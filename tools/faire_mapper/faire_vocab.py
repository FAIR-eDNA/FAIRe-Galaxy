"""The values a FAIRe term allows, for the boxes where a person corrects a workbook: the options of a
controlled vocabulary or Boolean term (from the FAIRe checklist), FAIRe's missing-value terms, and a search
of the Environment Ontology (ENVO) for env_broad_scale, env_local_scale and env_medium, whose values are
ENVO classes written as "label [ENVO:id]". It also finds the ENVO classes a sentence names, which find method
details offers for those terms (named_classes).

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


ENVO_VALUE = re.compile(r'^(.*?)\s*\[\s*ENVO[:_]\s*(\d+)\s*\]$', re.I)


def _envo_names(r):
    return {r['label'].lower()} | {x.strip().lower() for x in r.get('synonyms', '').split('|') if x.strip()}


def envo_by_name(name):
    """The ENVO classes whose label, or failing that a synonym, is this name (any case): [(id, label)]."""
    if 'by_name' not in _ENVO:
        by_label, by_synonym = {}, {}
        for i, r in envo()['rows'].items():
            by_label.setdefault(r['label'].lower(), []).append((i, r['label']))
            for x in _envo_names(r) - {r['label'].lower()}:
                by_synonym.setdefault(x, []).append((i, r['label']))
        _ENVO['by_name'] = (by_label, by_synonym)
    by_label, by_synonym = _ENVO['by_name']
    n = name.strip().lower()
    return by_label.get(n) or by_synonym.get(n, [])


def envo_mismatch(value):
    """For a "label [ENVO:id]" value (or several joined by |), the parts whose identifier is not in the
    bundled ENVO release, or whose label is not that class's label or one of its synonyms: a list of
    (the part, what is wrong, in words). "Marine biome [ENVO:01000020]" gives ('Marine biome
    [ENVO:01000020]', 'the label says Marine biome, but ENVO:01000020 is estuarine biome; marine biome is
    ENVO:00000447'). The class the label names is given when ENVO has one. Synonyms pass ("Seawater
    [ENVO:00002149]", for ocean water). Parts of other ontologies, and parts not in this form, are left alone."""
    rows = envo()['rows']
    out = []
    for part in (x.strip() for x in str(value).split('|')):
        m = ENVO_VALUE.match(part)
        if not m:
            continue
        label, i = m.group(1).strip(), f'ENVO:{m.group(2)}'
        r = rows.get(i)
        if r is not None and label.lower() in _envo_names(r):
            continue
        said = (f'the label says {label}, but {i} is {r["label"]}' if r is not None
                else f'the label says {label}, but {i} is not in {envo()["release"]}')
        named = [(k, lab) for k, lab in envo_by_name(label) if k != i] if label else []
        if named:
            said += '; ' + ' or '.join(f'{lab} is {k}' for k, lab in named[:2])
        out.append((part, said))
    return out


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


# ------------------------------------------------------------------ ENVO classes a text names
# Find method details offers, for the env_ terms, the ENVO classes whose labels or synonyms the methods use
# (peatland, seamount, waterhole, taiga). Labels count over synonyms; a synonym shared by more than two
# classes, a one-word synonym that is an everyday word, and the classes below are not used.

# Classes that are things, not settings (a table, a tote bag, a television set)
NAME_SKIP_ANCESTORS = {'manufactured product', 'piece of furniture', 'paper product', 'toilet fixture', 'vehicle',
                       'planetary structural layer', 'swimming pool', 'organic material', 'anthropogenic litter'}
# Materials of the laboratory, and classes too general or too administrative to describe a setting
NAME_SKIP_LABELS = {
    'distilled water', 'sterile water', 'tap water', 'gel', 'plastic', 'paint', 'gasoline', 'oil', 'concrete',
    'metallic material', 'outer space', 'liquid water', 'astrogeological ice', 'astrogeological gas', 'water ice',
    'gaseous environmental material', 'stagnant water', 'planetary landmass', 'habitat', 'undersea feature',
    'cultivated environment', 'environmental system', 'ecosystem', 'ecoregion', 'biota', 'litter',
    'anthropogenic litter', 'national geopolitical entity', 'administrative region', 'populated place',
    'human settlement', 'construction', 'layer', 'particle', 'room', 'house', 'building', 'school building', 'road',
    'star', 'research station', 'water intake', 'power plant', 'elevated landform', 'marine environment',
    'dioxygen dissolved in marine water', 'buffer zone', 'protected area', 'IUCN national park',
    'area designated as a nature reserve', 'game reserve', 'area of protected biodiversity', 'park',
    'woodland area', 'city', 'concrete exterior wall'}
# Everyday words that are also ENVO labels or synonyms: never enough alone
NAME_SKIP_WORDS = set("""table well field core cores tube tubes bag bags run runs range ranges side current currents
den source tissue tissues pump vacuum facility bottle bottles track trail trails space spaces branch branches course
reach fork ice wet gas oil metal biomass human humans village deep point points land ground bar cage cages pool pools
platform gaps channel slope summit peak plateau hollow hollows burrow burrows clearing water waters island islands
islet cycle cycles spoon spoons tile tiles pellet pellets cork snow trough basin basins drainage watershed catchment
reserve preserve canopy reef reefs wood farm farms rock rocks sand boulder boulders cobble silt clay gravel
tributary tributaries sea seas ocean mountain mountains hill hills coast sound inlet lock cut cuts state states key
star house road building layer room bank banks litter""".split())
NAME_COMMON = set("""broad stand stands down falls bluff flat drop bottom bottoms embayment intersection mount
benches bench environment environments ecosystem ecosystems silva burn scrub shrub elevation prefecture particles
terrace settlement settlements bahia""".split())
NAME_SHORT = {'bog', 'fen'}   # short synonyms worth using
ENV_TERMS = ('env_broad_scale', 'env_local_scale', 'env_medium')
_NAMES = {}


def _ancestors(i, rows, by_label):
    seen, todo = set(), [i]
    while todo:
        for p in rows[todo.pop()]['parents'].split('; '):
            if p and p not in seen:
                seen.add(p)
                if p in by_label:
                    todo.append(by_label[p])
    return seen


def _plurals(ws):
    """The wording, and with its last word plural, so 'stream' also finds 'streams'."""
    *head, last = ws
    out = [tuple(ws)]
    if len(last) > 2 and not last.endswith('s'):
        out.append(tuple(head + [last[:-1] + 'ies' if last.endswith('y') and last[-2] not in 'aeiou' else last + 's']))
        if last.endswith(('sh', 'ch', 'x')):
            out.append(tuple(head + [last + 'es']))
    return out


def name_index():
    """{tuple of words: {(term, ENVO id)}}: the labels and usable synonyms of the classes that suit each env_ term
    (a biome also without the word 'biome', so 'tundra' finds the tundra biome)."""
    if not _NAMES:
        rows = envo()['rows']
        by_label = {r['label']: i for i, r in rows.items()}
        labels, synonyms = {}, {}
        for i, r in rows.items():
            if r['label'] in NAME_SKIP_LABELS or NAME_SKIP_ANCESTORS & _ancestors(i, rows, by_label):
                continue
            for term in ENV_TERMS:
                if fits(r['branch'], term) != 'fits':
                    continue
                if term == 'env_local_scale' and 'environmental material' in r['branch']:
                    continue   # a material (seawater, soil) is a medium
                names = [(r['label'], labels)] + [
                    (x, synonyms) for x in r['synonyms'].split(' | ') if ' ' in x.strip()
                    or ((len(x) >= 4 or x.lower() in NAME_SHORT) and x.lower() not in NAME_COMMON)]
                if term == 'env_broad_scale':
                    names += [(n[:-len(' biome')], d) for n, d in names if n.endswith(' biome')]
                for n, d in names:
                    ws = _words(n)
                    if ws and ' '.join(ws) not in NAME_SKIP_WORDS:
                        for p in _plurals(ws):
                            d.setdefault(p, set()).add((term, i))
        _NAMES.update(labels)
        for k, v in synonyms.items():
            if k not in _NAMES and len({i for _, i in v}) <= 2:
                _NAMES[k] = v
    return _NAMES


def named_classes(text, longest=6):
    """The ENVO classes a sentence names, longest wording first: [(term, id, (start, end), in a place name)].
    A wording is in a place name when a word of it is capitalised (not the sentence's first word) outside a
    quoted title: 'Kissoski Beach', 'Bay of Palma'."""
    idx = name_index()
    toks = list(re.finditer(r'[A-Za-z0-9]+', text))
    ws = [t.group(0).lower() for t in toks]
    out, k = [], 0
    while k < len(ws):
        for n in range(min(longest, len(ws) - k), 0, -1):
            hit = idx.get(tuple(ws[k:k + n]))
            if hit:
                span = (toks[k].start(), toks[k + n - 1].end())
                place = (any(t.group(0)[0].isupper() and t.start() > 0 for t in toks[k:k + n])
                         and not in_quotes(text, span[0]))
                out += [(term, i, span, place) for term, i in sorted(hit)]
                k += n
                break
        else:
            k += 1
    return out


def in_quotes(text, at):
    """Whether the last quote mark before position at opens a quotation (a quoted title, say)."""
    marks = list(re.finditer('[\'"‘’“”]', text[:at]))
    return bool(marks) and (marks[-1].start() == 0 or text[marks[-1].start() - 1] in ' (')
