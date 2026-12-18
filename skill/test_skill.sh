#!/usr/bin/env bash
# Tests the faire-dataset skill package end to end on three demonstration sets, as an assistant would
# run it in conversation (the researcher's answers are written in here).
#   1. day-night (demo/daynight): metabarcoding, two assays, an Excel sample sheet that needs
#      corrections, methods text, primers, LCA outputs with FASTA files and a list of fastq files
#   2. khapra beetle (demo/khapra): targeted qPCR, a CSV sample table with the authors' own sample
#      types, a README as data dictionary, and results that need an assay name on each row
#   3. eelgrass (demo/eelgrass): no sample table, so one is made from the OTU table's columns and
#      the site coordinates
# Each ends with FAIRe-fier and the handover. The test checks that each workbook is written and that
# FAIRe-fier ran; the day-night workbook must pass.
# Usage: bash skill/test_skill.sh [OUTDIR]      (builds the package first; needs pandas, openpyxl,
#        pypdf, pydantic, numpy, jinja2 and pyyaml; PYTHON=... to use another Python)
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo="$here/.."
# With no OUTDIR, a new temporary folder (it used to be the current folder)
out=${1:-$(mktemp -d)}
out=$(mkdir -p "$out" && cd "$out" && pwd)
py="${PYTHON:-python3}"
SKILL_VERSION=v9.9.9 "$py" "$here/build_skill.py" "$out/dist" > /dev/null
pkg="$out/pkg"
rm -rf "$pkg" && mkdir -p "$pkg" && (cd "$pkg" && "$py" -c "import zipfile; zipfile.ZipFile('$out/dist/faire-dataset.zip').extractall()")
S="$py $pkg/faire-dataset/scripts/faire_session.py"
fail=0
# The Copilot installer: one text file that unpacks the skill, checked, and the plugin's version from the tag
inst="$out/installed"; rm -rf "$inst"
if "$py" "$out/dist/faire-dataset-installer.txt" "$inst" | grep -q "Unpacked the FAIRe dataset skill 9.9.9" \
   && "$py" "$inst/scripts/faire_session.py" --work "$out/installed_work" setup | grep -q "^Ready" \
   && grep -q '"version": "9.9.9"' "$out/dist/faire-dataset-plugin/.claude-plugin/plugin.json"; then
    echo "ok   installer: unpacks the skill, which runs; the version comes from the release tag"
