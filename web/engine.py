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

def preview(name, rows=12):
    """The first rows of a table, or the first lines of a text, for the person to check a file: a table as
    its rows are written (header=None), so they can see which row holds the headings."""
    p = IN / name
    kind = _ext(name)
    clip = (lambda v: '' if v is None else (str(v)[:80] + '…' if len(str(v)) > 80 else str(v)))
    try:
        if kind == 'xlsx':
            from openpyxl import load_workbook
            wb = load_workbook(p, read_only=True, data_only=True)
            ws = wb.worksheets[0]
            out = [[clip(v) for v in r[:40]] for _, r in zip(range(rows), ws.iter_rows(values_only=True))]
            more = f' (the workbook has {len(wb.sheetnames)} sheets)' if len(wb.sheetnames) > 1 else ''
            return json.dumps({'ok': True, 'kind': 'table', 'rows': out, 'sheets': wb.sheetnames,
                               'note': f'The first {len(out)} rows of the sheet {ws.title}{more}'})
        if kind in ('csv', 'tabular'):
            import pandas as pd
            sep = ',' if kind == 'csv' else '\t'
            df = pd.read_csv(p, sep=sep, header=None, nrows=rows, dtype=str, encoding='utf-8-sig',
                             keep_default_na=False, on_bad_lines='skip', engine='python')
            with open(p, 'rb') as f:
                total = sum(1 for _ in f)
            out = [[clip(v) for v in r[:40]] for r in df.values.tolist()]
            return json.dumps({'ok': True, 'kind': 'table', 'rows': out,
                               'note': f'The first {len(out)} of {total} lines'})
        if name.lower().endswith('.docx'):
            import re
            import zipfile
            xml = zipfile.ZipFile(p).read('word/document.xml').decode('utf-8', errors='replace')
            paras = [''.join(re.findall(r'<w:t[^>]*>([^<]*)</w:t>', x)) for x in re.findall(r'<w:p[ >].*?</w:p>', xml, re.S)]
            text = '\n'.join(x for x in paras if x.strip())
        else:
            import faire_mapper_text as ft
            text = ft.read_text(p)
        lines = text.splitlines()
        return json.dumps({'ok': True, 'kind': 'text', 'text': '\n'.join(x[:200] for x in lines[:60]),
                           'note': f'The first {min(60, len(lines))} of {len(lines)} lines'})
    except Exception as e:
        return json.dumps({'ok': False, 'message': f'This file could not be shown ({type(e).__name__}: {e}).'})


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
                 missing=_tsv(d / 'out' / 'missing_mandatory.tsv'), checks=_tsv(d / 'out' / 'review_list.tsv'))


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
    """Every FAIRe term, for the drop-downs and the FAIRe terms panel: term, sheet (data_type), section,
    requirement level and its condition, description, type, format, unit, the checklist's vocabulary (a list
    or an ontology's address), the values to offer (options), an example, the source and its URI."""
    import faire_vocab as fv
    import pandas as pd
    t = pd.read_excel(CHECKLIST, sheet_name='checklist', dtype=str).fillna('')
    return json.dumps([{'term': r['term_name'], 'sheet': r['data_type'], 'section': r['section'],
                        'level': r['requirement_level_code'], 'condition': r['requirement_level_condition'],
                        'description': r['description'], 'type': r['term_type'], 'format': r['fixed_format'],
                        'unit': r['unit'], 'vocab': r['controlled_vocabulary_options'],
                        'options': fv.options(r['controlled_vocabulary_options']), 'example': r['example'],
                        'source': r['source'], 'uri': r['URI']}
                       for _, r in t.iterrows() if r['term_name']])


def vocab():
    """FAIRe's missing-value terms, the ENVO release bundled and where each env_ term's classes are in ENVO."""
    import faire_vocab as fv
    return json.dumps({'ok': True, 'missing': fv.MISSING, 'envo_release': fv.envo()['release'],
                       'envo_roots': fv.ENVO_ROOTS})


def envo_search(term, query, limit=8):
    """ENVO classes for a wording, those that suit the term first (faire_vocab.search)."""
    import faire_vocab as fv
    rows, n = fv.search(query, term, int(limit))
    keep = ('id', 'label', 'value', 'fits', 'definition', 'synonyms', 'parents')
    return json.dumps({'ok': True, 'found': n, 'rows': [{k: r[k] for k in keep} for r in rows]})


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
    rows = _tsv(d / 'method_details.tsv')
    _envo_definitions(rows)
    return _done(ok, log, secs, rows=rows)


