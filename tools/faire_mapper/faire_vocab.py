"""The values a FAIRe term allows, for the boxes where a person corrects a workbook: the options of a
controlled vocabulary or Boolean term (from the FAIRe checklist), FAIRe's missing-value terms, and a search
of the Environment Ontology (ENVO) for env_broad_scale, env_local_scale and env_medium, whose values are
ENVO classes written as "label [ENVO:id]".

The ENVO table (envo/envo-terms.tsv) is made from an ENVO release by dev/envo/make_envo_terms.py, so the
search needs no internet. The ranking is the AI assistant's (skill/faire-dataset/scripts/faire_session.py,
envo_search), and the Shiny app's R version (shiny/R/vocab.R) follows it.
"""
import csv
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
ENVO_TABLE = HERE / 'envo' / 'envo-terms.tsv'

# FAIRe's missing-value terms (the INSDC vocabulary, https://fair-edna.github.io/guidelines.html#missing-values),
# for a mandatory term with no value
MISSING = ['not applicable: control sample', 'not applicable: sample group', 'not applicable',
           'missing: not collected: synthetic construct', 'missing: not collected: lab stock',
           'missing: not collected: third party data', 'missing: not collected',
           'missing: not provided: data agreement established pre-2023', 'missing: not provided',
           'missing: restricted access: endangered species', 'missing: restricted access: human-identifiable',
           'missing: restricted access']

# The ENVO branches that suit each term, as FAIRe describes them: biomes for env_broad_scale, the
# systems, features and layers around the sample for env_local_scale, materials for env_medium
ENVO_FITS = {'env_broad_scale': ('biome',),
             'env_local_scale': ('astronomical body part', 'construction', 'environmental system',
                                 'other material entity'),
             'env_medium': ('environmental material',)}
# Where each term's classes are in ENVO, from the checklist's controlled_vocabulary_options
ENVO_ROOTS = {'env_broad_scale': 'http://purl.obolibrary.org/obo/ENVO_00000428',
              'env_local_scale': 'http://purl.obolibrary.org/obo/ENVO_01000281',
              'env_medium': 'http://purl.obolibrary.org/obo/ENVO_00010483'}

_ENVO = {}


def options(vocab, kind=''):
    """The values a term's controlled_vocabulary_options allows, in the checklist's order: '' for a term
    with none, or with a link in place of a list (an ontology). 'numeric value' is a number, not a value to
    pick, and 'other:' is offered as 'other: ' (FAIRe asks for the description after it)."""
    vocab = (vocab or '').strip()
    if not vocab or vocab.startswith('http') or '[' in vocab:
        return []
    out = []
    for v in (x.strip() for x in vocab.split('|')):
        if not v or v == 'numeric value':
            continue
        out.append('other: ' if v == 'other:' else v)
    return out


def envo():
    """The bundled ENVO release: {'release', 'rows': {id: row}}."""
    if not _ENVO:
        lines = ENVO_TABLE.read_text(encoding='utf-8').splitlines()
        _ENVO['release'] = re.sub(r'^# (ENVO [^;]+);.*', r'\1', lines[0]).replace('releases/', '')
        rows = list(csv.DictReader(lines[1:], delimiter='\t', quoting=csv.QUOTE_NONE))
        _ENVO['rows'] = {r['id']: r for r in rows}
    return _ENVO


def fits(branch, term):
    """'fits' when an ENVO class's branch suits the term, 'not usually for' when not, '' for other terms."""
    if term not in ENVO_FITS:
        return ''
    if term == 'env_local_scale' and 'biome' in branch:   # biomes belong in env_broad_scale
        return 'not usually for'
    return 'fits' if any(b in branch for b in ENVO_FITS[term]) else 'not usually for'


def _words(x):
    return re.findall(r'[a-z0-9]+', x.lower())


def _stem(w):
    """The first six letters of a long word, so estuary finds estuarine and pelagic finds pelagial."""
    return w[:6] if len(w) > 6 else w


def search(query, term=None, limit=12):
    """ENVO classes for a wording, best first: the exact label or a synonym, then the wording as a phrase,
    then all its words in the label, synonyms or definition, then their stems in the label or synonyms.
    For an env_ term, the classes that suit it come first, then the rest; processes and qualities (never
    env_ values) come last. Returns (rows, number found); each row has id, label,
    branch, parents, synonyms, definition, fits and value (as the workbook needs it: label [ENVO:id])."""
    e = envo()
    qw = _words(query or '')
    if not qw:
        return [], 0
    phrase = ' '.join(qw)
    best = {}
    for r in e['rows'].values():
        lab = ' '.join(_words(r['label']))
        syns = [' '.join(_words(x)) for x in r['synonyms'].split(' | ') if x]
        text = set(_words(r['label'] + ' ' + r['synonyms']))
        if lab == phrase:
            sc = 100
        elif phrase in syns:
            sc = 90
        elif re.search(rf'\b{re.escape(phrase)}\b', lab):
            sc = 70
        elif any(re.search(rf'\b{re.escape(phrase)}\b', x) for x in syns):
            sc = 60
        elif set(qw) <= set(lab.split()):
            sc = 50
        elif set(qw) <= text:
            sc = 40
        elif set(qw) <= text | set(_words(r['definition'])):
            sc = 15
        elif {_stem(w) for w in qw} <= {_stem(w) for w in text}:
            sc = 10
        else:
            continue
        sc -= min(len(lab.split()) - len(qw), 8)  # nearer wordings first
        group = 0 if not term or fits(r['branch'], term) == 'fits' else 2 if 'not for' in r['branch'] else 1
        best[r['id']] = (group, -sc)
    order = sorted(best, key=lambda i: (best[i], e['rows'][i]['label']))
    rows = [dict(e['rows'][i], fits=fits(e['rows'][i]['branch'], term) if term else '',
                 value=f"{e['rows'][i]['label']} [{i}]") for i in order[:limit]]
    return rows, len(order)
