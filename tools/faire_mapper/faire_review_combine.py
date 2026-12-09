"""faire_review_combine: put the review sheets of the FAIRe mapper in one Excel workbook.

Map sample information, Find primers and Find method details each write a review sheet. Reviewing
them means downloading three files, filling in each and uploading them again. This script puts them
in one workbook, with a first sheet that says what to do in each, so the reviewer downloads one file,
fills it in and gives it back to Add DNA results and build the workbook, which reads all three parts.

The workbook starts as the review sheet from Map sample information, kept as it is (its drop-down
lists and highlighting), and the sheets of the other two are copied into it.
"""

import argparse
import sys
from copy import copy
from pathlib import Path

from openpyxl import load_workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.worksheet.datavalidation import DataValidation

sys.path.insert(0, str(Path(__file__).resolve().parent))
import faire_mapper_review as fr  # noqa: E402
import faire_method_details as fmd  # noqa: E402
import faire_primers as fp  # noqa: E402

__version__ = '0.18.2'
START = 'Start here'
HOW_METHODS = 'How to review methods'   # the method sheet's own How to review, renamed beside the mapping's


def copy_sheet(src, wb, title):
    """A copy of the worksheet src in the workbook wb: values, styles, widths, merged cells, frozen
    panes, filters, drop-down lists and conditional formatting."""
    ws = wb.create_sheet(title)
    for row in src.iter_rows():
        for c in row:
            n = ws.cell(row=c.row, column=c.column, value=c.value)
            if c.has_style:
                n.font, n.fill, n.border = copy(c.font), copy(c.fill), copy(c.border)
                n.alignment, n.number_format, n.protection = copy(c.alignment), c.number_format, copy(c.protection)
            if c.comment:
                n.comment = copy(c.comment)
    for key, dim in src.column_dimensions.items():
        ws.column_dimensions[key].width = dim.width
        ws.column_dimensions[key].hidden = dim.hidden
    for key, dim in src.row_dimensions.items():
        if dim.height:
            ws.row_dimensions[key].height = dim.height
    for rng in src.merged_cells.ranges:
        ws.merge_cells(str(rng))
    ws.freeze_panes = src.freeze_panes
    if src.auto_filter.ref:
        ws.auto_filter.ref = src.auto_filter.ref
    for dv in src.data_validations.dataValidation:
        new = DataValidation(type=dv.type, formula1=dv.formula1, formula2=dv.formula2, allow_blank=dv.allow_blank,
                             operator=dv.operator, showDropDown=dv.showDropDown,
                             showErrorMessage=dv.showErrorMessage, error=dv.error, errorTitle=dv.errorTitle)
        ws.add_data_validation(new)
        new.add(str(dv.sqref))
    for cf in src.conditional_formatting:
        for rule in cf.rules:
            ws.conditional_formatting.add(str(cf.sqref), rule)
    return ws


def start_sheet(ws, parts, names):
    """The first sheet: what the workbook holds and what to do with it."""
    lines = [
        ('Your review workbook', 'title'),
        (f'Made by FAIRe mapper {__version__} (Combine review sheets) from: {"; ".join(names)}.', ''),
        ('', ''),
        ('What to do', 'heading'),
        ('1. Work through the sheets listed below, in order. Each has its own "How to review" sheet that explains '
         'it in full.', ''),
        ('2. Save the workbook as Excel (.xlsx), keeping its name or giving it a new one. Do not rename or delete '
         'its sheets: Add DNA results and build the workbook finds each part by its sheet name.', ''),
        ('3. Upload it to Galaxy and give it to Add DNA results and build the workbook (or the FAIRe workflow '
         '"FAIRe mapper 2: write and check a FAIRe workbook") as the Review sheet or crosswalk. It reads all the parts below from '
         'this one file, so you do not need to give it again as values for the whole project.', ''),
        ('', ''),
        ('The sheets to fill in', 'heading')]
    for sheet, what in parts:
        lines.append((f'{sheet}: {what}', 'item'))
    lines += [
        ('', ''),
        ('In Primers and Method details, a row left without a decision is not used. In Review, a column left '
         'without a decision is applied as the mapper called it: its accepted matches are applied, and its matches '
         'for review are not. Add DNA results and build the workbook lists what was left undecided in its log, so '
         'you can come back to it. Accept only what you have checked.', ''),
        ('', ''),
        ('The other sheets (Choices, Additional checks to make, Crosswalk (details)) belong to the column review. '
         'Leave them as they are; Additional checks to make lists things to look at in your sample sheet.', '')]
    for text, kind in lines:
        ws.append([text])
        c = ws.cell(ws.max_row, 1)
        c.alignment = Alignment(wrap_text=True, vertical='top')
        if kind == 'title':
            c.font = Font(bold=True, size=14)
        elif kind == 'heading':
            c.font = Font(bold=True)
            c.fill = PatternFill('solid', fgColor='DDE7F0')
        elif kind == 'item':
            c.fill = PatternFill('solid', fgColor='FFF7E6')
    ws.column_dimensions['A'].width = 100


