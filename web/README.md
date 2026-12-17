# FAIRe workbook builder: the web page

A web page that runs the FAIRe mapper, FAIRe-fier and the converters written in Python inside your
web browser. There is nothing to install, and your files stay on your computer: the page runs Python
in the browser with [Pyodide](https://pyodide.org), and nothing you load is sent anywhere.

**Open it at <https://fair-edna.github.io/FAIRe-Galaxy/>.** The first visit downloads Python and its
packages (about 25 MB), so it takes up to a minute to start; your browser keeps a copy for later
visits. To try it first, press *Use the SEA-MES example*.

## What it does

The page takes you through six steps, and each step says what to do:

1. **Your files.** Build a workbook from your files, check a FAIRe workbook you already have, or
   download a blank FAIRe template.
2. **Map sample information.** Say what kind of study it is, then accept, change or reject the
   FAIRe term proposed for each column of your sample table.
3. **Methods and project.** Find the primers and other method details in your methods, then give
   the values for the whole project, including any mandatory terms still missing.
4. **Add DNA results and build the workbook**, from your OTU or ASV tables or your qPCR or ddPCR
   results.
5. **Check and download.** FAIRe-fier checks the workbook, with a box to correct each finding on the
   page, and the sense check draws your data in a few pictures and lists what looks wrong.
6. **Export** for GBIF or OBIS (Darwin Core), NCBI (BioSample and SRA), ENA (samples) and QIIME 2.

Hover over a FAIRe term to see its definition, or open *FAIRe terms and resources* in the header to
search the checklist.

It does not include FAIRe-ator or FAIRe2MDT (written in R), edna2obis (it looks names up in WoRMS and
GBIF with packages that do not run in a browser), ENA experiments and runs (they need ENA's receipt
for the samples), or *Review matches with a language model*. Use Galaxy or the Shiny app for these.

<details>
<summary><b>Each step in detail</b></summary>

The page follows the FAIRe mapper's steps, then checks and exports the workbook:

1. **Your files.** Three ways to start: build a workbook from your files, check a FAIRe workbook you
   already have (straight to steps 5 and 6), or download a blank FAIRe template (the checklist's full
   template; FAIRe-ator, in Galaxy and the Shiny app, makes one with only your terms). For your files,
   it works out what each is (*Prepare files*), and *Use it as* lets you change it, which changes
   where the file is offered. *Preview* shows the first rows of a table, or lines of a text, so you
   can check its layout. qPCR or ddPCR results make the study a targeted one.
2. **Map sample information.** *About your study* comes first: the assay type and sample types, which
   decide the FAIRe terms, what step 3 looks for and which results step 4 asks for. Then you review the proposed matches on the page: Accept, Change, Reject
   (kept under your own heading) or Leave out (dropped from the workbook). *What the decisions do*
   explains each, and each decision says what it will do to the column; it writes the same review sheet as Galaxy, which you can download.
   The mapper's calls are counted and coloured above the table: review (coral), no match (grey) and accept (green).
   An earlier review sheet, from the page, Galaxy or the Shiny app, carries its decisions over: add it in
   step 1 or with *Add one* here. *Download this review sheet*, below the table, keeps your decisions.
3. **Methods and project**, in three parts in order: *Find primers* and choose the pairs, then
   *Find method details* and decide on each value: Accept, Change (to correct it) or Reject, as in
   step 2 (those marked *accept* are set to Accept; each env_ term's ENVO classes are one list, with
   *None of these* chosen until you pick one, and the chosen class's ENVO definition and its sentence below it; a number whose unit the search did not find has a box for the unit; the values
   to review come first, and those the search accepted are folded below them), then the
   values for the whole project. There, the
   mandatory terms still missing are listed first (the table of values is folded under *See the data you have selected*), for each assay where a term is an assay's, each with
   a box to give its value in place (one at a time, or all at once); boxes
   for terms with a list offer FAIRe's values; and values for a sample term are in their own group,
   *For every sample*, each with a choice of rows: every sample including controls, the samples only,
   or none (you give it in your sample sheet). A number with no unit is listed with the missing terms.
   A value you give or change here, or correct in step 5, is yours: adding the pairs or method details
   again does not replace it, and the page says which values it kept.
   *Download these values* and *Add values from a file* keep the values for another time, in the
   tab-separated layout Galaxy and the Shiny app use.
4. **Add DNA results and build the workbook.** A metabarcoding study gives its OTU or ASV tables
   (each with its stage, assay and run, and a taxonomy table if separate) and a sequencing run report;
   a targeted study gives its qPCR or ddPCR results, with the column that names each reaction's assay.
   The assays in that column are the study's assays (in step 3, one primer pair can go under several
   of them, separated by commas). Each table is offered only the files used as that kind in step 1.
