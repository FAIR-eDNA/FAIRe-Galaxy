#!/usr/bin/env bash
# The day-night trial with the controls in a lab's own words (FAIRe mapper 0.18.1).
# Usage: DATA=demo/daynight lab_controls.sh RUNDIR OUTDIR one|two
#   RUNDIR is a finished run.sh output (its mapper/samples_prepared.xlsx is the starting sheet).
#   one: a single "Control" column with Filtration control, Extraction blank and PCR blank, empty for
#        samples (the sample type and control type columns removed)
#   two: "Sample type" says control or sample, and "Control type" holds the lab's words
# Then map, apply the reviewer's decisions, build the workbook and run FAIRe-fier, as run.sh does.
# With FAIRe mapper 0.18.0, FAIRe-fier found 5 errors (one) and 16 errors (two); with 0.18.1, none.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo="$here/../.."
tools="$repo/tools/faire_mapper"
ck="$tools/checklist/FAIRe_checklist_v1.0.2.xlsx"
tpl="$tools/checklist/FAIRe_checklist_v1.0.2_FULLtemplate.xlsx"
run=$(cd "${1:?usage: DATA=DIR lab_controls.sh RUNDIR OUTDIR one|two}" && pwd)
out=$(mkdir -p "${2:?OUTDIR}" && cd "$2" && pwd)
variant=${3:?one or two}
d=$(cd "${DATA:?set DATA to the folder that holds the study files}" && pwd)
files="$d/fastq_file_names.txt"; [ -f "$files" ] || files="$repo/demo/daynight/fastq_file_names.txt"
py=${PYTHON:-python3 -W ignore}
mkdir -p "$out/mapper" "$out/faire"

$py - "$run/mapper/samples_prepared.xlsx" "$out/mapper/samples_lab.xlsx" "$variant" <<'PY'
import sys, openpyxl
src, dst, variant = sys.argv[1:4]
wb = openpyxl.load_workbook(src)
ws = wb.active
head = [c.value for c in ws[1]]
t, c = head.index('Sample type') + 1, head.index('Control type') + 1
words = {'field negative': 'Filtration control', 'extraction negative': 'Extraction blank', 'PCR negative': 'PCR blank'}
for r in range(2, ws.max_row + 1):
    kind = ws.cell(r, c).value
    if variant == 'one':
        ws.cell(r, t).value = words.get(kind)
    else:
        ws.cell(r, t).value = 'control' if kind else 'sample'
        ws.cell(r, c).value = words.get(kind)
if variant == 'one':
    ws.cell(1, t).value = 'Control'
    ws.delete_cols(c)
wb.save(dst)
PY

$py "$tools/faire_mapper.py" map "$out/mapper/samples_lab.xlsx" --sample_types Water --checklist "$ck" \
    --assay_type metabarcoding -o "$out/mapper/m" > "$out/map.log" 2>&1
$py "$repo/dev/faire_mapper_seames/review.py" "$out/mapper/m/crosswalk.sssom.tsv" "$here/reviewer_decisions.tsv" \
    "$out/mapper/reviewed.sssom.tsv" > /dev/null
$py "$tools/faire_mapper_apply.py" "$out/mapper/samples_lab.xlsx" --crosswalk "$out/mapper/reviewed.sssom.tsv" \
    --checklist "$ck" --template "$tpl" --assay_type metabarcoding --sample_types Water \
    --project_id West2024_DayNight --assay_name 16S_Fish,COI_Leray --utc_offset +11:00 \
    --project_values "$here/project_values.tsv" --drop_unmapped --include_review \
    --otu "$d/Day_night_16S_LCA_output.txt" --otu_assay 16S_Fish --otu_run AGRF_NovaSeq6000_SP \
    --otu_sequences "$d/Day_night_16S_ASV.fasta" \
    --otu "$d/Day_night_COI_LCA_output.txt" --otu_assay COI_Leray --otu_run AGRF_NovaSeq6000_SP \
    --otu_sequences "$d/Day_night_COI_ASV.fasta" \
    --library "$files" --library_assay 16S_Fish --library_filter 16S_Fish --library_run AGRF_NovaSeq6000_SP \
    --library "$files" --library_assay COI_Leray --library_filter COI_Leray --library_run AGRF_NovaSeq6000_SP \
    -o "$out/faire/daynight.xlsx" --log "$out/faire/daynight.log" > "$out/apply.log" 2>&1
$py "$repo/tools/fairefier/fairefier_cli.py" "$out/faire/daynight.xlsx" -o "$out/faire/ff" \
    --checklist_dir "$repo/tools/fairefier/checklist" > /dev/null 2>&1 || true
grep "lab's words" "$out/faire/daynight.log" || true
$py -c "import json, sys; d = json.load(open(sys.argv[1])); print('FAIRe-fier sampleMetadata:', d['sampleMetadata'])" \
    "$out/faire/ff/fairefier_summary.json"