def _envo_definitions(rows):
    """Each ENVO class offered for an env_ term gets its definition from the bundled ENVO, to show beside the
    list it is chosen from."""
    import faire_vocab as fv
    envo = fv.envo()['rows']
    for r in rows:
        m = fv.ENVO_VALUE.match(str(r.get('value', '')).strip()) if str(r.get('term', '')).startswith('env_') else None
        x = envo.get(f'ENVO:{m.group(2)}') if m else None
        if x is not None:
            r['definition'] = x.get('definition', '')


# ---------------------------------------------------------------- 4. Add DNA results and build the workbook

def build(settings_json):
    """settings: table, header_row, assay_type, sample_types, project_id, date_order, project_values
    [{term, value, assay, applies_to}], otu [{file, assay, run, stage, taxa, sequences, layout}], library [{file, assay,
    filter, run}], amp [{file, assay_column}] (qPCR or ddPCR results, for targeted assays)."""
    s = json.loads(settings_json)
    d = WORK / 'build'
    d.mkdir(parents=True, exist_ok=True)
    pv = d / 'project_values.tsv'
    with open(pv, 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f, delimiter='\t', quoting=csv.QUOTE_MINIMAL)
        w.writerow(['term', 'value', 'assay', 'applies_to'])
        for r in s.get('project_values', []):
            if str(r.get('value', '')).strip():
                w.writerow([r['term'], r['value'], r.get('assay', ''), r.get('applies_to', '')])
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
    for q in s.get('amp', []):
        argv += ['--amp', IN / q['file'], '--amp_name', q['file'], '--amp_sheet', '',
                 '--amp_assay_column', q.get('assay_column', '')]
    argv += ['--table_name', s['table'], '--crosswalk_name', crosswalk.name,
             '--output', 'faire.xlsx', '--log', 'build_log.txt']
    for old in d.glob('*.xlsx'):   # an earlier build, or a workbook of the person's own, is not this one
        old.unlink()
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
    if summary.exists():
        try:
            import faire_workbook_cells as fwc
            fwc.readme_checked(wb, json.loads(summary.read_text()), by='the FAIRe workbook builder',
                               fix='in step 5 of the FAIRe workbook builder, which checks the workbook again')
        except Exception as e:   # the README's lines are a convenience; the check stands without them
            log += f'\nWARNING: the README sheet was not updated with the check ({type(e).__name__}: {e})'
    return _done(ok, log, secs, summary=json.loads(summary.read_text()) if summary.exists() else {},
                 issues=_tsv(d / 'out' / 'fairefier_issues.tsv'),
                 highlighted=str(d / 'out' / 'fairefier_highlighted.xlsx'))


def other_terms():
    """The MIxS and Darwin Core terms that FAIRe does not have, which the FAIRe mapper also accepts as a
    column's term (mixs_dwc_terms.tsv)."""
    return json.dumps(sorted({r['term'] for r in _tsv(MAPPER / 'mixs_dwc_terms.tsv') if r.get('term')}))


def _typed(v):
    """A value typed on the page, as a number when it is one (12, -32.0061), otherwise as text."""
    import re
    s = str(v).strip()
    if re.fullmatch(r'-?\d+', s) and not (len(s) > 1 and s.lstrip('-').startswith('0')):
        return int(s)
    if re.fullmatch(r'-?\d+\.\d+', s):
        return float(s)
    return s


