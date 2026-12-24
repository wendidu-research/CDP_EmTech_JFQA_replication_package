"""
Load the baseline emerging technology investment references.

A baseline reference is an occurrence from step 3 that is an EmTech term
under the baseline definition (freq_n_90_t3 == 1) and is classified as
investment-related by ELECTRA (label_invest_electra == "LABEL_1").
"""

import pandas as pd

import config

CALL_KEYS = ["filename", "source", "yearfolder"]


def load_classified():
    df = pd.read_csv(config.CLASSIFIED_FILE)
    if config.CHECK_COUNTS:
        assert df.shape[0] == config.EXPECTED["emtech_rows"][(0.80, "t3")]
    assert set(df["label_invest_electra"].unique()) == {"LABEL_1", "LABEL_0"}
    assert set(df[config.BASELINE_COLUMN].unique()) == {0, 1}
    return df


def baseline_counts_by_call():
    """{(filename, source, yearfolder): number of baseline EmTech occurrences}
    = the call-level freq_n_90_t3: rows of step 2/3 with freq_n_90_t3 == 1,
    whatever their investment label. Calls without any are absent (count 0)."""
    df = load_classified()
    base = df[df[config.BASELINE_COLUMN] == 1]
    counts = base.groupby(CALL_KEYS).size()
    return {(str(f), str(s), int(y)): int(n) for (f, s, y), n in counts.items()}


def baseline_terms_by_call():
    """{(filename, source, yearfolder): [terms mentioned in an investment context]}"""
    df = load_classified()
    refs = df[(df[config.BASELINE_COLUMN] == 1) & (df["label_invest_electra"] == "LABEL_1")].copy()
    refs["yearfolder"] = refs["yearfolder"].astype(int)
    out = {}
    for key, group in refs.groupby(CALL_KEYS, sort=False):
        out[(str(key[0]), str(key[1]), int(key[2]))] = list(group["buzzword"].unique())
    return out


def call_key(row):
    return (str(row["filename"]), str(row["source"]), int(row["yearfolder"]))
