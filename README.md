# Replication package: "Walking the Tech Talk? Hype, Credibility, and Investments in Emerging Technologies"

Sudheer Chava, Wendi Du, Nikhil Paradkar. *Journal of Financial and Quantitative Analysis*.

This package builds the emerging-technology (EmTech) measures from earnings call transcripts and links them to subsequent patenting and hiring. It finds dictionary terms in each call, keeps the terms that are emerging technologies in the year of the call, classifies each reference as investment-related or not with a fine-tuned language model, and produces the call-level data set used in the regressions.



## Contents

```
replication_package/
├── README.md
├── requirements.txt
├── config.py                               paths, parameters, expected counts (edit here only)
├── code/
│   ├── dictionary.py                       builds match patterns and spelling variants
│   ├── textmatch.py                        counts dictionary terms in text 
│   ├── investment_refs.py                  loads the baseline investment references 
│   ├── patents.py                          loads parsed patents with KPSS data 
│   ├── 00_split_sentences.py               optional: transcripts (XML) split into sentences
│   ├── 01_parse_transcripts.py             find dictionary terms in earnings calls
│   ├── 02_extract_emtech_discussions.py    select EmTech passages, mask the technology
│   ├── 03_classify_investment.py           classify passages as investment-related
│   ├── 04_parse_patents.py                 find dictionary terms in patent descriptions
│   ├── 05_patent_outcomes.py               related-technology patents after each call
│   ├── 06_job_posting_outcomes.py          related-technology job postings after each call
│   ├── 07_build_call_level_measures.py     call-level regression data set
│   ├── 08_technology_patents.py            CPC domains and later patenting of each technology
│   ├── 09_technology_success.py            references to successful vs. unsuccessful technologies
│   ├── 10_patent_self_citations.py         self-citations of firms' patents
│   ├── 11_patent_outcomes_by_exploitation.py   related-technology patents, exploitative vs. exploratory
│   ├── 12_call_text_measures.py            word count, uncertainty, R&D and technology discussion
│   ├── 13_classify_sentence_sentiment.py   FinBERT and SEC-BERT sentiment of every sentence
│   ├── 14_call_sentiment.py                call-level sentiment; sentiment of investment discussions
│   ├── 15_patent_citation_outcomes.py      citations of related-technology patents
│   ├── 16_build_regression_data.py         regression data set (input of stata/regressions.do)
│   ├── 17_export_shared_data.py            call-level data shared with the package
│   ├── make_pseudo_data.py                 pseudo regression data (random values, for running the Stata code)
│   ├── MOD_Load_MasterDictionary_v2020.py  Bill McDonald's loader for the LM dictionary 
│   ├── figures/
│   │   ├── figure2_industries.py           draws Figure 2 from data/figures/
│   │   ├── figure3_wordclouds.py           draws Figure 3 from data/figures/
│   │   ├── figure4_trends.py               draws Figure 4 from data/figures/
│   │   └── figure5_wordclouds.py           draws Figure 5 from data/figures/
│   └── wrds/                               SAS programs run on WRDS (variables from licensed data)
│       ├── car_eventus.sas                 CAR (Eventus, market model)
│       ├── abnormal_volume.sas             CAV[-1,+1]
│       ├── earnings_surprise.sas           earnings surprise, # analysts (I/B/E/S)
│       ├── institutional_holdings.sas      # institutional owners (13F)
│       └── discretionary_accruals.sas      discretionary accruals (Kothari et al., 2005)
├── stata/
│   └── regressions.do                      all regression tables (Stata)
├── pseudo_data/                            included
│   └── regression_data_pseudo.csv          pseudo regression data (random values; see "Pseudo data")
├── data/
│   ├── emtech_call_level_data.csv          included: call-level variables computed by the package (step 17)
│   ├── figures/                            included: data of Table 3 and of the figures
│   │   ├── table3_data.csv
│   │   ├── figure2_data.csv
│   │   ├── figure3_data.csv
│   │   ├── figure4_data.csv
│   │   └── figure5_data.csv
│   ├── dictionary/                         included
│   │   ├── emtech_dictionary.csv           the EmTech dictionary (see below)
│   │   └── LoughranMcDonald_MasterDictionary_2020.csv   Loughran-McDonald dictionary, 2020 version
│   ├── derived/                            included
│   │   └── emtech_year_patents_3y_20260401.csv   authors' step 8 output
│   ├── industry/                           included
│   │   └── FamaFrech_48_industry.csv       SIC to Fama–French 48 industries
│   └── raw/                                NOT included, see Data availability
│       ├── earnings_call_xml/
│       ├── earnings_call_sentences/
│       ├── earnings_calls_for_reg_sample_20241201.csv
│       ├── patent_text_for_sample_firms_20241116.tsv
│       ├── KPSS_2023.csv
│       ├── BGJobs_match_to_permno_20250103.csv
│       ├── g_cpc_current.tsv
│       ├── g_patent.tsv
│       ├── g_us_patent_citation.tsv
│       ├── g_us_application_citation.tsv
│       └── pg_granted_pgpubs_crosswalk.tsv
├── models/                                 fine-tuned classifiers 
│   ├── final_model_invest_or_not/
│   └── final_model_all_mpnet_invest_or_not/
├── output/                                 created by the code
└── tools/
    └── check_paths.py                      lists each step's inputs and whether they exist
```

