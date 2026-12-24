"""
Step 10: Self-citations of firms' patents, to separate exploitative from
exploratory patents (Table 10; Table IA.8).

Following Sorensen and Stuart (2000) and Chava et al. (2013), a patent is
exploitative if it cites a patent filed earlier by the same firm, and
exploratory otherwise. This step counts those self-citations; step 11
applies the rule.

1. Patents to classify. KPSS patents of firms with at least one call with a
   baseline investment reference (freq_90_t3_inv_electra > 0, step 7),
   filed or granted in 1996 or later, that were
     filed within one year    [call date, call date + 4 * 91 days], or
     granted within three years [call date, call date + 12 * 91 days]
   of one of those calls (both ends included). This is a superset of the
   patents used in step 11, which checks that every patent it needs is here.
2. Citations made by each patent (PatentsView):
     to granted U.S. patents          g_us_patent_citation.tsv
     to published U.S. applications   g_us_application_citation.tsv, mapped
                                      to the patents they were granted as
                                      through pg_granted_pgpubs_crosswalk.tsv
   Only utility patents (numeric ids) are kept, on both sides.
3. For each patent
     overall_cite = number of distinct granted patents it cites
     overlap_cite = number of those that are KPSS patents of the same firm
                    (permno) with a filing date before its own filing date

Input
  output/earnings_calls_for_reg_sample_with_EmTech_inv_info.csv   (step 7)
  data/raw/KPSS_2023.csv
  data/raw/g_us_patent_citation.tsv, g_us_application_citation.tsv,
           pg_granted_pgpubs_crosswalk.tsv     (PatentsView, release 2025-05-19)

Output
  output/patent_self_citations.csv
      The KPSS columns of each selected patent, plus overall_cite and overlap_cite.


Usage
  python code/10_patent_self_citations.py
"""

import sys
import datetime
from pathlib import Path
from time import time

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config


def check(name, value):
    print(f"  {name}: {value}", flush=True)
    if config.CHECK_COUNTS:
        assert value == config.EXPECTED[name], f"{name}: expected {config.EXPECTED[name]}"


def add_days(date, days):
    d = datetime.datetime.strptime(str(int(date)), "%Y%m%d") + datetime.timedelta(days=days)
    return int(d.strftime("%Y%m%d"))


def is_numeric_id(col):
    """True for utility patent / publication numbers (digits only)."""
    return col.astype(str).str.isnumeric()


# --------------------------------------------------------------------------
# 1. Patents to classify
# --------------------------------------------------------------------------
def in_some_window(dates, call_dates, days):
    """True where a date lies in [d, d + days] for one of the call dates.
    The latest call on or before the date has the latest window end, so it
    is the only call that needs checking. Missing dates are never inside."""
    starts = np.array(sorted(call_dates), dtype=np.int64)
    ends = np.array([add_days(d, days) for d in starts], dtype=np.int64)
    dates = dates.to_numpy(dtype=float)
    j = np.searchsorted(starts, dates, side="right") - 1
    return (j >= 0) & (ends[np.clip(j, 0, None)] >= dates)


def select_patents(kpss):
    calls = pd.read_csv(config.REGRESSION_DATA_FILE,
                        usecols=["permno", "eventdate_est", "freq_90_t3_inv_electra"])
    calls = calls[calls["freq_90_t3_inv_electra"] > 0]
    check("calls_with_inv_ref_electra", calls.shape[0])

    cand = kpss[kpss["permno"].isin(calls["permno"].unique())
                & ((kpss["filing_date"] >= 19960101) | (kpss["issue_date"] >= 19960101))]
    check("candidate_patents", cand.shape[0])

    dates_by_firm = {permno: set(int(d) for d in g) for permno, g in calls.groupby("permno")["eventdate_est"]}
    keep = pd.Series(False, index=cand.index)
    for permno, g in cand.groupby("permno", sort=False):
        d = dates_by_firm[permno]
        keep.loc[g.index] = (in_some_window(g["filing_date"], d, 4 * 91)
                             | in_some_window(g["issue_date"], d, 12 * 91))
    selected = cand[keep.to_numpy()].reset_index(drop=True)
    check("patents_to_classify", selected.shape[0])
    assert not selected["patent_num"].duplicated().any()
    assert not selected["filing_date"].isna().any()
    return selected


