"""
Step 5: Related-technology patents after each earnings call.

For each call in the regression sample that contains a baseline investment
reference (step 3), find the firm's patents whose descriptions mention the
same technologies (any spelling of the dictionary terms mentioned in the call),
and measure them after the call (91 days per quarter):
  pt_n_ap_num_emtech_inv_4q    number of patents applied for (filing date) within 4 quarters
  pt_n_ap_val_emtech_inv_4q    their total market value (KPSS xi_nominal, $ millions)
  pt_n_num_emtech_inv_12q      number of patents granted (issue date) within 12 quarters
  pt_n_val_emtech_inv_12q      their total market value
The window excludes the call date and includes the end date. Values are
missing when there is no such patent, and for firms with no patent granted
since 1996 in the KPSS data.

Input
  output/parsed_patents/*.csv                  (step 4)
  output/emtech_discussion_classified.csv      (step 3)
  data/raw/KPSS_2023.csv                       Kogan et al. (2017) patent data, 2023 update
  data/raw/earnings_calls_for_reg_sample_20241201.csv

Output
  output/patent_outcomes.csv   one row per call in the regression sample

Usage
  python code/05_patent_outcomes.py
"""

import sys
import datetime
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config
from dictionary import load_dictionary, related_spellings
from investment_refs import CALL_KEYS, baseline_counts_by_call, baseline_terms_by_call, call_key
from patents import load_parsed_patents

# Outcomes used in the paper: patents filed within 4 quarters, granted within 12 quarters
OUTCOME_COLUMNS = ["pt_n_ap_num_emtech_inv_4q", "pt_n_ap_val_emtech_inv_4q",
                   "pt_n_num_emtech_inv_12q", "pt_n_val_emtech_inv_12q"]


def add_days(date, days):
    d = datetime.datetime.strptime(str(date), "%Y%m%d") + datetime.timedelta(days=days)
    return int(d.strftime("%Y%m%d"))


def load_patents():
    patents, kpss = load_parsed_patents()
    # Firms with at least one patent granted since 1996
    patenting_firms = set(kpss[kpss["issue_date"] >= 19960101]["permno"].unique())
    by_firm = {permno: g for permno, g in patents.groupby("permno", sort=False)}
    return by_firm, patenting_firms


def patent_outcomes(firm_patents, date, spellings):
    """Outcomes for one call; missing (NaN) when no matching patent."""
    out = {}
    related = firm_patents[firm_patents["buzzword"].isin(spellings)]
    for q in (4, 12):
        end = add_days(date, q * 91)
        for prefix, date_col in (("pt_n", "issue_date"), ("pt_n_ap", "filing_date")):
            hits = related[(related[date_col] > date) & (related[date_col] <= end)]
            hits = hits.drop_duplicates(subset="patent_num")
            if hits.shape[0] > 0:
                out[f"{prefix}_num_emtech_inv_{q}q"] = hits.shape[0]
                out[f"{prefix}_val_emtech_inv_{q}q"] = sum(hits["xi_nominal"])
    return out


def main():
    print("Loading inputs")
    calls = pd.read_csv(config.REGRESSION_SAMPLE_FILE)
    terms_by_call = baseline_terms_by_call()
    emtech_counts = baseline_counts_by_call()  # call-level freq_n_90_t3
    _, d = load_dictionary(config.DICTIONARY_FILE)
    by_firm, patenting_firms = load_patents()

    print("Measuring related-technology patents")
    results = {c: np.full(calls.shape[0], np.nan) for c in OUTCOME_COLUMNS}
    for i, row in enumerate(calls.to_dict("records")):
        permno = int(row["permno"])
        if permno not in patenting_firms or not emtech_counts.get(call_key(row), 0) > 0:
            continue
        terms = terms_by_call.get(call_key(row))
        if not terms:
            continue
        firm_patents = by_firm.get(permno)
        if firm_patents is None:
            continue
        spellings = related_spellings(d["variants"], terms)
        for col, value in patent_outcomes(firm_patents, int(row["eventdate_est"]), spellings).items():
            if col in results:
                results[col][i] = value

    out = calls[CALL_KEYS].copy()
    for col in OUTCOME_COLUMNS:
        out[col] = results[col]
    config.PATENT_OUTCOMES_FILE.parent.mkdir(parents=True, exist_ok=True)
    out.to_csv(config.PATENT_OUTCOMES_FILE, index=False)
    print(f"Wrote {config.PATENT_OUTCOMES_FILE}")
    for col in ("pt_n_ap_val_emtech_inv_4q", "pt_n_val_emtech_inv_12q"):
        print(f"  calls with {col}: {out[col].notna().sum()}")


if __name__ == "__main__":
    main()
