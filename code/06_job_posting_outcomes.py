"""
Step 6: Related-technology job postings after each earnings call.

For each call in the regression sample that contains a baseline investment
reference (step 3), count the firm's job postings in the year after the call
(364 days; the call date excluded, the end date included) whose required
skills mention the same technologies (any spelling of the dictionary terms
mentioned in the call):
  jp_num_emtech_inv_4q   number of related-technology postings (0 if none)
The paper's RELATED_JOB_POSTING indicator is jp_num_emtech_inv_4q > 0.

Input
  data/raw/BGJobs_match_to_permno_20250103.csv
      Lightcast (Burning Glass) postings matched to CRSP PERMNO; columns used:
      JobID, permno, jobdate (YYYYMMDD), Skills
  output/emtech_discussion_classified.csv      (step 3)
  data/raw/earnings_calls_for_reg_sample_20241201.csv

Output
  output/job_posting_outcomes.csv   one row per call in the regression sample

Usage
  python code/06_job_posting_outcomes.py
"""

import sys
import datetime
from pathlib import Path

import nltk
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config
from dictionary import load_dictionary, related_spellings
from investment_refs import CALL_KEYS, baseline_counts_by_call, baseline_terms_by_call, call_key
from textmatch import SKILLS_TOKENIZER, count_terms, normalize_text

nltk.download("punkt", quiet=True)


def add_days(date, days):
    d = datetime.datetime.strptime(str(date), "%Y%m%d") + datetime.timedelta(days=days)
    return int(d.strftime("%Y%m%d"))


def check(name, value):
    print(f"  {name}: {value}")
    if config.CHECK_COUNTS:
        assert value == config.EXPECTED[name], f"{name}: expected {config.EXPECTED[name]}"


def load_postings():
    jp = pd.read_csv(config.JOB_POSTINGS_FILE, usecols=["JobID", "permno", "jobdate", "Skills"])
    check("job_postings", jp.shape[0])
    jp = jp[jp["permno"].notna() & jp["Skills"].notna()]
    check("job_postings_with_permno_and_skills", jp.shape[0])
    jp = jp.drop_duplicates()
    check("job_postings_deduplicated", jp.shape[0])
    assert not jp.duplicated(subset="JobID").any()
    return {permno: g for permno, g in jp.groupby("permno", sort=False)}


def main():
    print("Loading inputs")
    calls = pd.read_csv(config.REGRESSION_SAMPLE_FILE)
    terms_by_call = baseline_terms_by_call()
    emtech_counts = baseline_counts_by_call()  # call-level freq_n_90_t3
    _, d = load_dictionary(config.DICTIONARY_FILE)
    multiword, unigrams = set(d["multiword"]), set(d["unigrams"])
    postings_by_firm = load_postings()

    print("Counting related-technology job postings")
    counts = [0] * calls.shape[0]
    for i, row in enumerate(calls.to_dict("records")):
        if not emtech_counts.get(call_key(row), 0) > 0:
            continue
        terms = terms_by_call.get(call_key(row))
        if not terms:
            continue
        firm = postings_by_firm.get(int(row["permno"]))
        if firm is None:
            continue
        date = int(row["eventdate_est"])
        window = firm[(firm["jobdate"] > date) & (firm["jobdate"] <= add_days(date, 4 * 91))]
        if window.shape[0] == 0:
            continue
        spellings = related_spellings(d["variants"], terms)
        mw = [t for t in spellings if t in multiword]
        uni = [t for t in spellings if t in unigrams]
        counts[i] = sum(
            1 for skills in window["Skills"]
            if count_terms(normalize_text(str(skills)), mw, uni, tokenize=SKILLS_TOKENIZER.tokenize))

    out = calls[CALL_KEYS].copy()
    out["jp_num_emtech_inv_4q"] = counts
    config.JOB_OUTCOMES_FILE.parent.mkdir(parents=True, exist_ok=True)
    out.to_csv(config.JOB_OUTCOMES_FILE, index=False)
    print(f"Wrote {config.JOB_OUTCOMES_FILE}")
    print(f"  calls with a related posting: {(out['jp_num_emtech_inv_4q'] > 0).sum()}")


if __name__ == "__main__":
    main()
