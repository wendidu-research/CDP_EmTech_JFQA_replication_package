"""
Pseudo regression data (JFQA code sharing policy).

The regression data (output/regression_data.csv, step 16) is built from
licensed data and cannot be shared. This script writes a PSEUDO version with
the same 94 columns, names, types and missing-value patterns, filled with
RANDOM values, so that stata/regressions.do can be run end to end:

    python code/make_pseudo_data.py
    then, in Stata, from the replication_package folder:
    do stata/regressions.do pseudo

The pseudo data contain no information from any data source: firms
(permno 90001, ...), dates, industries and all values are drawn at random.
Results obtained from them are meaningless.

Output: pseudo_data/regression_data_pseudo.csv
"""
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "pseudo_data" / "regression_data_pseudo.csv"

N_FIRMS = 300
YEARS = range(2008, 2023)            # covers the sample cuts used in the do-file (2010-2020)
N_INDUSTRIES = 6                     # firms per industry-quarter cell large enough for the FE
SEED = 20261207

# freq measures: baseline and the alternative dictionaries / windows / classifier
FREQ = ["freq_90_t3_inv_electra"] + [f"freq_{c}_t3_inv_{m}" for m in ("electra", "mpnet") for c in (80, 85, 95)] \
       + ["freq_90_t1_inv_electra", "freq_90_t2_inv_electra"]
SENT_ALT = {f"st_m1_{c}_t3_{m}": f"freq_{c}_t3_inv_{m}" for m in ("electra", "mpnet") for c in (80, 85, 95)} \
           | {"st_m1_90_t1_electra": "freq_90_t1_inv_electra", "st_m1_90_t2_electra": "freq_90_t2_inv_electra"}
CAR = ["car_5_5", "car_3_3", "car_2_2", "car_1_1", "car_0_1", "car_0_2", "car_0_3", "car_0_5",
       "car_1_2", "car_4_2", "car_5_2", "car_6_2", "car_8_2", "car_10_2", "car_12_2", "car_14_2"]
# (SIC range, Fama-French 48 industry) -- fake but consistent pairs
INDUSTRIES = [((2830, 2836), 13), ((3570, 3579), 35), ((3600, 3699), 36),
              ((3810, 3829), 37), ((7370, 7379), 36), ((4810, 4899), 32)][:N_INDUSTRIES]


