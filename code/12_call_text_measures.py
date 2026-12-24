"""
Step 12: Word count, uncertainty, and R&D and technology discussion in each call.

For every call in the regression sample, reads the transcript file and computes
  n_words_split    number of words: whitespace-separated tokens of the transcript
                   file after cleaning (ftfy; hyphens and en dashes become spaces)
  per_uncertainty  Uncertainty (%): Loughran-McDonald uncertainty words as a
                   percentage of the words found in the LM Master Dictionary (2020),
                   following Bill McDonald's Generic_Parser.py
  rd_textual       R&D discussion intensity (%): occurrences of 'R&D', 'research and
                   development', 'development and innovation', 'innovation and
                   development', 'research and innovation' / n_words_split * 100
  tech_textual     Technology discussion intensity (%): occurrences of 'technology',
                   'tech', 'technological' / n_words_split * 100
Multi-word phrases are counted with regular-expression search on the lower-cased
text, single words among tokens split at spaces and . , ; '
Measures are not winsorized here.

Input
  data/raw/earnings_call_xml/{source}/{yearfolder}/{filename}   transcript files (licensed)
  data/raw/earnings_calls_for_reg_sample_20241201.csv            calls (filename, source, yearfolder)
  data/dictionary/LoughranMcDonald_MasterDictionary_2020.csv     LM Master Dictionary, 2020 version
  code/MOD_Load_MasterDictionary_v2020.py                        Bill McDonald's loader (unchanged)

Output
  output/call_text_measures.csv          one row per call in the regression sample
  output/call_text_measures_errors.csv   files that could not be processed (if any)

Usage
  python code/12_call_text_measures.py [n_workers]      (default 16)
"""

import re
import sys
import multiprocessing
from pathlib import Path
from time import time

import ftfy
import nltk
import pandas as pd
from nltk import FreqDist

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config
import MOD_Load_MasterDictionary_v2020 as LM
from investment_refs import CALL_KEYS

LM_DICTIONARY = LM.load_masterdictionary(str(config.LM_DICTIONARY_FILE), print_flag=False)

RD_PHRASES = ["r&d", "research and development", "development and innovation",
              "innovation and development", "research and innovation"]
TECH_PHRASES = ["technology", "tech", "technological"]
OUTPUT_COLUMNS = ["n_words_split", "per_uncertainty", "rd_textual", "tech_textual"]


def xml_path(source, yearfolder, filename):
    return Path(str(config.TRANSCRIPT_XML_PATTERN).format(
        source=source, yearfolder=yearfolder, filename=filename))


def read_text(raw, errors):
    """Decode a transcript file as Python's open(path, 'r') does on the
    cluster (UTF-8, universal newlines)."""
    text = raw.decode("utf-8", errors=errors)
    return text.replace("\r\n", "\n").replace("\r", "\n")


def clean(text):
    """Same cleaning as the other parsers: ftfy, hyphens and en dashes to spaces."""
    return ftfy.fix_text(text).replace("-", " ").replace("–", " ")


def uncertainty(text):
    """Uncertainty words in % of LM dictionary words (Generic_Parser.py).
    None if the text has no LM dictionary word."""
    doc = re.sub("(May|MAY)", " ", text).upper()  # drop all May month references
    n_lm = n_uncertain = 0
    for token in re.findall(r"\w+", doc):          # \w+ splits hyphenated words
        if not token.isdigit() and len(token) > 1 and token in LM_DICTIONARY:
            n_lm += 1
            if LM_DICTIONARY[token].uncertainty:
                n_uncertain += 1
    return n_uncertain / n_lm * 100 if n_lm else None


def phrase_count(text, phrases):
    """Total occurrences of the phrases in the lower-cased text."""
    text = text.lower()
    tokens = FreqDist(nltk.regexp_tokenize(text, pattern=r"\s|[\.,;']", gaps=True))
    return sum(sum(1 for _ in re.finditer(p, text)) if len(p.split()) > 1 else tokens[p]
               for p in phrases)


def describe(exc):
    """Error type and message, without the file content a decoding error carries."""
    return f"{type(exc).__name__}: {exc}"


def measure_call(key):
    filename, source, yearfolder = key
    row, errors = {}, []
    try:
        raw = xml_path(source, yearfolder, filename).read_bytes()
    except Exception as exc:
        return key, row, [("read", describe(exc))]

    try:  # word count and uncertainty
        text = clean(read_text(raw, "strict"))
        per = uncertainty(text)
        if per is None:
            errors.append(("uncertainty", "no word of the LM dictionary"))
        else:
            row["n_words_split"] = len(text.split())
            row["per_uncertainty"] = per
    except Exception as exc:
        errors.append(("uncertainty", describe(exc)))

    try:  # phrases
        text = clean(read_text(raw, "ignore"))
        row["rd_count"] = phrase_count(text, RD_PHRASES)
        row["tech_count"] = phrase_count(text, TECH_PHRASES)
    except Exception as exc:
        errors.append(("phrases", describe(exc)))
    return key, row, errors


def main(n_workers=16):
    calls = pd.read_csv(config.REGRESSION_SAMPLE_FILE, usecols=CALL_KEYS)
    if config.CHECK_COUNTS:
        assert calls.shape[0] == config.EXPECTED["regression_sample_calls"]
    keys = [(str(f), str(s), int(y)) for f, s, y in zip(calls["filename"], calls["source"], calls["yearfolder"])]
    print(f"calls: {len(keys)}", flush=True)

    rows, errors = [], []
    with multiprocessing.Pool(n_workers) as pool:
        for i, (key, row, errs) in enumerate(pool.imap(measure_call, keys, chunksize=100)):
            rows.append(row)
            errors += [dict(zip(CALL_KEYS, key), part=p, error=e) for p, e in errs]
            if i % 10000 == 0:
                print(f"  {i} / {len(keys)}", flush=True)

    m = pd.DataFrame(rows, columns=["n_words_split", "per_uncertainty", "rd_count", "tech_count"])
    out = calls.reset_index(drop=True)
    out["n_words_split"] = m["n_words_split"]
    out["per_uncertainty"] = m["per_uncertainty"]
    out["rd_textual"] = m["rd_count"] / m["n_words_split"] * 100
    out["tech_textual"] = m["tech_count"] / m["n_words_split"] * 100

    config.CALL_TEXT_MEASURES_FILE.parent.mkdir(parents=True, exist_ok=True)
    out.to_csv(config.CALL_TEXT_MEASURES_FILE, index=False)
    print(f"Wrote {config.CALL_TEXT_MEASURES_FILE}")
    for col in OUTPUT_COLUMNS:
        print(f"  missing {col}: {int(out[col].isna().sum())}")

    err_file = config.CALL_TEXT_MEASURES_FILE.with_name("call_text_measures_errors.csv")
    if errors:
        pd.DataFrame(errors).to_csv(err_file, index=False)
        print(f"  {len(errors)} problems, see {err_file}")
    elif err_file.exists():
        err_file.unlink()


if __name__ == "__main__":
    t0 = time()
    main(int(sys.argv[1]) if len(sys.argv) > 1 else 16)
    print(f"done in {(time() - t0) / 60:.1f} minutes")
