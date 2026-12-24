"""
Step 13: Sentiment of every sentence of every earnings call.

Each sentence of each call in the regression sample is classified as positive,
negative or neutral by two off-the-shelf fine-tuned models from Hugging Face:
  m1  yiyanghkust/finbert-tone          FinBERT (Huang, Wang, and Yang, 2023):
                                        the Sentiment control, Table IA.4 columns (1)-(2)
  m2  nickmuchi/sec-bert-finetuned-finance-classification
                                        SEC-BERT: Table IA.4 columns (3)-(4)
Sentences are read from the same sentence files as step 1, classified in
batches of 512 sentences, and truncated to the models' maximum input length
(512 tokens).

Input
  data/raw/earnings_call_sentences/*.csv               (as in step 1)
  data/raw/earnings_calls_for_reg_sample_20241201.csv  calls (filename, source, yearfolder)

Output
  output/sentence_sentiment/{source}_{yearfolder}_{filename}.csv
      One file per call, one row per sentence: id_paragraph, id_sentence,
      label_m1, score_m1, label_m2, score_m2 (score = probability of the label).
  output/sentence_sentiment_errors_{start}_{end}.csv   calls that failed (if any)

A GPU is used when available; scores computed on different hardware can differ 
in the last decimal places.

Usage
  python code/13_classify_sentence_sentiment.py              all calls
  python code/13_classify_sentence_sentiment.py START END    calls START..END-1 of the
                                                              regression sample, to split
                                                              the work across GPUs
"""

import sys
from pathlib import Path
from time import time

import pandas as pd
import torch
from transformers import BertForSequenceClassification, BertTokenizer, pipeline

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config
from investment_refs import CALL_KEYS

BATCH_SIZE = 512


def load_model(name, device):
    model = BertForSequenceClassification.from_pretrained(name, num_labels=3)
    tokenizer = BertTokenizer.from_pretrained(name)
    max_len = model.config.max_position_embeddings
    assert max_len == 512
    print(f"  {name}: revision {getattr(model.config, '_commit_hash', 'unknown')}", flush=True)
    return pipeline("sentiment-analysis", model=model, tokenizer=tokenizer, batch_size=BATCH_SIZE,
                    device=device, framework="pt", truncation="only_first", max_length=max_len)


def sentence_file(row):
    name = str(row["filename"]).replace(".xml", "")
    return f"{row['source']}_{int(row['yearfolder'])}_{name}.csv"


def classify_call(fname, models):
    transcript = pd.read_csv(config.TRANSCRIPT_SENTENCE_DIR / fname)
    sentences = [str(x) for x in transcript["sentence"]]
    for tag, nlp in models.items():
        res = nlp(sentences)
        assert len(res) == len(sentences)
        transcript[f"label_{tag}"] = [r["label"] for r in res]
        transcript[f"score_{tag}"] = [r["score"] for r in res]
    cols = ["id_paragraph", "id_sentence"] + [f"{k}_{t}" for t in models for k in ("label", "score")]
    transcript[cols].to_csv(config.SENTENCE_SENTIMENT_DIR / fname, index=False)


def main(start=None, end=None):
    device = 0 if torch.cuda.is_available() else -1
    print("device:", "GPU" if device == 0 else "CPU (slow)")

    calls = pd.read_csv(config.REGRESSION_SAMPLE_FILE, usecols=CALL_KEYS)
    if config.CHECK_COUNTS:
        assert calls.shape[0] == config.EXPECTED["regression_sample_calls"]
    if start is not None:
        calls = calls.iloc[start:end]
    files = [sentence_file(r) for r in calls.to_dict("records")]
    print(f"calls to classify: {len(files)}", flush=True)

    models = {"m1": load_model(config.SENTIMENT_MODELS["m1"], device),
              "m2": load_model(config.SENTIMENT_MODELS["m2"], device)}
    config.SENTENCE_SENTIMENT_DIR.mkdir(parents=True, exist_ok=True)

    errors = []
    for i, fname in enumerate(files):
        if i % 1000 == 0:
            print(f"  {i} / {len(files)}", flush=True)
        try:
            classify_call(fname, models)
        except Exception as exc:  # record and continue
            errors.append({"file": fname, "error": f"{type(exc).__name__}: {exc}"})

    tag = f"_{start}_{end}" if start is not None else ""
    err_file = config.OUTPUT_DIR / f"sentence_sentiment_errors{tag}.csv"
    if errors:
        pd.DataFrame(errors).to_csv(err_file, index=False)
        print(f"WARNING: {len(errors)} calls failed, see {err_file}")
    elif err_file.exists():
        err_file.unlink()
    print(f"done: {len(files) - len(errors)} calls classified")


if __name__ == "__main__":
    t0 = time()
    if len(sys.argv) == 3:
        main(int(sys.argv[1]), int(sys.argv[2]))
    else:
        main()
    print(f"done in {(time() - t0) / 60:.1f} minutes")
