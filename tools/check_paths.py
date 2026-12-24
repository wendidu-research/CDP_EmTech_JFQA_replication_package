"""
List, step by step, every input file the code reads and whether it exists.
Run from the replication_package folder before a (re)run:

    python tools/check_paths.py              all steps
    python tools/check_paths.py 1-11 13-15   only the steps you will run

Only inputs from outside the package are listed; outputs of earlier steps
are created by the run itself.
"""

import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import config

PATENTSVIEW_CPC = ["PATENTSVIEW_CPC_FILE", "PATENTSVIEW_PATENT_FILE"]
CITATIONS = ["PATENTSVIEW_CITATION_FILE", "PATENTSVIEW_APP_CITATION_FILE", "PATENTSVIEW_CROSSWALK_FILE"]
INPUTS = {
    0: ["REGRESSION_SAMPLE_FILE", "TRANSCRIPT_XML_PATTERN"],
    1: ["DICTIONARY_FILE", "TRANSCRIPT_SENTENCE_DIR"],
    2: ["DICTIONARY_FILE", "REGRESSION_SAMPLE_FILE", "TRANSCRIPT_SENTENCE_DIR"],
    3: ["CLASSIFIER_MODELS"],
    4: ["DICTIONARY_FILE", "PATENT_TEXT_FILE"],
    5: ["DICTIONARY_FILE", "REGRESSION_SAMPLE_FILE", "KPSS_FILE"],
    6: ["DICTIONARY_FILE", "REGRESSION_SAMPLE_FILE", "JOB_POSTINGS_FILE"],
    7: ["REGRESSION_SAMPLE_FILE"],
    8: ["DICTIONARY_FILE", "REGRESSION_SAMPLE_FILE", "KPSS_FILE"] + PATENTSVIEW_CPC,
    9: ["DICTIONARY_FILE", "PROVIDED_TECH_PATENTS_FILE"],
    10: ["KPSS_FILE"] + CITATIONS,
    11: ["DICTIONARY_FILE", "REGRESSION_SAMPLE_FILE", "KPSS_FILE"],
    12: ["REGRESSION_SAMPLE_FILE", "TRANSCRIPT_XML_PATTERN", "LM_DICTIONARY_FILE"],
    13: ["REGRESSION_SAMPLE_FILE", "TRANSCRIPT_SENTENCE_DIR", "SENTIMENT_MODELS"],
    14: ["TRANSCRIPT_SENTENCE_DIR"],
    15: ["DICTIONARY_FILE", "REGRESSION_SAMPLE_FILE", "KPSS_FILE"] + PATENTSVIEW_CPC,
    16: ["REGRESSION_SAMPLE_FILE", "KPSS_FILE", "COMPUSTAT_QUARTERLY_FILE", "CRSP_DAILY_FILE",
         "EARNINGS_SURPRISE_FILE", "CAR_FILE", "CAR_ALT_FILES", "CAV_FILE", "INST_HOLDINGS_FILE",
         "NCUSIP_LINK_FILE", "DISC_ACCRUALS_FILE", "MISSTATEMENT_FILE", "CULTURE_FILE", "FF48_FILE",
         "CALL_TEXT_MEASURES_FILE"],   # step 12 output; listed for runs that skip step 12
    17: [],
}


def selected_steps(args):
    if not args:
        return list(INPUTS)
    steps = []
    for a in args:
        lo, _, hi = a.partition("-")
        steps += list(range(int(lo), int(hi or lo) + 1))
    return [s for s in INPUTS if s in steps]


def entries(name):
    """(label, path, note) for one config setting."""
    value = getattr(config, name)
    if name == "SENTIMENT_MODELS":   # Hugging Face model names, downloaded on first use
        return [(f"{name}[{k}]", None, f"Hugging Face: {v}") for k, v in value.items()]
    if name == "TRANSCRIPT_XML_PATTERN":   # check the folder above {source}
        return [(name, str(value).split("{")[0], "folder of the XML archive")]
    if isinstance(value, dict):
        return [(f"{name}[{k}]", v, "") for k, v in value.items()]
    if name == "CAR_ALT_FILES":
        return [(f"{name}[{i}]", f, "") for i, (f, _) in enumerate(value)]
    return [(name, value, "")]


def exists(path):
    paths = path if isinstance(path, (list, tuple)) else [path]
    return all(os.path.exists(p) for p in paths)


print(f"outputs go to: {config.OUTPUT_DIR}\n")
missing = 0
for step in selected_steps(sys.argv[1:]):
    print(f"step {step}")
    for name in INPUTS[step]:
        for label, path, note in entries(name):
            if path is None:
                print(f"  {'(online)':8s}{label:34s} {note}")
                continue
            ok = exists(path)
            missing += not ok
            print(f"  {'ok' if ok else 'MISSING':8s}{label:34s} {path}" + (f"   ({note})" if note else ""))
print(f"\n{missing} missing" if missing else "\nall inputs found")
