"""Score find method details' options for env_broad_scale, env_local_scale and env_medium.

    python dev/faire_method_details/env_terms/env_terms.py
    python dev/faire_method_details/env_terms/env_terms.py heldout_keys.tsv /path/to/held-out/texts

First checks every value in tools/faire_mapper/method_details/environments.tsv (and in keys.tsv) against the
bundled ENVO release: the identifier exists, the label is ENVO's, and the class suits the term. Then runs the
rule on each study's methods text and compares the options with keys.tsv, which lists every class a scientist
could reasonably choose. FAIRe leaves the choice to the scientist, so what counts is whether the short list is
relevant: whether it holds at least one relevant class (covered), and how many of its options are relevant.
"""
import csv
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
sys.path.insert(0, str(REPO / 'tools' / 'faire_mapper'))
import faire_method_details as fmd  # noqa: E402
import faire_vocab as fv  # noqa: E402


def rows(path):
    lines = [ln for ln in Path(path).read_text(encoding='utf-8').splitlines() if ln.strip() and not ln.startswith('#')]
    return list(csv.DictReader(lines, delimiter='\t', quoting=csv.QUOTE_NONE))


def check_value(value, term):
    """Problems with 'label [ENVO:id]' for the term: unknown identifier, another label, or a class unsuited."""
    e = fv.envo()['rows']
    label, _, i = value.rpartition(' [')
    i = i.rstrip(']')
    if i not in e:
        return f'{i} is not a current ENVO class'
    if e[i]['label'] != label:
        return f"{i} is '{e[i]['label']}' in ENVO, not '{label}'"
    if fv.fits(e[i]['branch'], term) != 'fits' and term != 'env_broad_scale':
        return f"{value} is a {e[i]['branch']}, not usually for {term}"
    return ''


problems = [f"environments.tsv, {r['term']}: {p}" for r in fmd.load_environments() for p in [check_value(r['value'], r['term'])] if p]
args = sys.argv[1:]
KEYS = Path(args[0]) if args else HERE / 'keys.tsv'
TEXTS = Path(args[1]) if len(args) > 1 else None
keys = rows(KEYS if KEYS.is_absolute() or KEYS.exists() else HERE / KEYS)
# Rows for the same study and term are one key
problems += [f"{KEYS.name}, {k['study']} {k['term']}: {p}" for k in keys
             for v in (k['relevant'] + '|' + (k.get('not_relevant') or '')).split('|') if v
             for p in [check_value(v, k['term'])] if p]
print('\n'.join(problems) if problems else 'Every value is a current ENVO class with its ENVO label.')

vocab = fmd.load_vocabulary()
total = {'terms': 0, 'covered': 0, 'offered': 0, 'relevant': 0, 'unjudged': 0}
print(f"\n{'study':18s} {'term':16s} covered  relevant/offered  options")
for study in dict.fromkeys(k['study'] for k in keys):
    mine = {}
    for k in keys:
        if k['study'] == study:
            if k['term'] in mine:
                mine[k['term']]['relevant'] += '|' + k['relevant']
                mine[k['term']]['not_relevant'] = (mine[k['term']].get('not_relevant') or '') + '|' + (k.get('not_relevant') or '')
            else:
                mine[k['term']] = dict(k)
    mine = list(mine.values())
    name = mine[0]['text']
    text = ((TEXTS / f'{name}.txt') if TEXTS else REPO / name).read_text(encoding='utf-8')
    props, _, _ = fmd.find([(study, text)], vocab)
    opts = {t: list(dict.fromkeys(p.value for p in props if p.term == t)) for t in fmd.ENV_TERMS}
    for k in mine:
        offered = opts[k['term']]
        good = set(k['relevant'].split('|'))
        bad = set((k.get('not_relevant') or '').split('|'))
        rel = [v for v in offered if v in good]
        total['unjudged'] += sum(v not in good and v not in bad for v in offered)
        total['terms'] += 1
        total['covered'] += bool(rel)
        total['offered'] += len(offered)
        total['relevant'] += len(rel)
        print(f"{study:18s} {k['term']:16s} {'yes' if rel else 'NO ':7s}  {len(rel)}/{len(offered)}{'':14s}"
              + '; '.join(v + ('' if v in good else ' (not relevant)' if v in bad else ' (not judged)')
                          for v in offered))
print(f"\nCovered: {total['covered']} of {total['terms']} study-terms have at least one relevant option. "
      f"Relevant: {total['relevant']} of {total['offered']} options offered"
      + (f", {total['unjudged']} of them not judged in the keys (counted as not relevant)." if total['unjudged'] else '.'))
sys.exit(1 if problems else 0)
