"""Run the SEA-MES example through every step of the web page's engine, with this repository's tools.

The page runs engine.py in the browser (Pyodide); this runs the same calls in ordinary Python, so a
change to a tool that would break the page fails here first. It checks that each step works, that
FAIRe-fier passes the workbook, and that each export writes its files.

Usage: python web/test_engine.py
"""
import json
import os
import shutil
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
work = tempfile.mkdtemp(prefix='faire_web_test_')
os.environ['FAIRE_TOOLS'] = str(ROOT / 'tools')
os.environ['FAIRE_WORK'] = work
sys.path.insert(0, str(ROOT / 'web'))
import engine as E  # noqa: E402  (FAIRE_TOOLS and FAIRE_WORK must be set first)

DEMO = ROOT / 'shiny' / 'demo' / 'seames'
DECISIONS = {'Control_Neg': 'Accept', '*depth': 'Accept', 'samp_vol_we_dna_ext': 'Accept', 'sample_title': 'Reject',
             'replicate': 'Reject', 'bioproject_accession': 'Reject', 'Location': 'Leave out'}
VALUES = [('targetTaxonomicAssay', 'Fish (teleosts and elasmobranchs)'), ('recordedBy', 'missing: not provided'),
          ('project_contact', 'Bruce Deagle'), ('institution', 'CSIRO'),
          ('license', 'https://creativecommons.org/licenses/by/4.0/legalcode'), ('samp_vol_we_dna_ext_unit', 'mL')]
failed = []


def step(name, result, check=None):
    r = json.loads(result)
    problem = None if r['ok'] else 'did not work'
    if not problem and check:
        problem = check(r)
    print(f"{'ok  ' if not problem else 'FAIL'} {name} ({r.get('seconds', 0)} s)" + (f': {problem}' if problem else ''))
    if problem:
        failed.append(name)
        print('\n'.join('     ' + line for line in r.get('log', '').strip().splitlines()[-15:]))
    return r


E.reset()
# The values each term allows, and the ENVO search the correction boxes and the FAIRe terms panel use
step('Terms, with the values each allows', json.dumps({'ok': True, 'rows': json.loads(E.terms())}),
     lambda r: None if next(x for x in r['rows'] if x['term'] == 'samp_category')['options'][:2] == ['sample', 'negative control']
     and next(x for x in r['rows'] if x['term'] == 'env_medium')['options'] == [] else 'options wrong')
step('Missing-value terms and the ENVO release', E.vocab(),
     lambda r: None if 'missing: not collected' in r['missing'] and r['envo_release'].startswith('ENVO') else 'vocab wrong')
step('ENVO search', E.envo_search('env_broad_scale', 'estuary', 5),
     lambda r: None if r['rows'][0]['value'] == 'estuarine biome [ENVO:01000020]' else f"first hit {r['rows'][0]['value']}")
for f in ('SEA-MES_10L_samples.csv', '4_SEA-MES_16S_ASV_level_output_with_seq.csv', '5_SEA_MES_Fish16S_Tax_Feb_27_2025.csv',
          'methods.txt', 'SEA-MES_notes.md', 'filereport_read_run_PRJNA1263580.tsv'):
    shutil.copy(DEMO / f, E.IN / f)

step('Prepare files', E.identify(), lambda r: None if len(r['rows']) == 6 else f"{len(r['rows'])} files reported, not 6")
step('Preview a table', E.preview('SEA-MES_10L_samples.csv'),
     lambda r: None if r['kind'] == 'table' and 'sample_name' in ''.join(r['rows'][0]) else 'no heading row shown')
step('Preview a text', E.preview('methods.txt'), lambda r: None if r['kind'] == 'text' and r['text'] else 'no text shown')
m = step('Map sample information', E.map_table('SEA-MES_10L_samples.csv', 'metabarcoding', 'Water', 1),
         lambda r: None if r['review'] else 'no rows in the review sheet')
missing = sorted(set(DECISIONS) - {x['Input term'] for x in m['review']})
if missing:
    failed.append('review decisions')
    print(f'FAIL the review sheet has no rows for {missing}')
E.save_review(json.dumps([{'input': i, 'decision': d, 'replacement': ''} for i, d in DECISIONS.items()]))