**Transcript inputs.** Each earnings call is used in two forms: the original transcript file (XML), and the same transcript split into sentences (one CSV per call). The call-level word count and dictionary controls (step 12: `n_words_split`, `per_uncertainty`, `rd_textual`, `tech_textual`) are computed on the original transcript file. The EmTech references and their classification (steps 1–3) and the sentence sentiment (step 13) are computed on the sentence files.

The sentence files were built from the transcript files with `code/00_split_sentences.py` (optional step 0): the transcript text is split into speaker turns, paragraphs and sentences (NLTK's `sent_tokenize`), and each sentence records its paragraph and sentence number (`id_paragraph`, `id_sentence`), speaker, category, title, and whether it is in the Q&A section.


## The EmTech dictionary

`data/dictionary/emtech_dictionary.csv` is the dictionary used by all the code, one row per year and phrase (28,230 rows; 6,888 distinct phrases). Phrases were obtained by expanding the base emerging technology terms with synonyms from all-mpnet-base-v2 embeddings and include all phrases with cosine similarity ≥ 0.80, so that the alternative cut-offs of Table IA.5 can be applied. 

| Column | Content |
|---|---|
| `year` | year in which the technology is classified as emerging (2001–2021); a phrase of year *y* flags earnings calls held in [*y*−1, *y*+1] |
| `phrase` | dictionary phrase |
| `cosine` | similarity of the phrase to its base emerging technology (all-mpnet-base-v2); 1 = base technology term |
| `baseline` | 1 if `cosine` ≥ 0.90: the 12,792 technology–year phrases of the baseline measure (2,979 distinct phrases) |
| `matched_as` | strings searched for in normalized, lower-cased text, separated by " ; " (includes joined spellings such as "3dprinting") |

The code does not read `matched_as`; it derives the search strings from `phrase`. When the dictionary is loaded, `code/dictionary.py` checks that these derived strings equal `matched_as` and stops with an error otherwise, so the column always shows exactly what is searched for.

## Data availability

| File | Included | Source / description |
|---|---|---|
| `data/dictionary/emtech_dictionary.csv` | Yes | The EmTech dictionary; see "The EmTech dictionary" above. |
| `data/emtech_call_level_data.csv` | Yes | Call-level variables computed by the package for the 129,066 calls of the regression sample (output of step 17); see "Step 17" below. |
| `data/figures/table3_data.csv` | Yes | Table 3: the three emerging technologies most frequently referenced in an investment context each year 2002–2022, with their rank and number of references. |
| `data/figures/figure2_data.csv` | Yes | Data plotted in Figure 2: share of calls with an emerging technology investment reference, by Fama–French 12 industry. |
| `data/figures/figure4_data.csv` | Yes | Data plotted in Figure 4: percentage of firms referencing artificial intelligence, blockchain and cloud computing in their earnings calls, by year. |
| `data/figures/figure5_data.csv` | Yes | Data plotted in Figure 5: number of emerging technology investment references per technology, by CPC section; see "Figures" below. |
| `data/figures/figure3_data.csv` | Yes | Data plotted in Figure 3: number of emerging technology investment references per technology and period; see "Figures" below. |
| `pseudo_data/regression_data_pseudo.csv` | Yes | Pseudo regression data with random values, for running `stata/regressions.do`; see "Pseudo data" below. |
| `models/final_model_invest_or_not/` | Yes | Fine-tuned ELECTRA classifier (baseline). Base model: google/electra-base-discriminator. |
| `models/final_model_all_mpnet_invest_or_not/` | Yes | Fine-tuned all-mpnet-base-v2 classifier (Table IA.5, Panel B). |
| `data/raw/earnings_call_xml/{source}/{yearfolder}/{filename}` | No (licensed) | Refinitiv StreetEvents earnings call transcripts, as delivered (XML), one file per call. Read by step 12 (and the optional step 0). |
| `data/dictionary/LoughranMcDonald_MasterDictionary_2020.csv` | Yes | Loughran and McDonald (2011) Master Dictionary, 2020 version, from the Software Repository for Accounting and Finance (https://sraf.nd.edu). Read with Bill McDonald's loader, included as `code/MOD_Load_MasterDictionary_v2020.py`. |
| FinBERT (`yiyanghkust/finbert-tone`) and SEC-BERT (`nickmuchi/sec-bert-finetuned-finance-classification`) | Downloaded automatically (public) | Off-the-shelf fine-tuned sentiment models from Hugging Face, used in step 13. |
| `data/raw/earnings_call_sentences/*.csv` | No (licensed) | Refinitiv StreetEvents earnings call transcripts, 2001–2022, split into sentences. One file per call, named `{source}_{yearfolder}_{filename}.csv` (filename without `.xml`), with columns `filename`, `source`, `yearfolder`, `id_paragraph`, `id_sentence`, `sentence`. Built from the XML transcripts by the optional step 0 (`code/00_split_sentences.py`; see "Transcript inputs" above), which also writes the columns `speaker`, `category`, `title` and `QA`. |
| `data/raw/earnings_calls_for_reg_sample_20241201.csv` | No (licensed) | The 129,066 calls in the regression sample (Table IA.2): `filename`, `source`, `yearfolder` (StreetEvents call identifiers), `eventdate_est` (call date, YYYYMMDD), `permno` and `siccd` (CRSP), and `gvkey`, assigned from the CRSP–Compustat Merged link on WRDS (the link table is licensed and not included). All other variables are computed by the package. |
| `data/raw/patent_text_for_sample_firms_20241116.tsv` | No (public source; large) | Detailed description text (PatentsView, "Detailed Description Data Downloads") of the patents in `KPSS_2023.csv` held by sample firms. |
| `data/raw/KPSS_2023.csv` | No (public source) | Kogan, Papanikolaou, Seru, and Stoffman (2017) patent data, 2023 update, from the authors' website. |
| `data/raw/BGJobs_match_to_permno_20250103.csv` | No (licensed) | Lightcast (Burning Glass) job postings matched to CRSP PERMNO; columns used: `JobID`, `permno`, `jobdate` (YYYYMMDD), `Skills`. |
| `data/derived/emtech_year_patents_3y_20260401.csv` | Yes | Output of step 8 from the authors' run: for each call year and baseline technology, its top three CPC subclasses and the number of patents granted in them over the next three years (19,091 rows). Built only from the dictionary and public patent data. Step 9 uses it by default; see step 8 for why. |
| `data/industry/FamaFrech_48_industry.csv` | Yes | SIC code to Fama–French 48 industry mapping (Kenneth French's website), used in step 16. |
| `data/raw/g_cpc_current.tsv`, `data/raw/g_patent.tsv` (steps 8, 15) | No (public, large) | PatentsView bulk downloads, release of 2025-05-19: CPC classifications of all granted patents (`g_cpc_current`) and grant dates (`g_patent`). Available from https://patentsview.org/download/data-download-tables. |
| `data/raw/g_us_patent_citation.tsv`, `data/raw/g_us_application_citation.tsv`, `data/raw/pg_granted_pgpubs_crosswalk.tsv` | No (public, large) | PatentsView bulk downloads, release of 2025-05-19: citations made by granted patents to U.S. patents and to published U.S. applications, and the link from published applications to the patents they were granted as. Same source as above. |


## Software

Python 3 with the packages in `requirements.txt`. NLTK tokenizer data (`punkt`; `punkt_tab` for NLTK ≥ 3.8.2) is downloaded automatically. Steps 3 and 13 use a GPU when one is available.

Stata (the authors used Stata 19.5) with the packages `reghdfe`, `ftools`, `estout`, `outreg2`, `winsor` and `egenmore` (`ssc install ...`).

## How to run

The pipeline starts from the sentence-level transcript files (step 1). If only the XML transcripts are available, first build the sentence files with the optional step 0: `python code/00_split_sentences.py 16`. The two fine-tuned classifiers are attached to release `v1.0` of the GitHub repository; unzip both into `models/` before running step 3.

From the package root:

```
pip install -r requirements.txt
python code/01_parse_transcripts.py 100
python code/02_extract_emtech_discussions.py
python code/03_classify_investment.py
python code/04_parse_patents.py 16
python code/05_patent_outcomes.py
python code/06_job_posting_outcomes.py
python code/07_build_call_level_measures.py
python code/08_technology_patents.py
python code/09_technology_success.py
python code/10_patent_self_citations.py
python code/11_patent_outcomes_by_exploitation.py
python code/12_call_text_measures.py 16
python code/13_classify_sentence_sentiment.py
python code/14_call_sentiment.py 16
python code/15_patent_citation_outcomes.py
python code/16_build_regression_data.py
python code/17_export_shared_data.py
```
Then, in Stata: `do stata/regressions.do`.

The arguments to steps 0, 1, 4, 12 and 14 are the number of parallel worker processes; they do not change the results.

Before running, `python tools/check_paths.py` lists every input each step reads and whether it is where `config.py` expects it.

The code compares intermediate counts with the authors' run on the full data (`EXPECTED` in `config.py`) and stops if one differs. When running on a subsample or other data versions, set the environment variable `EMTECH_CHECK_COUNTS=0`. Paths can be redirected without editing code via `EMTECH_DATA_DIR`, `EMTECH_OUTPUT_DIR` and `EMTECH_MODEL_DIR`.


## What each step does

### Step 0 (optional): `00_split_sentences.py`

Builds the sentence files (`data/raw/earnings_call_sentences/`) from the XML transcripts of the regression sample, as described under "Transcript inputs". Only needed if the sentence files are not available. 

### Step 1: `01_parse_transcripts.py`

1. Normalizes each dictionary term: fixes text encoding (`ftfy`), removes leading dots, replaces hyphens, en dashes and quotation marks with spaces, lower-cases. 6,888 raw terms give 5,306 distinct normalized terms.
2. Adds spelling variants for multi-word terms whose first word has at most four characters, so that words written together are also found (e.g. "3d printing" also matches "3dprinting"). This gives 7,946 multi-word patterns and 1,983 single-word terms.
3. Cleans each transcript sentence the same way (encoding, hyphens and en dashes) and lower-cases it. Multi-word patterns are counted with regular-expression search; single-word terms are counted among NLTK word tokens. A call is first screened as a whole, and only calls with at least one match are processed sentence by sentence.
4. Writes one row per occurrence of a term (`buzzword`), numbered within the sentence by `id_buzzword_show`, to `output/parsed_sentences/`. Files that cannot be read are listed in `output/parse_errors/`.

### Step 2: `02_extract_emtech_discussions.py`

1. Keeps occurrences in calls in the regression sample; the call year is the year of `eventdate_est`.
2. Drops matches of "led" unless the sentence contains upper-case "LED".
3. Flags each occurrence as an emerging technology reference. A technology classified as emerging in year *y* (cosine similarity ≥ cut-off) flags calls held in a window around *y*. Indicators `freq_n_{cutoff}_{window}` are written for every combination of:
   - cut-off: 0.80, 0.85, **0.90**, 0.95
   - window: `t1` = [*y*], `t2` = [*y*, *y*+1], **`t3` = [*y*−1, *y*+1]**
4. Keeps the occurrences flagged under the widest definition (0.80, `t3`), which contains every narrower one.
5. Joins each sentence with the sentences before and after it (`discussion_3sents`), and replaces every token containing the matched technology with `<TECH>` (`discussion_3sents_mask`), so the language model classifies the discussion without seeing the technology name.

Output: `output/emtech_discussion_with_80_t3_for_labeling.csv` (174,866 rows). All rows are classified in step 3; each measure then uses the rows flagged by its indicator:

| Measure | Indicator | Used in |
|---|---|---|
| **Baseline** (cut-off 0.90, window [*y*−1, *y*+1]) | `freq_n_90_t3` | Main text, all tables |
| Cut-offs 0.80 / 0.85 / 0.95 | `freq_n_80_t3`, `freq_n_85_t3`, `freq_n_95_t3` | Table IA.5, Panels A and B |
| Window [*y*] (cut-off 0.90) | `freq_n_90_t1` | Table IA.5, Panel C, column (1) |
| Window [*y*, *y*+1] (cut-off 0.90) | `freq_n_90_t2` | Table IA.5, Panel C, column (2) |

### Step 3: `03_classify_investment.py`

Classifies every passage from step 2 as investment-related or not, using the masked text (`discussion_3sents_mask`) and two fine-tuned classifiers: ELECTRA (baseline) and all-mpnet-base-v2 (Table IA.5, Panel B). Each passage is classified on its own; text beyond the model's maximum input length is truncated.

Output: `output/emtech_discussion_classified.csv`, with all step 2 columns plus `label_invest_electra`, `score_invest_electra`, `label_invest_mpnet`, `score_invest_mpnet`. `LABEL_1` = investment-related, `LABEL_0` = not investment-related; the score is the probability of the predicted label. The **baseline investment references** are the rows with `freq_n_90_t3 == 1` and `label_invest_electra == "LABEL_1"`.

A GPU is used when available. To split the work across GPUs, pass a row range (`python code/03_classify_investment.py 0 90000`, then `90000 174866`); each run writes `emtech_discussion_classified_{start}_{end}.csv`. Then `python code/03_classify_investment.py combine` stacks the parts in row order into `emtech_discussion_classified.csv`, after checking that they cover every row.

**Fine-tuning:** the two classifiers were fine-tuned as described in Section II.B of the Internet Appendix; the fine-tuned models are provided in `models/`.

### Step 4: `04_parse_patents.py`

Finds dictionary terms in each patent's detailed description, with the same matching as step 1. Output: `output/parsed_patents/`, one row per patent and term (`patent_id`, `buzzword`, `freq`).

### Step 5: `05_patent_outcomes.py`

For each call with a baseline investment reference, finds the firm's patents whose descriptions mention the same technologies: any spelling of any dictionary term that the call's terms can be written as. After the call (91 days per quarter; the call date excluded, the end date included), it measures

| Column | Definition | Paper |
|---|---|---|
| `pt_n_ap_num_emtech_inv_4q`, `pt_n_ap_val_emtech_inv_4q` | number and KPSS value of related patents *filed* within 4 quarters | Table 9 Panel A; Table IA.7 Panel A (count) |
| `pt_n_num_emtech_inv_12q`, `pt_n_val_emtech_inv_12q` | number and KPSS value of related patents *granted* within 12 quarters | Table 9 Panel B; Table IA.7 Panel B (count) |

The split of these patents into exploitative and exploratory patents (Tables 10 and IA.8) is made in steps 10–11. Their citations (Table IA.7, Panels C–D; Table IA.9) are measured in step 15.

Values are missing when there is no such patent. Only firms with at least one patent granted since 1996 in the KPSS data are considered. Output: `output/patent_outcomes.csv`.

### Step 6: `06_job_posting_outcomes.py`

For each call with a baseline investment reference, counts the firm's job postings in the year after the call (4 × 91 days) whose required skills mention the same technologies (`jp_num_emtech_inv_4q`; 0 if none). Skill lists are tokenized with a regular-expression tokenizer suited to their format. `RELTECH_JOB_POSTING` (Table 11) is `jp_num_emtech_inv_4q > 0`. Output: `output/job_posting_outcomes.csv`.

### Step 7: `07_build_call_level_measures.py`

Writes, for each call of the regression sample (`filename`, `source`, `yearfolder`, `permno`, `eventdate_est`), the variables used in the paper:

| Column | Definition | Paper |
|---|---|---|
| `freq_90_t3_inv_electra` | number of baseline investment references in the call | `ET_INVESTMENT` = 1 if > 0; `ET_INVESTMENT_INTENSITY` = count / call word count, standardized |
| `pt_n_*`, `jp_num_emtech_inv_4q` | outcomes from steps 5 and 6 | Tables 9–11 |
| `freq_{80,85,95}_t3_inv_{electra,mpnet}`, `freq_90_{t1,t2}_inv_electra` | the same count for the alternative EmTech definitions (cut-off, window, classifier) | Table IA.5 |
| `pastemtechinv` | 1 if the firm had a call with a baseline investment reference in the 5 years (5 × 365 days) before this call | `PAST_ET_INVESTOR`, Table 5 |

Output: `output/earnings_calls_for_reg_sample_with_EmTech_inv_info.csv` (129,066 calls).

### Step 8: `08_technology_patents.py`

Measures each emerging technology's ex-post success (Section IV.C). For every call year *y* (2001–2022) and every baseline technology (cosine ≥ 0.90 in a year within [*y*−1, *y*+1]):

1. **Domains:** the three CPC subclasses with the most patents mentioning the technology (any spelling), among the parsed patents of sample firms (step 4). A patent's subclass is its first inventional CPC classification in PatentsView.
2. **Success:** `patent_num_3y`, the number of patents in the whole PatentsView universe granted in those subclasses in years *y*+1 to *y*+3. It is missing when no sample-firm patent mentions the technology.

Output: `output/emtech_year_patents_3y.csv`.

**Why step 9 uses the authors' copy by default.** When CPC subclasses tie in patent count at the third place, the code (as in the authors' run) uses pandas' default sort, which does not guarantee an order for ties; different NumPy versions or CPUs can then pick a different third subclass. To reproduce Table 6 exactly, step 9 reads the authors' output of this step (`data/derived/`). To use your own rerun, set `USE_PROVIDED_TECH_PATENTS = False` in `config.py`; the authors' own rerun of step 8 reproduces the provided file exactly.

### Step 9: `09_technology_success.py`

Classifies each technology–year as successful if `patent_num_3y` (0 when missing) is at or above a percentile of `patent_num_3y` across the year's baseline technologies, and counts each call's baseline investment references to successful and unsuccessful technologies. A spelling shared by several dictionary terms takes the classification of the term with the most patents.

| Columns | Successful if at or above | Paper |
|---|---|---|
| `success_50`, `fail_50` | median | Table 6, column (1) |
| `success_66`, `fail_66` | 66th percentile (top tercile) | Table 6, column (2) |
| `success_75`, `fail_75` | 75th percentile (top quartile) | Table 6, column (3) |
| `success_80`, `fail_80` | 80th percentile (top quintile) | Table 6, column (4) |

`INVESTMENT_SUCCESSFUL_ET` = 1 if `success_p` > 0 and `INVESTMENT_UNSUCCESSFUL_ET` = 1 if `fail_p` > 0. Counts are missing when zero, and for every call `success_p + fail_p = freq_90_t3_inv_electra` (checked by the code). Output: `output/technology_success_by_call.csv`, one row per call.

### Step 10: `10_patent_self_citations.py`

Following Sørensen and Stuart (2000) and Chava et al. (2013), a patent is *exploitative* if it cites a patent filed earlier by the same firm, and *exploratory* otherwise. This step counts each patent's citations to the firm's earlier patents.

1. **Patents.** KPSS patents of firms with at least one call with a baseline investment reference (`freq_90_t3_inv_electra > 0`), filed or granted in 1996 or later, that were filed within one year ([call date, call date + 4 × 91 days]) or granted within three years ([call date, call date + 12 × 91 days]) of one of those calls, both ends included: 964,938 patents. This covers every patent step 11 needs, which step 11 checks.
2. **Citations.** Citations to granted U.S. patents (`g_us_patent_citation`) and to published U.S. applications (`g_us_application_citation`), the latter mapped to the patents the applications were granted as (`pg_granted_pgpubs_crosswalk`). Only utility patents (numeric ids) are kept, on both sides, and duplicate citations are dropped.
3. **Counts.** `overall_cite` = number of distinct granted patents the patent cites; `overlap_cite` = number of those that are KPSS patents of the same firm (`permno`) filed before the citing patent's filing date.

Output: `output/patent_self_citations.csv`, the KPSS columns of each selected patent plus `overall_cite` and `overlap_cite`.

### Step 11: `11_patent_outcomes_by_exploitation.py`

Splits step 5's related-technology patents into exploitative (`overlap_cite > 0`, suffix `_exp`) and exploratory (suffix `_no_exp`) patents, with the same windows as step 5 (call date excluded, end date included):

| Columns | Definition | Paper |
|---|---|---|
| `pt_n_ap_val_em_4q_exp`, `pt_n_ap_val_em_4q_no_exp` | KPSS value of related patents *filed* within 4 quarters | Table 10, Panels A and B |
| `pt_n_val_em_12q_exp`, `pt_n_val_em_12q_no_exp` | KPSS value of related patents *granted* within 12 quarters | Table 10, Panels C and D |
| `pt_n_ap_num_em_4q_*`, `pt_n_num_em_12q_*` | the corresponding numbers of patents | Table IA.8 |

Values are missing when there is no such patent. For every call, exploitative + exploratory equals step 5's total (`pt_n_ap_*_emtech_inv_4q`, `pt_n_*_emtech_inv_12q`); the code checks this. Output: `output/patent_outcomes_by_exploitation.csv`, one row per call.

### Step 12: `12_call_text_measures.py`

Reads each call's original transcript file (XML, `data/raw/earnings_call_xml/`) and computes:

| Column | Definition | Paper |
|---|---|---|
| `n_words_split` | number of whitespace-separated words in the transcript file, after cleaning (`ftfy`; hyphens and en dashes become spaces) | word count, denominator of the intensity measures |
| `per_uncertainty` | Loughran–McDonald uncertainty words as a percentage of the words found in the LM Master Dictionary (2020 version), following Bill McDonald's Generic_Parser.py | Uncertainty (%) |
| `rd_textual` | occurrences of "R&D", "research and development", "development and innovation", "innovation and development" and "research and innovation" / `n_words_split` × 100 | R&D discussion intensity (%) |
| `tech_textual` | occurrences of "technology", "tech" and "technological" / `n_words_split` × 100 | Technology discussion intensity (%) |

Files that cannot be processed are listed in `output/call_text_measures_errors.csv`. Output: `output/call_text_measures.csv`, one row per call.

### Step 13: `13_classify_sentence_sentiment.py`

Classifies every sentence of every call in the regression sample as positive, negative or neutral with two off-the-shelf fine-tuned models: FinBERT (Huang, Wang, and Yang, 2023; `label_m1`, used for Sentiment and Table IA.4, columns (1)–(2)) and SEC-BERT (Loukas et al., 2022; `label_m2`, Table IA.4, columns (3)–(4)). Sentences are classified in batches of 512 and truncated to the models' maximum input length (512 tokens).

Output: `output/sentence_sentiment/`, one file per call with one row per sentence: `id_paragraph`, `id_sentence`, `label_m1`, `score_m1`, `label_m2`, `score_m2` (score = probability of the label). Calls that fail are listed in `output/sentence_sentiment_errors.csv` (`..._errors_{start}_{end}.csv` for a split run).

A GPU is used when available. To split the work across GPUs, pass a range of calls: `python code/13_classify_sentence_sentiment.py 0 65000`, then `65000 129066`; all parts write to the same folder. Scores computed on different hardware can differ in the last decimal places.

### Step 14: `14_call_sentiment.py`

Combines the sentence labels of step 13 with each call's EmTech investment references (step 3). A reference's discussion is its sentence plus the sentences immediately before and after it, in transcript order. With *N* the number of sentences in the call:

| Columns | Definition | Paper |
|---|---|---|
| `st_m1_ex` (`st_m2_ex`) | (positive − negative sentences outside the discussions of baseline investment references) / *N*, by FinBERT (SEC-BERT); all sentences for calls without such a reference | Sentiment |
| `st_m1_pos`, `st_m1_neg` (`st_m2_pos`, `st_m2_neg`) | positive and negative sentences inside those discussions / *N*; missing for calls without a baseline investment reference | ET INVESTMENT POS/NEG SENT, Table IA.4, columns (1)–(2) (columns (3)–(4)) |
| `st_m1_{d}_{model}` | the Sentiment control (FinBERT) for the alternative EmTech definitions of Table IA.5 (`80_t3`, `85_t3`, `95_t3` with `electra` and `mpnet`; `90_t1`, `90_t2` with `electra`), excluding the discussions of the investment references under that definition | Table IA.5 |

Output: `output/call_sentiment.csv`, one row per call.

### Step 15: `15_patent_citation_outcomes.py`

Measures the citations of the related-technology patents of steps 5 and 11. Each KPSS patent's adjusted citations are its forward citations (KPSS `cites`, 2023 update) divided by the average citations of KPSS patents in the same CPC class and filing year; a patent's CPC class is that of its first inventional CPC classification (as in step 8). Adjusted citations are missing for patents without a CPC classification and for class-years in which all patents have zero citations.

| Columns | Definition | Paper |
|---|---|---|
| `pt_n_ap_cit_em_4q`, `pt_n_cit_em_12q` | sum of the adjusted citations of the related patents filed within 4 quarters / granted within 12 quarters (step 5) | Table IA.7, Panels C–D |
| `..._exp`, `..._no_exp` | the same for exploitative and exploratory patents (step 11) | Table IA.9 |

Values are missing when there is no such patent; patents with missing adjusted citations count as 0 in the sums. Output: `output/patent_citation_outcomes.csv`, one row per call.

### Step 16: `16_build_regression_data.py`

Builds `output/regression_data.csv`, one row per call with every variable used by `stata/regressions.do` (not winsorized; the do-file winsorizes). It merges the package's measures (steps 7, 9, 11, 12, 14, 15) with the firm and call controls from Compustat, CRSP, I/B/E/S, Eventus and the other sources listed in "Variables from WRDS" below, and adds `patent_record` (1 if the firm has a KPSS patent granted since 1996, missing otherwise). How each control is matched to the call is described in the header of `code/16_build_regression_data.py`; the input files are listed in `config.py`.


### Step 17: `17_export_shared_data.py`

Writes `output/emtech_call_level_data.csv`, the data file shared with this package: one row per call of the regression sample (129,066 calls) with the variables the package computes from the transcripts, patents and job postings (steps 7, 9, 11, 12, 14, 15 and `patent_record`), not winsorized. As in `stata/regressions.do`, the investment-reference counts, the success/fail counts, the patent outcomes and the ET investment sentiment measures (`st_m1_ex`, `st_m2_ex`, `st_m1_pos`, `st_m1_neg`, `st_m2_pos`, `st_m2_neg`) are 0 when missing; the other variables keep missing values. For job postings only the dummy used in the paper is shared (`d_jp_num_emtech_inv_4q`, 1 if the firm posted EmTech jobs within a year after the call). The identifiers are `permno` and `eventdate_est` (unique; for merging with CRSP/Compustat) and `source`, `yearfolder`, `filename` (the StreetEvents transcript). Variables built from WRDS data (controls, CAR, CAV) are not included; `code/16_build_regression_data.py` and `code/wrds/` show how they are built.

### Variables from WRDS (`code/wrds/`)

These variables come from licensed data on WRDS (CRSP, Compustat, I/B/E/S, Thomson Reuters 13F, Eventus). The SAS programs show how each was computed; the data are not included. Each program's header gives the settings and credits.

| Variable | Program / source |
|---|---|
| CAR[−1, +1] and the alternative and pre-event windows | `car_eventus.sas` (WRDS Eventus) |
| CAV[−1, +1] | `abnormal_volume.sas` (CRSP daily stock file) |
| Earnings surprise, # Analysts | `earnings_surprise.sas` (adapted from WRDS's SUE sample programs) |
| # Institutional Owners | `institutional_holdings.sas` (13F) |
| Earnings management | `discretionary_accruals.sas` (adapted from Joost Impink's code) |
| Size, MTB, Leverage, Accruals, Earnings volatility, R&D expenses/Assets, Pre-period return | Compustat Fundamentals Quarterly and CRSP daily stock file; computed in step 16 |
| Misstatement risk | Bertomeu et al. (2021), https://sites.google.com/site/jeremybertomeu/restatement-risk-measure |
| Innovation score | "Corporate Culture" data on WRDS (Li et al., 2021) |
| FF48 industry | CRSP `siccd` with `data/industry/FamaFrech_48_industry.csv` |

### Regressions, tables and figures

`stata/regressions.do` prepares the regression variables and produces every regression table. It reads `output/regression_data.csv` (one row per call, built by step 16) and writes all tables (`.tex`/`.txt`) and the log to `output/tables/`. Run it from the package folder: `do stata/regressions.do`. It requires the Stata packages `reghdfe`, `ftools`, `estout`, `outreg2`, `winsor` and `egenmore` (`ssc install ...`). The authors used Stata 19.5.

| Section of the do-file | Paper |
|---|---|
| Descriptive statistics | Table 1 (the four successful/unsuccessful firm rows are written in the Table 7 section, to `Summary_statistics_firm_success.tex`) |
| Univariate comparisons | Table 2 (`group_diff_clustered.tex`: means, differences and t-statistics double-clustered by firm and year-quarter) |
| Immediate stock price reaction | Tables 4–5 |
| Successful vs. unsuccessful technologies | Table 6 |
| Successful vs. unsuccessful firms | Table 7, Table IA.6 |
| Cross-sectional analysis | Table 8 (Panel A: `car_firm_cuts_dummy`; Panel B: `car_firm_cuts_continous`; the paper's columns (1)–(6) are columns (2)–(7) of each file) |
| Related-technology patents (market value), exploitative vs. exploratory | Tables 9–10 |
| Related-technology job postings | Table 11 |
| Immediate volume reaction | Table IA.3 |
| Sentiment toward technologies | Table IA.4 |
| Robustness: dictionaries, windows, industries | Table IA.5 |
| Patent numbers and citations, exploitative vs. exploratory | Tables IA.7–IA.9 |
| Alternative and pre-event CAR windows | Figures IA.1–IA.2 (the figures plot these coefficients) |

### Table 3 and figures

The data of Table 3 and of the figures are included in `data/figures/`.

- **Table 3**: `data/figures/table3_data.csv`, for each year 2002–2022 the three technologies with the most emerging technology investment references (baseline definition): `year`, `rank`, `technology`, `references` (number of references that year).
- **Figure 2**: `data/figures/figure2_data.csv`, for each Fama–French 12 industry the share of the 129,066 calls with at least one emerging technology investment reference (mean of ET INVESTMENT). `python code/figures/figure2_industries.py` draws the figure.
- **Figure 3**: `data/figures/figure3_data.csv`, the number of emerging technology investment references (baseline definition) per technology in 2001–2006, 2007–2012, 2013–2018 and 2019–2022. `python code/figures/figure3_wordclouds.py` draws the four word clouds (word size proportional to the count; the word positions are random).
- **Figure 4**: `data/figures/figure4_data.csv`, for each year the percentage of firms referencing artificial intelligence (`p_firm_ai`), blockchain (`p_firm_bc`) and cloud computing (`p_firm_cc`) in their earnings calls. `python code/figures/figure4_trends.py` draws the figure.
- **Figure 5**: `data/figures/figure5_data.csv`, the number of emerging technology investment references (baseline definition) per technology, for each CPC section (A, B, C, E, F, G, H) among the technology's top three CPC subclasses (step 8). `python code/figures/figure5_wordclouds.py` draws the seven word clouds.

### Pseudo data

The regression data are built from licensed data and cannot be shared. As required by the JFQA code sharing policy, `pseudo_data/regression_data_pseudo.csv` is a pseudo version of `output/regression_data.csv`: the same 94 columns, with the same names, types and missing-value patterns, filled with random values (16,388 calls of 300 fictitious firms, 2008–2022). It contains no information from any data source, and results obtained from it are meaningless. It is written by `python code/make_pseudo_data.py` (fixed random seed) and lets the Stata code run end to end:

```
do stata/regressions.do pseudo
```

In this mode the do-file reads the pseudo data, skips the check that the sample has 129,066 calls, and writes the tables to `output/tables_pseudo/`.
