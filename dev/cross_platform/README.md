# Cross-platform test

A check that the four platforms build the same FAIRe workbook. It lives on this branch only, and is not
for merging into main.

The SEA-MES demonstration goes through each platform with the same inputs: the sample sheet and the
curated fish 16S table (`5_SEA_MES_Fish16S_Tax_Feb_27_2025.csv`, final, run `AGRF_2024-12`), the column
decisions in `decisions.tsv`, and only the mandatory project values in `project_values.tsv` (with
project ID `SEA-MES_eDNA` and assay `Fish16S`). The workbooks are then compared cell by cell.

## Galaxy

The workflow `.github/workflows/cross_platform_galaxy.yaml` runs on a push to this branch. It starts a
real Galaxy with planemo, runs Propose mapping, fills in the review sheet as a person would in Excel
(`fill_review.py`), runs Add DNA results and build the workbook, then FAIRe-fier. The outputs are
committed back to this branch, in `galaxy_out/`.

To run it again: merge main into this branch, delete `galaxy_out/`, and push.

## The other platforms

These run on a computer with the repository and the apps' set-up:

- **Shiny app:** the app's server code via Shiny's test harness (`testServer`), uploading the two files
  and giving the same decisions and values.
- **Web page:** the page in a browser (Playwright), with real Pyodide, clicking through the steps.
- **AI assistant:** the skill's session commands (`start`, `identify`, `map`, `decide`, `set`, `build`,
  `check`), as an assistant would run them.

## Result, 20 December 2026

Every cell of the eight data sheets matched across the four platforms, and FAIRe-fier passed each
workbook with 0 errors, 0 warnings and the same 8 notes. The README sheet differs only in its date, the
review sheet's file name and its check status: Galaxy's FAIRe-fier is a separate tool that does not
write back into the workbook, so its README still says "Not checked yet".
