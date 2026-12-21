<!-- The full guide. The help of every FAIRe tool in Galaxy gives a short version and links here
(@HELP_FAIRE_GUIDE@ in each tool folder's faire_guide.xml, copied from dev/faire_guide/faire_guide.xml
by dev/faire_guide/sync.py); until mapper 0.17.0 it held this text in full. Reviewed by Oliver Berry,
4 November 2026; reworded in fuller sentences, 7 November 2026; quick start added, 26 November 2026. -->

# Using the FAIRe tools in Galaxy

The FAIRe tools guide you through each step. Every form explains its fields, and each result tells
you what to do next. You don't need to read this whole page to get started: the quick start below is
enough.

## Quick start

<p align="center">
<img src="images/faire_quick_start.svg" width="100%" alt="Four steps from left to right. 1, You bring: your sample table, methods text, and OTU and taxonomy tables or qPCR results, or nothing yet if you start from a blank template. 2, The tools guide you: help on every form, suggested matches for you to review, problems listed and highlighted, fix then check again. 3, You get: a checked FAIRe workbook and files formatted for each repository. 4, Then you upload to NCBI or ENA for sequence data, to GBIF or OBIS for species records, or analyse in QIIME 2.">
</p>

### Where to start

| What you have | Start with | What it does |
| --- | --- | --- |
| No metadata yet, or you are planning a study | **FAIRe-ator** | Makes a blank template for you to fill in |
| Your own sample table, with OTU and taxonomy tables or qPCR results | **FAIRe mapper** | Builds the FAIRe workbook from your files |
| A FAIRe workbook | **FAIRe-fier** | Checks it and shows you what to fix |

Search Galaxy's tool panel for *FAIRe* or *edna2obis* to find the tools. Once your workbook passes
FAIRe-fier, choose the conversion tool for where your data are going (see *Which tool for which
destination* below). The tools write the files, and you upload them yourself.

## Full guide

The sections below give the detail for each tool. The same text is in the help below every tool's
form in Galaxy, so you can also read it there when you need it. Select a heading to open it.

<details>
<summary><b>Where to start, in more detail</b></summary>

Each FAIRe tool in Galaxy does one step of the job: it makes the metadata workbook, checks it, or converts it into a format that suits where you are depositing your data. Where you start depends on what you already have:

- **If you have no metadata yet**, or are planning a study, start with **FAIRe-ator**, which makes a blank template for you to fill in.
- **If you have a sample table in your own format**, start with the **FAIRe mapper** tools, which build the workbook from it. A sample table is the spreadsheet you keep for your samples, with one row per sample or filter and columns such as site, date, coordinates, depth, volume filtered and which samples are controls. Your reads per ASV or taxon, and your taxon assignments, go to the mapper as separate OTU and taxonomy tables, even if you keep them in the same spreadsheet.
- **If you already have a FAIRe workbook**, start with **FAIRe-fier**, which checks it.

</details>

<details>
<summary><b>The steps, in order</b></summary>

1. **Make the FAIRe workbook**, in one of two ways:
   - **FAIRe-ator** makes a blank Excel template for your study, from the project ID, assay names and sample types you give it. You fill it in outside Galaxy and upload it.
   - The **FAIRe mapper** tools build a FAIRe workbook from your own sample table, with optional help from a language model, and add your OTU and taxonomy tables, or your qPCR results. FAIRe mapper has its own guide to the files it can work with. The tools' descriptions number the mapper's steps:
     1. *Prepare files*: say what each file is and where it goes.
     2. *Map sample information*: match the columns of your sample table to FAIRe terms. *Profile sample sheet columns* (optional) describes the columns first.
     3. Review the matches in the review sheet that step 2 writes, in Excel or another spreadsheet. No tool runs in this step: you make the decisions. *Review matches with a language model* (optional) suggests terms for the columns to review, which you then check.
     4. *Find primers* and *Find method details*: values for the laboratory and bioinformatic methods, from your methods text. *Build a primer table* (optional) adds primers of your own.
     5. *Add DNA results and build the workbook*: write the workbook.

     FAIRe-fier's description calls it step 6 and the converters' descriptions call them step 7, which are steps 2 and 3 below.
