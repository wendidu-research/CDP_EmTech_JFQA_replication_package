"""
Build the emerging-technology (EmTech) dictionary used for parsing.

Starting from the raw dictionary terms, this module produces
  * the normalized term list,
  * the multi-word patterns matched as regular expressions on lower-cased text,
  * the single-word terms matched against NLTK word tokens, and
  * a map from each raw term to every spelling variant it can be found as.

Spelling variants: transcripts do not always space terms the same way, and
short leading words, often abbreviations or prefixes, are sometimes written
together with the next word. So for multi-word terms whose first word has at
most four characters (e.g. "3d printing", "led light bulb"), the words are
also matched when written together, e.g. "3dprinting" or "ledlight bulb".

Used by 01_parse_transcripts.py (patterns and unigrams) and
02_extract_emtech_discussions.py (variant map).
"""

import re

import ftfy
import pandas as pd


def normalize_term(raw):
    """Clean one raw dictionary term: fix encoding, drop leading dots,
    replace hyphens, en dashes and quotes with spaces, lower-case."""
    term = ftfy.fix_text(re.sub(r"^\.+", "", str(raw)))
    for ch in ("-", "–", "'", '"'):
        term = term.replace(ch, " ")
    return term.strip().lower()


def escape_pattern(term):
    """Escape the two regex characters that occur in dictionary terms."""
    return term.replace("+", "\\+").replace("|", "\\|").strip()


def _dedupe(items):
    """Remove duplicates, keeping first occurrence order."""
    return list(dict.fromkeys(items))


def spelling_variants(term):
    """Return (multiword_variants, unigram_variant) for a multi-word term
    whose first word has <= 4 characters.
    """
    w = term.split()
    if len(w) == 2:
        return [], "".join(w)
    if len(w) == 3:
        return ["".join(w[0:2]) + " " + w[2], w[0] + " " + "".join(w[1:3])], "".join(w)
    if len(w) == 4:
        return ["".join(w[0:2]) + " " + "".join(w[2:4]),
                w[0] + " " + "".join(w[1:4]),
                "".join(w[0:3]) + " " + w[3]], "".join(w)
    return [term], None


def build_dictionary(raw_terms):
    """Build matching lists and the variant map from the raw dictionary terms.

    Returns a dict with
      normalized   : normalized terms (deduplicated, file order)
      multiword    : regex patterns for multi-word terms and their variants
      unigrams     : single-word terms and joined variants
      variants     : {raw term: set of every escaped spelling it can be matched as}
    """
    raw_terms = list(raw_terms)
    normalized = _dedupe(normalize_term(x) for x in raw_terms)

    unigrams = [x for x in normalized if len(x.split()) == 1]
    multiword = [x for x in normalized if len(x.split()) > 1]
    short_first_word = [x for x in multiword if len(x.split()[0]) <= 4]

    extra_multiword, extra_unigrams = [], []
    for term in short_first_word:
        mw, uni = spelling_variants(term)
        extra_multiword += mw
        if uni is not None:
            extra_unigrams.append(uni)

    multiword_patterns = [escape_pattern(x)
                          for x in _dedupe(multiword + short_first_word + extra_multiword)]
    unigram_terms = _dedupe(unigrams + extra_unigrams)

    # Map each raw term to its normalized form plus spelling variants
    short_set = set(short_first_word)
    variants = {}
    for raw in raw_terms:
        norm = normalize_term(raw)
        forms = [norm]
        if norm in short_set:
            mw, uni = spelling_variants(norm)
            if uni is not None:
                forms += mw + [uni]
        variants[raw] = {escape_pattern(x) for x in forms}

    return {"normalized": normalized,
            "multiword": multiword_patterns,
            "unigrams": unigram_terms,
            "variants": variants}


def related_spellings(variants, mentioned):
    """All spellings of every dictionary term that can be written as one of
    the mentioned terms. Used to find patents and job postings about the
    same technologies a call mentions (e.g. a call mentioning "3dprinting"
    is linked to patents mentioning "3d printing")."""
    mentioned = set(mentioned)
    out = set()
    for spellings in variants.values():
        if spellings & mentioned:
            out |= spellings
    return out


MATCHED_AS_SEP = " ; "


def _readable(spelling):
    return spelling.replace("\\+", "+").replace("\\|", "|")


def load_dictionary(path):
    """Read data/dictionary/emtech_dictionary.csv and build the matching lists.

    Returns (phrases, dictionary). The matched_as column of the file must
    equal the spellings derived here, so the published file and the code
    cannot disagree.
    """
    df = pd.read_csv(path, keep_default_na=False)
    phrases = list(dict.fromkeys(df["phrase"]))
    d = build_dictionary(phrases)
    listed = df.drop_duplicates("phrase").set_index("phrase")["matched_as"]
    for phrase in phrases:
        derived = MATCHED_AS_SEP.join(sorted(_readable(v) for v in d["variants"][phrase]))
        assert listed[phrase] == derived, f"matched_as of '{phrase}' does not match the code"
    return phrases, d


def load_term_years(path):
    """(year, clean_words, cosine) for every phrase-year of the dictionary."""
    df = pd.read_csv(path, keep_default_na=False)
    return df[["year", "phrase", "cosine"]].rename(columns={"phrase": "clean_words"})


def write_dictionary(phrases_by_year, path):
    """Write the dictionary file from (year, phrase, cosine) rows; used when
    the dictionary is (re)built. Keeps the highest cosine per year and phrase."""
    df = (phrases_by_year.groupby(["year", "phrase"], as_index=False)["cosine"].max())
    df["baseline"] = (df["cosine"] >= 0.90).astype(int)
    d = build_dictionary(list(dict.fromkeys(df["phrase"])))
    df["matched_as"] = df["phrase"].map(
        lambda p: MATCHED_AS_SEP.join(sorted(_readable(v) for v in d["variants"][p])))
    df.sort_values(["year", "phrase"]).to_csv(path, index=False)
