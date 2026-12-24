"""
Step 7: Build the call-level regression data set.

For every call in the regression sample (identified by filename, source,
yearfolder; with permno and eventdate_est), writes
  freq_{cutoff}_t{window}_inv_{model}
      number of EmTech references classified as investment-related in the call:
      the baseline freq_90_t3_inv_electra, and the alternative definitions of
      Table IA.5 (80/85/95 at t3 for electra and mpnet; 90 at t1 and t2 for electra).
      In the paper,
        ET_INVESTMENT           = 1 if freq_90_t3_inv_electra > 0
        ET_INVESTMENT_INTENSITY = freq_90_t3_inv_electra / word count (standardized)
  pt_n_*_emtech_inv_*         related-technology patents (step 5)
  jp_num_emtech_inv_4q        related-technology job postings (step 6)
  pastemtechinv               1 if the firm had a call with a baseline investment
                              reference in the 5 years (5 x 365 days) before this call

Input
  data/raw/earnings_calls_for_reg_sample_20241201.csv
  output/emtech_discussion_classified.csv, patent_outcomes.csv, job_posting_outcomes.csv

Output
  output/earnings_calls_for_reg_sample_with_EmTech_inv_info.csv

Usage
  python code/07_build_call_level_measures.py
"""

import sys
import bisect
import datetime
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config
from investment_refs import CALL_KEYS, baseline_counts_by_call, call_key, load_classified
from importlib import import_module

PATENT_COLUMNS = import_module("05_patent_outcomes").OUTCOME_COLUMNS

# Investment-reference counts used in the paper: baseline (90, t3, ELECTRA) and the
# alternative definitions of Table IA.5 (cut-offs 80/85/95 at t3 with ELECTRA and mpnet;
# windows t1 and t2 at 90 with ELECTRA). All 24 are computed (and checked); these are kept.
USED_COUNTS = ["freq_90_t3_inv_electra"] + [f"freq_{c}_t3_inv_{m}" for m in ("electra", "mpnet") for c in (80, 85, 95)] \
              + ["freq_90_t1_inv_electra", "freq_90_t2_inv_electra"]


def check_missing(df, column, name):
    n = int(df[column].isna().sum())
    print(f"  {name}: {n}")
    if config.CHECK_COUNTS:
        assert n == config.EXPECTED[name], f"{name}: expected {config.EXPECTED[name]}"


def add_reference_counts(calls):
    """Count investment-related EmTech references per call, for every
    cut-off, window and model."""
    refs = load_classified()
    for model in ("electra", "mpnet"):
        col = f"label_invest_{model}"
        assert set(refs[col].unique()) == {"LABEL_1", "LABEL_0"}
        refs[col] = refs[col].astype(str).str.replace("LABEL_", "").astype(int)

    out = calls.copy()
    for cutoff in (80, 85, 90, 95):
        for window in (1, 2, 3):
            for model in ("electra", "mpnet"):
                name = f"freq_{cutoff}_t{window}_inv_{model}"
                counts = refs[refs[f"freq_n_{cutoff}_t{window}"] == 1].pivot_table(
                    index=CALL_KEYS, values=f"label_invest_{model}", aggfunc=np.nansum)
                counts.columns = [name]
                counts.reset_index(inplace=True)
                out = out.merge(counts, on=CALL_KEYS, how="left")
                assert out.shape[0] == calls.shape[0]
                out[name] = out[name].fillna(0)

    for model in ("electra", "mpnet"):
        n = int((out[f"freq_90_t3_inv_{model}"] > 0).sum())
        print(f"  calls with a baseline investment reference ({model}): {n}")
        if config.CHECK_COUNTS:
            assert n == config.EXPECTED[f"calls_with_inv_ref_{model}"]
    return out


def merge_outcomes(df):
    pt = pd.read_csv(config.PATENT_OUTCOMES_FILE)[CALL_KEYS + PATENT_COLUMNS]
    assert pt.shape[0] == df.shape[0] and not pt.duplicated(subset=CALL_KEYS).any()
    out = df.merge(pt, on=CALL_KEYS, how="left")
    check_missing(out, "pt_n_ap_val_emtech_inv_4q", "missing_pt_n_ap_val_emtech_inv_4q")
    check_missing(out, "pt_n_val_emtech_inv_12q", "missing_pt_n_val_emtech_inv_12q")

    jp = pd.read_csv(config.JOB_OUTCOMES_FILE)[CALL_KEYS + ["jp_num_emtech_inv_4q"]]
    assert jp.shape[0] == df.shape[0] and not jp.duplicated(subset=CALL_KEYS).any()
    out = out.merge(jp, on=CALL_KEYS, how="left")
    assert out.shape[0] == df.shape[0] and not out["jp_num_emtech_inv_4q"].isna().any()
    return out


def past_investment_reference(df):
    """1 if the same firm had a call with freq_90_t3_inv_electra > 0 on a
    date in [call date - 5*365 days, call date)."""
    flag = np.zeros(df.shape[0], dtype=int)
    for _, g in df.groupby("permno", sort=False):
        positive = sorted(int(x) for x in g.loc[g["freq_90_t3_inv_electra"] > 0, "eventdate_est"])
        if not positive:
            continue
        for idx, date in zip(g.index, g["eventdate_est"]):
            date = int(date)
            start = int((datetime.datetime.strptime(str(date), "%Y%m%d")
                         - datetime.timedelta(days=5 * 365)).strftime("%Y%m%d"))
            if bisect.bisect_left(positive, date) > bisect.bisect_left(positive, start):
                flag[df.index.get_loc(idx)] = 1
    return flag


def main():
    calls = pd.read_csv(config.REGRESSION_SAMPLE_FILE)
    if config.CHECK_COUNTS:
        assert calls.shape[0] == config.EXPECTED["regression_sample_calls"]

    # Every baseline EmTech occurrence (step 3) belongs to a call of the sample
    counts = baseline_counts_by_call()
    assert set(counts) <= {call_key(r) for r in calls[CALL_KEYS].to_dict("records")}, \
        "occurrences in calls outside the sample"
    print(f"  calls with a baseline EmTech occurrence: {len(counts)}")

    print("Counting investment references")
    df = add_reference_counts(calls)
    print("Merging patent and job posting outcomes")
    df = merge_outcomes(df)
    print("Past investment references")
    df["pastemtechinv"] = past_investment_reference(df)

    out = df[CALL_KEYS + ["permno", "eventdate_est"] + USED_COUNTS + PATENT_COLUMNS
             + ["jp_num_emtech_inv_4q", "pastemtechinv"]]
    out.to_csv(config.REGRESSION_DATA_FILE, index=False)
    print(f"Wrote {config.REGRESSION_DATA_FILE} ({out.shape[0]} calls)")


if __name__ == "__main__":
    main()
