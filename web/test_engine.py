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
             'replicate': 'Reject', 'bioproject_accession': 'Reject', 'Location': 'Reject'}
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
    return None if 'carried over' in r['log'] and not undecided else 'decisions not carried over'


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
step('Add DNA results and build the workbook', E.build(json.dumps(settings)))
step('FAIRe-fier', E.check(), lambda r: None if all(r['summary'].get(s, {}).get('valid')
                                                    for s in ('projectMetadata', 'sampleMetadata'))
     else 'the workbook fails')


def corrected(r):
    if r['not_made'] or [m['cells'] for m in r['made']] != [1, 13]:
        return f"made {r['made']}, not made {r['not_made']}"


# A correction made on the page: a project value, and a value for every sample (a column all of one value)
step('Correct the workbook', E.apply_fixes(json.dumps([
    {'sheet': 'projectMetadata', 'record': 'ALL', 'term': 'project_contact', 'old': '', 'new': 'Bruce Deagle (CSIRO)'},
    {'sheet': 'sampleMetadata', 'record': 'ALL', 'term': 'geo_loc_name', 'old': 'Australia: Pacific Ocean', 'new': 'Australia: Tasman Sea'}])),
    corrected)
step('FAIRe-fier, after the correction', E.check(),
     lambda r: None if r['summary'].get('valid') else 'the corrected workbook fails')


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

# A sample sheet with one name used twice: the mapping says which, with the rows of the sheet
src = (E.IN / 'SEA-MES_10L_samples.csv').read_text(encoding='utf-8-sig').splitlines()
(E.IN / 'repeated_names.csv').write_text('\n'.join([src[0], src[1], 'M056' + src[2][src[2].index(','):]] + src[3:]) + '\n')
step('Map a sheet with a repeated sample name', E.map_table('repeated_names.csv', 'metabarcoding', 'Water', 1),
     lambda r: None if any(c['check'] == 'repeated sample names' and c['rows'] == 'M056 (rows 2 and 3)' for c in r['checks'])
     else f"no repeated name found: {[c['check'] for c in r['checks']]}")

shutil.rmtree(work, ignore_errors=True)
if failed:
    sys.exit(f'{len(failed)} step(s) failed: ' + ', '.join(failed))
print('Every step of the web page works with these tools.')