def combine(mapping, out, primers=None, details=None, names=None):
    """Writes the combined workbook to out and returns the names of its parts."""
    names = names or {}
    if not fr.is_review_sheet(mapping):
        raise SystemExit(f"ERROR: {names.get('mapping', Path(mapping).name)} is not a review sheet from Map sample "
                         "information (it needs the sheets Review and Crosswalk (details))")
    with open(mapping, 'rb') as fh:   # by content: Galaxy names its files dataset_N.dat
        wb = load_workbook(fh)
    taken = set(wb.sheetnames)
    if START in taken or fp.REVIEW_SHEET in taken or fmd.SHEET in taken:
        raise SystemExit(f"ERROR: {names.get('mapping', Path(mapping).name)} is already a combined review workbook: "
                         "give the review sheet from Map sample information")
    parts = [(fr.REVIEW, 'the columns of your sample sheet and the FAIRe term proposed for each. Choose Accept, '
                         'Reject or Change for the rows marked for review (see the sheet How to review).')]
    used = [names.get('mapping', Path(mapping).name)]
    if primers:
        if not fp.is_review_sheet(primers):
            raise SystemExit(f"ERROR: {names.get('primers', Path(primers).name)} is not a review sheet from Find primers "
                             f"(it needs a {fp.REVIEW_SHEET} sheet with the column {fp.USE})")
        with open(primers, 'rb') as fh:
            src = load_workbook(fh)
        copy_sheet(src[fp.REVIEW_SHEET], wb, fp.REVIEW_SHEET)
        if fp.REVIEW_HOW in src.sheetnames:
            copy_sheet(src[fp.REVIEW_HOW], wb, fp.REVIEW_HOW)
        parts.append((fp.REVIEW_SHEET, 'the primer pairs found. Write Yes in Use this pair for each pair you used, '
                                       'with the assay name your OTU tables use (see How to review primers).'))
        used.append(names.get('primers', Path(primers).name))
    if details:
        if not fmd.is_review_sheet(details):
            raise SystemExit(f"ERROR: {names.get('details', Path(details).name)} is not a review sheet from Find method "
                             f"details (it needs a {fmd.SHEET} sheet)")
        with open(details, 'rb') as fh:
            src = load_workbook(fh)
        copy_sheet(src[fmd.SHEET], wb, fmd.SHEET)
        if 'How to review' in src.sheetnames:
            copy_sheet(src['How to review'], wb, HOW_METHODS)
        parts.append((fmd.SHEET, "the values found in your methods. Choose Accept, Reject or Change in Reviewer's "
                                 'decision, and give what is missing in Your value (see How to review methods).'))
        used.append(names.get('details', Path(details).name))
    start_sheet(wb.create_sheet(START), parts, used)
    # Start here first, then the sheets to fill in, then their guides, then the rest
    order = [START, fr.REVIEW, fp.REVIEW_SHEET, fmd.SHEET, fr.HOW, fp.REVIEW_HOW, HOW_METHODS]
    wb._sheets.sort(key=lambda s: order.index(s.title) if s.title in order else len(order))
    wb.active = 0
    for s in wb.worksheets:
        s.sheet_view.tabSelected = s.title == START
    wb.save(out)
    return [p for p, _ in parts]


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('--version', action='version', version=f'faire_review_combine {__version__}')
    ap.add_argument('--mapping', required=True, help='review sheet from Map sample information (Excel)')
    ap.add_argument('--primers', help='review sheet from Find primers (Excel)')
    ap.add_argument('--details', help='review sheet from Find method details (Excel)')
    ap.add_argument('--mapping_name', help='the mapping review sheet\'s name, as the user knows it')
    ap.add_argument('--primers_name', help='the primer review sheet\'s name, as the user knows it')
    ap.add_argument('--details_name', help='the method review sheet\'s name, as the user knows it')
    ap.add_argument('-o', '--output', required=True, help='the combined review workbook (Excel)')
    args = ap.parse_args(argv)
    names = {k: v for k, v in (('mapping', args.mapping_name), ('primers', args.primers_name),
                               ('details', args.details_name)) if v}
    parts = combine(args.mapping, args.output, args.primers or None, args.details or None, names)
    print(f"INFO: wrote one review workbook with {', '.join(parts)}")
    return 0


if __name__ == '__main__':
    sys.exit(main())
