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
    if summary.exists():
        try:
            _readme_checked(wb, json.loads(summary.read_text()))
        except Exception as e:   # the README's lines are a convenience; the check stands without them
            log += f'\nWARNING: the README sheet was not updated with the check ({type(e).__name__}: {e})'
    return _done(ok, log, secs, summary=json.loads(summary.read_text()) if summary.exists() else {},
                 issues=_tsv(d / 'out' / 'fairefier_issues.tsv'),
                 highlighted=str(d / 'out' / 'fairefier_highlighted.xlsx'))


def _readme_checked(path, summary):
    """Write FAIRe-fier's result into the workbook's README, as this page checks the workbook as soon as it is
    built: the Check the workbook and Export or convert stages, the next step, and the line that said to run
    FAIRe-fier. The FAIRe mapper writes the README before any check, so it says to run FAIRe-fier."""
    import re
    from openpyxl import load_workbook
    wb = load_workbook(path, read_only=True)
    if 'README' not in wb.sheetnames:
        return
    rows = {i: [c for c in r[:3]] for i, r in enumerate(wb['README'].iter_rows(max_col=3, values_only=True), 1)}
    wb.close()
    text = {i: str(r[0] or '') for i, r in rows.items()}
    find = (lambda start: next((i for i, t in text.items() if t.startswith(start)), None))
    passes = bool(summary.get('valid'))
    n = sum(int((summary.get(k) or {}).get('errors') or 0) for k in ('projectMetadata', 'sampleMetadata'))
    errors = f"{n} error{'' if n == 1 else 's'}"
    cells, style = {}, {}
    done_cell = find('Prepare files')
    k = find('Check the workbook')
    if k:
        if passes:
            cells[(k, 2)], cells[(k, 3)] = '\u2714 Done', 'FAIRe-fier passes it (checked by the FAIRe workbook builder)'
            if done_cell:
                style[(k, 2)] = (done_cell, 2)
        else:
            cells[(k, 3)] = f'FAIRe-fier found {errors}: correct them in step 5 of the FAIRe workbook builder'
    k = find('Export or convert')
    if k and passes:
        cells[(k, 2)] = '\u25cb Optional'
        cells[(k, 3)] = 'Optional, for publishing or analysis: convert it for NCBI, ENA, GBIF, OBIS or QIIME 2'
    top, end = find('Next step'), find('To review before you submit')
    if top and end:
        block = [i for i in range(top + 1, end) if text.get(i)]
        if passes and block:
            cells[(block[0], 1)] = ('FAIRe-fier passes the workbook. If you are publishing or analysing the data, '
                                    'convert it for NCBI, ENA, GBIF, OBIS or QIIME 2.')
            keep = False
            for i in block[1:]:   # keep only the changes to look over, and their link
                keep = text[i].startswith('\u2022 Look over') or (keep and text[i].startswith('\u2192'))
                if not keep:
                    cells[(i, 1)] = ''
        for i in block:
            if not passes and text[i].startswith(('\u2022 Check the workbook with FAIRe-fier', '\u2022 FAIRe-fier found')):
                cells[(i, 1)] = (f'\u2022 FAIRe-fier found {errors}. Correct them in step 5 of the FAIRe workbook '
                                 f'builder, which checks the workbook again.')
    for i, t in text.items():
        if end and i > end and t.startswith(('Run FAIRe-fier on the workbook', 'FAIRe-fier was run', 'FAIRe-fier found')):
            cells[(i, 1)] = ('FAIRe-fier was run on this workbook by the FAIRe workbook builder: it passes.' if passes
                             else f'FAIRe-fier found {errors} in this workbook: correct them, and it checks again.')
        if end and i > end and t.startswith('FAIRe mapper flagged nothing'):
            cells[(i, 1)] = ('FAIRe mapper flagged nothing' + (', and FAIRe-fier passes the workbook' if passes
                             else f', and FAIRe-fier found {errors}') + '. The values still rest on the review: check them.')
        if end and i > end and passes and re.match(r'\d+ mandatory terms? ha(s|ve) values missing', t):
            cells[(i, 1)] = 'Every mandatory term now has a value.'
    if cells:
        _write_cells(path, 'README', cells, style_of=style)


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


