# FAIRe sense check

A one-page look at a FAIRe workbook before the data go to a repository. It draws the data in a few
small pictures and lists the things that look wrong, so that a large mistake shows at a glance:
samples plotted on land, a date in the future, reads in a negative control, a Cq value above the
number of cycles run. It sits beside FAIRe-fier, which checks each value against the checklist.

```
python faire_sense_check.py WORKBOOK.xlsx -o sense_check.html --flags flags.tsv --pdf sense_check.pdf
```

- **The page** is a single HTML file with no web requests, so it opens offline and can be attached
  or archived. It follows the reader's light or dark setting. Hovering over a mark names the samples
  behind it; clicking it opens the chart's table at their rows, with the row numbers and column
  letters of the workbook's sheets.
- **The PDF** (`--pdf`, needs WeasyPrint) is the flags and pictures laid out for A4, without the
  tables behind them. Printing the page from a browser gives the same layout.
- **The flags** (`--flags`) are a tab-separated table of level, area and message.
- **The taxa to consider removing** (`--candidates`) are a tab-separated table of the taxa in the
  final OTU tables from people, pets or farm animals (matched by genus, so an ASV named only *Bos* is
  listed), and those with reads in negative controls: otu_sheet, assay, seq_id, taxon, why, reads in
  samples, reads in negative controls, and suggested (yes for the first two kinds; no for a taxon in
  controls and in samples, as removing it is a choice about the analysis). Nothing is removed here.

## Removing taxa

`faire_remove_taxa.py` takes the taxa a researcher chooses out of the final tables (otuFinal and its
taxaFinal) and keeps them in the raw tables, so the record of what was sequenced stays complete. A
sheet, *Taxa removed*, lists each one with its reason and reads, and screen_contam_method says what
was done (or gives the researcher's own words with `--method`).

```
python faire_remove_taxa.py WORKBOOK.xlsx -o OUT.xlsx --remove candidates.tsv   # rows with remove = yes
python faire_remove_taxa.py WORKBOOK.xlsx -o OUT.xlsx --taxa 'Homo, Bos'          # every ASV of these
```

Some names on the list can be real detections (dingoes and wild dogs, feral pigs, cattle in a farmed
catchment), so nothing is removed unless the researcher chooses it. It needs only openpyxl. A workbook
of about two million cells (the full day-night study) takes about half a minute, most of it opening
and saving the file.

The HTML needs only pandas, numpy and openpyxl, so the web page runs it in the browser (Pyodide).

## Where it runs

| Platform | How |
|---|---|
| Galaxy | This tool: the page, the flags, the taxa to consider removing and (optionally) the PDF. *FAIRe remove taxa* takes the chosen ones out |
| Web page | Step 5, *Sense check*, after FAIRe-fier: the page in place, with downloads, and a checklist of taxa to remove |
| Shiny app | *2. Check*, *Sense check*: the page in place, with downloads (PDF when WeasyPrint is installed), and a checklist of taxa to remove |
| AI assistant | `faire_session.py sense-check`, after `check`; the page goes in the handover zip. It lists the taxa to consider removing, and the assistant removes the chosen ones from a copy of the OTU table (`table drop-rows`) |

## What it shows

| Panel | What it shows | Flags it raises |
|---|---|---|
| What to look at | The flags, most serious first | |
| Where the samples were taken | Map of the positions, samples and controls (for qPCR, detected and not detected), with a locator map for small areas | Coordinates missing, out of range, at 0, 0 or apparently swapped; samples described as marine that plot more than 10 km inland, or land and freshwater samples more than 10 km out to sea (problem past 25 km). Positions given as a missing value (*missing: restricted access*) are a note |
| When the samples were taken | Samples per day, month or year | Dates in the future or before 1970; samples with no date; samples dated by a period |
| Samples and controls | Samples, positions and controls by type | No controls; no negative controls; a few positions with one sample where most have more |
| Measured values | Each numeric FAIRe term of the sample sheet | Values that cannot be right (negative depth, volume of zero) or are unusual |
| Links between the sheets | Sample names across sampleMetadata, the OTU tables, experimentRunMetadata and ampData | Columns or libraries for samples not in the sample sheet; samples with no reads |
| Reads per sample | One column per sample, then the controls | Samples with no reads, or under a tenth of the median |
| Controls with reads | Each control with reads, its type and its main taxa | Controls with reads, and taxa found in controls but in no sample |
| What was detected | Reads by class, and the share named at each rank | Under half of the reads in the assay's target group; reads of people or domestic animals |
| qPCR | Cq values for samples, negative and positive controls, with the cycles run | Cq above the cycles run; negative controls that amplified; positive controls that did not |
| What GBIF or OBIS would receive | Records, records with a sequence, taxon names | |
| How complete | Terms with a value, by sheet and requirement level | |

Three levels: **Problem** (cannot be right), **Check** (worth a look; may be fine) and **Note**. The
thresholds are in the script, near the top or in the panel that uses them. The coastline is Natural
Earth's 1:50 million land (public domain), cut to 0.01 degrees (`data/ne_50m_land.json.gz`, made by
`dev/faire_sense_check/make_coastline.py`). At that scale bays, estuaries and small islands are rough,
so only positions more than 10 km on the wrong side are flagged.

## Galaxy

The tool needs its own BioContainers image: WeasyPrint, for the PDF, brings drawing libraries that
the other Python tools do not need (`python dev/check_requirements.py --targets`, set *sense_check*).
Galaxy cleans HTML outputs unless an administrator allows the tool; the charts are plain SVG and
still show, and the PDF shows the same pictures.

## History

- 0.2.1 (14 December 2026): a samp_category that is not one of FAIRe's values (a missing-value term such as
  "not applicable: control sample", say) is flagged to check, and such a row with a neg_cont_type or
  pos_cont_type counts as that kind of control.
- 0.2.0 (13 December 2026): from the prototype of 25 November 2026 (pull request #49) to a tool in
  Galaxy, the web page, the Shiny app and the AI assistant. A PDF copy, laid out for print; positions
  withheld with a missing value are a note; the workbook's name can be given (`--name`).

## Not yet done

- Checking the country in geo_loc_name against the coordinates (needs country outlines).
- Flagging records of threatened species or biosecurity detections at exact coordinates.
- Checking names against GBIF or WoRMS, and marine or freshwater taxa against the environment.
