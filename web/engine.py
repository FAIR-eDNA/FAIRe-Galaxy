"""The FAIRe tools in the browser: one function per step, each running a tool's script with the same
arguments as its Galaxy wrapper and the FAIRe tools app (shiny/R/tools.R).

The page (index.html) runs this module in Pyodide. Files live in Pyodide's in-memory file system:
the tools under TOOLS, the person's files under IN and each step's outputs in its own folder under WORK.
Every function returns JSON text for the page.
"""
import contextlib
import csv
import importlib
import io
import json
import os
import sys
import time
from pathlib import Path

TOOLS = Path(os.environ.get('FAIRE_TOOLS', '/tools'))
WORK = Path(os.environ.get('FAIRE_WORK', '/work'))
IN = WORK / 'in'
MAPPER = TOOLS / 'faire_mapper'
CHECKLIST = MAPPER / 'checklist' / 'FAIRe_checklist_v1.0.2.xlsx'
TEMPLATE = MAPPER / 'checklist' / 'FAIRe_checklist_v1.0.2_FULLtemplate.xlsx'
for p in (MAPPER, TOOLS / 'fairefier'):
    if str(p) not in sys.path:
        sys.path.insert(0, str(p))

PRIMER_FIELDS = ['targetTaxonomicAssay', 'targetTaxonomicScope', 'target_gene', 'target_subfragment',
                 'pcr_primer_name_forward', 'pcr_primer_forward', 'pcr_primer_reference_forward',
                 'pcr_primer_name_reverse', 'pcr_primer_reverse', 'pcr_primer_reference_reverse',
                 'ampliconSize', 'annealingTemp', 'pcr_cycles']


def _run(module, argv, folder):
    """Run module.main(argv) in folder; return (ok, log, seconds)."""
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    out = io.StringIO()
    here = os.getcwd()
    t0 = time.time()
    ok = True
    try:
        os.chdir(folder)
        m = importlib.import_module(module)
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            try:
                code = m.main([str(a) for a in argv])
                ok = code in (None, 0)
            except SystemExit as e:
                ok = e.code in (None, 0)
            except Exception as e:   # shown to the person, as Galaxy shows a failed job's message
                print(f'ERROR: {type(e).__name__}: {e}')
                ok = False
    finally:
        os.chdir(here)
    return ok, out.getvalue(), round(time.time() - t0, 1)


def _tsv(path):
    path = Path(path)
    if not path.exists():
        return []
    with open(path, encoding='utf-8-sig', newline='') as f:
        rows = [r for r in csv.reader(f, delimiter='\t') if r and not r[0].startswith('#')]
    if not rows:
        return []
    head = rows[0]
    return [dict(zip(head, r + [''] * (len(head) - len(r)))) for r in rows[1:]]


def _ext(name):
    e = name.rsplit('.', 1)[-1].lower() if '.' in name else ''
    return {'xlsx': 'xlsx', 'xlsm': 'xlsx', 'xls': 'xlsx', 'csv': 'csv', 'tsv': 'tabular', 'tab': 'tabular',
            'json': 'json', 'yaml': 'yaml', 'yml': 'yaml'}.get(e, 'txt')


def _done(ok, log, secs, **more):
    return json.dumps({'ok': ok, 'log': log, 'seconds': secs, **more})


def reset():
    """A new session: forget the person's files and every step's outputs."""
    import shutil
    if WORK.exists():
        shutil.rmtree(WORK)
    IN.mkdir(parents=True)
    return json.dumps({'ok': True})


def files():
    return json.dumps(sorted(p.name for p in IN.iterdir()) if IN.exists() else [])


# ---------------------------------------------------------------- 1. Prepare files

def identify():
    argv = ['--checklist', CHECKLIST]
    for p in sorted(IN.iterdir()):
        argv += ['--file', p, '--name', p.name, '--format', _ext(p.name)]
    argv += ['-o', 'identify_report.tsv']
    d = WORK / 'identify'
    ok, log, secs = _run('faire_mapper_identify', argv, d)
    return _done(ok, log, secs, rows=_tsv(d / 'identify_report.tsv'))


# ---------------------------------------------------------------- 2. Map sample information