def apply_fixes(fixes_json):
    """Correct the workbook as the person asks on the page, then FAIRe-fier can check it again. Each fix is
    {sheet, record, term, old, new}: record is a sample name (sampleMetadata) or a column of projectMetadata
    (project_level or an assay's), or ALL, when every cell of the term that holds old (empty for none) gets
    new. Returns the fixes made and those that could not be."""
    from openpyxl import load_workbook
    path = _workbook()
    wb = load_workbook(path, read_only=True)
    made, not_made, edits = [], [], {}
    for f in json.loads(fixes_json):
        sheet, record, term = f.get('sheet', ''), str(f.get('record', '')).strip(), str(f.get('term', '')).strip()
        old, new = str(f.get('old') or '').strip(), _typed(f.get('new', ''))
        if sheet not in wb.sheetnames:
            not_made.append({**f, 'why': f'there is no {sheet} sheet'})
            continue
        rows = [list(r) for r in wb[sheet].iter_rows(values_only=True)]
        key = {'sampleMetadata': 'samp_name', 'experimentRunMetadata': 'samp_name'}.get(sheet, 'term_name')
        hr = next((i for i, r in enumerate(rows[:6]) if key in [str(v).strip() for v in r if v is not None]), None)
        if hr is None:
            not_made.append({**f, 'why': f'no {key} heading in {sheet}'})
            continue
        head = [str(v).strip() if v is not None else '' for v in rows[hr]]
        text = (lambda v: '' if v is None else str(v).strip())
        cells = []
        if sheet in ('sampleMetadata', 'experimentRunMetadata'):
            if term not in head:
                not_made.append({**f, 'why': f'{term} is not a column of {sheet}'})
                continue
            # a row of experimentRunMetadata is a library: named by lib_id, or by its sample
            k = head.index('lib_id') if sheet == 'experimentRunMetadata' and 'lib_id' in head else head.index('samp_name')
            c = head.index(term)
            for i, r in enumerate(rows[hr + 1:], hr + 2):
                if len(r) <= k or text(r[k]) == '':
                    continue
                v = text(r[c]) if c < len(r) else ''
                if (record == 'ALL' and v == old) or text(r[k]) == record or \
                        (sheet == 'experimentRunMetadata' and text(r[head.index('samp_name')]) == record):
                    cells.append((i, c + 1))
        else:
            k = head.index('term_name')
            col = 'project_level' if record == 'ALL' else record
            if col not in head:
                not_made.append({**f, 'why': f'{col} is not a column of projectMetadata'})
                continue
            c = head.index(col)
            cells = [(i, c + 1) for i, r in enumerate(rows[hr + 1:], hr + 2) if len(r) > k and text(r[k]) == term]
        if not cells:
            not_made.append({**f, 'why': 'no cell matched'})
            continue
        for rc in cells:
            edits.setdefault(sheet, {})[rc] = new
        made.append({**f, 'cells': len(cells)})
    wb.close()
    import faire_workbook_cells as fwc
    for sheet, cells in edits.items():
        fwc.write_cells(path, sheet, cells, recalculate=('README',))   # its counts follow the cells
    return json.dumps({'ok': True, 'made': made, 'not_made': not_made})


def sample_values(terms_json):
    """The values of some terms in the built workbook's sampleMetadata, by sample: {term: {samp_name: value}},
    so the page can tell whether one value is credible for several samples with none."""
    from openpyxl import load_workbook
    terms = json.loads(terms_json)
    wb = load_workbook(_workbook(), read_only=True)
    out = {t: {} for t in terms}
    if 'sampleMetadata' in wb.sheetnames:
        rows = [list(r) for r in wb['sampleMetadata'].iter_rows(values_only=True)]
        hr = next((i for i, r in enumerate(rows[:6]) if 'samp_name' in [str(v).strip() for v in r if v is not None]), None)
        if hr is not None:
            head = [str(v).strip() if v is not None else '' for v in rows[hr]]
            k = head.index('samp_name')
            for r in rows[hr + 1:]:
                name = '' if len(r) <= k or r[k] is None else str(r[k]).strip()
                if not name:
                    continue
                for t in terms:
                    if t in head:
                        v = r[head.index(t)] if head.index(t) < len(r) else None
                        out[t][name] = '' if v is None else str(v).strip()
    wb.close()
    return json.dumps({'ok': True, 'values': out})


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


def use_workbook(name):
    """A FAIRe workbook of the person's own (one they made, or a corrected copy of the one built here) as the
    workbook to check, correct and convert, in place of a built one."""
    import openpyxl
    src = IN / name
    try:
        sheets = openpyxl.load_workbook(src, read_only=True).sheetnames
    except Exception as e:
        return json.dumps({'ok': False, 'log': f'{name} could not be read as an Excel workbook ({type(e).__name__}).'})
    need = [s for s in ('projectMetadata', 'sampleMetadata') if s not in sheets]
    if need:
        return json.dumps({'ok': False, 'log': f"{name} is not a FAIRe workbook: it has no {' or '.join(need)} sheet."})
    d = WORK / 'build'
    d.mkdir(parents=True, exist_ok=True)
    for old in d.glob('*.xlsx'):
        old.unlink()
    dest = d / ('own_faire.xlsx' if name == 'faire.xlsx' else name)   # faire.xlsx is the build's working name
    dest.write_bytes(src.read_bytes())
    return json.dumps({'ok': True, 'workbook': str(dest), 'log': '', 'own': True})


def sense_check():
    """The sense check of the workbook: its data in pictures, and a list of things that look wrong."""
    d = WORK / 'sense'
    for old in d.glob('*') if d.exists() else []:
        old.unlink()
    wb = Path(_workbook())
    page = d / f'{wb.stem}_sense_check.html'
    ok, log, secs = _script(TOOLS / 'faire_sense_check' / 'faire_sense_check.py',
                            [wb, '--output', page, '--flags', d / 'flags.tsv', '--candidates', d / 'candidates.tsv',
                             '--name', wb.name], d)
    flags = _tsv(d / 'flags.tsv') if (d / 'flags.tsv').exists() else []
    cand = _tsv(d / 'candidates.tsv') if (d / 'candidates.tsv').exists() else []
    return _done(ok and page.exists(), log, secs, page=str(page), flags=flags, candidates=cand)


