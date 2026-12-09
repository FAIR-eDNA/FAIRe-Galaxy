"""Change cells of a FAIRe workbook in place, and record FAIRe-fier's result in its README.

write_cells edits the cells of one sheet in the workbook's XML, so that everything else stays as it is: the
README's charts (which openpyxl would drop on saving), the highlights, the notes on terms and the drop-downs.
readme_checked uses it to write FAIRe-fier's result into the README of a workbook the FAIRe mapper wrote.
The FAIRe workbook builder (the web page), the FAIRe tools app and the AI assistant skill run FAIRe-fier on
the workbook they build, and call this, so the README they hand over says what FAIRe-fier found instead of
asking the person to run it.

Usage: python faire_workbook_cells.py readme-checked WORKBOOK FAIREFIER_SUMMARY_JSON [--by TEXT] [--fix TEXT]
"""
import argparse
import json
import re
import sys
import zipfile
from pathlib import Path
from xml.sax.saxutils import escape

from openpyxl import load_workbook
from openpyxl.utils import get_column_letter


def write_cells(path, sheet, cells, recalculate=(), style_of=None):
    """Set cells of one sheet in the saved workbook, {(row, column): value}, by editing the sheet's XML.
    Loading and saving with openpyxl would drop the README's charts, so only the cells change: each keeps
    its style, and the highlights, notes and drop-downs stay. The formulas of the sheets in recalculate
    lose their stored values, so that Excel and LibreOffice work them out again when they open the
    workbook (LibreOffice keeps a stored value until a cell it depends on is edited). style_of gives some
    cells the style of another cell of the sheet, {(row, column): (row, column)}."""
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


def readme_checked(path, summary, by='the FAIRe tools', fix='with the FAIRe tools, and check it again'):
    """Write FAIRe-fier's result (its summary, as a dict) into the README of a workbook the FAIRe mapper wrote:
    the Check the workbook and Export or convert stages, the next step, the line that said to run FAIRe-fier,
    and the mandatory terms line once every one has a value. The mapper writes the README before any check,
    so it says to run FAIRe-fier; a tool that then runs it (the web page, the FAIRe tools app, the AI
    assistant skill) calls this. by names that tool; fix says where its person corrects the errors. A
    workbook with no README, or not the mapper's, is left as it is. Returns the number of cells written."""
    wb = load_workbook(path, read_only=True)
    if 'README' not in wb.sheetnames:
        wb.close()
        return 0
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
            cells[(k, 2)], cells[(k, 3)] = '\u2714 Done', f'FAIRe-fier passes it (checked by {by})'
            if done_cell:
                style[(k, 2)] = (done_cell, 2)
        else:
            cells[(k, 3)] = f'FAIRe-fier found {errors}: correct them {fix}'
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
                cells[(i, 1)] = f'\u2022 FAIRe-fier found {errors}. Correct them {fix}.'
    for i, t in text.items():
        if end and i > end and t.startswith(('Run FAIRe-fier on the workbook', 'FAIRe-fier was run', 'FAIRe-fier found')):
            cells[(i, 1)] = (f'FAIRe-fier was run on this workbook by {by}: it passes.' if passes
                             else f'FAIRe-fier found {errors} in this workbook: correct them {fix}.')
        if end and i > end and t.startswith('FAIRe mapper flagged nothing'):
            cells[(i, 1)] = ('FAIRe mapper flagged nothing' + (', and FAIRe-fier passes the workbook' if passes
                             else f', and FAIRe-fier found {errors}') + '. The values still rest on the review: check them.')
        if end and i > end and passes and re.match(r'\d+ mandatory terms? ha(s|ve) values missing', t):
            cells[(i, 1)] = 'Every mandatory term now has a value.'
    if cells:
        write_cells(path, 'README', cells, style_of=style)
    return len(cells)


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest='command', required=True)
    r = sub.add_parser('readme-checked', help="write FAIRe-fier's result into the workbook's README")
    r.add_argument('workbook')
    r.add_argument('summary', help="FAIRe-fier's fairefier_summary.json")
    r.add_argument('--by', default='the FAIRe tools', help='the tool that ran FAIRe-fier, for the README')
    r.add_argument('--fix', default='with the FAIRe tools, and check it again',
                   help='where the person corrects the errors, for the README')
    args = ap.parse_args(argv)
    n = readme_checked(args.workbook, json.loads(Path(args.summary).read_text(encoding='utf-8')), args.by, args.fix)
    print(f'INFO: {n} cells of the README now give FAIRe-fier\'s result')
    return 0


if __name__ == '__main__':
    sys.exit(main())