def map_table(table, assay_type='metabarcoding', sample_types='', header_row=1, earlier=''):
    """earlier: a review sheet (or crosswalk) from an earlier round, made here, in Galaxy or in the app,
    whose decisions are carried over"""
    d = WORK / 'map'
    argv = ['map', IN / table, '--header_row', int(header_row or 1), '--checklist', CHECKLIST]
    if earlier:
        argv += ['--earlier_review', IN / earlier, '--earlier_review_name', earlier]
    if assay_type != 'any':
        argv += ['--assay_type', assay_type]
    if sample_types:
        argv += ['--sample_types', sample_types]
    argv += ['--shortlist', 5, '--shortlist_close', 10, '--table_name', table, '--outdir', 'out']
    ok, log, secs = _run('faire_mapper', argv, d)
    return _done(ok, log, secs, review=_read_review(d / 'out' / 'review_sheet.xlsx'),
                 missing=_tsv(d / 'out' / 'missing_mandatory.tsv'))


def _read_review(path):
    """The rows of the review sheet: what the person sees in Excel, for the page to show."""
    if not Path(path).exists():
        return []
    from openpyxl import load_workbook
    ws = load_workbook(path, read_only=True)['Review']
    rows = list(ws.iter_rows(values_only=True))
    hr = next(i for i, r in enumerate(rows[:10]) if any(str(c or '').strip() == 'Input term' for c in r))
    head = [str(c or '').strip() for c in rows[hr]]
    out = []
    for r in rows[hr + 1:]:
        rec = {h: ('' if v is None else str(v)) for h, v in zip(head, r) if h}
        if rec.get('Input term'):
            out.append(rec)
    return out


def terms():
    """Every FAIRe term, for the drop-downs: term, sheet (data_type), section, requirement level, description."""
    import pandas as pd
    t = pd.read_excel(CHECKLIST, sheet_name='checklist', dtype=str).fillna('')
    return json.dumps([{'term': r['term_name'], 'sheet': r['data_type'], 'section': r['section'],
                        'level': r['requirement_level_code'], 'description': r['description']}
                       for _, r in t.iterrows() if r['term_name']])


def save_review(decisions_json):
    """Write the decisions into a copy of the review sheet, as a person would in Excel."""
    decisions = json.loads(decisions_json)
    d = WORK / 'review'
    d.mkdir(parents=True, exist_ok=True)
    tsv = d / 'decisions.tsv'
    with open(tsv, 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f, delimiter='\t', quoting=csv.QUOTE_NONE, escapechar='\\')
        w.writerow(['input', 'decision', 'replacement'])
        for r in decisions:
            w.writerow([r['input'], r.get('decision', ''), r.get('replacement', '')])
    from openpyxl import load_workbook
    wb = load_workbook(WORK / 'map' / 'out' / 'review_sheet.xlsx')
    ws = wb['Review']
    hr = next(i for i, row in enumerate(ws.iter_rows(min_row=1, max_row=10, values_only=True), 1)
              if any(str(c or '').strip() == 'Input term' for c in row))
    head = [str(c.value or '').strip() for c in ws[hr]]
    ci, cd, cr = (head.index(h) + 1 for h in ('Input term', "Reviewer's decision", 'Replacement FAIRe term'))
    given = {r['input']: r for r in decisions}
    n = 0
    for row in range(hr + 1, ws.max_row + 1):
        r = given.get(str(ws.cell(row, ci).value or '').strip())
        if r is None:
            continue
        ws.cell(row, cd).value = r.get('decision') or None
        ws.cell(row, cr).value = r.get('replacement') or None
        n += 1
    wb.save(d / 'review_sheet_reviewed.xlsx')
    return json.dumps({'ok': True, 'written': n})


# ---------------------------------------------------------------- 3. Methods: primers and method details

def primers(texts):
    d = WORK / 'primers'
    argv = ['text'] + [IN / t for t in texts.split(',') if t] + ['--output', 'primer_candidates.tsv']
    ok, log, secs = _run('faire_primers', argv, d)
    return _done(ok, log, secs, rows=_tsv(d / 'primer_candidates.tsv'), fields=PRIMER_FIELDS)


