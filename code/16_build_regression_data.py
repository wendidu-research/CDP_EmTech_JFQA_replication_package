"""
Step 16: Regression data set (input of stata/regressions.do).

One row per earnings call of the regression sample (129,066 calls), with every
variable the regressions use, not winsorized (the do-file winsorizes):

  From the package
    freq_*_inv_*, pt_n_*_emtech_inv_*, jp_num_emtech_inv_4q, pastemtechinv  (step 7)
    success_{50,66,75,80}, fail_{50,66,75,80}                                (step 9)
    pt_n_*_em_*_exp, pt_n_*_em_*_no_exp                                      (step 11)
    n_words_split, per_uncertainty, rd_textual, tech_textual                 (step 12)
    st_m1_*, st_m2_*                                                         (step 14)
    pt_n_*_cit_em_*                                                          (step 15)
    patent_record   1 if the firm has a KPSS patent granted since 1996, missing otherwise
  Firm and call controls (licensed data; see README and code/wrds/)
    Compustat quarterly, matched to the latest quarter with an earnings
    announcement date (rdq) on or before the call:
      accruals  (net income - quarterly operating cash flow) / total assets
      size      log market capitalization
      mtb       (market capitalization + total liabilities) / total assets
      leverage  long-term debt / total assets
      earnvol   standard deviation of net income / total assets over the
                last 20 quarters (at least 8)
      rd_at     R&D expenses (0 if missing) / total assets
      naics     NAICS code
    ue, numest            earnings surprise (sue3) and number of analysts (I/B/E/S)
    car_*                 cumulative abnormal returns (Eventus), car_1_1 = CAR[-1,+1]
    mavg_return           mean daily return over trading days [-71,-11] before
                          the event date used by Eventus (CRSP daily)
    cnav_dol_adj          CAV[-1,+1]
    numinstinv            number of institutional owners, quarter before the call (13F)
    da_kothari            discretionary accruals (Kothari et al., 2005), fiscal year
                          whose datadate falls in the calendar year before the call
    pred                  misstatement risk (Bertomeu et al., 2021), fiscal year t-1
    s_innovation          innovation score (Li et al., 2021), year t-1
    sic, ff48             CRSP SIC code and Fama-French 48 industry (48 if unmatched)
  t is the calendar year of the call.

Input
  data/raw/earnings_calls_for_reg_sample_20241201.csv  filename, source, yearfolder,
                                                       eventdate_est, permno, gvkey, siccd
  outputs of steps 7, 9, 11, 12, 14, 15
  data/raw/: Compustat quarterly, CRSP daily, earnings surprises, Eventus CAR,
             CAV, 13F holdings and NCUSIP link, discretionary accruals,
             misstatement risk, corporate culture, KPSS     (see config.py)
  data/industry/FamaFrech_48_industry.csv

Output
  output/regression_data.csv

Usage
  python code/16_build_regression_data.py
"""

import sys
from datetime import datetime
from pathlib import Path

import numpy as np
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config
from investment_refs import CALL_KEYS


def check(name, value):
    print(f"  {name}: {value}", flush=True)
    if config.CHECK_COUNTS and name in config.EXPECTED:
        assert value == config.EXPECTED[name], f"{name}: expected {config.EXPECTED[name]}"


def merge_checked(df, other, on, what):
    """Left merge that must not change the number of rows."""
    out = df.merge(other, on=on, how="left")
    assert out.shape[0] == df.shape[0], f"{what}: merge changed the number of calls"
    return out


# --------------------------------------------------------------------------
# Compustat quarterly
# --------------------------------------------------------------------------
def load_compustat(gvkeys):
    comp = pd.read_csv(config.COMPUSTAT_QUARTERLY_FILE)
    comp = comp[comp["gvkey"].isin(gvkeys)]
    # duplicates of gvkey-datadate: keep the most recent fiscal quarter
    comp = comp.sort_values(by=["gvkey", "datadate", "fyearq", "fqtr"], ascending=False).reset_index(drop=True)
    comp = comp.drop_duplicates(subset=["gvkey", "datadate"])
    comp = comp.sort_values(by=["gvkey", "datadate", "fyearq", "fqtr"], ascending=True).reset_index(drop=True)
    return comp