# Mapping again with that review sheet as the earlier review: every decision is carried over
shutil.copy(Path(work) / 'review' / 'review_sheet_reviewed.xlsx', E.IN / 'earlier_review.xlsx')


def carried_over(r):
    undecided = [x for x in r['review'] if x["Mapper's call"].startswith('review') and not x["Reviewer's decision"]]
    if 'carried over' not in r['log'] or undecided:
        return 'decisions not carried over'
    loc = next((x for x in r['review'] if x['Input term'] == 'Location'), {})
    if loc.get("Reviewer's decision") != 'Leave out':
        return 'Location\'s Leave out not carried over (now ' + repr(loc.get("Reviewer's decision")) + ')'


step('Map sample information, with an earlier review',
     E.map_table('SEA-MES_10L_samples.csv', 'metabarcoding', 'Water', 1, 'earlier_review.xlsx'), carried_over)
step('Prepare files, with the earlier review', E.identify(),
     lambda r: None if any(x['file'] == 'earlier_review.xlsx' and x['kind'] == 'crosswalk' for x in r['rows'])
     else 'the earlier review sheet is not recognised as one')
(E.IN / 'earlier_review.xlsx').unlink()
pr = step('Find primers', E.primers('methods.txt,SEA-MES_notes.md'),
          lambda r: None if any(x.get('assay_name') == 'Fish16S' for x in r['rows']) else 'no Fish16S primer pair')
md = step('Find method details', E.method_details('methods.txt,SEA-MES_notes.md', 'Fish16S', 'metabarcoding'))

pair = next(x for x in pr['rows'] if x.get('assay_name') == 'Fish16S')
pv = [{'term': f, 'value': pair[f], 'assay': 'Fish16S'} for f in pr['fields'] if pair.get(f, '').strip()]
pv = [p for p in pv if p['term'] != 'ampliconSize'] + [{'term': 'ampliconSize', 'value': '180-230', 'assay': 'Fish16S'}]
pv += [{'term': x['term'], 'value': x['value'], 'assay': x.get('assay', '')} for x in md['rows'] if x['confidence'] == 'reliable']
pv += [{'term': t, 'value': v, 'assay': ''} for t, v in VALUES]
settings = {'table': 'SEA-MES_10L_samples.csv', 'header_row': 1, 'assay_type': 'metabarcoding', 'sample_types': 'Water',
            'project_id': 'SEA-MES_eDNA', 'assay_name': 'Fish16S', 'date_order': 'stop', 'project_values': pv,
            'otu': [{'file': '4_SEA-MES_16S_ASV_level_output_with_seq.csv', 'assay': 'Fish16S', 'run': 'AGRF_2024-12',
                     'stage': 'raw'},
                    {'file': '5_SEA_MES_Fish16S_Tax_Feb_27_2025.csv', 'assay': 'Fish16S', 'run': 'AGRF_2024-12',
                     'stage': 'final'}],
            'library': [{'file': 'filereport_read_run_PRJNA1263580.tsv', 'assay': 'Fish16S', 'filter': '16SFish'}]}
def left_out(r):
    from openpyxl import load_workbook
    wb = load_workbook(r['workbook'], read_only=True)
    heads = {str(v).strip() for row in wb['sampleMetadata'].iter_rows(max_row=6, values_only=True) for v in row if v}
    wb.close()
    if 'Location' in heads:
        return 'Location, left out in the review, is in sampleMetadata'
    if "left out of the workbook, as the reviewer decided: 'Location'" not in r['build_log']:
        return 'the log does not list Location as left out'
    if 'replicate' not in heads:
        return 'replicate, rejected in the review, is not kept as a user-defined field'


step('Add DNA results and build the workbook', E.build(json.dumps(settings)), left_out)
step('FAIRe-fier', E.check(), lambda r: None if all(r['summary'].get(s, {}).get('valid')
                                                    for s in ('projectMetadata', 'sampleMetadata'))
     else 'the workbook fails')
step('Sense check', E.sense_check(),
     lambda r: None if Path(r['page']).exists() and 'Sense check:' in Path(r['page']).read_text()
     and any(f['area'] == 'Controls' for f in r['flags']) else 'no page, or the controls with reads not flagged')


