"""
Count EmTech dictionary terms in a piece of text.

Shared by earnings calls (step 1), patent descriptions (step 4) and job
posting skills (step 6), so every source is matched the same way:
  * text is cleaned with ftfy, hyphens and en dashes become spaces,
    and it is lower-cased;
  * multi-word terms are counted with re.finditer (terms are regular
    expression patterns);
  * single-word terms are counted among word tokens. Earnings calls and
    patents use NLTK's word tokenizer; job posting skill lists use a
    regular-expression tokenizer suited to their list format.
"""

import re

import ftfy
import nltk
from nltk import FreqDist
from nltk.tokenize import RegexpTokenizer

# Tokenizer for job posting skill lists 
SKILLS_TOKENIZER = RegexpTokenizer(r"[a-zA-Z0-9\.\$\#]+|[\/\|\(\)\[\]\s\']")


def normalize_text(text):
    """Clean text the same way as the dictionary terms (before lower-casing)."""
    return ftfy.fix_text(text).replace("-", " ").replace("–", " ")


def count_terms(text, multiword_terms, unigram_terms, tokenize=None):
    """Return {term: number of occurrences in text}, multi-word terms first.

    tokenize: function splitting lower-cased text into tokens for the
    single-word terms; default nltk.tokenize.word_tokenize.
    """
    tokenize = tokenize or nltk.tokenize.word_tokenize
    counts = {}
    text = text.lower()

    for term in multiword_terms:
        pattern = " ".join(w for w in term.split(" ") if w)
        n = sum(1 for _ in re.finditer(pattern, text))
        if n > 0:
            counts[term] = n

    tokens = FreqDist(tokenize(text))
    for term in unigram_terms:
        if term in tokens:
            counts[term] = tokens[term]

    return counts
