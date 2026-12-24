"""
Step 2: Select EmTech discussions and build the text passed to the language model.

Input
  output/parsed_sentences/*.csv                     (from step 1)
  data/raw/earnings_calls_for_reg_sample_20241201.csv
  data/raw/earnings_call_sentences/*.csv            (for context sentences)
  data/dictionary/emtech_dictionary.csv

Steps
  1. Keep term occurrences in calls that are in the regression sample and
     date each call (year = year of eventdate_est).
  2. Drop matches of "led" unless the sentence contains upper-case "LED".
  3. A technology that is emerging in year y (cosine similarity >= cut-off)
     flags calls held in a window around y: t1 = [y], t2 = [y, y+1],
     t3 = [y-1, y+1]. Write 0/1 indicators freq_n_{cutoff}_{window} for
     cut-offs 0.80, 0.85, 0.90, 0.95.
  4. Keep occurrences flagged under the widest definition (0.80, t3), which
     contains all narrower ones. The baseline measure in the paper uses the
     rows with freq_n_90_t3 == 1; the other indicators give Table IA.5.
  5. For each occurrence, join the sentence with the sentences before and
     after it (discussion_3sents) and replace the matched technology with
     <TECH> (discussion_3sents_mask), so the language model cannot use the
     technology name itself.

Output
  output/emtech_discussion_with_80_t3_for_labeling.csv

Usage
  python code/02_extract_emtech_discussions.py
"""

import re
import sys
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config
from dictionary import load_dictionary, load_term_years

CALL_KEYS = ["filename", "source", "yearfolder"]


def check(name, value):
    """Compare a count with the authors' run (config.EXPECTED)."""
    print(f"  {name}: {value}")
    if config.CHECK_COUNTS:
        expected = config.EXPECTED[name]
        assert value == expected, f"{name}: got {value}, expected {expected}"


def report(name, value):
    """Counts over all parsed transcripts: depend on which transcripts were parsed
    in step 1, not on the results for the sample calls. Reported, not enforced."""
    expected = config.EXPECTED[name]
    note = "same as" if value == expected else "authors' run, with all their parsed transcripts:"
    print(f"  {name}: {value}  ({note} {expected})")


def chunk_start(path):
    return int(path.stem.split("_")[0])


# --------------------------------------------------------------------------
# 1. Parsed occurrences within the regression sample
# --------------------------------------------------------------------------
def load_occurrences():
    print("Loading parsed occurrences")
    reg_sample = pd.read_csv(config.REGRESSION_SAMPLE_FILE)
    check("regression_sample_calls", reg_sample.shape[0])

    files = sorted(config.PARSED_SENTENCE_DIR.glob("*.csv"), key=chunk_start)
    print(f"  parsed chunk files: {len(files)}")  # equals the number of workers in step 1
    parsed = pd.concat([pd.read_csv(f) for f in files], ignore_index=True)

    assert not parsed.duplicated(keep=False).any()
    report("parsed_rows", parsed.shape[0])
    report("parsed_calls", parsed[CALL_KEYS].drop_duplicates().shape[0])

    terms_found = list(parsed["buzzword"].unique())
    report("distinct_terms_found", len(terms_found))

    df = parsed.merge(reg_sample[CALL_KEYS + ["eventdate_est"]], on=CALL_KEYS, how="left")
    df = df[~df["eventdate_est"].isna()]
    check("rows_in_regression_sample", df.shape[0])

    df["year"] = df["eventdate_est"] // 10000
    assert not df["year"].isna().any()

    # "led" is only a technology when written as LED
    is_led = df["buzzword"].isin(["led"])
    df = df[~is_led | (is_led & (df["sentence"].str.count("LED") > 0))]
    check("rows_after_led_filter", df.shape[0])
    check("calls_after_led_filter", df[CALL_KEYS].drop_duplicates().shape[0])

    return df, terms_found


# --------------------------------------------------------------------------
# 2. Year-specific EmTech indicators
# --------------------------------------------------------------------------
def add_emtech_flags(df, terms_found, term_years, variants, threshold):
    """Add freq_n_{threshold}_{t1,t2,t3}: 1 if the matched term is an EmTech
    term with cosine >= threshold in a year inside the window."""
    tag = round(threshold * 100)
    kept = term_years[term_years["cosine"] >= threshold]
    if config.CHECK_COUNTS:
        assert kept.shape[0] == config.EXPECTED["term_years_by_threshold"][threshold]

    for window in config.YEAR_WINDOWS:
        df[f"freq_n_{tag}_{window}"] = 0

    for year in list(df["year"].unique()):
        for window, (lo, hi) in config.YEAR_WINDOWS.items():
            raw_terms = set(kept[kept["year"].between(year + lo, year + hi)]["clean_words"])
            spellings = set().union(*(variants[w] for w in raw_terms)) if raw_terms else set()
            matched = [t for t in terms_found if t in spellings]
            df.loc[(df["year"] == year) & (df["buzzword"].isin(matched)),
                   f"freq_n_{tag}_{window}"] = 1
    return df