2. **Check the workbook with FAIRe-fier.** It lists missing mandatory fields and values in the wrong format, and suggests corrections. Fix the workbook and check it again until it passes. GBIF, OBIS, NCBI and ENA accept a dataset only when every mandatory term has a value, or a FAIRe missing-value term where it is truly unknown (such as *missing: not collected*).
   Then look it over with **FAIRe sense check**, which draws the data in a few pictures and lists what looks wrong, such as samples plotted on land or reads in a negative control. It also lists taxa you may want to remove as likely contaminants: reads of people, pets or farm animals, and taxa with reads in negative controls. To take the ones you choose out of the final tables, use **FAIRe remove taxa** (optional), then check the workbook again.
3. **Convert the checked workbook** to a format that suits where your data are going: a sequence archive (NCBI or ENA), a biodiversity database (GBIF or OBIS), or an analysis in QIIME 2. Each destination has its own tool, as the table under *Which tool for which destination* below shows.

The tools are named here as they appear in Galaxy's tool panel. Search the panel for *FAIRe* or *edna2obis* to find them.

</details>

<details>
<summary><b>What inputs each tool needs</b></summary>

FAIRe-fier and the conversion tools all take the FAIRe workbook (.xlsx), except edna2obis: match taxa, which needs only taxonomy tables. The entries below say what else each tool needs. Names such as sampleMetadata, otuFinal and taxaFinal are FAIRe's names for the sheets and tables of a FAIRe dataset, and names such as samp_name and lib_id are FAIRe fields (terms) within them.

### Making and checking the workbook

- **FAIRe-ator** needs nothing uploaded. On the form, give a project ID, the assay names (short, with no spaces), the assay type (metabarcoding or targeted), the sample types and the requirement levels to include.
- **FAIRe mapper** needs your sample table, and can also use a data dictionary, methods text, values for the whole project, and OTU and taxonomy tables. Its own guide explains each of these.
- **FAIRe-fier** needs the FAIRe workbook, laid out as FAIRe templates are (in sampleMetadata, the field names are on row 3). If it finds problems, it returns a workbook (*fairefier_warn_error*) with the sheets to fix. This holds a list of the errors and warnings, and a copy of each problem sheet with those cells highlighted, red for errors and yellow for warnings. Correct the copies and give that workbook back to check it again.
- **FAIRe sense check** needs the FAIRe workbook. It writes a page of pictures with a list of what looks wrong, and a table of *taxa to consider removing*.
- **FAIRe remove taxa** needs a metabarcoding workbook with final OTU tables, and the taxa to remove: the sense check's table with a column **remove** marked yes on the rows you choose, or names such as *Homo, Bos*. The taxa go from otuFinal and taxaFinal and stay in the raw tables; a sheet *Taxa removed* lists them, and screen_contam_method says what was done. Some names on the list can be real detections, so decide each one.

### Depositing your FAIR eDNA data

**For the sequence archives**

- **FAIRe2NCBI: BioSample** needs the organism to use for your samples (for example *marine metagenome*), and your BioProject accession if you have one. You need an NCBI account to upload the table in the Submission Portal.
- **FAIRe2NCBI: SRA** needs experimentRunMetadata filled in, with samp_name, assay_name, lib_id and the fastq file names. In the Submission Portal, upload the fastq files after the table.
- **FAIRe2ENA: samples** needs your centre name, as registered with your ENA Webin account, and the sample taxon. You submit the XML files to ENA yourself, and ENA returns a receipt with the sample accessions.
- **FAIRe2ENA: experiments and runs** needs the receipt from the samples step, the ENA study accession, your centre name, the sequencing instrument, and the MD5 checksum of each fastq file in experimentRunMetadata. Upload the fastq files to your Webin upload area first.

**For the biodiversity databases**