5. **Check and download.** The workbook is shown first, with its download button. FAIRe-fier's
   findings and the warnings from building the workbook are in one list, each with a box to correct
   it where it is shown. The page changes the workbook's cells and checks it again. A value for the
   project, or for every sample or library, also joins the project values in step 3; a value for one
   sample is made again each time the workbook is built; a UTC offset for the dates builds it again.
   Where several samples lack a value for a term that can credibly share one (the other samples share
   a value, or none has one), they get one box, with the shared value offered. A box for a term with a
   list of values offers FAIRe's values and the missing-value terms, and the boxes for env_broad_scale,
   env_local_scale and env_medium search ENVO as you type (the tools' `faire_vocab.py`, with the ENVO
   release in `tools/faire_mapper/envo/`), with the options *Find method details* found in the methods
   as buttons above the search. Warnings from building name their term; an ENVO value whose label and
   identifier disagree offers the class the label names, in one click. To correct the workbook in Excel instead, download it and check the
   corrected copy with *Check a corrected copy of the workbook*.
   With each check, the *sense check* draws the data in a few pictures (where and when the samples
   were taken, reads per sample, controls with reads, what was detected, qPCR) and lists what looks
   wrong. Its counts and download sit beside the workbook's; the page shows below FAIRe-fier's findings,
   and opens in a new tab to print or save as PDF. Above it, *Taxa to remove from the final tables*
   lists the taxa from people, pets or farm animals and those with reads in negative controls, none
   ticked: the ones ticked, or named, go from the final tables (FAIRe remove taxa) and stay in the raw
   tables, and are removed again after each new build.

*FAIRe terms and resources*, in the header, opens every term of the checklist, searchable, with its
definition, whether it is needed, its format and allowed values (with an ENVO search for the env_
terms), and links to the FAIRe guidelines and other resources. Clicking a term's name anywhere on the
page opens it there.

Hovering over a FAIRe term (or tabbing to it) shows its definition from the checklist. The next step
is always a violet button, at the end of the step you finish and in the step list beside the page.
6. **Export**, grouped by where the files go. Biodiversity databases: a Darwin Core Archive for GBIF
   or OBIS (FAIRe to Darwin Core); for a workbook with more than one assay, *Assays to publish* lets
   you leave some out, and a targeted study can leave out its absences. Sequence archives: NCBI
   BioSample and SRA tables, and ENA sample XML. Analysis: QIIME 2 metadata and manifests. SRA and
   QIIME 2 are shown for metabarcoding studies only.

</details>

## For developers

<details>
<summary><b>How it stays in step with the tools, its files, running it locally and publishing it</b></summary>

### How it stays in step with the tools

The page runs the tools' own scripts from `tools/`, with the same arguments as their Galaxy wrappers
and the Shiny app (`engine.py` has one function for each step). At each release, the workflow
`.github/workflows/web.yaml` rebuilds the page from that release's tools and publishes it, so it
always runs the latest release. The page shows the FAIRe mapper and FAIRe-fier versions at the foot
of step 5.

On a pull request that changes these tools or the page, `.github/workflows/web_test.yaml` runs
`test_engine.py`: the SEA-MES example through every step, in ordinary Python with the same package
versions as the page. A tool change that would break the page fails there.

The page uses Pyodide's packages, which can be newer than those the Galaxy tools use (pandas 3.0 in
the page, 2.2 in Galaxy). The tests for both pass on the SEA-MES example, and a workbook built in
the page matched one built in ordinary Python cell for cell.

### Files

| File | What it is |
|---|---|
| `index.html` | The page |
| `worker.js` | Runs Python and the tools in the background, so the page stays responsive |
| `engine.py` | One function for each step, which runs the tool's script with its Galaxy arguments |
| `build_site.py` | Builds the site: the page, a zip of the tools, openpyxl and pypdf, and the SEA-MES example |
| `test_engine.py` | Runs the SEA-MES example through every step |
| `requirements.txt` | The package versions for `test_engine.py`, the same as the page's |

### Running it on your own computer

```bash
python web/build_site.py _site
cd _site && python -m http.server 8000
```

Then open <http://localhost:8000> in your web browser. Pyodide loads from its website, so this needs
an internet connection the first time.

### Publishing it

GitHub Pages must be turned on once: in the repository's *Settings > Pages*, set *Source* to
*GitHub Actions*. After that, each published release updates the page. To update it between releases,
run the *Web page* workflow from the *Actions* tab.

</details>