# --------------------------------------------------------------------------
# 3. Context sentences and masking
# --------------------------------------------------------------------------
def mask_technology(text, buzzword):
    """Replace every token containing the matched term with <TECH>."""
    if buzzword != "led":
        target = " ".join(w for w in buzzword.split(" ") if w)
        return re.sub(r"\S*" + target + r"\S*", "<TECH>", text, flags=re.IGNORECASE)
    return re.sub(r"\S*LED\S*", "<TECH>", text)  # case-sensitive for LED


def add_context(sample):
    """Add the [-1, +1] sentence window and its masked version."""
    discussions, masked = [], []
    cached_path, transcript = None, None

    for i in range(sample.shape[0]):
        if i % 10000 == 0:
            print(f"  {i} / {sample.shape[0]}")
        row = sample.iloc[i]

        name = row["filename"].replace(".xml", "")
        path = config.TRANSCRIPT_SENTENCE_DIR / f"{row['source']}_{int(row['yearfolder'])}_{name}.csv"
        if path != cached_path:  # rows of the same call are contiguous
            transcript = pd.read_csv(path)
            transcript.sort_values(by=["id_paragraph", "id_sentence"], ascending=True, inplace=True)
            transcript.reset_index(inplace=True, drop=True)
            cached_path = path

        loc = int(transcript[(transcript["id_paragraph"] == int(row["id_paragraph"]))
                             & (transcript["id_sentence"] == int(row["id_sentence"]))].index[0])
        window = transcript.iloc[max(0, loc - 1):min(transcript.index.max() + 1, loc + 2)]
        if not 2 <= window.shape[0] <= 3:
            raise ValueError(f"unexpected context length for row {i}")

        text = " ".join(list(window["sentence"]))
        discussions.append(text)
        masked.append(mask_technology(text, str(row["buzzword"])))

    sample["discussion_3sents"] = discussions
    sample["discussion_3sents_mask"] = masked
    assert (sample["discussion_3sents_mask"].astype(str).str.count("<TECH>") > 0).all()
    return sample


# --------------------------------------------------------------------------
def main():
    df, terms_found = load_occurrences()

    print("Building dictionary variants")
    phrases, d = load_dictionary(config.DICTIONARY_FILE)
    if config.CHECK_COUNTS:
        assert len(phrases) == config.EXPECTED["dictionary_phrases"]
        assert len(d["normalized"]) == config.EXPECTED["normalized_terms"]
    variants = d["variants"]
    all_spellings = set().union(*variants.values())
    assert all(t in all_spellings for t in terms_found), "matched term missing from dictionary"

    term_years = load_term_years(config.DICTIONARY_FILE)
    assert set(term_years["clean_words"]) == set(variants.keys())
    baseline_phrases = (term_years[term_years["cosine"] >= 0.90][["year", "clean_words"]]
                        .drop_duplicates().shape[0])
    print(f"  dictionary phrases at 0.90 (technology-year): {baseline_phrases}")
    assert baseline_phrases == config.EXPECTED["baseline_dictionary_phrases"]

    years = df["year"].unique()
    check("n_years", len(years))
    check("first_year", min(years))
    check("last_year", max(years))

    print("Flagging EmTech terms")
    thresholds = list(config.FLAG_THRESHOLDS)
    if config.SAMPLE_THRESHOLD not in thresholds:
        thresholds.append(config.SAMPLE_THRESHOLD)
    for threshold in sorted(thresholds):
        df = add_emtech_flags(df, terms_found, term_years, variants, threshold)

    sample_col = f"freq_n_{round(config.SAMPLE_THRESHOLD * 100)}_{config.SAMPLE_WINDOW}"
    sample = df[df[sample_col] == 1].reset_index(drop=True)
    print(f"  EmTech occurrences ({sample_col}): {sample.shape[0]}")
    expected = config.EXPECTED["emtech_rows"].get((config.SAMPLE_THRESHOLD, config.SAMPLE_WINDOW))
    if config.CHECK_COUNTS and expected is not None:
        assert sample.shape[0] == expected
    n_base = int((sample[config.BASELINE_COLUMN] == 1).sum())
    print(f"  of which baseline ({config.BASELINE_COLUMN} == 1): {n_base}")
    if config.CHECK_COUNTS and config.EXPECTED["baseline_rows"] is not None:
        assert n_base == config.EXPECTED["baseline_rows"]

    print("Adding context sentences")
    sample = add_context(sample)

    out = config.extraction_output_file()
    out.parent.mkdir(parents=True, exist_ok=True)
    sample.to_csv(out, index=False)
    print(f"Wrote {out}")


if __name__ == "__main__":
    main()