def match_quarter(calls, comp):
    """datadate of the latest quarter with rdq on or before the call date. When two
    quarters share that rdq (e.g. a late quarter reported together with the next one),
    the later datadate is used."""
    comp_rdq = comp[~comp["rdq"].isna()][["gvkey", "rdq", "datadate"]]
    by_firm = {g: d for g, d in comp_rdq.groupby("gvkey", sort=False)}
    datadate = np.full(calls.shape[0], np.nan)
    for i, (gvkey, date) in enumerate(zip(calls["gvkey"], calls["eventdate_est"])):
        firm = by_firm.get(gvkey)
        if firm is None or pd.isna(gvkey):
            continue
        match = firm[firm["rdq"] <= int(date)]
        if match.shape[0] > 0:
            match = match.sort_values(by=["rdq", "datadate"], ascending=False, kind="stable").reset_index()
            datadate[i] = match.loc[0, "datadate"]
    return datadate


def compustat_controls(comp):
    comp = comp.sort_values(by=["gvkey", "datadate", "fyearq", "fqtr"], ascending=True).reset_index(drop=True)
    # quarterly operating cash flow from the year-to-date oancfy
    oancfq = comp.groupby(["gvkey", "fyearq"])["oancfy"].diff()
    oancfq[comp["fqtr"] == 1] = comp.loc[comp["fqtr"] == 1, "oancfy"]
    comp["accruals"] = (comp["niq"] - oancfq) / comp["atq"]
    comp["size"] = np.log(comp["cshoq"] * comp["prccq"])
    comp["mtb"] = (comp["cshoq"] * comp["prccq"] + comp["ltq"]) / comp["atq"]
    comp["leverage"] = comp["dlttq"] / comp["atq"]
    comp["niq_atq"] = comp["niq"] / comp["atq"]
    comp["earnvol"] = (comp.groupby("gvkey")["niq_atq"].rolling(window=20, min_periods=8).std()
                       .reset_index(0, drop=True))
    comp["rd_at"] = comp["xrdq"].fillna(0) / comp["atq"]
    return comp[["gvkey", "datadate", "naics", "accruals", "size", "mtb", "leverage", "earnvol", "rd_at"]]


# --------------------------------------------------------------------------
# Market data
# --------------------------------------------------------------------------
def earnings_surprise():
    es = pd.read_csv(config.EARNINGS_SURPRISE_FILE)
    es.columns = [c.lower() for c in es.columns]
    # duplicates of permno-datadate: keep the most recent fiscal quarter
    es = es.sort_values(by=["lpermno", "datadate", "fyearq", "fqtr"], ascending=False).reset_index(drop=True)
    es = es.drop_duplicates(subset=["lpermno", "datadate"]).reset_index(drop=True)
    es = es.rename(columns={"lpermno": "permno", "sue3": "ue"})
    es["ue"] = es["ue"].astype(float)
    return es[["permno", "datadate", "ue", "numest"]]


def eventus_windows(path, windows):
    """CAR windows of one Eventus output file, renamed as in the authors' merge."""
    car = pd.read_csv(path)
    cols = ["PERMNO", "EventDat", "Original_EventDat"] + [f"CAR_Window_{k + 1}" for k in range(len(windows))]
    car = car[cols].drop_duplicates()
    car.columns = ["permno", "autodate", "eventdate_est"] + list(windows)
    assert not car.duplicated(subset=["permno", "eventdate_est"]).any()
    return car


def cumulative_abnormal_returns():
    """CAR[-1,+1] and alternative windows, plus autodate (the event date Eventus used)."""
    return eventus_windows(config.CAR_FILE, config.CAR_WINDOWS)


def alternative_car_windows(calls):
    """CAR[-1,+2] and the pre-event windows, from two more Eventus runs (SAS data sets)."""
    for path, windows in config.CAR_ALT_FILES:
        car = pd.read_sas(path)
        check("eventus_alt_rows", car.shape[0])
        car = car[["PERMNO", "Original_EventDat"] + [f"CAR_Window_{k + 1}" for k in range(len(windows))]]
        car.columns = ["permno", "eventdate_est"] + list(windows)
        car["eventdate_est"] = car["eventdate_est"].astype(str).str.replace("-", "").astype(int)
        assert not car.duplicated(subset=["permno", "eventdate_est"]).any()
        used = [w for w in windows if w in config.CAR_ALT_USED]
        n = calls.shape[0]
        calls = calls.merge(car[["permno", "eventdate_est"] + used], on=["permno", "eventdate_est"], how="left")
        assert calls.shape[0] == n
        if config.CHECK_COUNTS:
            assert not calls[used].isna().any().any(), "every call has the alternative CAR windows"
    return calls


