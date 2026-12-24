"""
Central configuration for the EmTech replication package.

All paths are relative to the package root, so the code runs from any
location. Environment variables can override the folders and the count
checks (useful on a computing cluster):

    EMTECH_DATA_DIR      default: <package root>/data
    EMTECH_OUTPUT_DIR    default: <package root>/output
    EMTECH_MODEL_DIR     default: <package root>/models
    EMTECH_CHECK_COUNTS  set to 0 to skip the count checks (subsamples, other data versions)
"""

import os
from pathlib import Path

# --------------------------------------------------------------------------
# Paths
# --------------------------------------------------------------------------
ROOT = Path(__file__).resolve().parent
DATA_DIR = Path(os.environ.get("EMTECH_DATA_DIR", ROOT / "data"))
OUTPUT_DIR = Path(os.environ.get("EMTECH_OUTPUT_DIR", ROOT / "output"))

# Optional machine-specific settings (config_local.py, not distributed):
# OUTPUT_DIR here, individual file paths in PATHS at the end of this file.
try:
    import config_local as _local
except ImportError:
    _local = None
if _local is not None and getattr(_local, "OUTPUT_DIR", None):
    OUTPUT_DIR = Path(_local.OUTPUT_DIR)

# Dictionary files (distributed with the package): one row per year and phrase
DICTIONARY_FILE = DATA_DIR / "dictionary" / "emtech_dictionary.csv"

# Licensed inputs (NOT distributed; see README, "Data availability")
#   One CSV per earnings call, one row per sentence, named
#   {source}_{yearfolder}_{filename without .xml}.csv
TRANSCRIPT_SENTENCE_DIR = DATA_DIR / "raw" / "earnings_call_sentences"
# Optional step 0 writes the sentence files here (None: TRANSCRIPT_SENTENCE_DIR)
SENTENCE_SPLIT_DIR = None
#   Earnings calls in the regression sample (filename, source, yearfolder, eventdate_est)
REGRESSION_SAMPLE_FILE = DATA_DIR / "raw" / "earnings_calls_for_reg_sample_20241201.csv"

# Outputs of step 1
PARSED_SENTENCE_DIR = OUTPUT_DIR / "parsed_sentences"
PARSE_ERROR_DIR = OUTPUT_DIR / "parse_errors"

# --------------------------------------------------------------------------
# Measure parameters
# --------------------------------------------------------------------------
# A technology classified as emerging in year y flags earnings calls held in
# a window around y. In the paper's notation (call years relative to y):
#   t1: [y]          Table IA.5, Panel C, column (1)
#   t2: [y, y+1]     Table IA.5, Panel C, column (2)
#   t3: [y-1, y+1]   baseline
# Equivalently, a call in year t uses terms with year y in [t-lo, t+hi]:
YEAR_WINDOWS = {"t1": (0, 0), "t2": (-1, 0), "t3": (-1, 1)}

# Cosine similarity cut-offs, one set of indicators per cut-off:
#   0.90 baseline; 0.80, 0.85, 0.95 in Table IA.5, Panels A and B
FLAG_THRESHOLDS = [0.80, 0.85, 0.90, 0.95]

# Rows kept in the step 2 output: the widest definition (0.80, [y-1, y+1]),
# which contains every narrower definition above. The language model is run
# on all of these rows; each measure is then built by filtering on its
# indicator column. The BASELINE measure uses rows with freq_n_90_t3 == 1.
SAMPLE_THRESHOLD = 0.80
SAMPLE_WINDOW = "t3"
BASELINE_COLUMN = "freq_n_90_t3"

# Output of step 2
def extraction_output_file():
    tag = f"{round(SAMPLE_THRESHOLD * 100)}_{SAMPLE_WINDOW}"
    return OUTPUT_DIR / f"emtech_discussion_with_{tag}_for_labeling.csv"

# --------------------------------------------------------------------------
# Step 3: investment classifiers
# --------------------------------------------------------------------------
MODEL_DIR = Path(os.environ.get("EMTECH_MODEL_DIR", ROOT / "models"))
CLASSIFIER_MODELS = {
    "electra": MODEL_DIR / "final_model_invest_or_not",            # baseline
    "mpnet": MODEL_DIR / "final_model_all_mpnet_invest_or_not",    # Table IA.5, Panel B
}
CLASSIFIER_INPUT_FILE = extraction_output_file()
CLASSIFIED_FILE = OUTPUT_DIR / "emtech_discussion_classified.csv"

