#!/usr/bin/env python3
"""FAIRe remove taxa: takes taxa the researcher chooses (likely contaminants, say) out of the final OTU
or ASV tables of a FAIRe workbook.

The taxa go from each final table (otuFinal and its taxaFinal) and stay in the raw tables (otuRaw and
taxaRaw), so the record of what was sequenced is complete. A sheet, *Taxa removed*, lists each one with
the reason given, and screen_contam_method in projectMetadata says what was done. Nothing is removed
unless it is named: the researcher decides each taxon.

Choose the taxa in one or both of two ways:

- --remove TABLE: a tab-separated table with seq_id and, optionally, otu_sheet (the final table it is
  in), taxon and why, as the sense check's candidates table has them (faire_sense_check.py
  --candidates). If it has a column remove, only the rows with yes (or true, 1) are taken.
- --taxa NAMES: names separated by commas or |, such as 'Homo, Bos, Canis'. An ASV goes if one of its
  ranks (kingdom to genus), its scientific name, or the first word of its name is one of them.

Usage: python faire_remove_taxa.py WORKBOOK.xlsx -o OUT.xlsx [--remove TABLE.tsv] [--taxa NAMES]
       [--method TEXT] [--removed removed.tsv]
"""
import argparse
import csv
import re
import shutil
import sys
from pathlib import Path

import openpyxl

__version__ = '0.3.0'

SHEET = 'Taxa removed'
RANKS = ['kingdom', 'phylum', 'class', 'order', 'family', 'genus']
YES = {'yes', 'y', 'true', '1', 'x'}


class Stop(Exception):
    pass


def missing(v):
    return v is None or str(v).strip() == '' or str(v).strip().lower() in ('nan', 'none') or \
        str(v).strip().lower().startswith(('missing', 'not applicable', 'not provided', 'not collected'))


def header_row(ws):
    """The row (1-based) whose first cell is seq_id: after any rows that start with #."""
    for i, r in enumerate(ws.iter_rows(min_row=1, max_row=10, values_only=True), 1):
        if r and str(r[0] or '').strip() == 'seq_id':
            return i
    return None


def final_sheets(wb):
    """Each final OTU table with its taxa sheet: {otuFinal_X: taxaFinal_X or None}."""
    out = {}
    for s in wb.sheetnames:
        m = re.match(r'^otuFinal(_.+)?$', s)
        if m:
            t = 'taxaFinal' + (m.group(1) or '')
            out[s] = t if t in wb.sheetnames else None
    return out


def taxa_rows(ws):
    """seq_id -> {column: value} for a taxa sheet."""
    h = header_row(ws)
    if not h:
        return {}
    head = [str(c or '').strip() for c in next(ws.iter_rows(min_row=h, max_row=h, values_only=True))]
    out = {}
    for r in ws.iter_rows(min_row=h + 1, values_only=True):
        if r and not missing(r[0]):
            out[str(r[0]).strip()] = {head[j]: r[j] for j in range(min(len(head), len(r))) if head[j]}
    return out


def name_of(row, sid):
    if not row:
        return sid
    for c in ('scientificName', 'verbatimIdentification'):
        if not missing(row.get(c)):
            return str(row[c]).strip()
    if not missing(row.get('genus')) and not missing(row.get('specificEpithet')):
        return f"{str(row['genus']).strip()} {str(row['specificEpithet']).strip()}"
    for c in reversed(RANKS):
        if not missing(row.get(c)):
            return str(row[c]).strip()
    return sid


def matches(row, sid, names):
    """Whether an ASV's ranks, scientific name or first word of its name is one of the names (lower case)."""
    if not row:
        return False
    vals = {str(row[c]).strip().lower() for c in RANKS if not missing(row.get(c))}
    n = name_of(row, sid).lower()
    vals |= {n, n.split()[0] if n.split() else n}
    return bool(vals & names)