def pre_event_return(calls):
    """Mean CRSP daily return over trading days [-71, -11] before autodate."""
    crsp = pd.read_csv(config.CRSP_DAILY_FILE)
    crsp.columns = [c.lower() for c in crsp.columns]
    assert not crsp["permno"].isna().any()
    crsp = crsp[crsp["permno"].isin(list(calls["permno"].unique()))]
    crsp = crsp[~crsp["prc"].isna()].copy()
    crsp.loc[crsp["ret"].isin(["C", "B"]), "ret"] = np.nan
    crsp["ret"] = crsp["ret"].astype(float)
    crsp = crsp.sort_values(by=["permno", "date"]).reset_index(drop=True)
    trade_days = sorted(crsp["date"].unique())
    position = {int(d): i for i, d in enumerate(trade_days)}
    by_firm = {p: g for p, g in crsp.groupby("permno", sort=False)}

    out = np.full(calls.shape[0], np.nan)
    for i, (permno, autodate) in enumerate(zip(calls["permno"], calls["autodate"])):
        if pd.isna(autodate) or int(autodate) not in position or permno not in by_firm:
            continue
        loc = position[int(autodate)]
        day_71, day_11 = trade_days[loc - 71], trade_days[loc - 11]  
        window = by_firm[permno]
        window = window[window["date"].between(day_71, day_11)]
        if window.shape[0] > 0:
            out[i] = np.nanmean(window["ret"])
    return out


# --------------------------------------------------------------------------
# Firm characteristics for the cross-sectional cuts
# --------------------------------------------------------------------------
def institutional_owners(calls):
    s34 = pd.read_csv(config.INST_HOLDINGS_FILE)
    link = pd.read_csv(config.NCUSIP_LINK_FILE)
    link = link[~link["NCUSIP"].isna()]
    pairs = link[["NCUSIP", "PERMNO"]].drop_duplicates()
    assert not pairs.duplicated(subset=["NCUSIP"]).any(), "one NCUSIP must map to one PERMNO"
    pairs.columns = ["cusip", "permno"]
    s34 = s34.merge(pairs, on="cusip", how="left")
    s34["quarter_last"] = s34["year"].astype(str) + "Q" + s34["qtr"].astype(str)
    s34 = s34[~s34["permno"].isna()][["permno", "quarter_last", "numinstinv", "totinstownpc"]]
    # two CUSIPs of one PERMNO in a quarter: keep the higher institutional ownership
    s34 = s34.sort_values(by=["permno", "quarter_last", "totinstownpc"], ascending=False).reset_index(drop=True)
    s34 = s34.drop_duplicates(subset=["permno", "quarter_last"])

    df = calls[["permno", "eventdate_est"]].copy()
    df["quarter_last"] = (pd.PeriodIndex(pd.to_datetime(df["eventdate_est"].astype(int).astype(str), format="%Y%m%d"),
                                         freq="Q") - 1).astype(str)
    df = merge_checked(df, s34[["permno", "quarter_last", "numinstinv"]], ["permno", "quarter_last"], "13F")
    return df["numinstinv"].fillna(0).to_numpy()


def lagged_firm_year(calls, path, year_col, value_col, lag_from=None, name=""):
    """Value for gvkey and the call year t, taken from year t-1 of the file."""
    df = pd.read_csv(path)
    if name:
        check(f"{name.replace(' ', '_')}_rows", len(df))
    if lag_from == "datadate":
        df["year"] = df["datadate"] // 10000 + 1
        df = df.sort_values(by=["gvkey", "year", "datadate"], ascending=False).reset_index(drop=True)
        df = df.drop_duplicates(subset=["gvkey", "year"])  # latest datadate of the year
    else:
        df["year"] = df[year_col] + 1
        assert not df.duplicated(subset=["gvkey", "year"]).any()
    out = merge_checked(calls[["gvkey", "year"]], df[["gvkey", "year", value_col]], ["gvkey", "year"], name)
    return out[value_col].to_numpy()