def main():
    rng = np.random.default_rng(SEED)

    # ---- panel: each firm holds one call per quarter while listed
    firms = pd.DataFrame({"permno": 90001 + np.arange(N_FIRMS),
                          "ind": rng.integers(0, N_INDUSTRIES, N_FIRMS),
                          "first": rng.integers(0, 12, N_FIRMS),            # entry quarter index
                          "talk": rng.beta(2, 3, N_FIRMS),                  # firm propensity to discuss EmTech
                          "patenting": rng.random(N_FIRMS) < 0.7})
    quarters = [(y, q) for y in YEARS for q in range(1, 5)]
    rows = [(f, i) for f in range(N_FIRMS) for i in range(firms.at[f, "first"], len(quarters))]
    df = pd.DataFrame(rows, columns=["f", "qi"])
    df = df.merge(firms, left_on="f", right_index=True)
    n = len(df)
    year = np.array([quarters[i][0] for i in df["qi"]])
    month = np.array([3 * quarters[i][1] - 2 for i in df["qi"]]) + rng.integers(0, 3, n)   # a month of the quarter
    day = rng.integers(1, 29, n)
    out = pd.DataFrame({
        "filename": [f"pseudo_{k:06d}.xml" for k in range(1, n + 1)],
        "source": "pseudo",
        "yearfolder": year,
        "eventdate_est": year * 10000 + month * 100 + day,
        "permno": df["permno"].to_numpy(),
    })

    # ---- firm and call controls
    firm_sic = {p: rng.integers(lo, hi + 1) for p, lo, hi in
                zip(firms["permno"], [INDUSTRIES[i][0][0] for i in firms["ind"]], [INDUSTRIES[i][0][1] for i in firms["ind"]])}
    out["naics"] = 300000 + 10 * df["ind"].to_numpy() + rng.integers(0, 10, n)
    out["accruals"] = rng.normal(-0.02, 0.05, n)
    out["size"] = rng.normal(7, 1.8, n)
    out["mtb"] = np.exp(rng.normal(0.6, 0.5, n))
    out["leverage"] = rng.beta(2, 6, n)
    out["earnvol"] = np.abs(rng.normal(0.02, 0.02, n))
    out["rd_at"] = np.where(rng.random(n) < 0.4, 0, np.abs(rng.normal(0.02, 0.02, n)))
    out["ue"] = rng.normal(0, 0.01, n)
    out["numest"] = rng.integers(1, 25, n).astype(float)
    for c in CAR:
        out[c] = rng.normal(0, 0.06, n)
    out["mavg_return"] = rng.normal(0.0005, 0.002, n)
    out["cnav_dol_adj"] = rng.normal(0.3, 0.5, n)
    out["numinstinv"] = rng.poisson(150, n).astype(float)
    out["da_kothari"] = rng.normal(0, 0.08, n)
    out["pred"] = rng.beta(2, 30, n)
    out["s_innovation"] = np.abs(rng.normal(1.5, 1.0, n))
    out["sic"] = [firm_sic[p] for p in out["permno"]]
    out["ff48"] = [INDUSTRIES[i][1] for i in df["ind"]]
    out["patent_record"] = np.where(df["patenting"], 1.0, np.nan)
    # missing values as in the real data (not every call is covered by every source)
    for c, share in [("numest", 0.10), ("da_kothari", 0.15), ("pred", 0.25), ("s_innovation", 0.08),
                     ("cnav_dol_adj", 0.001), ("ue", 0.02)]:
        out.loc[rng.random(n) < share, c] = np.nan

    # ---- EmTech investment discussions (step 7)
    talk = df["talk"].to_numpy()
    base = np.where(rng.random(n) < talk * 0.9, rng.geometric(0.5, n), 0)
    out["freq_90_t3_inv_electra"] = base
    for c in FREQ[1:]:
        out[c] = np.maximum(base + rng.integers(-1, 2, n) * (rng.random(n) < 0.3), 0)
    em = base > 0
    pt = lambda shape: np.where(em, np.where(rng.random(n) < 0.25, 0, rng.gamma(*shape, n)), np.nan)
    out["pt_n_ap_num_emtech_inv_4q"] = np.round(pt((1.0, 3.0)))
    out["pt_n_ap_val_emtech_inv_4q"] = pt((1.0, 40.0))
    out["pt_n_num_emtech_inv_12q"] = np.round(pt((1.0, 6.0)))
    out["pt_n_val_emtech_inv_12q"] = pt((1.0, 80.0))
    out["jp_num_emtech_inv_4q"] = np.where(rng.random(n) < 0.7, np.where(rng.random(n) < 0.5, 0, rng.poisson(3, n)), np.nan)
    prior = pd.Series(em.astype(int)).groupby(out["permno"]).cumsum() - em.astype(int)   # earlier calls of the firm
    out["pastemtechinv"] = (prior.to_numpy() > 0).astype(int)

    # ---- successful / unsuccessful technologies (step 9): success_p + fail_p = freq_90_t3_inv_electra
    for p, share in [(50, 0.5), (66, 0.34), (75, 0.25), (80, 0.2)]:
        s = rng.binomial(base, share)
        out[f"success_{p}"] = s
        out[f"fail_{p}"] = base - s

    # ---- patents by exploitation (step 11) and citations (step 15): only calls with EmTech discussions
    for a, h, scale in [("num", "12q", 4), ("val", "12q", 60), ("ap_num", "4q", 2), ("ap_val", "4q", 30)]:
        for e in ("exp", "no_exp"):
            v = pt((1.0, scale))
            out[f"pt_n_{a}_em_{h}_{e}"] = np.round(v) if "num" in a else v
    for c in ["pt_n_cit_em_12q", "pt_n_cit_em_12q_exp", "pt_n_cit_em_12q_no_exp",
              "pt_n_ap_cit_em_4q", "pt_n_ap_cit_em_4q_exp", "pt_n_ap_cit_em_4q_no_exp"]:
        out[c] = pt((1.0, 5.0))

    # ---- text-based controls (step 12)
    out["n_words_split"] = rng.integers(3000, 12000, n)
    out["per_uncertainty"] = np.abs(rng.normal(1.0, 0.3, n))
    out["rd_textual"] = np.where(rng.random(n) < 0.7, 0, rng.poisson(2, n))
    out["tech_textual"] = np.where(rng.random(n) < 0.5, 0, rng.poisson(3, n))

    # ---- sentiment (step 14): shares; investment-discussion sentiment missing without such discussions
    out["st_m1_ex"] = rng.normal(0.10, 0.08, n)
    out["st_m2_ex"] = rng.normal(0.05, 0.06, n)
    for m in ("m1", "m2"):
        pos = rng.beta(3, 4, n)
        neg = (1 - pos) * rng.beta(1, 6, n)
        out[f"st_{m}_pos"] = np.where(em, pos, np.nan)
        out[f"st_{m}_neg"] = np.where(em, neg, np.nan)
    for c, f in SENT_ALT.items():
        out[c] = np.where(out[f] > 0, rng.normal(0.10, 0.08, n), np.nan)

    order = (["filename", "source", "yearfolder", "eventdate_est", "permno", "naics", "accruals", "size", "mtb",
              "leverage", "earnvol", "rd_at", "ue", "numest"] + CAR
             + ["mavg_return", "cnav_dol_adj", "numinstinv", "da_kothari", "pred", "s_innovation", "sic", "ff48",
                "patent_record"] + FREQ
             + ["pt_n_ap_num_emtech_inv_4q", "pt_n_ap_val_emtech_inv_4q", "pt_n_num_emtech_inv_12q",
                "pt_n_val_emtech_inv_12q", "jp_num_emtech_inv_4q", "pastemtechinv"]
             + [f"{k}_{p}" for k in ("success", "fail") for p in (50, 66, 75, 80)]
             + [f"pt_n_{a}_em_{h}_{e}" for a, h in (("num", "12q"), ("val", "12q"), ("ap_num", "4q"), ("ap_val", "4q"))
                for e in ("exp", "no_exp")]
             + ["n_words_split", "per_uncertainty", "rd_textual", "tech_textual",
                "st_m1_ex", "st_m2_ex", "st_m1_pos", "st_m1_neg", "st_m2_pos", "st_m2_neg"] + list(SENT_ALT)
             + ["pt_n_cit_em_12q", "pt_n_cit_em_12q_exp", "pt_n_cit_em_12q_no_exp",
                "pt_n_ap_cit_em_4q", "pt_n_ap_cit_em_4q_exp", "pt_n_ap_cit_em_4q_no_exp"])
    out = out[order]
    OUT.parent.mkdir(exist_ok=True)
    out.to_csv(OUT, index=False)
    print(f"{len(out):,} pseudo calls, {out['permno'].nunique()} pseudo firms, {out.shape[1]} columns -> {OUT}")


if __name__ == "__main__":
    main()
