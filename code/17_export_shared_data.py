"""
Step 17: Call-level data shared with the replication package.

Writes, for the 129,066 calls of the regression sample, the variables the
package computes from the transcripts, patents and job postings, so that
readers can merge them with their own CRSP/Compustat data on
(permno, eventdate_est), which is unique, or with StreetEvents on
(source, yearfolder, filename). Values are not winsorized
(stata/regressions.do winsorizes).

  Identifiers   filename, source, yearfolder (StreetEvents), permno, eventdate_est
  Step 7        freq_*_inv_*, pt_n_*_emtech_inv_*, pastemtechinv
                d_jp_num_emtech_inv_4q: 1 if the firm posted EmTech jobs within a year
                after the call, 0 otherwise 
  Step 9        success_*, fail_*
  Step 11       pt_n_*_em_*_exp, pt_n_*_em_*_no_exp
  Step 12       n_words_split, per_uncertainty, rd_textual, tech_textual
  Step 14       st_m1_*, st_m2_*
  Step 15       pt_n_*_cit_em_*
  Step 16       patent_record

Variables built from licensed WRDS data (controls, CAR, CAV) are not included.

Input   output/regression_data.csv (step 16)
Output  output/emtech_call_level_data.csv
"""
import re
import sys
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import config

IDS = ["filename", "source", "yearfolder", "permno", "eventdate_est"]
SHARED = re.compile(r"^(freq_|pt_n_|st_m[12]_|success_|fail_)")
SHARED_NAMED = ["pastemtechinv", "d_jp_num_emtech_inv_4q", "n_words_split", "per_uncertainty",
                "rd_textual", "tech_textual", "patent_record"]
# filled with 0 if missing, as in stata/regressions.do
ZERO_FILL = re.compile(r"^(freq_.*_inv_|success_|fail_|pt_n_)|^st_m[12]_(ex|pos|neg)$")


def main():
    reg = pd.read_csv(config.REGRESSION_INPUT_FILE)
    jp = reg.pop("jp_num_emtech_inv_4q")
    reg["d_jp_num_emtech_inv_4q"] = (jp > 0).astype(int)   # missing -> 0, as in the do-file
    cols = IDS + [c for c in reg.columns
                  if c not in IDS and (SHARED.match(c) or c in SHARED_NAMED)]
    out = reg[cols].copy()
    zero = [c for c in out.columns if ZERO_FILL.match(c)]
    out[zero] = out[zero].fillna(0)
    if config.CHECK_COUNTS:
        assert len(out) == config.EXPECTED["regression_sample_calls"]
        assert not out.duplicated(["permno", "eventdate_est"]).any()
    out.to_csv(config.SHARED_DATA_FILE, index=False)
    print(f"{len(out):,} calls, {len(cols) - len(IDS)} variables -> {config.SHARED_DATA_FILE}")
    print("Not shared:", ", ".join(["jp_num_emtech_inv_4q"] + [c for c in reg.columns if c not in cols]))


if __name__ == "__main__":
    main()