- **FAIRe2MDT** needs the OTU table (otuFinal) and taxonomy table (taxaFinal), either as sheets of the workbook or as separate files, plus the assay name and sequencing run ID. Run it once for each assay and sequencing run.
- **edna2obis: match taxa** needs a taxonomy table for each assay. It looks the names up in WoRMS or GBIF, so it needs internet access.
- **edna2obis: build Darwin Core tables** needs a taxonomy table and an abundance table for each assay, and the reviewed mapping table from *match taxa* (or it can look the names up during the run). It also takes the dataset details (title, contact, licence), which you can instead write later in the IPT. You need access to an IPT (Integrated Publishing Toolkit) to publish.
- **FAIRe to Darwin Core** publishes presence and absence: qPCR or ddPCR results (detected_notDetected, with ampData if you have it), or metabarcoding data as presence. It needs the name of each assay's target (targetTaxonomicAssay), or taxaFinal, and takes an optional taxon table with identifiers and higher taxonomy. It writes a Darwin Core archive for an IPT.

### Analysis

- **FAIRe2QIIME** needs target_gene for each assay in projectMetadata. To write manifests, it also needs the fastq file names in experimentRunMetadata, and the folder that holds the sequencing run folders on the computer where QIIME 2 runs.

</details>

<details>
<summary><b>Which tool for which destination</b></summary>

The tools write the files, and you then upload them to the archive or database yourself, outside Galaxy.

| Destination | Tools, in order | What they write | Where you upload it |
| --- | --- | --- | --- |
| NCBI (BioSample and SRA) | FAIRe2NCBI: BioSample, then FAIRe2NCBI: SRA | BioSample table, SRA table | NCBI Submission Portal, then the fastq files |
| ENA | FAIRe2ENA: samples, then FAIRe2ENA: experiments and runs | Sample XML, then experiment and run XML | ENA's Webin REST service; fastq files to your Webin upload area first |
| GBIF, through MDT | FAIRe2MDT, once for each assay and run | MDT workbook | GBIF's Metabarcoding Data Toolkit |
| OBIS and GBIF, through an IPT | edna2obis: match taxa, then edna2obis: build Darwin Core tables | Darwin Core archive (.zip) | An IPT (Integrated Publishing Toolkit) |
| GBIF and OBIS, presence and absence (qPCR, ddPCR) | FAIRe to Darwin Core | Darwin Core archive (.zip) | An IPT |
| QIIME 2 analysis | FAIRe2QIIME | Sample metadata and manifests | QIIME 2 (qiime tools import) |

GBIF can take the same metabarcoding data by either route. MDT turns its own workbook into Darwin Core, while edna2obis writes the Darwin Core in Galaxy, and its output also suits OBIS. Neither takes qPCR or ddPCR results: FAIRe to Darwin Core does, and also metabarcoding data with no read counts.


</details>

### Occurrence core or event core

The tools make occurrence-core archives: one record for each detection, with the DNA-derived data extension, and an eventID that links the records from one sample. This is the layout GBIF recommends for DNA-derived data, and OBIS accepts it. Since 2026 OBIS also accepts event-core archives for eDNA, where each sample is recorded once as an event and its detections are linked to it, but GBIF does not yet accept the DNA-derived data extension with an event core, and the conventions for eDNA in this layout are still being settled. edna2obis: build Darwin Core tables offers an event core (*Darwin Core archive layout*), but treat it as a trial for now: the edna2obis developers have open issues on how read totals and dates are placed on the events ([#41](https://github.com/aomlomics/edna2obis/issues/41), [#44](https://github.com/aomlomics/edna2obis/issues/44)). We will add the event core to the other tools once GBIF and OBIS have settled how eDNA data should be published in it.


## Where to find more

- **Each tool's help**, below its form in Galaxy, describes every field, the outputs, and the tool's limits.
- **The upstream repositories**, linked under *Credits* in each tool's help, explain how the original scripts work and how to run them outside Galaxy.
- **The FAIRe standard and checklist** are at [fair-edna.github.io](https://fair-edna.github.io/).
