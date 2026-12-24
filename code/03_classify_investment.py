"""
Step 3: Classify each EmTech passage as investment-related or not.

Two fine-tuned classifiers are applied to the masked three-sentence passage
(discussion_3sents_mask) from step 2:
  * ELECTRA (google/electra-base-discriminator), the baseline model
  * all-mpnet-base-v2 (sentence-transformers), used in Table IA.5, Panel B
Fine-tuning is described in Section II.B of the Internet Appendix.

Input
  output/emtech_discussion_with_80_t3_for_labeling.csv   (from step 2)
  models/final_model_invest_or_not/                      (fine-tuned ELECTRA)
  models/final_model_all_mpnet_invest_or_not/            (fine-tuned all-mpnet-base-v2)

Output
  output/emtech_discussion_classified.csv
      All columns from step 2, plus for each model ("electra", "mpnet"):
        label_invest_{model}   predicted label, LABEL_1 = investment-related
        score_invest_{model}   probability of the predicted label
  output/emtech_discussion_classified_errors.csv  passages that failed (if any)

Each passage is classified on its own (batch of one), as in the authors' run.
Texts longer than the model's maximum input length are truncated.

Usage
  python code/03_classify_investment.py              all rows
  python code/03_classify_investment.py START END    rows START..END-1 only,
                                                      to split the work across GPUs
  python code/03_classify_investment.py combine      afterwards: stack the parts into
                                                      emtech_discussion_classified.csv
"""

import sys
from pathlib import Path
from time import time

import pandas as pd
import torch
from transformers import AutoConfig, AutoModelForSequenceClassification, AutoTokenizer, pipeline

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import config


def load_classifier(model_dir, device):
    """Load a fine-tuned sequence classifier as a text-classification pipeline."""
    tokenizer = AutoTokenizer.from_pretrained(model_dir, do_lower_case=True, do_basic_tokenize=True)
    model = AutoModelForSequenceClassification.from_pretrained(model_dir, num_labels=2)
    model_config = AutoConfig.from_pretrained(model_dir)
    return pipeline("text-classification", model=model, tokenizer=tokenizer,
                    config=model_config, device=device)


def classify(df, classifiers):
    """Classify every passage with every model. Rows where any model fails
    are returned separately and left out of the results."""
    labels = {name: [] for name in classifiers}
    scores = {name: [] for name in classifiers}
    ok, failed = [], []

    for i in range(df.shape[0]):
        if i % 1000 == 0:
            print(f"  {i} / {df.shape[0]}", flush=True)
        text = str(df["discussion_3sents_mask"].iloc[i])
        try:
            out = {name: clf([text], truncation="only_first")[0] for name, clf in classifiers.items()}
        except Exception as exc:  # record and continue, as in the original run
            failed.append((i, repr(exc)))
            continue
        ok.append(i)
        for name in classifiers:
            labels[name].append(out[name]["label"])
            scores[name].append(out[name]["score"])

    result = df.iloc[ok].reset_index(drop=True)
    for name in classifiers:
        result[f"label_invest_{name}"] = labels[name]
        result[f"score_invest_{name}"] = scores[name]

    errors = df.iloc[[i for i, _ in failed]].reset_index(drop=True)
    errors["error"] = [e for _, e in failed]
    return result, errors


def combine():
    """Stack the parts of a split run, in row order, into the full output file."""
    stem = config.CLASSIFIED_FILE.stem
    parts = sorted(config.CLASSIFIED_FILE.parent.glob(f"{stem}_*_*.csv"),
                   key=lambda p: int(p.stem.split("_")[-2]))
    parts = [p for p in parts if not p.stem.startswith(f"{stem}_errors")]
    n_input = pd.read_csv(config.CLASSIFIER_INPUT_FILE, usecols=[0]).shape[0]
    bounds = [tuple(map(int, p.stem.split("_")[-2:])) for p in parts]
    assert bounds and bounds[0][0] == 0 and all(a[1] == b[0] for a, b in zip(bounds, bounds[1:])) \
        and bounds[-1][1] >= n_input, f"parts do not cover rows 0-{n_input}: {bounds}"
    df = pd.concat([pd.read_csv(p) for p in parts], ignore_index=True)
    df.to_csv(config.CLASSIFIED_FILE, index=False)
    print(f"Wrote {config.CLASSIFIED_FILE} ({df.shape[0]} rows from {len(parts)} parts; input has {n_input})")
    if df.shape[0] != n_input:
        print("WARNING: some passages failed; see the errors files")


def main(start=None, end=None):
    device = 0 if torch.cuda.is_available() else -1
    print("device:", "GPU" if device == 0 else "CPU (slow, and scores may differ from GPU in the last digits)")

    df = pd.read_csv(config.CLASSIFIER_INPUT_FILE)
    suffix = ""
    if start is not None:
        df = df.iloc[start:end]
        suffix = f"_{start}_{end}"
    print(f"passages to classify: {df.shape[0]}")

    classifiers = {name: load_classifier(path, device) for name, path in config.CLASSIFIER_MODELS.items()}
    result, errors = classify(df, classifiers)

    out = config.CLASSIFIED_FILE.with_name(f"{config.CLASSIFIED_FILE.stem}{suffix}.csv")
    result.to_csv(out, index=False)
    print(f"Wrote {out} ({result.shape[0]} rows)")
    for name in classifiers:
        share = (result[f"label_invest_{name}"] == "LABEL_1").mean()
        print(f"  {name}: share classified as investment-related = {share:.4f}")
    if errors.shape[0] > 0:
        err = config.OUTPUT_DIR / f"emtech_discussion_classified_errors{suffix}.csv"
        errors.to_csv(err, index=False)
        print(f"WARNING: {errors.shape[0]} passages failed, see {err}")


if __name__ == "__main__":
    t0 = time()
    if len(sys.argv) == 2 and sys.argv[1] == "combine":
        combine()
    elif len(sys.argv) == 3:
        main(int(sys.argv[1]), int(sys.argv[2]))
    else:
        main()
    print(f"done in {(time() - t0) / 60:.1f} minutes")
