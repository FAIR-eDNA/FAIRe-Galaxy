"""Write a reviewer's decisions into a copy of a FAIRe mapper review sheet, as a person would in Excel.

Usage: python fill_review_sheet.py REVIEW_SHEET DECISIONS_TSV OUT

DECISIONS_TSV has the columns input, decision (Accept, Reject, Change or empty) and replacement, and
optionally chosen_by: 'model' for a decision that follows a language model's suggestion, which the
Mapper's call then records (apply mapping counts these). Each row of the Review sheet takes the decision
and replacement given for its input term; rows not in the file keep what they have. Everything else in
the sheet (the drop-downs, shading and the other sheets) is kept.
"""
import csv
import sys

from openpyxl import load_workbook


def main(sheet, decisions, out):
    with open(decisions, encoding='utf-8', newline='') as f:
        given = {r['input'].strip(): r for r in csv.DictReader(f, delimiter='\t', quoting=csv.QUOTE_NONE)}
    wb = load_workbook(sheet)
    ws = wb['Review']
    # The headings are in row 1 in sheets from FAIRe mapper 0.13 and before, and below a title and the
    # count of decisions still needed in later ones
    hr = next((i for i, row in enumerate(ws.iter_rows(min_row=1, max_row=10, values_only=True), 1)
               if any(str(c or '').strip() == 'Input term' for c in row)), 1)
    head = [str(c.value or '').strip() for c in ws[hr]]
    col_input, col_decision, col_replacement = (
        head.index(h) + 1 for h in ('Input term', "Reviewer's decision", 'Replacement FAIRe term'))
    col_call = head.index("Mapper's call") + 1 if "Mapper's call" in head else None
    n = 0
    for r in range(hr + 1, ws.max_row + 1):
        d = given.get(str(ws.cell(r, col_input).value or '').strip())
        if d is None:
            continue
        ws.cell(r, col_decision).value = d['decision'].strip() or None
        ws.cell(r, col_replacement).value = d['replacement'].strip() or None
        if col_call and (d.get('chosen_by') or '').strip() == 'model' and d['decision'].strip():
            ws.cell(r, col_call).value = 'review (chosen by a model, confirmed by the reviewer)'
        n += 1
    wb.save(out)
    print(f'{n} decisions written to the review sheet')


if __name__ == '__main__':
    main(*sys.argv[1:4])
