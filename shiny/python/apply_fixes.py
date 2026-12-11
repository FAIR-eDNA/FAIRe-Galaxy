"""Correct cells of a FAIRe workbook as the person asks on the Check page, so FAIRe-fier can check it again.

Usage: python apply_fixes.py MAPPER_DIR WORKBOOK FIXES_JSON OUT_JSON

MAPPER_DIR is the FAIRe mapper's tool folder (for faire_workbook_cells.py). FIXES_JSON is a list of
{sheet, record, term, old, new}: record is a sample name (sampleMetadata) or a column of projectMetadata
(project_level or an assay's), or ALL, when every cell of the term that holds old (empty for none) gets
new. OUT_JSON gets {made: [... with cells, the number of cells changed], not_made: [... with why]}.

The cells change in the workbook's XML (faire_workbook_cells.write_cells), so its README charts, highlights,
notes and drop-downs stay. This follows apply_fixes in web/engine.py, which does the same on the web page:
keep the two in step.
"""
import json
import re
import sys
from pathlib import Path

from openpyxl import load_workbook


def typed(v):
    """A value typed on the page, as a number when it is one (12, -32.0061), otherwise as text."""
    s = str(v).strip()
    if re.fullmatch(r'-?\d+', s) and not (len(s) > 1 and s.lstrip('-').startswith('0')):
        return int(s)
    if re.fullmatch(r'-?\d+\.\d+', s):
        return float(s)
    return s


def apply_fixes(path, fixes):
    import faire_workbook_cells as fwc
    wb = load_workbook(path, read_only=True)
    made, not_made, edits = [], [], {}
    text = (lambda v: '' if v is None else str(v).strip())
    for f in fixes:
        sheet, record, term = f.get('sheet', ''), str(f.get('record', '')).strip(), str(f.get('term', '')).strip()
        old, new = str(f.get('old') or '').strip(), typed(f.get('new', ''))
        if sheet not in wb.sheetnames:
            not_made.append({**f, 'why': f'there is no {sheet} sheet'})
            continue
        rows = [list(r) for r in wb[sheet].iter_rows(values_only=True)]
        key = {'sampleMetadata': 'samp_name', 'experimentRunMetadata': 'samp_name'}.get(sheet, 'term_name')
        hr = next((i for i, r in enumerate(rows[:6]) if key in [str(v).strip() for v in r if v is not None]), None)
        if hr is None:
            not_made.append({**f, 'why': f'no {key} heading in {sheet}'})
            continue
        head = [text(v) for v in rows[hr]]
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
            col = 'project_level' if record in ('ALL', '') else record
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
        fwc.write_cells(path, sheet, cells, recalculate=('README',))   # its counts follow the cells
    return {'made': made, 'not_made': not_made}


def main(mapper_dir, workbook, fixes_json, out_json):
    sys.path.insert(0, mapper_dir)
    fixes = json.loads(Path(fixes_json).read_text(encoding='utf-8'))
    result = apply_fixes(workbook, fixes)
    Path(out_json).write_text(json.dumps(result), encoding='utf-8')
    cells = sum(m['cells'] for m in result['made'])
    print(f"INFO: corrected {cells} cell{'s' if cells != 1 else ''}; {len(result['not_made'])} correction(s) not made")
    return 0


if __name__ == '__main__':
    if len(sys.argv) != 5:
        sys.exit(__doc__)
    sys.exit(main(*sys.argv[1:]))
