# FAIRe sense check: development files

The sense check itself is `tools/faire_sense_check/` (see its README). Here:

- `test_sense_check.py`: small workbooks with one of each problem, a qPCR one and a clean one, and
  the flags each should raise. `python dev/faire_sense_check/test_sense_check.py`
- `run_demos.sh OUTDIR`: builds the four demonstration workbooks with their pipelines and runs the
  sense check on each.
- `make_coastline.py`: makes `tools/faire_sense_check/data/ne_50m_land.json.gz` from Natural Earth.

What it found on the four demonstration sets (25 November 2026):

| Set | Problems | Checks | What stood out |
|---|---|---|---|
| Day/night (`demo/daynight`, 150 ASVs per assay) | 0 | 3 | COI: 28% of reads in the target group (Metazoa); 20,000 reads of *Homo sapiens* |
| SEA-MES (Fish16S) | 0 | 2 | All 7 field negatives in the curated table have fish reads, up to 146,000 |
| Khapra beetle (qPCR) | 2 | 5 | Cq values above the cycles run in both ViiA 7 assays; negative controls amplified in all four assays |
| Eelgrass (with sequences) | 0 | 2 | The North River field control (NOR-C) has 84 reads of *Polydora cornuta* |