def corrected(r):
    if r['not_made'] or [m['cells'] for m in r['made']] != [1, 13]:
        return f"made {r['made']}, not made {r['not_made']}"


# A correction made on the page: a project value, and a value for every sample (a column all of one value)
step('Correct the workbook', E.apply_fixes(json.dumps([
    {'sheet': 'projectMetadata', 'record': 'ALL', 'term': 'project_contact', 'old': '', 'new': 'Bruce Deagle (CSIRO)'},
    {'sheet': 'sampleMetadata', 'record': 'ALL', 'term': 'geo_loc_name', 'old': 'Australia: Pacific Ocean', 'new': 'Australia: Tasman Sea'}])),
    corrected)
from openpyxl import load_workbook as _lw
_wb = _lw(E._workbook(), read_only=True)
_rows = [list(r) for r in _wb['experimentRunMetadata'].iter_rows(values_only=True)]
_wb.close()
_hr = next(i for i, r in enumerate(_rows[:6]) if 'lib_id' in [str(v).strip() for v in r if v is not None])
_libs = [r for r in _rows[_hr + 1:] if any(v not in (None, '') for v in r)]
EMPTY_RUN = next(str(h).strip() for k, h in enumerate(_rows[_hr]) if h and str(h).strip() != 'lib_id'
                 and all((r[k] if k < len(r) else None) in (None, '') for r in _libs))
step(f'Correct experimentRunMetadata ({EMPTY_RUN}, every library)', E.apply_fixes(json.dumps([
    {'sheet': 'experimentRunMetadata', 'record': 'ALL', 'term': EMPTY_RUN, 'old': '', 'new': 'test value'}])),
    lambda r: None if r['made'] and r['made'][0]['cells'] == len(_libs) and not r['not_made'] else f"made {r['made']}, not made {r['not_made']}")
step('Sample values, for one box for several samples', E.sample_values(json.dumps(['geo_loc_name', 'samp_category'])),
     lambda r: None if r['values']['samp_category'] and len(set(r['values']['geo_loc_name'].values())) == 1
     else f"got {r}")
step('FAIRe-fier, after the correction', E.check(),
     lambda r: None if r['summary'].get('valid') else 'the corrected workbook fails')


# A term empty in a few samples is reported for those samples, even when another term is empty in every
# sample (pandas 3 once made FAIRe-fier report both as empty everywhere). The page offers one box for the few.
def blank(sample_rows, every):
    from openpyxl import load_workbook
    p = E._workbook(); wb = load_workbook(p); ws = wb['sampleMetadata']
    rows = list(ws.iter_rows())
    hr = next(i for i, r in enumerate(rows[:6]) if 'samp_name' in [str(c.value).strip() for c in r if c.value is not None])
    head = [str(c.value).strip() if c.value is not None else '' for c in rows[hr]]
    data = [r for r in rows[hr + 1:] if r[head.index('samp_name')].value]
    saved = {(i, k): data[i][k].value for i in range(len(data)) for k in (head.index('samp_category'), head.index(every))}
    for r in data[:sample_rows]:
        r[head.index('samp_category')].value = None
    for r in data:
        r[head.index(every)].value = None
    wb.save(p)
    return p, saved, head, hr


_p, _saved, _head, _hr = blank(5, 'geo_loc_name')
step('FAIRe-fier, a term empty in some samples and one in every sample', E.check(), lambda r: None if (
    sorted(x['record'] for x in r['issues'] if x['term'] == 'samp_category') == sorted(
        list(json.loads(E.sample_values(json.dumps(['samp_category'])))['values']['samp_category'])[:5])
    and [x['record'] for x in r['issues'] if x['term'] == 'geo_loc_name'] == ['ALL'])
    else str([(x['record'], x['term']) for x in r['issues'] if x['term'] in ('samp_category', 'geo_loc_name')]))


def restore(p, saved, head, hr):
    from openpyxl import load_workbook
    wb = load_workbook(p); ws = wb['sampleMetadata']
    data = [r for r in list(ws.iter_rows())[hr + 1:] if r[head.index('samp_name')].value]
    for (i, k), v in saved.items():
        data[i][k].value = v
    wb.save(p)


restore(_p, _saved, _head, _hr)