def remove_taxa(picks_json, names=''):
    """Takes the taxa the person chose out of the workbook's final tables (FAIRe remove taxa), in place, as the
    corrections are made. picks_json is a list of {otu_sheet, seq_id, taxon, why}; names, taxa by name
    ('Homo, Bos'). The raw tables keep them; the sheet Taxa removed lists them."""
    d = WORK / 'remove_taxa'
    d.mkdir(parents=True, exist_ok=True)
    picks = json.loads(picks_json or '[]')
    args = [_workbook(), '--output', _workbook(), '--removed', d / 'removed.tsv']
    if picks:
        with open(d / 'remove.tsv', 'w', newline='', encoding='utf-8') as f:
            w = csv.DictWriter(f, fieldnames=['otu_sheet', 'seq_id', 'taxon', 'why'], delimiter='\t',
                               extrasaction='ignore', lineterminator='\n')
            w.writeheader()
            w.writerows(picks)
        args += ['--remove', d / 'remove.tsv']
    if str(names or '').strip():
        args += ['--taxa', str(names).strip()]
    (d / 'removed.tsv').unlink(missing_ok=True)
    ok, log, secs = _script(TOOLS / 'faire_sense_check' / 'faire_remove_taxa.py', args, d)
    removed = _tsv(d / 'removed.tsv') if ok and (d / 'removed.tsv').exists() else []
    return _done(ok, log, secs, removed=removed)


def amp_assays(name, assay_column=''):
    """A qPCR or ddPCR results table's columns, the one that gives the assay (as the mapper finds it, or the one
    named), and the assays in it: the assay names the study uses."""
    import faire_mapper as fm
    import faire_mapper_amp as fma
    try:
        df = fm.read_table(IN / name, None)
        # a column named as FAIRe names the term (assay_name) wins over a looser name (Assay, Target)
        if not assay_column and 'assay_name' in [str(c) for c in df.columns]:
            assay_column = 'assay_name'
        cols = fma.find_columns(list(df.columns), assay_column or '')
    except Exception as e:
        return json.dumps({'ok': False, 'log': f'{name}: {e}', 'columns': [], 'column': '', 'assays': []})
    col = cols.get('assay_name', '')
    assays = sorted({str(v).strip() for v in df[col].dropna() if str(v).strip()}) if col else []
    return json.dumps({'ok': True, 'columns': [str(c) for c in df.columns], 'column': col, 'assays': assays,
                       'reactions': len(df), 'has': sorted(cols)})


def workbook_assays():
    """The assays of the workbook, as FAIRe to Darwin Core reads them from projectMetadata."""
    import pandas as pd
    folder = str(TOOLS / 'faire2dwc')
    if folder not in sys.path:
        sys.path.insert(0, folder)
    try:
        wb = _workbook()
        _, assays = importlib.import_module('faire2dwc').read_project(wb, pd.ExcelFile(wb).sheet_names)
    except Exception as e:
        return json.dumps({'ok': False, 'assays': [], 'log': f'{type(e).__name__}: {e}'})
    return json.dumps({'ok': True, 'assays': list(assays)})


def blank_template():
    """The FAIRe checklist's full template, every term on its sheet, for filling in by hand."""
    return json.dumps({'path': str(TEMPLATE)})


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
                   organisation='', email='', absences=True, assays=''):
    d = WORK / 'export' / 'dwc'
    wb = _workbook()
    argv = [wb, '--workbook_name', wb.name, '--absences' if absences else '--no-absences',
            '--country_code', country_code, '--target', target, '--title', title, '--abstract', abstract,
            '--keywords', ''] + (['--licence', licence] if licence else []) + \
        ['--given_name', given_name, '--surname', surname, '--organisation', organisation, '--email', email,
         '--orcid', '', '--archive', 'dwca.zip', '--occurrence', 'occurrence.txt', '--dna', 'dna_derived_data.txt',
         '--eml', 'eml.xml', '--report', 'report.md'] + (['--assays', assays] if assays else [])
    return _export('DarwinCore', d, *_script(TOOLS / 'faire2dwc' / 'faire2dwc.py', argv, d), main='report.md',
                   keep=('dwca.zip', 'report.md'))
