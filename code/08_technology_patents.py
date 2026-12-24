"""
Step 8: Ex-post patenting in each emerging technology's domains (Section IV.C).

For every baseline EmTech term and call year y (2001-2022):
  1. The term's technological domains are the three CPC subclasses with the
     most patents mentioning the term (any spelling), among patents of sample
     firms (step 4 parsing). Each patent's CPC subclass is its first
     inventional CPC classification in PatentsView.
  2. patent_num_3y = number of patents in the whole PatentsView universe
     granted in those subclasses in years y+1 to y+3.
The baseline terms for call year y are those with cosine >= 0.90 for a year
in [y-1, y+1], matching the baseline window.

Input
  output/parsed_patents/*.csv                   (step 4)
  data/raw/KPSS_2023.csv
  data/raw/earnings_calls_for_reg_sample_20241201.csv   (sample firms: permno)
  data/raw/g_cpc_current.tsv, data/raw/g_patent.tsv     (PatentsView, release 2025-05-19)
  data/dictionary/emtech_dictionary.csv

Output
  output/emtech_year_patents_3y.csv
      year, clean_words, cpc_subclass (top subclasses joined by "---";
      missing if no sample-firm patent mentions the term), patent_num_3y

Note on ties: when CPC subclasses tie in patent count at the third place,
the choice follows pandas' default (non-stable) sort, as in the authors' run;
different NumPy versions or CPUs can break such ties differently. The authors'
output of this step is provided as data/derived/emtech_year_patents_3y_20260401.csv,
and step 9 uses it by default (config.USE_PROVIDED_TECH_PATENTS).

Usage
  python code/08_technology_patents.py
"""

import sys
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config
from dictionary import load_dictionary, load_term_years
from patents import load_parsed_patents


def check(name, value):
    print(f"  {name}: {value}")
    if config.CHECK_COUNTS:
        assert value == config.EXPECTED[name], f"{name}: expected {config.EXPECTED[name]}"


def first_inventional_cpc():
    """Each patent's first inventional CPC classification."""
    cpc = pd.read_csv(config.PATENTSVIEW_CPC_FILE, sep="\t")
    if config.CHECK_COUNTS:
        assert cpc.shape == config.EXPECTED["cpc_shape"]
    cpc = cpc[cpc["cpc_type"] == "inventional"]
    cpc = cpc.sort_values(by=["patent_id", "cpc_sequence"], ascending=True).reset_index(drop=True)
    cpc = cpc.drop_duplicates(subset="patent_id").rename(columns={"patent_id": "patent_num"})
    return cpc


def sample_firm_patents(cpc):
    """Parsed patents of sample firms, with their CPC subclass."""
    patents, kpss = load_parsed_patents()
    sample_permnos = pd.read_csv(config.REGRESSION_SAMPLE_FILE)["permno"].unique()
    check("sample_firms", len(sample_permnos))
    patents = patents[patents["permno"].isin(sample_permnos)]
    check("sample_firm_patent_term_rows", patents.shape[0])
    patents = patents.merge(cpc[["patent_num", "cpc_section", "cpc_class", "cpc_subclass", "cpc_group"]],
                            on="patent_num", how="left")
    check("sample_firm_rows_without_cpc", int(patents["cpc_group"].isna().sum()))
    return patents[patents["cpc_group"].notna()]


def baseline_terms_by_year(variants):
    """(year, clean_words) for every call year and baseline term in [y-1, y+1]."""
    term_years = load_term_years(config.DICTIONARY_FILE)
    assert set(term_years["clean_words"]) == set(variants.keys())
    t90 = term_years[term_years["cosine"] >= 0.90]
    rows = []
    for year in config.CALL_YEARS:
        words = sorted(set(t90[t90["year"].between(year - 1, year + 1)]["clean_words"]))
        rows += [(year, w) for w in words]
    df = pd.DataFrame(rows, columns=["year", "clean_words"])
    check("technology_years", df.shape[0])
    check("baseline_technologies", df["clean_words"].nunique())
    return df


def top_subclasses(patents, variants, terms):
    """{clean_words: top three CPC subclasses joined by '---'}."""
    by_term = {b: g[["cpc_subclass", "patent_num"]] for b, g in patents.groupby("buzzword", sort=False)}
    out = {}
    for key in variants:
        if key not in terms:
            continue
        pieces = [by_term[b] for b in variants[key] if b in by_term]
        if not pieces:
            continue
        counts = pd.concat(pieces).pivot_table(index="cpc_subclass", values="patent_num",
                                               aggfunc=lambda xx: len(xx.unique()))
        counts.reset_index(inplace=True)
        counts.sort_values(by="patent_num", ascending=False, inplace=True)  # default sort, as in the original
        out[key] = "---".join(list(counts.head(3)["cpc_subclass"]))
    return out


def grants_by_subclass_year(cpc):
    """{(cpc_subclass, grant year): number of patents granted}, whole USPTO universe."""
    gp = pd.read_csv(config.PATENTSVIEW_PATENT_FILE, sep="\t", usecols=["patent_id", "patent_date"])
    gp = gp[gp["patent_id"].astype(str).str.isnumeric()].copy()
    gp["patent_num"] = gp["patent_id"].astype(int)
    gp["patent_date"] = gp["patent_date"].astype(str).str.replace("-", "").astype(int)
    assert not gp.duplicated(subset="patent_num").any()
    cpc = cpc.merge(gp[["patent_num", "patent_date"]], on="patent_num", how="left")
    assert not cpc["patent_date"].isna().any()
    cpc["year"] = cpc["patent_date"] // 10000
    counts = cpc.groupby(["cpc_subclass", "year"])["patent_num"].nunique()
    return counts.to_dict()


def main():
    _, d = load_dictionary(config.DICTIONARY_FILE)
    variants = d["variants"]

    print("Technologies by call year")
    tech = baseline_terms_by_year(variants)
    print("CPC classifications")
    cpc = first_inventional_cpc()
    patents = sample_firm_patents(cpc)

    print("Top CPC subclasses of each technology")
    top = top_subclasses(patents, variants, set(tech["clean_words"]))
    tech["cpc_subclass"] = tech["clean_words"].map(top)
    check("technology_years_without_cpc", int(tech["cpc_subclass"].isna().sum()))

    print("Patents granted in those subclasses over the next three years")
    grants = grants_by_subclass_year(cpc)
    tech["patent_num_3y"] = [
        float(sum(grants.get((c, y), 0) for c in subclasses.split("---") for y in range(year + 1, year + 4)))
        if isinstance(subclasses, str) else np.nan
        for year, subclasses in zip(tech["year"], tech["cpc_subclass"])]

    config.TECH_PATENTS_OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    tech.to_csv(config.TECH_PATENTS_OUTPUT, index=False)
    print(f"Wrote {config.TECH_PATENTS_OUTPUT}")


if __name__ == "__main__":
    main()
