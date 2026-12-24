"""
Load the patent parsing results (step 4) merged with the KPSS patent data.
Used by steps 5 and 8.
"""

import pandas as pd

import config


def load_parsed_patents():
    """One row per patent and dictionary term, with KPSS permno, dates and value."""
    files = sorted(config.PARSED_PATENT_DIR.glob("*.csv"), key=lambda p: int(p.stem.split("_")[0]))
    parsed = pd.concat([pd.read_csv(f) for f in files], ignore_index=True)
    parsed.columns = ["patent_num", "buzzword", "freq"]
    print(f"  patent-term rows: {parsed.shape[0]}")
    if config.CHECK_COUNTS:
        assert parsed.shape[0] == config.EXPECTED["patent_term_rows"]

    kpss = pd.read_csv(config.KPSS_FILE)
    if config.CHECK_COUNTS:
        assert kpss.shape == config.EXPECTED["kpss_shape"]

    patents = parsed.merge(kpss, on="patent_num", how="left")
    assert patents.shape[0] == parsed.shape[0]
    assert not (patents["freq"] <= 0).any()
    assert not patents["permno"].isna().any(), "every parsed patent must be in KPSS"
    assert not patents["xi_nominal"].isna().any()
    return patents, kpss