def has(*names):
    """A check that the export wrote files ending with each of these names."""
    def check(r):
        absent = [n for n in names if not any(f['name'].endswith(n) for f in r['files'])]
        return f'missing {absent}' if absent else None
    return check


step('Export: NCBI BioSample', E.to_ncbi_biosample('seawater metagenome', '', 'not collected', 'replicate'),
     has('biosample.tsv'))
step('Export: NCBI SRA', E.to_ncbi_sra('seawater metagenome'), has('sra.tsv'))
step('Export: ENA samples', E.to_ena_samples('CSIRO', '408172'), has('samples.xml', 'submission.xml'))
step('Export: QIIME 2', E.to_qiime('lib_id', '/path/to/sequences'), has('metadata.tsv', 'manifest.tsv'))
step('Export: Darwin Core', E.to_darwin_core('gbif', 'AU', 'SEA-MES eDNA', '', '', 'Bruce', 'Deagle', 'CSIRO', '', True),
     has('dwca.zip', 'report.md'))
step('Assays of the workbook, for Darwin Core', E.workbook_assays(),
     lambda r: None if r['assays'] == ['Fish16S'] else f"assays: {r['assays']}")
step('Export: Darwin Core, one assay chosen', E.to_darwin_core('obis', 'AU', '', '', '', '', '', '', '', True, 'Fish16S'),
     has('dwca.zip'))

# A FAIRe workbook of your own, checked and converted in place of a built one; then a file that is not one
(E.IN / 'own.xlsx').write_bytes(Path(E._workbook()).read_bytes())
step('Use your own FAIRe workbook', E.use_workbook('own.xlsx'),
     lambda r: None if r['workbook'].endswith('own.xlsx') and Path(E._workbook()).name == 'own.xlsx' else 'not used')
step('FAIRe-fier, your own workbook', E.check(),
     lambda r: None if r['summary'].get('projectMetadata') else 'not checked')
step('Export: Darwin Core, your own workbook', E.to_darwin_core('obis'), has('dwca.zip'))
# Taxa removed from the final tables: one the sense check lists, chosen as on the page
r = step('Sense check: taxa to consider removing', E.sense_check(),
         lambda r: None if r['candidates'] and all(c['suggested'] in ('yes', 'no') for c in r['candidates'])
         else 'no candidates listed')
pick = [{k: c[k] for k in ('otu_sheet', 'seq_id', 'taxon', 'why')} for c in r['candidates'][:1]]


def taken_out(r):
    w = _lw(E._workbook())
    left = [str(x[0].value) for x in w[pick[0]['otu_sheet']].iter_rows(min_row=2)]
    if [x['seq_id'] for x in r['removed']] != [pick[0]['seq_id']] or pick[0]['seq_id'] in left:
        return f"removed {r['removed']}"
    if 'Taxa removed' not in w.sheetnames:
        return 'no sheet Taxa removed'


step('Remove taxa', E.remove_taxa(json.dumps(pick), ''), taken_out)
step('FAIRe-fier, after removing taxa', E.check(),
     lambda r: None if r['summary'].get('projectMetadata', {}).get('valid') else 'projectMetadata fails')
(E.IN / 'not_faire.xlsx').write_bytes((E.IN / 'own.xlsx').read_bytes())
wb = _lw(E.IN / 'not_faire.xlsx')
wb['projectMetadata'].title = 'Sheet1'
wb.save(E.IN / 'not_faire.xlsx')
r = json.loads(E.use_workbook('not_faire.xlsx'))
print('ok  ' if not r['ok'] and 'projectMetadata' in r['log'] else 'FAIL', ' A workbook with no projectMetadata is not taken')
if r['ok']:
    failed.append('not a FAIRe workbook')
step('Blank FAIRe template', json.dumps({'ok': Path(json.loads(E.blank_template())['path']).exists(), 'log': ''}))

# A sample sheet with one name used twice: the mapping says which, with the rows of the sheet
src = (E.IN / 'SEA-MES_10L_samples.csv').read_text(encoding='utf-8-sig').splitlines()
(E.IN / 'repeated_names.csv').write_text('\n'.join([src[0], src[1], 'M056' + src[2][src[2].index(','):]] + src[3:]) + '\n')
step('Map a sheet with a repeated sample name', E.map_table('repeated_names.csv', 'metabarcoding', 'Water', 1),
     lambda r: None if any(c['check'] == 'repeated sample names' and c['rows'] == 'M056 (rows 2 and 3)' for c in r['checks'])
     else f"no repeated name found: {[c['check'] for c in r['checks']]}")

