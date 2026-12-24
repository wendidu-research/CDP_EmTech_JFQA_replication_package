"""
Step 0 (optional): Split earnings call transcripts into sentences.

Builds the sentence-level transcript files read by steps 1, 2, 13 and 14
from the original StreetEvents transcript files (XML). Not needed if the
sentence files are already available: the pipeline starts at step 1.

For each call, the text of the <Body> element is split into its sections
(lines of "=" or "-"). From the first section containing "[1]" (the first
speaker turn), each section is either a speaker line (ending in "[n]") or
spoken text. Spoken text is split into paragraphs (one per line), and each
paragraph into sentences with NLTK's sent_tokenize. Speaker name, category
(corporate / conference call participant) and title come from the
participant list at the top of the transcript; QA = 1 for paragraphs after
the start of the Q&A section.

Input
  data/raw/earnings_calls_for_reg_sample_20241201.csv   filename, source, yearfolder
  data/raw/earnings_call_xml/{source}/{yearfolder}/{filename}
Output
  data/raw/earnings_call_sentences/{source}_{yearfolder}_{filename}.csv
      ("xml" replaced by "csv"), one row per sentence:
      sentence, id_sentence, speaker, category, title, QA, id_paragraph,
      filename, source, yearfolder
  output/sentence_split_errors/error_{start}_{end}.csv
      Calls whose transcript could not be processed (if any).

The authors built their sentence files with this code. Results do not depend on the number of
workers.

Usage
  python code/00_split_sentences.py [n_workers]      (default 16)
"""
import multiprocessing
import re
import sys
from pathlib import Path
from time import time

import ftfy
import numpy as np
import pandas as pd
from bs4 import BeautifulSoup
from nltk.tokenize import sent_tokenize

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import config

CALL_KEYS = ["filename", "source", "yearfolder"]
OUT_DIR = config.SENTENCE_SPLIT_DIR or config.TRANSCRIPT_SENTENCE_DIR
ERROR_DIR = config.OUTPUT_DIR / "sentence_split_errors"


def xml_path(source, yearfolder, filename):
    return Path(str(config.TRANSCRIPT_XML_PATTERN).format(
        source=source, yearfolder=yearfolder, filename=filename))


def split_call(index, index_df):
    row_m = index_df.iloc[index, ]
    filename = str(row_m["filename"])
    source = str(row_m["source"])
    yearfolder = str(row_m["yearfolder"])

    with open(xml_path(source, yearfolder, filename), "r", encoding="utf-8", errors="ignore") as file:
        content = file.read()

    # the transcript text is the content of the <Body> element
    soup = BeautifulSoup(content, "lxml-xml")
    body = soup.find("Body")
    article_body = ftfy.fix_text(body.text)

    transcript = sentence_segment_func(source, filename, yearfolder, article_body)
    output_filename = f"{source}_{int(yearfolder)}_{filename}".replace("xml", "csv")
    transcript.to_csv(OUT_DIR / output_filename, index=False)


