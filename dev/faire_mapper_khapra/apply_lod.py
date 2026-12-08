"""Apply the authors' detection rule to the khapra beetle workbook, after apply mapping.

The workbook tool counts a sample as detected for an assay when any replicate amplified, as the
paper's Table 2 does. The authors have since advised that amplification past the Ct at the limit of
detection (48.17 for the Olson assay, 40.78 for the Furui assay) was found by sequencing to be
artefact (A. Trujillo-Gonzalez, pers. comm., December 2026). This script sets detected_notDetected to
0 for each sample and assay whose only amplification is past that Ct. ampData keeps every reaction
and its measured Cq, so the published data are unchanged and the change can be traced.

The Franklin runs used the ViiA 7's limits (the Franklin could not run standard curves), so the same
Ct applies to each primer pair on both machines.

Usage: python apply_lod.py WORKBOOK.xlsx RESULTS.csv OUT.xlsx
  RESULTS.csv: the results as prepare_results.py writes them (with assay_name)
"""

import sys

import pandas as pd
from openpyxl import load_workbook

LOD_CT = {'Olson': 48.17, 'Furui': 40.78}

src, results, out = sys.argv[1:4]
df = pd.read_csv(results, dtype=str, keep_default_na=False)
df['cq'] = pd.to_numeric(df['Cq'], errors='coerce')
df['amplified'] = df['cq'] > 0
df['lod'] = df['assay_name'].map(lambda a: next(v for k, v in LOD_CT.items() if a.startswith(k)))
df['within'] = df['amplified'] & (df['cq'] <= df['lod'])
by = df.groupby(['Sample ID', 'assay_name']).agg(any_amp=('amplified', 'any'), any_within=('within', 'any'))
past_only = {(str(s).strip(), a) for (s, a), r in by.iterrows() if r.any_amp and not r.any_within}

wb = load_workbook(src)
ws = wb['sampleMetadata']
head_row = next(r for r in range(1, 10) if any(c.value == 'samp_name' for c in ws[r]))
cols = {c.value: c.column for c in ws[head_row] if c.value}
changed = {}
for r in range(head_row + 1, ws.max_row + 1):
    samp = str(ws.cell(r, cols['samp_name']).value or '').strip()
    for (s, a) in past_only:
        col = cols.get(f'detected_notDetected_{a}')
        if s == samp and col and str(ws.cell(r, col).value).strip() == '1':
            ws.cell(r, col).value = 0
            changed.setdefault(a, []).append(samp)
wb.save(out)
total = sum(len(v) for v in changed.values())
print(f'detected_notDetected set to 0 for {total} sample and assay pairs whose only amplification is past the '
      f'Ct at the limit of detection: ' + ', '.join(f'{a} {len(v)}' for a, v in sorted(changed.items())))