def method_details(texts, assay_names='', assay_type='metabarcoding'):
    d = WORK / 'method_details'
    names = [t for t in texts.split(',') if t]
    argv = [IN / t for t in names]
    for t in names:
        argv += ['--label', t]
    argv += ['--checklist', CHECKLIST, '--assay_type', assay_type]
    if assay_names:
        argv += ['--assay_names', assay_names]
    argv += ['--output', 'method_details.tsv', '--review_sheet', 'method_details_review_sheet.xlsx']
    ok, log, secs = _run('faire_method_details', argv, d)
    return _done(ok, log, secs, rows=_tsv(d / 'method_details.tsv'))


# ---------------------------------------------------------------- 4. Add DNA results and build the workbook

def build(settings_json):
    """settings: table, header_row, assay_type, sample_types, project_id, date_order, project_values
    [{term, value, assay}], otu [{file, assay, run, stage, taxa, sequences, layout}], library [{file, assay,
    filter, run}]."""
    s = json.loads(settings_json)
    d = WORK / 'build'
    d.mkdir(parents=True, exist_ok=True)
    pv = d / 'project_values.tsv'
    with open(pv, 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f, delimiter='\t', quoting=csv.QUOTE_MINIMAL)
        w.writerow(['term', 'value', 'assay'])
        for r in s.get('project_values', []):
            if str(r.get('value', '')).strip():
                w.writerow([r['term'], r['value'], r.get('assay', '')])
    crosswalk = WORK / 'review' / 'review_sheet_reviewed.xlsx'
    if not crosswalk.exists():
        crosswalk = WORK / 'map' / 'out' / 'review_sheet.xlsx'
    argv = [IN / s['table'], '--header_row', int(s.get('header_row') or 1), '--crosswalk', crosswalk,
            '--checklist', CHECKLIST, '--template', TEMPLATE, '--assay_type', s['assay_type']]
    if s.get('sample_types'):
        argv += ['--sample_types', s['sample_types']]
    if s.get('assay_name'):
        argv += ['--assay_name', s['assay_name']]
    argv += ['--project_id', s['project_id'], '--date_order', s.get('date_order') or 'stop',
             '--project_values', pv, '--req_lev', 'M,HR,R,O']
    if s.get('utc_offset'):
        argv += [f"--utc_offset={s['utc_offset']}"]
    for o in s.get('otu', []):
        argv += ['--otu', IN / o['file'], '--otu_name', o['file'], '--otu_sheet', '', '--otu_assay', o.get('assay', ''),
                 '--otu_run', o.get('run', ''), '--otu_assay_column', '', '--otu_curated_column', '',
                 '--otu_lineage', '', '--otu_stage', o.get('stage') or 'final',
                 '--otu_layout', o.get('layout') or 'detect',
                 '--otu_sequences', IN / o['sequences'] if o.get('sequences') else '',
                 '--otu_sequences_name', o.get('sequences', ''),
                 '--taxa', IN / o['taxa'] if o.get('taxa') else '', '--taxa_sheet', '']
    for lib in s.get('library', []):
        argv += ['--library', IN / lib['file'], '--library_name', lib['file'], '--library_sheet', '',
                 '--library_assay', lib.get('assay', ''), '--library_filter', lib.get('filter', ''),
                 '--library_run', lib.get('run', '')]
    argv += ['--table_name', s['table'], '--crosswalk_name', crosswalk.name,
             '--output', 'faire.xlsx', '--log', 'build_log.txt']
    ok, log, secs = _run('faire_mapper_apply', argv, d)
    wb = d / 'faire.xlsx'
    named = d / f"{s['project_id']}.xlsx"   # as the FAIRe guidelines name a workbook
    if wb.exists():
        named.write_bytes(wb.read_bytes())
    log_text = (d / 'build_log.txt').read_text(encoding='utf-8') if (d / 'build_log.txt').exists() else ''
    return _done(ok and named.exists(), log, secs, workbook=str(named) if named.exists() else '', build_log=log_text)


# ---------------------------------------------------------------- 5. Check with FAIRe-fier