# --------------------------------------------------------------------------
# Steps 4-7: patents, job postings, call-level data set
# --------------------------------------------------------------------------
# Inputs (see README, Data availability)
PATENT_TEXT_FILE = DATA_DIR / "raw" / "patent_text_for_sample_firms_20241116.tsv"
KPSS_FILE = DATA_DIR / "raw" / "KPSS_2023.csv"
JOB_POSTINGS_FILE = DATA_DIR / "raw" / "BGJobs_match_to_permno_20250103.csv"

# Outputs
PARSED_PATENT_DIR = OUTPUT_DIR / "parsed_patents"
PARSED_PATENT_ERROR_DIR = OUTPUT_DIR / "parsed_patents_errors"
PATENT_OUTCOMES_FILE = OUTPUT_DIR / "patent_outcomes.csv"
JOB_OUTCOMES_FILE = OUTPUT_DIR / "job_posting_outcomes.csv"
REGRESSION_DATA_FILE = OUTPUT_DIR / "earnings_calls_for_reg_sample_with_EmTech_inv_info.csv"

# --------------------------------------------------------------------------
# Steps 8-9: successful vs. unsuccessful technologies
# --------------------------------------------------------------------------
# PatentsView bulk files, release of 2025-05-19
PATENTSVIEW_CPC_FILE = DATA_DIR / "raw" / "g_cpc_current.tsv"
PATENTSVIEW_PATENT_FILE = DATA_DIR / "raw" / "g_patent.tsv"
CALL_YEARS = range(2001, 2023)

TECH_PATENTS_OUTPUT = OUTPUT_DIR / "emtech_year_patents_3y.csv"            # step 8 rerun
PROVIDED_TECH_PATENTS_FILE = DATA_DIR / "derived" / "emtech_year_patents_3y_20260401.csv"  # authors' step 8 output
# Step 9 uses the authors' step 8 output by default, so Table 6 is reproduced
# exactly even where CPC subclasses tie (see 08_technology_patents.py).
# Set to False to use your own rerun of step 8.
USE_PROVIDED_TECH_PATENTS = True
TECH_SUCCESS_FILE = OUTPUT_DIR / "technology_success_by_call.csv"

# --------------------------------------------------------------------------
# Steps 10-11: exploitative vs. exploratory patents
# --------------------------------------------------------------------------
# PatentsView bulk files, release of 2025-05-19
PATENTSVIEW_CITATION_FILE = DATA_DIR / "raw" / "g_us_patent_citation.tsv"
PATENTSVIEW_APP_CITATION_FILE = DATA_DIR / "raw" / "g_us_application_citation.tsv"
PATENTSVIEW_CROSSWALK_FILE = DATA_DIR / "raw" / "pg_granted_pgpubs_crosswalk.tsv"

SELF_CITATION_FILE = OUTPUT_DIR / "patent_self_citations.csv"                     # step 10
EXPLOITATION_OUTCOMES_FILE = OUTPUT_DIR / "patent_outcomes_by_exploitation.csv"   # step 11

# --------------------------------------------------------------------------
# Step 12: word count, uncertainty, R&D and technology discussion
# --------------------------------------------------------------------------
# Transcript files (licensed); {source}, {yearfolder}, {filename} are filled in per call
TRANSCRIPT_XML_PATTERN = DATA_DIR / "raw" / "earnings_call_xml" / "{source}" / "{yearfolder}" / "{filename}"
# Loughran-McDonald Master Dictionary, 2020 version (https://sraf.nd.edu)
LM_DICTIONARY_FILE = DATA_DIR / "dictionary" / "LoughranMcDonald_MasterDictionary_2020.csv"
CALL_TEXT_MEASURES_FILE = OUTPUT_DIR / "call_text_measures.csv"

# --------------------------------------------------------------------------
# Step 13: sentence sentiment
# --------------------------------------------------------------------------
# Off-the-shelf fine-tuned models from Hugging Face (downloaded on first use)
SENTIMENT_MODELS = {
    "m1": "yiyanghkust/finbert-tone",                                # FinBERT: Sentiment; Table IA.4 (1)-(2)
    "m2": "nickmuchi/sec-bert-finetuned-finance-classification",     # SEC-BERT: Table IA.4 (3)-(4)
}
SENTENCE_SENTIMENT_DIR = OUTPUT_DIR / "sentence_sentiment"