def read_remove_table(path):
    """[(otu_sheet or '', seq_id, taxon, why)] from a removal table."""
    with open(path, newline='', encoding='utf-8-sig') as f:
        rows = list(csv.DictReader(f, delimiter='\t'))
    if rows and 'seq_id' not in rows[0]:
        raise Stop(f'{Path(path).name} has no seq_id column: give the sense check\'s candidates table, or a table '
                   'with seq_id (and otu_sheet, to name the final table).')
    if rows and 'remove' in rows[0]:
        rows = [r for r in rows if str(r.get('remove') or '').strip().lower() in YES]
    return [(str(r.get('otu_sheet') or '').strip(), str(r['seq_id']).strip(), str(r.get('taxon') or '').strip(),
             str(r.get('why') or '').strip()) for r in rows if str(r.get('seq_id') or '').strip()]


def drop_rows(ws, ids):
    """Removes the rows whose first cell is one of ids, below the header; returns {seq_id: reads in the row}."""
    h = header_row(ws)
    if not h:
        return {}
    first = h + 1
    rows = list(ws.iter_rows(min_row=first, values_only=True))
    keep, gone = [], {}
    for r in rows:
        sid = str(r[0]).strip() if r and r[0] is not None else ''
        if sid and sid in ids:
            gone[sid] = sum(v for v in r[1:] if isinstance(v, (int, float)) and not isinstance(v, bool))
        else:
            keep.append(r)
    if not gone:
        return gone
    # Rewrite the rows below the first one removed, then delete the surplus at the end: one pass, in
    # place of a delete_rows call for each row (slow on tables of thousands of ASVs)
    start = next(i for i, r in enumerate(rows) if r and r[0] is not None and str(r[0]).strip() in ids)
    width = ws.max_column
    for i in range(start, len(keep)):
        r = keep[i]
        for j in range(width):
            ws.cell(first + i, j + 1).value = r[j] if j < len(r) else None
    ws.delete_rows(first + len(keep), len(rows) - len(keep))
    return gone


def set_project_value(wb, term, value):
    """Writes value to a projectMetadata term's project_level column; returns the value it had."""
    if 'projectMetadata' not in wb.sheetnames:
        return None
    ws = wb['projectMetadata']
    head = [str(c.value or '').strip() for c in ws[1]]
    if 'term_name' not in head or 'project_level' not in head:
        return None
    t, p = head.index('term_name') + 1, head.index('project_level') + 1
    for r in range(2, ws.max_row + 1):
        if str(ws.cell(r, t).value or '').strip() == term:
            old = ws.cell(r, p).value
            ws.cell(r, p).value = value
            return old
    r = ws.max_row + 1
    ws.cell(r, t).value = term
    ws.cell(r, p).value = value
    return None


def record_sheet(wb, rows):
    """Adds the removed taxa to the sheet Taxa removed (made at the end of the workbook if new)."""
    head = ['Final table', 'seq_id', 'Taxon', 'Why', 'Reads in the final table']
    if SHEET in wb.sheetnames:
        ws = wb[SHEET]
    else:
        ws = wb.create_sheet(SHEET)
        ws.append(['Taxa removed from the final tables, as the researcher chose. The raw tables (otuRaw, taxaRaw) '
                   'keep them.'])
        ws.append(head)
        ws.cell(1, 1).font = openpyxl.styles.Font(bold=True)
        for j in range(1, len(head) + 1):
            ws.cell(2, j).font = openpyxl.styles.Font(bold=True)
        for col, w in zip('ABCDE', (26, 16, 34, 36, 22)):
            ws.column_dimensions[col].width = w
    for r in rows:
        ws.append(list(r))


