"""
Step 15: Citations of the related-technology patents after each call
(Table IA.7, Panels C-D; Table IA.9).

1. Adjusted citations of each KPSS patent: its forward citations (KPSS `cites`,
   2023 update) divided by the average citations of KPSS patents in the same
   CPC class and filing year. A patent's CPC class is that of its first
   inventional CPC classification in PatentsView (as in step 8). Missing for
   patents without a CPC classification, and for class-years whose patents
   all have zero citations.
2. For each call, the related-technology patents of step 5 (same windows: 12
   quarters for grants, 4 quarters for filings; call date excluded, end date
   included), and their split into exploitative and exploratory patents of
   step 11, and the sum of their adjusted citations:
     pt_n_cit_em_12q,    pt_n_cit_em_12q_exp,    pt_n_cit_em_12q_no_exp
     pt_n_ap_cit_em_4q,  pt_n_ap_cit_em_4q_exp,  pt_n_ap_cit_em_4q_no_exp
   Missing when there is no such patent; patents with missing adjusted
   citations count as 0 in the sums.

Input
  output/parsed_patents/*.csv, output/emtech_discussion_classified.csv   (steps 4, 3)
  output/patent_self_citations.csv                                        (step 10)
  data/raw/KPSS_2023.csv, data/raw/g_cpc_current.tsv
  data/raw/earnings_calls_for_reg_sample_20241201.csv

Output
  output/patent_citation_outcomes.csv   one row per call in the regression sample

Usage
  python code/15_patent_citation_outcomes.py
"""

import sys
from importlib import import_module
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config
from dictionary import load_dictionary, related_spellings
from investment_refs import CALL_KEYS, baseline_counts_by_call, baseline_terms_by_call, call_key

step5 = import_module("05_patent_outcomes")
step8 = import_module("08_technology_patents")
step11 = import_module("11_patent_outcomes_by_exploitation")

OUTCOME_COLUMNS = [f"{prefix}_cit_em_{q}q{cls}" for prefix, _, q in step11.WINDOWS
                   for cls in ("", "_exp", "_no_exp")]


def check(name, value):
    print(f"  {name}: {value}", flush=True)
    if config.CHECK_COUNTS:
        assert value == config.EXPECTED[name], f"{name}: expected {config.EXPECTED[name]}"


def adjusted_citations():
    """{patent_num: adjusted citations} for KPSS patents with a CPC class."""
    kpss = pd.read_csv(config.KPSS_FILE)
    if config.CHECK_COUNTS:
        assert kpss.shape == config.EXPECTED["kpss_shape"]
    assert not kpss["patent_num"].duplicated().any()

    cpc = step8.first_inventional_cpc()
    check("patents_with_first_inventional_cpc", cpc.shape[0])
    df = kpss.merge(cpc[["patent_num", "cpc_class"]], on="patent_num", how="left")
    assert df.shape[0] == kpss.shape[0]
    check("kpss_patents_without_cpc", int(df["cpc_class"].isna().sum()))
    df = df[df["cpc_class"].notna()].copy()

    df["year"] = df["filing_date"] // 10000
    assert not df["year"].isna().any()
    assert not df["cites"].isna().any() and (df["cites"] >= 0).all()
    avg = df.groupby(["cpc_class", "year"])["cites"].mean().rename("avg_class_year")
    check("cpc_class_years", avg.shape[0])
    df = df.merge(avg.reset_index(), on=["cpc_class", "year"], how="left")
    assert not df["avg_class_year"].isna().any()
    check("patents_in_zero_citation_class_years", int((df["avg_class_year"] == 0).sum()))

    df["adj_cites"] = df["cites"] / df["avg_class_year"]
    df.loc[df["avg_class_year"] == 0, "adj_cites"] = np.nan
    return dict(zip(df["patent_num"], df["adj_cites"]))


def citation_outcomes(firm_patents, date, spellings, exploiting):
    """Sums of adjusted citations for one call; NaN when there is no patent."""
    out = {}
    related = firm_patents[firm_patents["buzzword"].isin(spellings)]
    for prefix, date_col, q in step11.WINDOWS:
        end = step5.add_days(date, q * 91)
        hits = related[(related[date_col] > date) & (related[date_col] <= end)]
        hits = hits.drop_duplicates(subset="patent_num")
        if hits.shape[0] == 0:
            continue
        out[f"{prefix}_cit_em_{q}q"] = sum(hits["adj_cites"].dropna())
        flag = hits["patent_num"].map(exploiting)
        assert not flag.isna().any(), "a related patent is missing from step 10"
        for cls, value in (("_exp", 1), ("_no_exp", 0)):
            group = hits[(flag == value).to_numpy()]
            if group.shape[0] > 0:
                out[f"{prefix}_cit_em_{q}q{cls}"] = sum(group["adj_cites"].dropna())
    return out


def main():
    print("Adjusted citations")
    adj = adjusted_citations()

    print("Loading inputs")
    calls = pd.read_csv(config.REGRESSION_SAMPLE_FILE)
    terms_by_call = baseline_terms_by_call()
    emtech_counts = baseline_counts_by_call()  # call-level freq_n_90_t3
    _, d = load_dictionary(config.DICTIONARY_FILE)
    by_firm, patenting_firms = step5.load_patents()
    by_firm = {k: g.assign(adj_cites=g["patent_num"].map(adj)) for k, g in by_firm.items()}
    exploiting = step11.load_exploiting()

    print("Citations of related-technology patents")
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
        for col, value in citation_outcomes(firm_patents, int(row["eventdate_est"]), spellings, exploiting).items():
            results[col][i] = value

    out = calls[CALL_KEYS].copy()
    for col in OUTCOME_COLUMNS:
        out[col] = results[col]
    for prefix, _, q in step11.WINDOWS:  # exploitative + exploratory = total
        parts = out[[f"{prefix}_cit_em_{q}q_exp", f"{prefix}_cit_em_{q}q_no_exp"]]
        assert (parts.isna().all(axis=1) == out[f"{prefix}_cit_em_{q}q"].isna()).all()
        assert (parts.sum(axis=1) - out[f"{prefix}_cit_em_{q}q"].fillna(0)).abs().max() < 1e-6

    out.to_csv(config.CITATION_OUTCOMES_FILE, index=False)
    print(f"Wrote {config.CITATION_OUTCOMES_FILE}")
    for col in OUTCOME_COLUMNS:
        print(f"  calls with {col}: {out[col].notna().sum()}")


if __name__ == "__main__":
    main()