# --------------------------------------------------------------------------
# Step 14: call-level sentiment
# --------------------------------------------------------------------------
# Alternative EmTech definitions (cut-off_window, classifier) of Table IA.5 for
# which the Sentiment control is also computed (the baseline is 90_t3, electra)
SENTIMENT_ALTERNATIVES = [(f"{c}_t3", m) for m in ("electra", "mpnet") for c in (80, 85, 95)] \
                         + [(f"90_{w}", "electra") for w in ("t1", "t2")]
CALL_SENTIMENT_FILE = OUTPUT_DIR / "call_sentiment.csv"

# Step 15: citations of related-technology patents
CITATION_OUTCOMES_FILE = OUTPUT_DIR / "patent_citation_outcomes.csv"

# --------------------------------------------------------------------------
# Step 16: regression data set (licensed inputs; see README and code/wrds/)
# --------------------------------------------------------------------------
COMPUSTAT_QUARTERLY_FILE = DATA_DIR / "raw" / "comp_quarterly_200001_202406_20240610.csv"  # WRDS, 2024-06-10
CRSP_DAILY_FILE = DATA_DIR / "raw" / "crsp_daily_20241029.csv"                            # WRDS, 2024-10-29
EARNINGS_SURPRISE_FILE = DATA_DIR / "raw" / "Earnings_Surprises_20240611.csv"             # code/wrds/earnings_surprise.sas
# Eventus output (code/wrds/car_eventus.sas): CAR_Window_k is the k-th window of its windows statement
CAR_FILE = DATA_DIR / "raw" / "car_20241029.csv"
CAR_WINDOWS = ["car_5_5", "car_3_3", "car_2_2", "car_1_1", "car_0_1", "car_0_2", "car_0_3", "car_0_5"]
# Two more Eventus runs (same settings), six windows each, in the order of the
# windows statement (CAR_Window_1, ..., CAR_Window_6)
CAR_ALT_FILES = [
    (DATA_DIR / "raw" / "car_eventus_alt_windows_20260415.sas7bdat",
     ["car_30_2", "car_20_2", "car_15_2", "car_10_2", "car_5_2", "car_1_2"]),
    (DATA_DIR / "raw" / "car_eventus_alt_windows_20260424_p1.sas7bdat",
     ["car_4_2", "car_6_2", "car_8_2", "car_12_2", "car_14_2", "car_16_2"]),
]
CAR_ALT_USED = ["car_1_2", "car_4_2", "car_5_2", "car_6_2", "car_8_2", "car_10_2", "car_12_2", "car_14_2"]
CAV_FILE = DATA_DIR / "raw" / "earnings_calls_cav.csv"                                    # code/wrds/abnormal_volume.sas
INST_HOLDINGS_FILE = DATA_DIR / "raw" / "institutional_holding_20241114.csv"              # code/wrds/institutional_holdings.sas
NCUSIP_LINK_FILE = DATA_DIR / "raw" / "ncusip_to_permno_20241114.csv"                     # CRSP, WRDS
DISC_ACCRUALS_FILE = DATA_DIR / "raw" / "e_wins_20241116.csv"                             # code/wrds/discretionary_accruals.sas
MISSTATEMENT_FILE = DATA_DIR / "raw" / "main_measure.csv"                                 # Bertomeu et al. (2021)
CULTURE_FILE = DATA_DIR / "raw" / "corporate_culture_20250408.csv"                        # Li et al. (2021), WRDS
FF48_FILE = DATA_DIR / "industry" / "FamaFrech_48_industry.csv"
REGRESSION_INPUT_FILE = OUTPUT_DIR / "regression_data.csv"                                # input of stata/regressions.do

# Step 17: call-level data shared with the package
SHARED_DATA_FILE = OUTPUT_DIR / "emtech_call_level_data.csv"

