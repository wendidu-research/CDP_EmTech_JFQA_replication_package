"""
Step 14: Call-level sentiment, and the sentiment of the investment discussions.

For each call, the sentence labels of step 13 are combined with the call's
EmTech investment references (step 3). A reference's discussion is its
sentence plus the sentences just before and after it (in transcript order,
across paragraphs). With N = number of sentences in the call:

  st_m1_ex, st_m2_ex
      Sentiment control: (positive - negative sentences outside the
      investment discussions) / N. Calls without a baseline investment
      reference use all sentences. m1 = FinBERT (Positive/Negative),
      m2 = SEC-BERT (bullish/bearish).
  st_m1_pos, st_m1_neg, st_m2_pos, st_m2_neg
      Sentiment of the investment discussions (Table IA.4): positive and
      negative sentences inside the discussions / N. Only for calls with a
      baseline investment reference (missing otherwise).
  st_m1_{d}_{model}
      The Sentiment control (FinBERT) for the alternative EmTech definitions
      of Table IA.5 (cut-off and window d, classifier model), excluding the
      discussions of the investment references under that definition.

The baseline investment references are those with freq_n_90_t3 == 1 and
label_invest_electra == LABEL_1.

Input
  output/sentence_sentiment/*.csv              (step 13)
  output/emtech_discussion_classified.csv      (step 3)
  output/earnings_calls_for_reg_sample_with_EmTech_inv_info.csv   (step 7: reference counts)
  data/raw/earnings_call_sentences/*.csv       (sentence order and count)

Output
  output/call_sentiment.csv     one row per call in the regression sample

Usage
  python code/14_call_sentiment.py [n_workers]      (default 16)
"""

import sys
import multiprocessing
from pathlib import Path
from time import time

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config
from investment_refs import CALL_KEYS, load_classified

BASELINE = ("90_t3", "electra")
DEFINITIONS = [BASELINE] + list(config.SENTIMENT_ALTERNATIVES)
LABELS = {"m1": {"pos": "Positive", "neg": "Negative"},
          "m2": {"pos": "bullish", "neg": "bearish"}}

REFS = None  # {call key: DataFrame of classified rows}, set in main (shared with workers by fork)


def call_file(key):
    filename, source, yearfolder = key
    return f"{source}_{int(yearfolder)}_{filename.replace('.xml', '')}.csv"


def net(df, model, n):
    lab = LABELS[model]
    return ((df[f"label_{model}"] == lab["pos"]).sum() - (df[f"label_{model}"] == lab["neg"]).sum()) / n


def discussion_flag(df_call, refs, d, model, expected):
    """1 for sentences in the three-sentence discussion of an investment
    reference under definition d (cut-off_window) and classifier model."""
    sel = refs[(refs[f"label_invest_{model}"] == 1) & (refs[f"freq_n_{d}"] == 1)][["id_paragraph", "id_sentence"]]
    assert sel.shape[0] == expected, "references differ from the step 7 count"
    sel = sel.drop_duplicates().assign(flag=1)
    flag = df_call.merge(sel, on=["id_paragraph", "id_sentence"], how="left")["flag"].fillna(0)
    assert len(flag) == len(df_call)
    mask = flag == 1
    flag[mask.shift(1, fill_value=False)] = 1
    flag[mask.shift(-1, fill_value=False)] = 1
    return flag


def call_sentiment(args):
    key, counts = args
    fname = call_file(key)
    df_call = pd.read_csv(config.TRANSCRIPT_SENTENCE_DIR / fname)
    df_call = df_call.sort_values(by=["id_paragraph", "id_sentence"]).reset_index(drop=True)
    df_sent = pd.read_csv(config.SENTENCE_SENTIMENT_DIR / fname)
    assert df_call.shape[0] == df_sent.shape[0]
    assert not df_sent.duplicated(subset=["id_paragraph", "id_sentence"]).any()
    df = df_call[["id_paragraph", "id_sentence"]].merge(df_sent, on=["id_paragraph", "id_sentence"], how="left")
    assert not df["label_m1"].isna().any() and not df["label_m2"].isna().any()
    n = df.shape[0]
    refs = REFS.get(key)

    out = {}
    for d, model in DEFINITIONS:
        baseline = (d, model) == BASELINE
        suffix = "_ex" if baseline else f"_{d}_{model}"
        models = ("m1", "m2") if baseline else ("m1",)  # alternatives: FinBERT only
        k = counts[f"freq_{d}_inv_{model}"]
        if k > 0:
            flag = discussion_flag(df[["id_paragraph", "id_sentence"]], refs, d, model, k)
            inside, outside = df[flag.values == 1], df[flag.values == 0]
            for m in models:
                out[f"st_{m}{suffix}"] = net(outside, m, n)
                if baseline:
                    for tag, lab in LABELS[m].items():
                        out[f"st_{m}_{tag}"] = (inside[f"label_{m}"] == lab).sum() / n
        else:
            for m in models:
                out[f"st_{m}{suffix}"] = net(df, m, n)
    return key, out


def main(n_workers=16):
    global REFS
    calls = pd.read_csv(config.REGRESSION_DATA_FILE)
    if config.CHECK_COUNTS:
        assert calls.shape[0] == config.EXPECTED["regression_sample_calls"]
    count_cols = [f"freq_{d}_inv_{m}" for d, m in DEFINITIONS]

    refs = load_classified()
    for m in ("electra", "mpnet"):
        refs[f"label_invest_{m}"] = refs[f"label_invest_{m}"].astype(str).str.replace("LABEL_", "").astype(int)
    REFS = {(str(f), str(s), int(y)): g for (f, s, y), g in refs.groupby(CALL_KEYS)}

    jobs = [((str(r["filename"]), str(r["source"]), int(r["yearfolder"])), {c: r[c] for c in count_cols})
            for r in calls[CALL_KEYS + count_cols].to_dict("records")]
    print(f"calls: {len(jobs)}", flush=True)
    rows = []
    with multiprocessing.Pool(n_workers) as pool:
        for i, (key, out) in enumerate(pool.imap(call_sentiment, jobs, chunksize=100)):
            rows.append(out)
            if i % 10000 == 0:
                print(f"  {i} / {len(jobs)}", flush=True)

    columns = (["st_m1_ex", "st_m2_ex"] + [f"st_{m}_{t}" for m in ("m1", "m2") for t in ("pos", "neg")]
               + [f"st_m1_{d}_{model}" for d, model in config.SENTIMENT_ALTERNATIVES])
    out = pd.concat([calls[CALL_KEYS].reset_index(drop=True), pd.DataFrame(rows, columns=columns)], axis=1)
    out.to_csv(config.CALL_SENTIMENT_FILE, index=False)
    print(f"Wrote {config.CALL_SENTIMENT_FILE}")
    print(f"  calls with investment-discussion sentiment: {int(out['st_m1_pos'].notna().sum())}")


if __name__ == "__main__":
    t0 = time()
    main(int(sys.argv[1]) if len(sys.argv) > 1 else 16)
    print(f"done in {(time() - t0) / 60:.1f} minutes")