def fama_french_48(calls):
    ff = pd.read_csv(config.FF48_FILE)
    assert not ff["SIC"].duplicated().any()
    out = merge_checked(calls[["siccd"]].rename(columns={"siccd": "SIC"}), ff[["SIC", "FF48"]], ["SIC"], "FF48")
    return out["FF48"].fillna(48).to_numpy()


# --------------------------------------------------------------------------
def main():
    calls = pd.read_csv(config.REGRESSION_SAMPLE_FILE)
    calls = calls[CALL_KEYS + ["eventdate_est", "permno", "gvkey", "siccd"]]
    check("regression_sample_calls", calls.shape[0])
    calls["year"] = calls["eventdate_est"] // 10000

    print("Compustat controls")
    comp = load_compustat(set(calls["gvkey"].dropna().unique()))
    calls["datadate"] = match_quarter(calls, comp)
    calls = merge_checked(calls, compustat_controls(comp), ["gvkey", "datadate"], "Compustat")

    print("Earnings surprise, CAR, CAV, pre-event return")
    calls = merge_checked(calls, earnings_surprise(), ["permno", "datadate"], "earnings surprise")
    calls = merge_checked(calls, cumulative_abnormal_returns(), ["permno", "eventdate_est"], "CAR")
    calls = alternative_car_windows(calls)
    calls["mavg_return"] = pre_event_return(calls)
    cav = pd.read_csv(config.CAV_FILE)[["permno", "eventdate_est", "cnav_dol_adj"]]
    assert not cav.duplicated(subset=["permno", "eventdate_est"]).any()
    calls = merge_checked(calls, cav, ["permno", "eventdate_est"], "CAV")
    check("missing_cnav_dol_adj", int(calls["cnav_dol_adj"].isna().sum()))

    print("Cross-sectional characteristics and industries")
    calls["numinstinv"] = institutional_owners(calls)
    calls["da_kothari"] = lagged_firm_year(calls, config.DISC_ACCRUALS_FILE, None, "DA_Kothari", "datadate", "accruals")
    calls["pred"] = lagged_firm_year(calls, config.MISSTATEMENT_FILE, "fyear", "pred", name="misstatement risk")
    calls["s_innovation"] = lagged_firm_year(calls, config.CULTURE_FILE, "year", "s_innovation", name="culture")
    check("missing_culture", int(calls["s_innovation"].isna().sum()))
    calls["sic"] = calls["siccd"]
    calls["ff48"] = fama_french_48(calls)
    kpss = pd.read_csv(config.KPSS_FILE, usecols=["permno", "issue_date"])
    patenting = set(kpss.loc[kpss["issue_date"] >= 19960101, "permno"].unique())
    calls["patent_record"] = np.where(calls["permno"].isin(patenting), 1, np.nan)

    print("Package measures")
    measures = [
        (config.REGRESSION_DATA_FILE, None),        # step 7
        (config.TECH_SUCCESS_FILE, None),           # step 9
        (config.EXPLOITATION_OUTCOMES_FILE, None),  # step 11
        (config.CALL_TEXT_MEASURES_FILE, None),     # step 12
        (config.CALL_SENTIMENT_FILE, None),         # step 14
        (config.CITATION_OUTCOMES_FILE, None),      # step 15
    ]
    for path, _ in measures:
        m = pd.read_csv(path).drop(columns=["permno", "eventdate_est"], errors="ignore")
        assert m.shape[0] == calls.shape[0] and not m.duplicated(subset=CALL_KEYS).any(), path.name
        calls = merge_checked(calls, m, CALL_KEYS, path.name)

    out = calls.drop(columns=["year", "datadate", "autodate", "siccd", "gvkey"])
    out.to_csv(config.REGRESSION_INPUT_FILE, index=False)
    print(f"Wrote {config.REGRESSION_INPUT_FILE} ({out.shape[0]} calls, {out.shape[1]} columns)")


if __name__ == "__main__":
    main()
