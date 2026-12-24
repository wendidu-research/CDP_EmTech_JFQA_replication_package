"""
Step 1: Find EmTech dictionary terms in earnings call transcripts.

Input
  data/raw/earnings_call_sentences/*.csv
      One file per earnings call, one row per sentence. Required columns:
      filename, source, yearfolder, id_paragraph, id_sentence, sentence.
  data/dictionary/emtech_dictionary.csv

Output
  output/parsed_sentences/{start}_{end}.csv
      One row per occurrence of a dictionary term in a sentence: all columns of
      the transcript row, plus
        buzzword          the matched term (as normalized/escaped pattern)
        id_buzzword_show  0, 1, 2, ... for repeated occurrences in the sentence
  output/parse_errors/{start}_{end}.csv
      Transcript files that could not be processed (if any).

Matching
  Text is cleaned with ftfy, hyphens and en dashes become spaces, and the text
  is lower-cased. Multi-word terms are counted with re.finditer (the terms are
  regular expression patterns). Single-word terms are counted among NLTK word
  tokens.

Usage
  python code/01_parse_transcripts.py [n_workers]      (default 16)
  Results do not depend on the number of workers; only how rows are split 
  across chunk files.
"""

import sys
import multiprocessing
from pathlib import Path
from time import time

import nltk
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config
from dictionary import load_dictionary
from textmatch import count_terms, normalize_text

nltk.download("punkt", quiet=True)      # tokenizer data for nltk.word_tokenize
nltk.download("punkt_tab", quiet=True)  # required by NLTK >= 3.8.2


# --------------------------------------------------------------------------
# Dictionary
# --------------------------------------------------------------------------
PHRASES, DICT = load_dictionary(config.DICTIONARY_FILE)
MULTIWORD = DICT["multiword"]
UNIGRAMS = DICT["unigrams"]


def check_dictionary():
    if not config.CHECK_COUNTS:
        return
    e = config.EXPECTED
    assert len(PHRASES) == e["dictionary_phrases"]
    assert len(DICT["normalized"]) == e["normalized_terms"]
    assert len(MULTIWORD) == e["multiword_patterns"]
    assert len(UNIGRAMS) == e["unigram_terms"]


# --------------------------------------------------------------------------
# Matching (see textmatch.py)
# --------------------------------------------------------------------------
def parse_transcript(transcript, multiword_terms, unigram_terms):
    """Return one row per term occurrence for one sentence-level transcript."""
    transcript["sentence"] = transcript["sentence"].apply(normalize_text)

    # Screen the whole call first; only calls with a match are parsed by sentence
    found = count_terms(" ".join(list(transcript["sentence"])), multiword_terms, unigram_terms)
    if not found:
        return pd.DataFrame()

    multiword_set, unigram_set = set(multiword_terms), set(unigram_terms)
    call_multiword = [t for t in found if t in multiword_set]
    call_unigrams = [t for t in found if t in unigram_set]

    pieces = []
    for _, row in transcript.iterrows():
        for term, freq in count_terms(row["sentence"], call_multiword, call_unigrams).items():
            row["buzzword"] = term
            for k in range(freq):
                row["id_buzzword_show"] = k
                pieces.append(pd.DataFrame(row).T)

    return pd.concat(pieces, ignore_index=True) if pieces else pd.DataFrame()


# --------------------------------------------------------------------------
# Batch processing
# --------------------------------------------------------------------------
def parse_chunk(start, end, filenames):
    """Parse transcripts filenames[start:end] and write one output chunk."""
    results, errors = [], []

    for i in range(start, min(end, len(filenames))):
        filename = filenames[i]
        print(i, flush=True)
        try:
            transcript = pd.read_csv(config.TRANSCRIPT_SENTENCE_DIR / filename)
            parsed = parse_transcript(transcript, MULTIWORD, UNIGRAMS)
            if parsed.shape[0] > 0:
                results.append(parsed)
        except Exception as exc:  # record and continue, as in the original run
            errors.append({"filename": filename, "error": repr(exc)})

    tag = f"{start}_{end}.csv"
    if results:
        pd.concat(results, ignore_index=True).to_csv(config.PARSED_SENTENCE_DIR / tag, index=False)
    if errors:
        pd.DataFrame(errors).to_csv(config.PARSE_ERROR_DIR / tag, index=False)


def chunk_bounds(n_files, n_workers):
    """Split [0, n_files) into n_workers equal chunks (last ones may be short)."""
    end = n_files
    if end % n_workers:
        end = (end // n_workers + 1) * n_workers
    size = end // n_workers
    return [(k * size, (k + 1) * size) for k in range(n_workers)]


def main(n_workers=16):
    check_dictionary()
    for folder in (config.PARSED_SENTENCE_DIR, config.PARSE_ERROR_DIR):
        folder.mkdir(parents=True, exist_ok=True)
        for old in folder.glob("*.csv"):  # chunk names depend on the worker count
            old.unlink()

    filenames = sorted(p.name for p in config.TRANSCRIPT_SENTENCE_DIR.glob("*.csv"))
    print("number of files", len(filenames))

    jobs = [multiprocessing.Process(target=parse_chunk, args=(s, e, filenames))
            for s, e in chunk_bounds(len(filenames), n_workers)]
    for job in jobs:
        job.start()
    for job in jobs:
        job.join()


if __name__ == "__main__":
    t0 = time()
    main(int(sys.argv[1]) if len(sys.argv) > 1 else 16)
    print(f"done in {(time() - t0) / 60:.1f} minutes")
