"""
Step 4: Find EmTech dictionary terms in patent descriptions.

Input
  data/raw/patent_text_for_sample_firms_20241116.tsv
      Tab-separated, with a header row and two columns: patent id, and the
      patent's detailed description text (PatentsView), for patents in the
      KPSS data of sample firms.
  data/dictionary/emtech_dictionary.csv

Output
  output/parsed_patents/{first_row}_{n_rows}.csv
      One row per patent and matched term: patent_id, buzzword, freq
      (number of occurrences of the term in the description).
  output/parsed_patents_errors/  descriptions that could not be processed

Matching is identical to the earnings calls (textmatch.py).

Usage
  python code/04_parse_patents.py [n_workers]       (default 16)
"""

import sys
import multiprocessing
from pathlib import Path
from time import time

import nltk
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import config
from dictionary import load_dictionary
from textmatch import count_terms, normalize_text

nltk.download("punkt", quiet=True)
nltk.download("punkt_tab", quiet=True)

_, DICT = load_dictionary(config.DICTIONARY_FILE)
CHUNK_ROWS = 2000


def parse_chunk(args):
    """Parse one block of patents and write its output file."""
    first_row, chunk = args
    rows, errors = [], []
    for patent_id, text in zip(chunk["patent_id"], chunk["text"]):
        try:
            counts = count_terms(normalize_text(str(text)), DICT["multiword"], DICT["unigrams"])
        except Exception as exc:
            errors.append({"patent_id": patent_id, "error": repr(exc)})
            continue
        for term, freq in counts.items():
            rows.append({"patent_id": patent_id, "buzzword": term, "freq": freq})

    tag = f"{first_row}_{chunk.shape[0]}.csv"
    pd.DataFrame(rows, columns=["patent_id", "buzzword", "freq"]).to_csv(
        config.PARSED_PATENT_DIR / tag, index=False)
    if errors:
        pd.DataFrame(errors).to_csv(config.PARSED_PATENT_ERROR_DIR / tag, index=False)
    return first_row, chunk.shape[0], len(errors)


def chunks():
    reader = pd.read_csv(config.PATENT_TEXT_FILE, sep="\t", header=0,
                         names=["patent_id", "text"], chunksize=CHUNK_ROWS)
    first = 0
    for chunk in reader:
        yield first, chunk
        first += chunk.shape[0]


def main(n_workers=16):
    for folder in (config.PARSED_PATENT_DIR, config.PARSED_PATENT_ERROR_DIR):
        folder.mkdir(parents=True, exist_ok=True)
        for old in folder.glob("*.csv"):
            old.unlink()
    total = n_err = 0
    max_pending = 2 * n_workers  # read ahead only a few chunks, so memory stays bounded
    with multiprocessing.Pool(n_workers) as pool:
        pending = []
        for item in chunks():
            pending.append(pool.apply_async(parse_chunk, (item,)))
            while len(pending) >= max_pending or (pending and pending[0].ready()):
                first, n, e = pending.pop(0).get()
                total += n
                n_err += e
                print(f"  rows {first}-{first + n - 1} done", flush=True)
        for job in pending:
            first, n, e = job.get()
            total += n
            n_err += e
            print(f"  rows {first}-{first + n - 1} done", flush=True)
    print(f"patents parsed: {total}; errors: {n_err}")
    expected = config.EXPECTED.get("patents_parsed")
    if config.CHECK_COUNTS and expected is not None:
        assert total == expected, f"expected {expected} patents"

    parsed = pd.concat([pd.read_csv(f) for f in config.PARSED_PATENT_DIR.glob("*.csv")], ignore_index=True)
    print(f"patent-term rows: {parsed.shape[0]}; patents with a match: {parsed['patent_id'].nunique()}")
    assert not parsed.duplicated(subset=["patent_id", "buzzword"]).any()
    if config.CHECK_COUNTS:
        assert parsed.shape[0] == config.EXPECTED["patent_term_rows"], \
            f"expected {config.EXPECTED['patent_term_rows']} patent-term rows"


if __name__ == "__main__":
    t0 = time()
    main(int(sys.argv[1]) if len(sys.argv) > 1 else 16)
    print(f"done in {(time() - t0) / 60:.1f} minutes")