def sentence_segment_func(source, filename, yearfolder, article_body):
    # sections, separated by lines of "=" or "-"
    segments = re.split(r'[=-]+\n+', article_body)

    # start of the call: first section with the first speaker turn "[1]"
    op_loc = 0
    for seg in segments:
        if (seg.count('[1]') > 0):
            op_loc = segments.index(seg)
            break

    # start of the Q&A section (if any)
    qa_loc = np.nan
    for seg in segments:
        if (len([m.start() for m in re.finditer("question(s*)\s*and\s*answer(s*)\n", str(seg).lower().replace('-', ' ').replace('–', ' '))]) > 0):
            qa_loc = segments.index(seg)
            break
    if str(qa_loc) == 'nan':
        for seg in segments:
            # search after the first five sections of the call
            if (segments.index(seg) > op_loc + 5) & (len([m.start() for m in re.finditer("question(s*)\s*and\s*answer(s*)", str(seg).lower().replace('-', ' ').replace('–', ' '))]) > 0):
                qa_loc = segments.index(seg)
                break

    # start of the participant list
    par_loc = np.nan
    for seg in segments:
        if (len([m.start() for m in re.finditer("corporate participant", str(seg).lower().replace('-', ' ').replace('–', ' '))]) > 0):
            par_loc = segments.index(seg)
            break
    if str(par_loc) == 'nan':
        for seg in segments:
            if (len([m.start() for m in re.finditer("conference call participant", str(seg).lower().replace('-', ' ').replace('–', ' '))]) > 0):
                par_loc = segments.index(seg)
                break

    # participants: name -> category and title
    participants = {}
    if str(par_loc) != 'nan':
        for seg in segments[par_loc:op_loc]:
            if (seg.count("Corporate Participant") > 0) | (seg.count("Conference Call Participant") > 0):
                category = seg.strip()
            else:
                # one entry per "*"; first line name, second line title
                subseg = [x for x in re.split(r'\*', seg) if len(x.strip()) > 0]
                for seg_d in subseg:
                    ls = [re.sub(r'^[^a-zA-Z0-9]+', '', xxx).strip() for xxx in seg_d.split('\n') if len(re.sub(r'^[^a-zA-Z0-9]+', '', xxx).strip()) > 0]
                    if len(ls) > 1:
                        participants[ls[0]] = {'category': category, 'title': ls[1]}
                    else:
                        participants[ls[0]] = {'category': category, 'title': np.nan}

    # paragraphs of the call, with speaker and section
    tran_paras = {}
    para_id = 1
    name = np.nan
    category = np.nan
    title = np.nan
    for ii in range(len(segments)):
        if ii >= op_loc:
            node = segments[ii]
            if bool(re.search(r'\s*\[\d+\]$', node)):  # speaker line: "Name, Company - Title  [n]"
                node_c = re.sub(r'\s*\[\d+\]$', '', node).strip()
                name = node_c.split(",")[0].strip()
                if name in list(participants.keys()):
                    category = participants[name]['category']
                    title = participants[name]['title']
                else:
                    category = np.nan
                    title = np.nan
            else:  # spoken text
                text = ftfy.fix_text(node)
                text = text.replace('-', ' ')
                text = text.replace('–', ' ')
                para = text.split('\n')
                paras = [x.strip() for x in para if len(x.replace(' ', '')) > 0]
                QA = 1 if ii > qa_loc else 0  # no Q&A section found: all paragraphs QA = 0
                for cont in paras:
                    tran_paras[para_id] = {'speaker': name, 'category': category, 'title': title, 'paragraph': cont, 'QA': QA}
                    para_id = para_id + 1

    # sentences of each paragraph
    transcript = pd.DataFrame()
    for p_id in list(tran_paras.keys()):
        para_st = tran_paras[p_id]['paragraph']
        para_st = para_st.lstrip('.').strip()  # a leading dot breaks sent_tokenize
        sents = sent_tokenize(para_st)
        transcript_temp = pd.DataFrame({'sentence': sents, 'id_sentence': list(range(1, 1 + len(sents)))})
        for var in ['speaker', 'category', 'title', 'QA']:
            transcript_temp[var] = tran_paras[p_id][var]
        transcript_temp['id_paragraph'] = p_id
        transcript = pd.concat([transcript, transcript_temp], ignore_index=True)

    transcript['filename'] = filename
    transcript['source'] = source
    transcript['yearfolder'] = int(yearfolder)
    return transcript


def split_chunk(start_loc, end_loc, calls):
    error_df = pd.DataFrame()
    index_df = calls.iloc[start_loc:end_loc, :]
    index_df.reset_index(inplace=True, drop=True)
    for index, row in index_df.iterrows():
        try:
            split_call(index, index_df)
        except Exception as e:
            print(f"{row['filename']}: {type(e).__name__}")
            error_df = pd.concat([error_df, pd.DataFrame({'filename': [str(row['filename'])], 'source': [str(row['source'])],
                                                          'yearfolder': [int(row['yearfolder'])], 'error': [type(e).__name__]})],
                                 ignore_index=True)
    if error_df.shape[0] > 0:
        error_df.to_csv(ERROR_DIR / f"error_{start_loc}_{end_loc}.csv", index=False)


def chunk_bounds(n_files, n_workers):
    """Split [0, n_files) into n_workers equal chunks (last ones may be short)."""
    end = n_files
    if end % n_workers:
        end = (end // n_workers + 1) * n_workers
    size = end // n_workers
    return [(k * size, (k + 1) * size) for k in range(n_workers)]


def main(n_workers=16):
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    ERROR_DIR.mkdir(parents=True, exist_ok=True)
    for old in ERROR_DIR.glob("*.csv"):  # chunk names depend on the worker count
        old.unlink()
    calls = pd.read_csv(config.REGRESSION_SAMPLE_FILE, usecols=CALL_KEYS)
    print("number of files", len(calls))
    jobs = [multiprocessing.Process(target=split_chunk, args=(s, e, calls))
            for s, e in chunk_bounds(len(calls), n_workers)]
    for job in jobs:
        job.start()
    for job in jobs:
        job.join()
    n_err = sum(len(pd.read_csv(f)) for f in ERROR_DIR.glob("*.csv"))
    print(f"sentence files written to {OUT_DIR}; calls not processed: {n_err}")


if __name__ == "__main__":
    t0 = time()
    main(int(sys.argv[1]) if len(sys.argv) > 1 else 16)
    print(f"done in {(time() - t0) / 60:.1f} minutes")