def check():
    d = WORK / 'check'
    wb = next((WORK / 'build').glob('*.xlsx'), None)
    wb = next((p for p in (WORK / 'build').glob('*.xlsx') if p.name != 'faire.xlsx'), wb)
    (d / 'out').mkdir(parents=True, exist_ok=True)
    (d / 'input.xlsx').write_bytes(wb.read_bytes())
    ok, log, secs = _run('fairefier_cli', ['input.xlsx', '--outdir', 'out', '--checklist_dir',
                                           TOOLS / 'fairefier' / 'checklist', '--checklist_version', 'auto'], d)
    summary = d / 'out' / 'fairefier_summary.json'
    return _done(ok, log, secs, summary=json.loads(summary.read_text()) if summary.exists() else {},
                 issues=_tsv(d / 'out' / 'fairefier_issues.tsv'),
                 highlighted=str(d / 'out' / 'fairefier_highlighted.xlsx'))


# ---------------------------------------------------------------- 6. Export (the converters written in Python)

def _script(script, argv, folder):
    """Run a tool's script as `python script argv` would, in folder; return (ok, log, seconds).
    A script that starts another Python script (FAIRe2QIIME's wrapper does) has it run in this Python too.
    Modules the script loads are forgotten afterwards: several tools carry their own normalise_faire.py."""
    import subprocess
    import pandas as pd
    script, folder = Path(script), Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    out = io.StringIO()
    here, argv0, path0, mods0 = os.getcwd(), sys.argv, list(sys.path), set(sys.modules)
    read_excel0, run0 = pd.read_excel, subprocess.run
    t0 = time.time()
    ok = True

    def inproc_run(cmd, *a, **kw):
        if cmd and str(cmd[0]) == sys.executable and len(cmd) > 1:
            sub = io.StringIO()
            with contextlib.redirect_stdout(sub), contextlib.redirect_stderr(sub):
                code = 0 if _script_inner(cmd[1], [str(c) for c in cmd[2:]]) else 1
            text = sub.getvalue()
            as_text = kw.get('text') or kw.get('universal_newlines')
            return subprocess.CompletedProcess(cmd, code, text if as_text else text.encode(), '' if as_text else b'')
        return run0(cmd, *a, **kw)

    try:
        os.chdir(folder)
        subprocess.run = inproc_run
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
            ok = _script_inner(script, [str(a) for a in argv])
    finally:
        os.chdir(here)
        sys.argv, sys.path[:] = argv0, path0
        pd.read_excel, subprocess.run = read_excel0, run0
        for m in set(sys.modules) - mods0:
            del sys.modules[m]
    return ok, out.getvalue(), round(time.time() - t0, 1)


def _script_inner(script, argv):
    import runpy
    script = Path(script).resolve()
    argv0, path0 = sys.argv, list(sys.path)
    sys.argv = [str(script)] + argv
    sys.path.insert(0, str(script.parent))
    try:
        runpy.run_path(str(script), run_name='__main__')
        return True
    except SystemExit as e:
        if isinstance(e.code, str):
            print(e.code)
        return e.code in (None, 0)
    except Exception as e:
        print(f'ERROR: {type(e).__name__}: {e}')
        return False
    finally:
        sys.argv, sys.path[:] = argv0, path0


def _workbook():
    return next(p for p in (WORK / 'build').glob('*.xlsx') if p.name != 'faire.xlsx')


def _export(name, folder, ok, log, secs, main=None, keep=()):
    """Zip a converter's outputs, the files Galaxy gives as its outputs (the viewer saves .zip but not .tsv
    or .xml), and preview its main file."""
    import zipfile
    folder = Path(folder)
    files = sorted({p for pat in keep for p in folder.glob(pat) if p.is_file()})
    z = WORK / 'exports' / f'{_workbook().stem}_{name}.zip'
    z.parent.mkdir(parents=True, exist_ok=True)
    if z.exists():
        z.unlink()
    if ok and files:
        with zipfile.ZipFile(z, 'w', zipfile.ZIP_DEFLATED) as zf:
            for p in files:
                zf.write(p, p.relative_to(folder))
    preview = ''
    if main and (folder / main).exists():
        preview = '\n'.join((folder / main).read_text(encoding='utf-8', errors='replace').splitlines()[:12])
    return _done(ok and z.exists(), log, secs, zip=str(z) if z.exists() else '',
                 files=[{'name': str(p.relative_to(folder)), 'size': p.stat().st_size} for p in files],
                 preview=preview)