# The day-night sample sheet names its controls (Filtration control 1 + 2 ...) but no column marks them: the
# mapping says so, and a Sample type column clears it
DAYNIGHT = ROOT / 'demo' / 'daynight' / 'Day_night_Tasmania_sample_data.xlsx'
shutil.copy(DAYNIGHT, E.IN / 'daynight_samples.xlsx')
step('Map a sheet with controls named but not marked', E.map_table('daynight_samples.xlsx', 'metabarcoding', 'Water', 1),
     lambda r: None if any(c['check'] == 'controls not marked' and c['rows'].startswith('Filtration control 1 + 2')
                           for c in r['checks']) else f"no unmarked controls found: {[c['check'] for c in r['checks']]}")
import pandas as _pd  # noqa: E402
_dn = _pd.read_excel(DAYNIGHT)
_dn.insert(1, 'Sample type', ['filtration control' if 'control' in str(v).lower() else 'sample' for v in _dn['Sample ID']])
_dn.to_excel(E.IN / 'daynight_marked.xlsx', index=False)
step('Map the same sheet with a Sample type column', E.map_table('daynight_marked.xlsx', 'metabarcoding', 'Water', 1),
     lambda r: None if not any(c['check'] == 'controls not marked' for c in r['checks'])
     and any(x['Input term'] == 'Sample type' and x['Proposed FAIRe term'] == 'samp_category' for x in r['review'])
     else 'the controls are still not marked')

# A targeted study: the khapra beetle qPCR results (766 reactions, four assays named in the assay_name column)
E.reset()
KHAPRA = Path(__file__).resolve().parent.parent / 'shiny' / 'demo' / 'khapra'
for f in ('khapra_samples_prepared.csv', 'khapra_qpcr_prepared.csv', 'Trujillo_Gonzalez_et_al_2022_README.txt'):
    shutil.copy(KHAPRA / f, E.IN / f)
step('Prepare files, a qPCR study', E.identify(),
     lambda r: None if any(x['file'] == 'khapra_qpcr_prepared.csv' and x['kind'] == 'qPCR results' for x in r['rows'])
     else 'the qPCR results are not recognised')
KHAPRA_ASSAYS = ['FuruiFranklin', 'FuruiViiA7', 'OlsonFranklin', 'OlsonViiA7']
step('The assays in the qPCR results', E.amp_assays('khapra_qpcr_prepared.csv'),
     lambda r: None if r['column'] == 'assay_name' and r['assays'] == KHAPRA_ASSAYS and r['reactions'] == 766
     else f"column {r['column']}, assays {r['assays']}")
step('Map a qPCR study', E.map_table('khapra_samples_prepared.csv', 'targeted', 'Air', 1))


def amp_rows(r):
    from openpyxl import load_workbook
    wb = load_workbook(r['workbook'], read_only=True)
    if 'ampData' not in wb.sheetnames:
        return 'no ampData sheet'
    n = sum(1 for row in wb['ampData'].iter_rows(values_only=True) if row and row[0] not in (None, ''))
    return None if n >= 766 else f'ampData has {n} rows, not 766 reactions'


step('Build a qPCR workbook', E.build(json.dumps({
    'table': 'khapra_samples_prepared.csv', 'header_row': 1, 'assay_type': 'targeted', 'sample_types': 'Air',
    'project_id': 'khapra_eDNA', 'assay_name': ', '.join(KHAPRA_ASSAYS), 'date_order': 'dmy',
    'project_values': [{'term': 'target_gene', 'value': '16S rRNA', 'assay': a} for a in KHAPRA_ASSAYS],
    'otu': [], 'library': [], 'amp': [{'file': 'khapra_qpcr_prepared.csv', 'assay_column': 'assay_name'}]})), amp_rows)

shutil.rmtree(work, ignore_errors=True)
if failed:
    sys.exit(f'{len(failed)} step(s) failed: ' + ', '.join(failed))
print('Every step of the web page works with these tools.')