# --------------------------------------------------------------------------
# 2. Citations 
# --------------------------------------------------------------------------
def patent_citations():
    df = pd.read_csv(config.PATENTSVIEW_CITATION_FILE, sep="\t", usecols=["patent_id", "citation_patent_id"])
    check("patent_citations", df.shape[0])
    df = df[is_numeric_id(df["patent_id"])]
    check("patent_citations_utility_citing", df.shape[0])
    df = df[is_numeric_id(df["citation_patent_id"])]
    check("patent_citations_utility_both", df.shape[0])
    df = df.astype({"patent_id": np.int64, "citation_patent_id": np.int64})
    df = df.drop_duplicates(subset=["patent_id", "citation_patent_id"])
    check("patent_citations_unique", df.shape[0])
    return df


def application_citations():
    df = pd.read_csv(config.PATENTSVIEW_APP_CITATION_FILE, sep="\t",
                     usecols=["patent_id", "citation_document_number"])
    check("application_citations", df.shape[0])
    df = df[is_numeric_id(df["patent_id"])]
    check("application_citations_utility_citing", df.shape[0])
    # citation_document_number: publication number of the cited application
    df = df[is_numeric_id(df["citation_document_number"])]
    check("application_citations_numeric_cited", df.shape[0])
    df = df.astype({"patent_id": np.int64, "citation_document_number": np.int64})
    df = df.drop_duplicates(subset=["patent_id", "citation_document_number"])
    check("application_citations_unique", df.shape[0])
    return df


def publication_to_patent():
    """Published application number (pgpub_id) -> granted patent number."""
    df = pd.read_csv(config.PATENTSVIEW_CROSSWALK_FILE, sep="\t", usecols=["patent_id", "pgpub_id"])
    check("crosswalk_rows", df.shape[0])
    df = df[df["pgpub_id"].notna() & df["patent_id"].notna()]
    check("crosswalk_linked", df.shape[0])
    df = df[is_numeric_id(df["patent_id"])]
    check("crosswalk_linked_utility", df.shape[0])
    return df.astype({"patent_id": np.int64, "pgpub_id": np.int64})


# --------------------------------------------------------------------------
# 3. Self-citation counts
# --------------------------------------------------------------------------
def cited_patents(focal_ids):
    """(patent_id, cited): distinct granted patents cited by each focal patent,
    directly or through the published application they were granted from."""
    direct = patent_citations()
    direct = direct[direct["patent_id"].isin(focal_ids)]
    direct = direct.rename(columns={"citation_patent_id": "cited"})

    via_app = application_citations()
    via_app = via_app[via_app["patent_id"].isin(focal_ids)]
    link = publication_to_patent().rename(columns={"patent_id": "cited"})
    via_app = via_app.merge(link, left_on="citation_document_number", right_on="pgpub_id")

    cited = pd.concat([direct[["patent_id", "cited"]], via_app[["patent_id", "cited"]]], ignore_index=True)
    return cited.drop_duplicates()


def self_citation_counts(selected, kpss, cited):
    overall = cited.groupby("patent_id").size()

    focal = selected[["patent_num", "permno", "filing_date"]].rename(
        columns={"patent_num": "patent_id", "filing_date": "focal_filing_date"})
    own = kpss[["patent_num", "permno", "filing_date"]].rename(columns={"patent_num": "cited"})
    pairs = cited.merge(focal, on="patent_id").merge(own, on=["cited", "permno"])
    pairs = pairs[pairs["filing_date"] < pairs["focal_filing_date"]]
    overlap = pairs.groupby("patent_id").size()

    out = selected.copy()
    out["overlap_cite"] = out["patent_num"].map(overlap).fillna(0).astype(int)
    out["overall_cite"] = out["patent_num"].map(overall).fillna(0).astype(int)
    return out


def main():
    kpss = pd.read_csv(config.KPSS_FILE)
    if config.CHECK_COUNTS:
        assert kpss.shape == config.EXPECTED["kpss_shape"]
    assert not kpss["patent_num"].duplicated().any()

    print("Selecting patents", flush=True)
    selected = select_patents(kpss)

    print("Reading citations", flush=True)
    cited = cited_patents(set(selected["patent_num"]))

    print("Counting self-citations", flush=True)
    out = self_citation_counts(selected, kpss, cited)
    print(f"  share of patents with a self-citation: {(out['overlap_cite'] > 0).mean():.4f}")
    print(f"  share of patents citing no granted patent: {(out['overall_cite'] == 0).mean():.4f}")

    config.SELF_CITATION_FILE.parent.mkdir(parents=True, exist_ok=True)
    out.to_csv(config.SELF_CITATION_FILE, index=False)
    print(f"Wrote {config.SELF_CITATION_FILE}")


if __name__ == "__main__":
    t0 = time()
    main()
    print(f"done in {(time() - t0) / 60:.1f} minutes")