# --------------------------------------------------------------------------
# Sanity checks on the full data
# --------------------------------------------------------------------------
# Counts from the authors' run on the full transcript data. Set the
# environment variable EMTECH_CHECK_COUNTS=0 when running on a subsample or test data.
CHECK_COUNTS = os.environ.get("EMTECH_CHECK_COUNTS", "1") != "0"

EXPECTED = {
    # dictionary
    "dictionary_phrases": 6888,
    "normalized_terms": 5306,
    "multiword_patterns": 7946,
    "unigram_terms": 1983,
    # step 2 inputs
    "regression_sample_calls": 129066,
    "parsed_rows": 1110402,
    "parsed_calls": 200413,
    "distinct_terms_found": 1562,
    "rows_in_regression_sample": 588486,
    "rows_after_led_filter": 505878,
    "calls_after_led_filter": 81408,
    "term_years_by_threshold": {0.80: 28230, 0.85: 19382, 0.90: 12792, 0.95: 8191},  # phrase-years at each cut-off
    # distinct (year, phrase) pairs at 0.90: the 12,792 phrases reported in the paper
    "baseline_dictionary_phrases": 12792,
    "n_years": 22,
    "first_year": 2001,
    "last_year": 2022,
    # step 2 output, by sample definition
    "emtech_rows": {(0.80, "t3"): 174866},
    "baseline_rows": None,  
    # steps 4-7
    "patents_parsed": None,  
    "patent_term_rows": 6707991,
    "kpss_shape": (3324963, 7),
    "job_postings": 56907405,
    "job_postings_with_permno_and_skills": 49252642,
    "job_postings_deduplicated": 49251535,
    "calls_with_inv_ref_electra": 21517,   # ET_INVESTMENT = 1 (Table 1)
    "calls_with_inv_ref_mpnet": 21575,
    "missing_pt_n_ap_val_emtech_inv_4q": 123070,
    "missing_pt_n_val_emtech_inv_12q": 121318,
    # steps 8-9
    "cpc_shape": (56521537, 7),
    "sample_firms": 4547,
    "sample_firm_patent_term_rows": 4949250,
    "sample_firm_rows_without_cpc": 15855,
    "technology_years": 19091,
    "baseline_technologies": 2979,
    "technology_years_without_cpc": 5962,
    "baseline_investment_references": 92423,
    "share_successful": {50: 0.5013880886281494, 66: 0.34204599025718924,
                         75: 0.25357498297627157, 80: 0.20475616782777226},
    "technology_year_spellings": 33157,
    "unique_technology_year_spellings": 22298,
    # step 10: patents to classify
    "candidate_patents": 1360885,
    "patents_to_classify": 964938,
    # step 10: PatentsView citations (read and filtered as in the authors' run)
    "patent_citations": 147616690,
    "patent_citations_utility_citing": 130836047,
    "patent_citations_utility_both": 128714186,
    "patent_citations_unique": 128502321,
    "application_citations": 73877952,
    "application_citations_utility_citing": 71850513,
    "application_citations_numeric_cited": 71850320,
    "application_citations_unique": 71850208,
    "crosswalk_rows": 12092397,
    "crosswalk_linked": 5212932,
    "crosswalk_linked_utility": 5204426,
    # step 15: adjusted citations
    "patents_with_first_inventional_cpc": 8263748,
    "kpss_patents_without_cpc": 620907,
    "cpc_class_years": 6485,
    "patents_in_zero_citation_class_years": 3465,
    # step 16
    "missing_cnav_dol_adj": 5,
    "eventus_alt_rows": 270202,        # each of the two alternative-window Eventus files
    "misstatement_risk_rows": 73919,   # main_measure.csv: 73,919 rows x 3 columns
    "missing_culture": 9960,
}

# --------------------------------------------------------------------------
# Machine-specific overrides from config_local.py (not distributed)
# --------------------------------------------------------------------------
if _local is not None:
    for _name, _value in getattr(_local, "PATHS", {}).items():
        assert _name in globals(), f"config_local.PATHS: unknown setting {_name}"
        if _name == "CAR_ALT_FILES":   # list of (file, window names)
            globals()[_name] = [(Path(f), list(w)) for f, w in _value]
        else:
            globals()[_name] = Path(_value)
    if getattr(_local, "CLASSIFIER_MODELS", None):
        CLASSIFIER_MODELS = {k: Path(v) for k, v in _local.CLASSIFIER_MODELS.items()}