else echo "FAIL installer"; fail=1; fi
check_pass() {  # session folder, label, whether FAIRe-fier must pass
    local w=$1 label=$2 must=$3
    [ -e "$w/handover/README.md" ] || { echo "FAIL $label: no handover"; fail=1; return; }
    ls "$w"/build/*_FAIRe.xlsx > /dev/null 2>&1 || { echo "FAIL $label: no workbook"; fail=1; return; }
    [ -e "$w/check/fairefier_summary.json" ] || { echo "FAIL $label: FAIRe-fier did not run"; fail=1; return; }
    if [ "$must" = pass ]; then
        "$py" -c "import json,sys; sys.exit(0 if json.load(open('$w/check/fairefier_summary.json'))['valid'] else 1)" \
            || { echo "FAIL $label: FAIRe-fier did not pass"; fail=1; return; }
    fi
    echo "ok   $label"
}

$S setup > /dev/null

echo "== 1. day-night"
D="$repo/demo/daynight"; W="$out/daynight"; rm -rf "$W"
$S --work "$W" start --assay_type metabarcoding --sample_types Water --assays 16S_Fish,COI_Leray \
    --project_id West2024_DayNight --utc_offset +11:00 > /dev/null
$S --work "$W" identify "$D"/* > /dev/null
$S --work "$W" map "$D/Day_night_Tasmania_sample_data.xlsx" > /dev/null
$S --work "$W" table set "Sample ID" --value 9B --where "Sample ID=8B" --nth 2 --reason "typing slip" > /dev/null
$S --work "$W" table add-column "Sample type" --value sample > /dev/null
$S --work "$W" table set "Sample type" --value "negative control" --where "Sample ID~^Filtration control" > /dev/null
$S --work "$W" table add-column "Control type" > /dev/null
$S --work "$W" table set "Control type" --value "field negative" --where "Sample ID~^Filtration control" > /dev/null
$S --work "$W" table add-row --cells "Sample ID=Extbl19_4" "Sample type=negative control" "Control type=extraction negative" > /dev/null
for c in "Collected by" "Filtered by" "Information:"; do $S --work "$W" table drop-column "$c" --reason notes > /dev/null; done
$S --work "$W" table add-column Country --value Australia > /dev/null
$S --work "$W" map --again > /dev/null
# a clear match the researcher accepts counts as their decision, and still does after map --again
$S --work "$W" decide Country accept > /dev/null
$S --work "$W" map --again > /dev/null
grep -q "1 decided by the researcher (1 of them clear matches accepted)" <<< "$($S --work "$W" items --all)" \
    || { echo "FAIL day-night: items does not count a clear match the researcher accepted"; fail=1; }
m=$($S --work "$W" methods "$D/methods.txt")
# the methods end with one question: the reliable values as one list, and no value to check with them
if grep -q "^ASK NOW, as ONE numbered list: the [0-9]* reliable values" <<< "$m" \
   && ! grep -q "ASK NOW, as ONE question" <<< "$m" && ! grep -q "Also found, to check" <<< "$m"; then
    echo "ok   day-night: methods asks about the reliable values as one list, on their own"
else echo "FAIL day-night: methods does not ask about the reliable values on their own"; fail=1; fi
$S --work "$W" method-decide accept --all-reliable --except 9 > /dev/null
m=$($S --work "$W" method-decide reject --row 9)
grep -q "^ASK NOW, as ONE numbered list: the [0-9]* short, clear values to check" <<< "$m" \
    || { echo "FAIL day-night: after the reliable values, the short values to check do not come as a second list"; fail=1; }
m=$($S --work "$W" method-decide accept --all-simple)
grep -q "^ASK NOW, as ONE question" <<< "$m" \
    || { echo "FAIL day-night: after the two lists, method-decide does not ask one question at a time"; fail=1; }
grep -q "samp_size =" <<< "$(sed -n '/short, clear values/,/^Ask:/p' <<< "$($S --work "$W" method-items --all)")" \
    && { echo "FAIL day-night: a commonly confused term (samp_size) was in the short list"; fail=1; }
# a term takes one value: two alternatives come as one question, and a second accepted row stops
X="$out/daynight_clash"; rm -rf "$X"; cp -r "$W" "$X"
first=$($S --work "$X" method-items 2>/dev/null | sed -n '/ASK NOW, as ONE question with these options/,/^[0-9]* more/p' | grep -o "row [0-9]*" | head -2 | tr -d 'row ')
if [ "$(wc -w <<< "$first")" -eq 2 ]; then
    read -r r1 r2 <<< "$(tr '\n' ' ' <<< "$first")"
    $S --work "$X" method-decide accept --row "$r1" > /dev/null
    second=$($S --work "$X" method-decide accept --row "$r2") || true
    if grep -q "STOPPED: .* already has a value, from row $r1" <<< "$second"; then
        echo "ok   day-night: alternatives for one term come as one question, and a second value is refused"
    else echo "FAIL day-night: a second value for one term was accepted"; fail=1; fi
else echo "FAIL day-night: no question with alternatives for one term ($first)"; fail=1; fi
$S --work "$W" primers-use pp_1152ed015a --assay 16S_Fish > /dev/null
$S --work "$W" primers-use pp_2bd38e4e28 --assay COI_Leray > /dev/null
$S --work "$W" set annealingTemp 54 --assay 16S_Fish --source "methods Table 1" > /dev/null
$S --work "$W" set annealingTemp 46 --assay COI_Leray --source "methods Table 1" > /dev/null
$S --work "$W" set project_contact katrina.west@example.org > /dev/null
$S --work "$W" set recordedBy "Tyson Jones | Olivia Johnson | Ella Clausius" > /dev/null
$S --work "$W" set env_broad_scale "marine biome [ENVO:00000447]" > /dev/null
# a value the researcher gave is kept when a pair is chosen again (then put back as the pair has it)
fwd=$(awk -F'\t' '$1=="pcr_primer_forward" && $3=="16S_Fish" {print $2}' "$W/values.tsv")
$S --work "$W" set pcr_primer_forward ACGTACGTACGT --assay 16S_Fish > /dev/null
again=$($S --work "$W" primers-use pp_1152ed015a --assay 16S_Fish)
if grep -q "Kept the values the researcher gave" <<< "$again" \
   && awk -F'\t' '$1=="pcr_primer_forward" && $3=="16S_Fish" {exit $2=="ACGTACGTACGT" ? 0 : 1}' "$W/values.tsv"; then
    echo "ok   day-night: primers-use keeps a value given with set"
else echo "FAIL day-night: primers-use replaced a value given with set"; fail=1; fi
$S --work "$W" set pcr_primer_forward "$fwd" --assay 16S_Fish --source "primer reference table, as chosen" > /dev/null
$S --work "$W" set env_local_scale "marine subtidal rocky reef [ENVO:01000150]" > /dev/null
$S --work "$W" set env_medium "ocean water [ENVO:00002149]" > /dev/null
# ENVO: the search finds dust first for env_medium, and set refuses an identifier that names another class
$S --work "$W" envo dust --term env_medium --limit 3 | sed -n 2p | grep -q "^ENVO:00002008  dust " \
    || { echo "FAIL day-night: envo search"; fail=1; }
if $S --work "$W" set env_medium "dust [ENVO:00002221]" > /dev/null 2>&1; then
    echo "FAIL day-night: set took a mismatched ENVO identifier"; fail=1
fi
$S --work "$W" set targetTaxonomicAssay Actinopterygii --assay 16S_Fish > /dev/null
$S --work "$W" set targetTaxonomicAssay Metazoa --assay COI_Leray > /dev/null
$S --work "$W" set neg_cont_0_1 1 > /dev/null
$S --work "$W" set pos_cont_0_1 0 > /dev/null
mand=$($S --work "$W" gaps)   # metabarcoding always uses PCR: apply mapping writes pcr_0_1, so it is not asked
! grep -q "pcr_0_1" <<< "$mand" || { echo "FAIL day-night: gaps asks for pcr_0_1 in a metabarcoding study"; fail=1; }
gaps=$($S --work "$W" gaps --recommended)   # the optional terms offered as one checklist
grep -q "samp_vol_we_dna_ext:" <<< "$gaps" || { echo "FAIL day-night: gaps --recommended misses samp_vol_we_dna_ext"; fail=1; }
! grep -q "probeReporter" <<< "$gaps" || { echo "FAIL day-night: gaps --recommended lists qPCR probe terms"; fail=1; }
$S --work "$W" set samp_vol_we_dna_ext 500 --source "methods: half of each 1 L filter was extracted" > /dev/null
$S --work "$W" set samp_vol_we_dna_ext_unit mL > /dev/null
# taxa the researcher leaves out (likely contaminants, say) come out of a copy of the OTU table, in a
# session of its own so the workbook below keeps every taxon
X="$out/daynight_droprows"; rm -rf "$X"
$S --work "$X" start --assay_type metabarcoding --assays 16S_Fish --project_id DropRows > /dev/null
dropped=$($S --work "$X" table drop-rows --file "$D/Day_night_16S_LCA_output.txt" --where 'genus~^(Trachinops|Notolabrus)$' \
    --reason "taxa left out")
if grep -q "9 row(s) removed" <<< "$dropped" \
   && ! cut -f6 "$X/table/Day_night_16S_LCA_output_corrected.txt" | grep -qx -E "Trachinops|Notolabrus" \
   && grep -q "9 row(s) removed" "$X/table/corrections.tsv"; then
    echo "ok   day-night: drop-rows removes taxa from a copy of an OTU table, and logs it"
else echo "FAIL day-night: drop-rows"; fail=1; fi
if $S --work "$X" table drop-rows --file "$D/Day_night_16S_LCA_output.txt" > /dev/null 2>&1; then
    echo "FAIL day-night: drop-rows ran without --where"; fail=1
fi
dn_build=(build
    --otu "$D/Day_night_16S_LCA_output.txt" assay=16S_Fish run=AGRF_NovaSeq6000_SP sequences="$D/Day_night_16S_ASV.fasta"
    --otu "$D/Day_night_COI_LCA_output.txt" assay=COI_Leray run=AGRF_NovaSeq6000_SP sequences="$D/Day_night_COI_ASV.fasta"
    --library "$D/fastq_file_names.txt" assay=16S_Fish filter=16S_Fish run=AGRF_NovaSeq6000_SP
    --library "$D/fastq_file_names.txt" assay=COI_Leray filter=COI_Leray run=AGRF_NovaSeq6000_SP)
$S --work "$W" "${dn_build[@]}" > /dev/null
# not asked for (above) because the build writes it: check that it did
grep -q "pcr_0_1 = 1, as metabarcoding amplifies DNA by PCR" "$W/build/apply_mapping_log.txt" \
    || { echo "FAIL day-night: the build did not write pcr_0_1 = 1"; fail=1; }
nxt=$($S --work "$W" check | tail -1) || true
grep -q "^NEXT: Step 7: sense-check" <<< "$nxt" || { echo "FAIL day-night: check does not end with the next step ($nxt)"; fail=1; }
# FAIRe remove taxa: the sense check numbers the taxa to consider removing; the first chosen goes from the
# final tables (not the raw ones), is listed in Taxa removed, and is removed again when the workbook is built again
$S --work "$W" sense-check > "$out/daynight_sense.txt"
if grep -qE "^ +1\. " "$out/daynight_sense.txt" && $S --work "$W" remove-taxa --pick 1 > "$out/daynight_removed.txt" \
   && $S --work "$W" "${dn_build[@]}" > "$out/daynight_rebuild.txt" && grep -q "Removed again the 1 taxa" "$out/daynight_rebuild.txt" \
   && "$py" - "$W"/build/*_FAIRe.xlsx <<'PY'
import sys, openpyxl
wb = openpyxl.load_workbook(sys.argv[1], read_only=True)
rows = [r for r in wb['Taxa removed'].iter_rows(values_only=True) if any(r)]
sys.exit(0 if len(rows) >= 2 else 1)
PY
then echo "ok   day-night: remove-taxa takes a chosen taxon out of the final tables, and again at the next build"
else echo "FAIL day-night: remove-taxa"; cat "$out/daynight_sense.txt" "$out/daynight_removed.txt" 2>/dev/null | tail -20; fail=1; fi
$S --work "$W" check > /dev/null || true
# convert check says what each conversion needs before any runs: NCBI a field that tells the replicate
# samples apart, ENA a centre name; the Darwin Core archive and QIIME 2 are ready
$S --work "$W" convert check --mandatory_fill "not collected" > "$out/daynight_check.txt"
grep -q "gbif: GBIF or OBIS (Darwin Core): ready" "$out/daynight_check.txt" \
    && grep -q "qiime: QIIME 2: ready" "$out/daynight_check.txt" \
    && grep -q "ncbi: NCBI (BioSample and SRA): needs" "$out/daynight_check.txt" \
    && grep -q "identical attributes" "$out/daynight_check.txt" \
    && grep -q "ena: ENA (samples): needs" "$out/daynight_check.txt" \
    || { echo "FAIL day-night: convert check"; cat "$out/daynight_check.txt"; fail=1; }
# Conversions: the Darwin Core archive, ENA samples and QIIME 2 metadata are written; NCBI stops,
# as these replicate samples have identical BioSample attributes, and says so.
$S --work "$W" convert gbif --licence CC-BY-4.0 --given_name Katrina --surname West > /dev/null
$S --work "$W" convert ena --center_name "Example University" > /dev/null
$S --work "$W" convert qiime > /dev/null
if $S --work "$W" convert ncbi --mandatory_fill "not collected" > "$out/ncbi.txt"; then
    echo "FAIL day-night: NCBI should stop on identical BioSamples"; fail=1
elif ! grep -q "identical BioSample attributes" "$out/ncbi.txt"; then
    echo "FAIL day-night: NCBI stopped for another reason"; cat "$out/ncbi.txt"; fail=1
fi
for f in gbif/dwca.zip ena/samples.xml qiime/out/West2024_DayNight_16S_metadata.tsv; do
    [ -s "$W/convert/$f" ] || { echo "FAIL day-night: no convert/$f"; fail=1; }
done
$S --work "$W" summary > /dev/null
[ -s "$W/handover/convert/gbif/dwca.zip" ] || { echo "FAIL day-night: conversions not in the handover"; fail=1; }
check_pass "$W" day-night pass
"$py" - "$W"/build/*_FAIRe.xlsx <<'PY' || { echo "FAIL day-night: samp_vol_we_dna_ext not in the workbook"; fail=1; }
import sys, openpyxl
rows = list(openpyxl.load_workbook(sys.argv[1], read_only=True)['sampleMetadata'].iter_rows(values_only=True))
head = next(r for r in rows if r and r[0] == 'samp_name')
vals = {str(r[head.index('samp_vol_we_dna_ext')]) for r in rows[rows.index(head) + 1:] if r and r[0]}
sys.exit(0 if vals == {'500'} or vals == {'500.0'} else 1)
PY

echo "== 2. khapra beetle (qPCR)"
K="$repo/demo/khapra"; W="$out/khapra"; rm -rf "$W"
$S --work "$W" start --assay_type targeted --sample_types Air,Other --project_id khapra_eDNA \
    --date_order dmy --assays FURUIFranklin,FURUIViiA7,OLSONFranklin,OLSONViiA7 > /dev/null
$S --work "$W" map "$K/Sample_metadata.csv" --dictionary "$K/Trujillo_Gonzalez_et_al_2022_README.txt" > /dev/null
$S --work "$W" table add-column Category --value sample > /dev/null
$S --work "$W" table set Category --value "negative control" --where "sample type=Field control" > /dev/null
$S --work "$W" table set Category --value "positive control" --where "sample type~^(eDNA Positive control|Specimen)$" > /dev/null
$S --work "$W" map --again > /dev/null
$S --work "$W" decide "sample type" reject > /dev/null
$S --work "$W" decide Category change samp_category > /dev/null
$S --work "$W" decide "Extraction technique" change nucl_acid_ext_kit > /dev/null
$S --work "$W" table add-column assay_name --file "$K/Amplification_data_khapra_05012022_dryad.csv" \
    --template "{Assay}{machine}" > /dev/null
$S --work "$W" set pcr_0_1 1 > /dev/null
$S --work "$W" set amp_vis_method qPCR > /dev/null
$S --work "$W" build --amp "$K/Amplification_data_khapra_05012022_dryad.csv" assay_column=assay_name > /dev/null
$S --work "$W" check > /dev/null || true
# convert check: only the Darwin Core archive suits a targeted study, and the empty mandatory terms come first
$S --work "$W" convert check > "$out/khapra_check.txt"
grep -q "^First: .* mandatory term" "$out/khapra_check.txt" \
    && grep -q "ncbi: NCBI (BioSample and SRA): not for this study" "$out/khapra_check.txt" \
    && grep -q "qiime: QIIME 2: not for this study" "$out/khapra_check.txt" \
    && ! grep -q "gbif: GBIF or OBIS (Darwin Core): not for this study" "$out/khapra_check.txt" \
    || { echo "FAIL khapra: convert check"; cat "$out/khapra_check.txt"; fail=1; }
# Mandatory terms are left for the researcher, so convert refuses, names them, and says why
if $S --work "$W" convert gbif > "$out/khapra_convert.txt" 2>&1; then echo "FAIL khapra: converted with mandatory terms empty"; fail=1; fi
grep -q "need at least every mandatory FAIRe term" "$out/khapra_convert.txt" && grep -q "recordedBy" "$out/khapra_convert.txt" \
    || { echo "FAIL khapra: convert did not say which mandatory terms are empty"; cat "$out/khapra_convert.txt"; fail=1; }
[ ! -e "$W/convert/gbif" ] || { echo "FAIL khapra: a conversion was written"; fail=1; }
# the sense check: negative controls that amplified are flagged, and the page goes in the handover
$S --work "$W" sense-check > "$out/khapra_sense.txt"
grep -q "check (qPCR): .*negative controls amplified" "$out/khapra_sense.txt" && ls "$W"/sense/*_sense_check.html > /dev/null \
    || { echo "FAIL khapra: sense check"; cat "$out/khapra_sense.txt"; fail=1; }
$S --work "$W" summary > /dev/null
ls "$W"/handover/*_sense_check.html > /dev/null 2>&1 || { echo "FAIL khapra: the sense check is not in the handover"; fail=1; }
check_pass "$W" khapra ran

echo "== 3. eelgrass (no sample table)"
E="$repo/demo/eelgrass"; W="$out/eelgrass"; rm -rf "$W"
$S --work "$W" start --assay_type metabarcoding --sample_types Water --assays COI_Leray --project_id Trask_eelgrass \
    > /dev/null
$S --work "$W" new-table "$E/Final_ASVTable_withTaxonomy_Filtered.csv" \
    --split '(?P<Code>[A-Z]+[0-9]*)-(?P<Replicate>[0-9]+)' --join "$E/Site_coordinates.csv" --on 'Code=Code' > /dev/null
$S --work "$W" table set Site --value "Wreck Cove" --where "Code=WRK02" > /dev/null
$S --work "$W" table set Latitude --value 44.60293333 --where "Code=WRK02" > /dev/null
$S --work "$W" table set Longitude --value -63.51615 --where "Code=WRK02" > /dev/null
$S --work "$W" table rename-column Site --value "Site name" > /dev/null
$S --work "$W" table add-column Date --value "2019-07/2019-09" > /dev/null
$S --work "$W" table set Date --value "2023-06/2023-10" --where "Code~^(ASB|CHB|LIN|MIR|CHT|NOR|ESB)$" > /dev/null
$S --work "$W" table add-column "Sample type" --value sample > /dev/null
$S --work "$W" map --dictionary "$E/Dryad_README.md" > /dev/null
$S --work "$W" decide Code reject > /dev/null
$S --work "$W" decide Replicate leave-out > /dev/null
$S --work "$W" decide "Site name" change geo_loc_name > /dev/null
$S --work "$W" set pcr_0_1 1 > /dev/null
$S --work "$W" build --otu "$E/Final_ASVTable_withTaxonomy_Filtered.csv" run=run_unknown stage=final > /dev/null
$S --work "$W" check > /dev/null || true
$S --work "$W" summary > /dev/null
check_pass "$W" eelgrass ran
# Replicate, left out in the review, is not in the workbook; Code, rejected, is kept under its own name
"$py" - "$W" <<'PY' || { echo "FAIL eelgrass: leave-out"; fail=1; }
import glob, sys
from openpyxl import load_workbook
ws = load_workbook(glob.glob(sys.argv[1] + '/build/*_FAIRe.xlsx')[0], read_only=True)['sampleMetadata']
heads = {str(v).strip() for row in ws.iter_rows(max_row=6, values_only=True) for v in row if v}
sys.exit(0 if 'Replicate' not in heads and 'Code' in heads else 1)
PY

[ $fail = 0 ] && echo "All passed. Outputs in $out" || { echo "Some tests failed. Outputs in $out"; exit 1; }