def remove(workbook, out, table=None, taxa=None, method=None):
    """Removes the chosen taxa; returns the rows removed (sheet, seq_id, taxon, why, reads)."""
    workbook, out = Path(workbook), Path(out)
    wanted = read_remove_table(table) if table else []
    names = {n.strip().lower() for n in re.split(r'[,|]', taxa or '') if n.strip()}
    if not wanted and not names:
        raise Stop('Name the taxa to remove: give a table with --remove (rows marked yes, if it has a remove column), '
                   'or names with --taxa.')
    wb = openpyxl.load_workbook(workbook)
    finals = final_sheets(wb)
    if not finals:
        raise Stop('The workbook has no final OTU tables (otuFinal). Taxa are removed only from the final tables, '
                   'so that the raw tables keep everything that was sequenced.')
    removed, unknown_sheets = [], sorted({s for s, _, _, _ in wanted if s and s not in finals})
    for otu, tx in finals.items():
        trows = taxa_rows(wb[tx]) if tx else {}
        pick = {}
        for s, sid, taxon, why in wanted:
            if not s or s == otu:
                pick[sid] = (taxon, why or 'chosen by the researcher')
        if names:
            for sid, row in trows.items():
                if sid not in pick and matches(row, sid, names):
                    pick[sid] = ('', 'named by the researcher')
        if not pick:
            continue
        gone = drop_rows(wb[otu], set(pick))
        if tx:
            drop_rows(wb[tx], set(gone))
        for sid, reads in gone.items():
            taxon, why = pick[sid]
            removed.append((otu, sid, taxon or name_of(trows.get(sid), sid), why, int(reads)))
    if unknown_sheets:
        print(f"WARNING: no final table {', '.join(unknown_sheets)} in the workbook: its rows were not removed.")
    if not removed:
        raise Stop('None of the taxa named is in the final tables, so nothing was removed.')
    record_sheet(wb, removed)
    # screen_contam_method counts every taxon in the sheet, this time's and any removed before
    listed = [r for r in wb[SHEET].iter_rows(min_row=3, values_only=True) if r and r[1]]
    shown = sorted({str(r[2]) for r in listed})
    auto = (f"{len(listed)} {'ASV or OTU' if len(listed) == 1 else 'ASVs or OTUs'} removed from the final tables "
            'as likely contaminants '
            f"({', '.join(shown[:12])}{' and others' if len(shown) > 12 else ''}), listed in the sheet {SHEET}; "
            'the raw tables keep them')
    old = None
    if 'projectMetadata' in wb.sheetnames:
        old = next((r[3] for r in wb['projectMetadata'].iter_rows(min_row=2, values_only=True)
                    if len(r) > 3 and str(r[2] or '').strip() == 'screen_contam_method'), None)
    if method:
        value = method
    elif missing(old) or re.match(r'^\d+ ASVs? or OTUs? removed from the final tables', str(old)):
        value = auto   # in place of the line this tool wrote before
    elif re.search(r'; \d+ ASVs? or OTUs? removed from the final tables.*$', str(old)):
        value = re.sub(r'; \d+ ASVs? or OTUs? removed from the final tables.*$', '; ' + auto, str(old))
    else:
        value = f'{old}; {auto}'
    set_project_value(wb, 'screen_contam_method', value)
    tmp = out.with_name(out.name + '.part')
    wb.save(tmp)
    shutil.move(tmp, out)
    return removed


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0], formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('workbook', help='a FAIRe workbook (.xlsx)')
    ap.add_argument('-o', '--output', required=True, help='the workbook to write (may be the same file)')
    ap.add_argument('--remove', help="a table of the taxa to remove (seq_id, and otu_sheet), such as the sense check's "
                                     'candidates table with a column remove')
    ap.add_argument('--taxa', help="names of taxa to remove, separated by commas or |, such as 'Homo, Bos'")
    ap.add_argument('--method', help='the text for screen_contam_method (default: says what was removed)')
    ap.add_argument('--removed', help='also write the taxa removed as a tab-separated table')
    ap.add_argument('--version', action='version', version=__version__)
    a = ap.parse_args(argv)
    try:
        removed = remove(a.workbook, a.output, a.remove, a.taxa, a.method)
    except Stop as e:
        print(f'ERROR: {e}')
        return 2
    if a.removed:
        with open(a.removed, 'w', newline='', encoding='utf-8') as f:
            w = csv.writer(f, delimiter='\t', lineterminator='\n')
            w.writerow(['otu_sheet', 'seq_id', 'taxon', 'why', 'reads'])
            w.writerows(removed)
    by = {}
    for r in removed:
        by[r[0]] = by.get(r[0], 0) + 1
    print(f"INFO: removed {len(removed)} {'taxon' if len(removed) == 1 else 'taxa'} from the final tables ({'; '.join(f'{s}: {n}' for s, n in by.items())}); "
          f'listed in the sheet {SHEET}, with screen_contam_method set. Wrote {a.output}.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
