"""Fill Reviewer's decision in a mapper review sheet, as a person would in Excel: python fill_review.py in.xlsx decisions.tsv out.xlsx"""
import sys, csv
from openpyxl import load_workbook
wb = load_workbook(sys.argv[1]); ws = wb['Review']
dec = {r['input']: r['decision'] for r in csv.DictReader(open(sys.argv[2]), delimiter='\t')}
hdr = None
for row in ws.iter_rows():
    vals = [c.value for c in row]
    if hdr is None:
        if 'Input term' in vals: hdr = {v: i for i, v in enumerate(vals) if v}
        continue
    name = vals[hdr['Input term']]
    if name in dec:
        row[hdr["Reviewer's decision"]].value = dec.pop(name)
assert not dec, f'not in the sheet: {dec}'
wb.save(sys.argv[3]); print('filled', sys.argv[3])
