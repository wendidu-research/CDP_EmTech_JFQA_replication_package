"""
Step 9: Investment references to successful vs. unsuccessful technologies (Table 6).

A technology referenced in call year y is "successful" if its patent_num_3y
(step 8; 0 if it has no CPC domain) is at or above a percentile of
patent_num_3y across all baseline technologies of year y:
  50th (median), 66th (top tercile), 75th (top quartile), 80th (top quintile).
Each baseline investment reference is then classified through its matched
spelling. A spelling can belong to several dictionary terms; it takes the
classification of the term with the most patents.

Input
  output/emtech_discussion_classified.csv                  (step 3)
  data/derived/emtech_year_patents_3y_20260401.csv          (authors' step 8 output; default)
    or output/emtech_year_patents_3y.csv                    (rerun of step 8)
  output/earnings_calls_for_reg_sample_with_EmTech_inv_info.csv   (step 7, for the check)

Output
  output/technology_success_by_call.csv
      Per call: success_{p} / fail_{p} = number of baseline investment
      references to successful / unsuccessful technologies, p in 50, 66, 75, 80
      (missing when zero). In the paper,
        INVESTMENT_SUCCESSFUL_ET   = 1 if success_p > 0
        INVESTMENT_UNSUCCESSFUL_ET = 1 if fail_p > 0
      For every call, success_p + fail_p = freq_90_t3_inv_electra.

Usage
  python code/09_technology_success.py
"""

import sys
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config
from dictionary import load_dictionary
from investment_refs import CALL_KEYS, load_classified

PERCENTILES = {50: 0.50, 66: 0.66, 75: 0.75, 80: 0.80}


def check(name, value):
    print(f"  {name}: {value}")
    if config.CHECK_COUNTS:
        assert value == config.EXPECTED[name], f"{name}: expected {config.EXPECTED[name]}"


def classify_technologies(tech):
    """Add d_sf_{p} = 1 if patent_num_3y is at or above the year's p-th percentile."""
    tech = tech.copy()
    tech["patent_num_3y"] = tech["patent_num_3y"].fillna(0)
    assert not tech.duplicated(subset=["year", "clean_words"]).any()
    for p, q in PERCENTILES.items():
        tech[f"sf_{p}"] = tech.groupby(["year"])["patent_num_3y"].transform(lambda x: x.quantile(q))
    for p in PERCENTILES:
        tech[f"d_sf_{p}"] = 0
        tech.loc[tech["patent_num_3y"] >= tech[f"sf_{p}"], f"d_sf_{p}"] = 1
        share = tech[f"d_sf_{p}"].mean()
        print(f"  share successful at {p}th percentile: {share}")
        if config.CHECK_COUNTS:
            assert share == config.EXPECTED["share_successful"][p]
    return tech


def by_spelling(tech, variants):
    """One row per (year, spelling); a spelling shared by several terms keeps
    the term with the most patents."""
    terms = set(tech["clean_words"].unique())
    spellings = pd.DataFrame([(k, list(v)) for k, v in variants.items() if k in terms],
                             columns=["clean_words", "buzzword"])
    df = tech.merge(spellings, on="clean_words", how="left")
    assert df.shape[0] == tech.shape[0]
    df = df.explode("buzzword").reset_index(drop=True)
    check("technology_year_spellings", df.shape[0])
    df = df.sort_values(by=["year", "buzzword", "patent_num_3y"], ascending=False).reset_index(drop=True)
    df = df.drop_duplicates(subset=["year", "buzzword"])
    check("unique_technology_year_spellings", df.shape[0])
    return df


def main():
    print("Loading baseline investment references")
    refs = load_classified()
    refs["label_invest_electra"] = refs["label_invest_electra"].astype(str).str.replace("LABEL_", "").astype(int)
    refs = refs[(refs["label_invest_electra"] == 1) & (refs["freq_n_90_t3"] == 1)]
    check("baseline_investment_references", refs.shape[0])
    assert (refs["year"] == refs["eventdate_est"] // 10000).all()

    src = config.PROVIDED_TECH_PATENTS_FILE if config.USE_PROVIDED_TECH_PATENTS else config.TECH_PATENTS_OUTPUT
    print(f"Classifying technologies ({src.name})")
    tech = pd.read_csv(src)
    check("technology_years", tech.shape[0])
    tech = classify_technologies(tech)

    _, d = load_dictionary(config.DICTIONARY_FILE)
    spell = by_spelling(tech, d["variants"])

    refs = refs.merge(spell[["year", "buzzword"] + [f"d_sf_{p}" for p in PERCENTILES]],
                      on=["year", "buzzword"], how="left")
    for p in PERCENTILES:
        assert not refs[f"d_sf_{p}"].isna().any(), "every reference must match a technology-year"

    calls = pd.read_csv(config.REGRESSION_DATA_FILE)
    out = calls[["yearfolder", "source", "filename"]].copy()
    for p in PERCENTILES:
        counts = refs.pivot_table(index=["yearfolder", "source", "filename"], columns=f"d_sf_{p}",
                                  values="buzzword", aggfunc=len)
        counts.columns = [f"fail_{p}", f"success_{p}"]
        counts.reset_index(inplace=True)
        out = out.merge(counts, on=["yearfolder", "source", "filename"], how="left")
        assert out.shape[0] == calls.shape[0]
        assert (calls["freq_90_t3_inv_electra"] == out[[f"fail_{p}", f"success_{p}"]].sum(axis=1)).all()

    out = out[CALL_KEYS + [c for p in PERCENTILES for c in (f"fail_{p}", f"success_{p}")]]
    out.to_csv(config.TECH_SUCCESS_FILE, index=False)
    print(f"Wrote {config.TECH_SUCCESS_FILE}")


if __name__ == "__main__":
    main()