def _write_cells(path, sheet, cells, recalculate=(), style_of=None):
    """Set cells of one sheet in the saved workbook, {(row, column): value}, by editing the sheet's XML.
    Loading and saving with openpyxl would drop the README's charts, so only the cells change: each keeps
    its style, and the highlights, notes and drop-downs stay. The formulas of the sheets in recalculate
    lose their stored values, so that Excel and LibreOffice work them out again when they open the
    workbook (LibreOffice keeps a stored value until a cell it depends on is edited). style_of gives some
    cells the style of another cell of the sheet, {(row, column): (row, column)}."""
    import re
    import zipfile
    from xml.sax.saxutils import escape
    from openpyxl.utils import get_column_letter
    with zipfile.ZipFile(path) as z:
        items = [(i, z.read(i.filename)) for i in z.infolist()]
    files = {i.filename: d for i, d in items}
    rid = re.search(rf'<sheet [^>]*name="{re.escape(escape(sheet, {chr(34): "&quot;"}))}"[^>]*r:id="([^"]+)"',
                    files['xl/workbook.xml'].decode())
    target = re.search(rf'Id="{rid.group(1)}"[^>]*Target="([^"]+)"|Target="([^"]+)"[^>]*Id="{rid.group(1)}"',
                       files['xl/_rels/workbook.xml.rels'].decode())
    name = (target.group(1) or target.group(2)).lstrip('/')
    name = name if name.startswith('xl/') else 'xl/' + name
    xml = files[name].decode('utf-8')

    def cell_xml(ref, value, style):
        if isinstance(value, (int, float)) and not isinstance(value, bool):
            return f'<c r="{ref}"{style}><v>{value}</v></c>'
        if value in ('', None):
            return f'<c r="{ref}"{style}/>'
        return f'<c r="{ref}"{style} t="inlineStr"><is><t xml:space="preserve">{escape(str(value))}</t></is></c>'

    def style_at(r, c):
        row = re.search(rf'<row r="{r}"[^>]*>(.*?)</row>', xml, re.S)
        cell = row and re.search(rf'<c r="{get_column_letter(c)}{r}"(?=[ />])([^>]*)', row.group(1))
        m = cell and re.search(r' s="\d+"', cell.group(1))
        return m.group(0) if m else ''
    copied = {rc: style_at(*src) for rc, src in (style_of or {}).items()}

    for (r, c), value in sorted(cells.items()):
        ref = f'{get_column_letter(c)}{r}'
        row = re.search(rf'<row r="{r}"([^>]*?)(/>|>(.*?)</row>)', xml, re.S)
        if row is None:
            raise ValueError(f'row {r} of {sheet} is not in the workbook')
        inner = row.group(3) or ''
        old = re.search(rf'<c r="{ref}"(?=[ />])([^>]*?)(/>|>.*?</c>)', inner, re.S)
        style = re.search(r' s="\d+"', old.group(1)).group(0) if old and re.search(r' s="\d+"', old.group(1)) else ''
        new = cell_xml(ref, value, copied.get((r, c), style))
        if old:
            inner = inner[:old.start()] + new + inner[old.end():]
        else:   # a cell openpyxl left out, as it was empty: put it in column order
            after = [m for m in re.finditer(r'<c r="([A-Z]+)\d+"', inner)
                     if len(m.group(1)) > len(get_column_letter(c))
                     or (len(m.group(1)) == len(get_column_letter(c)) and m.group(1) > get_column_letter(c))]
            at = after[0].start() if after else len(inner)
            inner = inner[:at] + new + inner[at:]
        xml = xml[:row.start()] + f'<row r="{r}"{row.group(1)}>{inner}</row>' + xml[row.end():]
        if value in ('', None):   # an emptied cell keeps no link (the README's "Go to" lines)
            xml = re.sub(rf'<hyperlink [^>]*ref="{ref}"[^>]*/>', '', xml)
    xml = re.sub(r'<hyperlinks>\s*</hyperlinks>', '', xml)
    files[name] = xml.encode('utf-8')
    for other in recalculate:
        o = re.search(rf'<sheet [^>]*name="{re.escape(other)}"[^>]*r:id="([^"]+)"', files['xl/workbook.xml'].decode())
        t = o and re.search(rf'Id="{o.group(1)}"[^>]*Target="([^"]+)"|Target="([^"]+)"[^>]*Id="{o.group(1)}"',
                            files['xl/_rels/workbook.xml.rels'].decode())
        if t:
            f = (t.group(1) or t.group(2)).lstrip('/')
            f = f if f.startswith('xl/') else 'xl/' + f
            x = files[f].decode('utf-8')
            x = re.sub(r'(<c [^>]*?) t="str"(>\s*<f>)', r'\1\2', x)
            files[f] = re.sub(r'(<f>[^<]*</f>)<v>[^<]*</v>', r'\1<v />', x).encode('utf-8')
    tmp = Path(str(path) + '.tmp')
    with zipfile.ZipFile(tmp, 'w', zipfile.ZIP_DEFLATED) as z:
        for info, _ in items:
            z.writestr(info, files[info.filename])
    tmp.replace(path)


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
        key = 'samp_name' if sheet == 'sampleMetadata' else 'term_name'
        hr = next((i for i, r in enumerate(rows[:6]) if key in [str(v).strip() for v in r if v is not None]), None)
        if hr is None:
            not_made.append({**f, 'why': f'no {key} heading in {sheet}'})
            continue
        head = [str(v).strip() if v is not None else '' for v in rows[hr]]
        text = (lambda v: '' if v is None else str(v).strip())
        cells = []
        if sheet == 'sampleMetadata':
            if term not in head:
                not_made.append({**f, 'why': f'{term} is not a column of sampleMetadata'})
                continue
            c, k = head.index(term), head.index('samp_name')
            for i, r in enumerate(rows[hr + 1:], hr + 2):
                if len(r) <= k or text(r[k]) == '':
                    continue
                v = text(r[c]) if c < len(r) else ''
                if (record == 'ALL' and v == old) or text(r[k]) == record:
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
    for sheet, cells in edits.items():
        _write_cells(path, sheet, cells, recalculate=('README',))   # its counts follow the cells
    return json.dumps({'ok': True, 'made': made, 'not_made': not_made})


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