def to_ncbi_biosample(organism='marine metagenome', bioproject='', mandatory_fill='stop', duplicates_column=''):
    d = WORK / 'export' / 'ncbi_biosample'
    argv = ['biosample', '--input_file', _workbook()]
    argv += ['--bioproject', bioproject] if bioproject else []
    argv += ['--organism', organism, '--mandatory_fill', mandatory_fill, '--associated', 'all']
    argv += ['--duplicates_column', duplicates_column] if duplicates_column else []
    argv += ['--sample_title', 'default', '--extra_columns', 'all', '--output', 'biosample.tsv',
             '--config_out', 'config.yaml']
    return _export('NCBI_BioSample', d, *_script(TOOLS / 'faire2ncbi' / 'faire2ncbi_galaxy.py', argv, d),
                   main='biosample.tsv', keep=('biosample.tsv', 'config.yaml'))


def to_ncbi_sra(organism='marine metagenome'):
    d = WORK / 'export' / 'ncbi_sra'
    argv = ['sra', '--input_file', _workbook(), '--runs_by', 'all', '--associated', 'all',
            '--organism', organism, '--output', 'sra.tsv', '--config_out', 'config.yaml']
    return _export('NCBI_SRA', d, *_script(TOOLS / 'faire2ncbi' / 'faire2ncbi_galaxy.py', argv, d), main='sra.tsv',
                   keep=('sra.tsv', 'config.yaml'))


def to_ena_samples(center_name, taxon_id='408172'):
    d = WORK / 'export' / 'ena_samples'
    argv = ['sample', '--input_file', _workbook(), '--center_name', center_name, '--taxon_id', taxon_id,
            '--output_file', 'samples.xml', '--submission_file', 'submission.xml']
    return _export('ENA_samples', d, *_script(TOOLS / 'faire2ena' / 'faire2ena_galaxy.py', argv, d), main='samples.xml',
                   keep=('samples.xml', 'submission.xml'))


def to_qiime(sample_name_column='lib_id', sequences_folder='/path/to/sequences'):
    d = WORK / 'export' / 'qiime'
    d.mkdir(parents=True, exist_ok=True)
    (d / 'input.xlsx').write_bytes(_workbook().read_bytes())
    q = TOOLS / 'faire2qiime'
    ok, log, secs = _script(q / 'normalise_faire.py', ['input.xlsx', 'normalised.xlsx', '--check_column',
                                                       sample_name_column, '--check_filled', 'filename'], d)
    if ok:
        (d / 'out').mkdir(exist_ok=True)
        argv = [q / 'faire2qiime.py', 'normalised.xlsx', 'out', '--', '--sample_name_column', sample_name_column,
                '--absolute_path_sequences', sequences_folder]
        ok2, log2, secs2 = _script(q / 'faire2qiime_by_assay.py', argv, d)
        ok, log, secs = ok2, log + log2, secs + secs2
    main = next((str(p.relative_to(d)) for p in sorted((d / 'out').glob('*metadata*'))), None)
    return _export('QIIME2', d, ok, log, round(secs, 1), main=main, keep=('out/*',))


def to_darwin_core(target='gbif', country_code='', title='', abstract='', licence='', given_name='', surname='',
                   organisation='', email='', absences=True):
    d = WORK / 'export' / 'dwc'
    wb = _workbook()
    argv = [wb, '--workbook_name', wb.name, '--absences' if absences else '--no-absences',
            '--country_code', country_code, '--target', target, '--title', title, '--abstract', abstract,
            '--keywords', ''] + (['--licence', licence] if licence else []) + \
        ['--given_name', given_name, '--surname', surname, '--organisation', organisation, '--email', email,
         '--orcid', '', '--archive', 'dwca.zip', '--occurrence', 'occurrence.txt', '--dna', 'dna_derived_data.txt',
         '--eml', 'eml.xml', '--report', 'report.md']
    return _export('DarwinCore', d, *_script(TOOLS / 'faire2dwc' / 'faire2dwc.py', argv, d), main='report.md',
                   keep=('dwca.zip', 'report.md'))
