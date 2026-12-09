<!-- The full help of "Add DNA results and build the workbook" (FAIRe mapper), moved here from the
tool's form in Galaxy in version 0.17.0 so the form's help can stay short. Keep it in step with
tools/faire_mapper/faire_mapper_apply.py. -->

# Add DNA results and build the workbook: full details

This page gives the details behind the short help on the Galaxy form of **Add DNA results and build
the workbook** (FAIRe mapper step 5). For what each kind of input file can be, see
[What inputs the FAIRe mapper can work with](faire_mapper_inputs.md).

## What it does

This tool writes a FAIRe metadata workbook from your table and the crosswalk made by **Map sample information**, which is the table, checked by you, that pairs each column of your table
with a FAIRe term. The workbook has the same layout that FAIRe-ator makes (README, projectMetadata,
sampleMetadata, the sheets for the assay type, and the drop-down values), so it can go straight to
**FAIRe-fier** for checking and then on to the submission tools.

The tool writes each mapped column to its FAIRe term. Where FAIRe needs values in a set form, it
converts them:

- **Dates** become ISO 8601 dates, so 12-Feb-19 becomes 2019-02-12. If a column's dates could be
  read either day first or month first (06/09/2017), the tool stops unless you tell it which. A
  single value such as 13/09/2017 settles it for the whole column. The dates as written are kept in
  verbatimEventDate, FAIRe's term for the date before formatting, unless a column of the table gives
  it. Dates stored as Excel date cells have no text to keep.
- **Durations** become ISO 8601 durations: "2 days" becomes P2D, and 316 under a header such as
  *Days frozen* becomes P316D.
- **A number and its unit** in one cell ("1 L") are split between the term and its unit term
  (samp_size and samp_size_unit). Where the term has a set unit, the tool keeps just the number, so
  "0.2 micron" for size_frac becomes 0.2, and millimetres are converted to µm.
- **Place names in several columns** are combined into geo_loc_name, in the order given in the
  crosswalk: "Australia: Great Barrier Reef, Lizard Island". The first part must be an INSDC country
  or sea name; when it is not (no column gives the country), the tool keeps the values as they are
  and warns, so you can correct them in your table or in the workbook.
- **Latitude and longitude in one cell** (MIxS lat_lon, "40.57773667 S 148.7301917 E") are split
  into decimalLatitude and decimalLongitude, with south and west written as negative numbers.
- **Yes/no** values become 1 and 0, allowed values take the checklist's spelling, and country names
  take the INSDC spelling. A yes/no column that marks the controls (`value_part` *negative control
  if yes*) is written to samp_category as *negative control* or *sample*.
- **A lab's words for controls** in a column given samp_category, neg_cont_type or pos_cont_type
  are written as FAIRe's terms, following Table 2 of Klymus et al. 2024, which FAIRe cites:
  *Filtration control*, *Field blank* and *Equipment blank* become field negative; *Extraction
  blank*, *EB* and *Kit blank* extraction negative; *PCR blank*, *NTC* and *No template control* PCR
  negative; *Blank filter* and *Lab blank* process negative; *Mock community* and *PCR positive*
  positive control, with the words kept as pos_cont_type; *Standard* PCR standard. One column fills
  samp_category and the control type, and in a column that names only the controls, the empty rows
  become *sample*. *Blank* or *Control* alone becomes negative control, and you give its type. The
  log lists each change. A filtration control filtered in the lab is a process negative, so write
  that in your table if it applies. Once read as controls, extraction and PCR negatives get "not
  applicable: control sample" in their empty mandatory cells (eventDate, geo_loc_name), and field
  negatives keep their sites and dates.
- **Dates saved with a time of midnight** (2023-06-30 00:00:00, as Excel and many scripts save
  them) are written as dates only.
- **"missing: not collected" in a control** (a negative or positive control, or a PCR standard) is
  written as "not applicable: control sample", which is FAIRe's term for a value that a control
  does not have.
- **A column with one value for a project-level term** is written once, to projectMetadata.
- **project_contact given as a name and an email** ("Bruce Deagle (bruce.deagle@csiro.au)", or
  with < > or a comma) is written as the email, as FAIRe's example has it, and the name goes to
  recordedBy (the people responsible for the dataset) when recordedBy is not given.

Columns with no `skos:exactMatch` row are kept as user-defined fields, as FAIRe allows, unless you
tick *Leave out columns that are not matched to a FAIRe term*.

A confirmed row with a MIxS or Darwin Core term (*MIXS:0000505*, *dwc:verbatimDepth*, or a term
named in `mixs_dwc_terms.tsv`), which Map sample information suggests for columns with no FAIRe term,
names that column's user-defined field after the term, as the FAIRe guidelines ask: *Phosphate (uM)*
becomes *phosphate*. MIxS writes a number with its unit (0.7 micromole per liter), so for a MIxS
number the unit in brackets at the end of the column name is added to each value (0.21 uM), and is
not lost with the old name. These rows are applied only when confirmed as `skos:exactMatch`, even
with *Also apply the matches for review* ticked, and the column is kept even when unmatched columns are
left out. If the name is already a column of sampleMetadata, the column keeps its own name and the
log says so.



## Inputs

- **Your table**, as you gave it to *Map sample information*.
- **Review sheet or crosswalk**: the review sheet from *Map sample information*, with your decisions. For
  each column, Accept applies the proposed term (all its parts, such as both depth terms; a MIxS or
  Darwin Core term names the column), Reject keeps the column as a user-defined field under its own
  term, and Change applies the replacement term (a FAIRe term, or a MIxS or Darwin Core term such as
  *phosphate (MIxS term)*). A column with no decision
  is applied as the mapper called it: its accepted matches are applied and its matches for review
  are not. The log counts each kind of decision. The review sheet's *Crosswalk (details)* sheet
  carries what the tool needs to apply them, so keep it. You can give the review workbook from
  *Combine review sheets* here instead: it holds the same review sheet, and the tool also reads the
  primer pairs and method values you chose in it, so you need not give them as values for the whole
  project.

  Or the SSSOM crosswalk from *Map sample information*. The tool applies the rows marked
  `skos:exactMatch`, which are the accepted and confirmed matches. It leaves out the rows marked
  for review (`skos:closeMatch`), including a language model's matches, unless you tick the option
  to apply them. You can edit the
  crosswalk to confirm a match (change `skos:closeMatch` to `skos:exactMatch`), to change the
  term (`object_label`), or to stop a column being matched (delete its row).

  Two columns of the crosswalk say how to build values. `combine_order` numbers the columns that
  together make geo_loc_name; edit it to change the order of the parts. `value_part` says which
  part of each cell a term takes: the number or the unit of "1 L", the latitude or the longitude of
  a MIxS lat_lon, or *negative control if yes*. A column can have several rows, one for each term it
  fills, so one depth column fills both minimumDepthInMeters and maximumDepthInMeters.
- **Project ID, assay names, sample types and requirement levels**, as in FAIRe-ator.
- **Values for the whole project** (optional): a table with the columns `term` and `value`, and
  optionally `status` and `assay`, such as the values found in the methods text. Only rows with
  the status *supported* or *confirmed*, or with no status, are applied. With several assays, a row
  that gives an assay name (as given in *Assay name(s)*) goes to that assay's column of
  projectMetadata. This means values that differ between assays, such as the primers and the target
  gene, each sit with their own assay. Rows without an assay go to project_level. The review sheets
  from *Find primers* and *Find method details* can be given here too, once you have filled them in:
  each primer pair with Yes in *Use this pair* gives its assay its primer values.
- **OTU or ASV tables** (optional; one per assay, or two per assay, raw and final). These hold the
  reads of each sequence or taxon in each sample.

  The tool works out whether the samples are columns or rows from the sample names, which must
  match samp_name or lib_id, or be their Illumina file names (M108_S7_L001 for M108), or carry a
  prefix that every sample column has (S_M108 for M108). If the log says a table was read the wrong
  way round, set its *Layout of this table*.

  A table in long form, with one row per sample and sequence (and columns such as *sample*, *ASV*
  and *reads*), is turned into one row per sequence. Counts on repeated rows are added together,
  and columns that vary within a sequence are left out. A table that holds several assays, with a
  column giving each row's assay (Wilderlab's *target*), is split by that column (*Column that gives
  each row's assay*). A sample column that appears twice is used once, with a warning. A name given
  with its rank (NCBI's names and ranks, as Wilderlab gives them) fills its rank term. *root* means
  no assignment, so no name is written, and *unclassified Paracalanus* is named Paracalanus.

  With the samples as columns, the first column is the ASV ID or the sequence itself (as DADA2
  writes it), and taxonomy, confidence and sequence columns may follow the counts. With the samples
  as rows (a published matrix of reads per taxon, say), the counts end at the first column that is
  not counts or that names a sample detail (*Site depth*), and the columns from there on are left
  out. Empty cells are written as 0.
- **Taxonomy table** (optional, one for each OTU table). This can hold FAIRe columns, rank columns
  (Kingdom ... Species) or a lineage column (`k__Animalia; p__Chordata; ...`), and is keyed by the
  ASV ID or its sequence.

  FAIRe's rank terms (kingdom to species) are Linnaean ranks, so the tool fills them fully only for
  Linnaean classifications, such as NCBI or BOLD taxonomy, whose names typically carry Linnaean
  ranks. Lineages from PR2 and SILVA without rank labels, as mothur and the Wang classifier write
  them (`Eukaryota(100);Obazoa(100);...`), are read by position. From SILVA the tool takes the
  phylum to genus, and from PR2 only the genus and species, since PR2's levels in between are not
  Linnaean ranks (its class can be Arthropoda, for example). An ASV named only above genus in PR2
  gets that name as scientificName, with taxonRank *other: PR2 division* (or another PR2 level),
  and identificationRemarks on each PR2 row says that PR2 was used. Add the PR2 version you used
  (for example PR2 v5.0.0) as otu_db in your values for the whole project.

  Placeholders such as *Dinophyta_XX*, *Calanoida_fa* or *_unclassified* are skipped, and the
  classifier's confidence for the name given becomes confidence_score. The lineage itself is kept
  in verbatimIdentification. If there are several lineage columns, the first (or the one named on
  the form) gives the taxonomy, and the others are kept in identificationRemarks.

  A name column (scientificName, or a curated name such as *New_Name*) gives the rank too. Binomials
  are species, and names such as *Trachurus Sp* or *Diaphus Sp1* are named to their first word (the
  genus Trachurus) and kept as written in verbatimIdentification. A name that reads as a common
  name (*Atlantic Salmon*) is kept in verbatimIdentification, the rank columns name the taxon, and
  the log lists it for you to check. With no taxonomy, the tool uses the names in a table of reads
  per taxon: binomials as species, names ending in -idae as families, -iformes as orders, and other
  single words as genera.
- **Raw and final tables.** FAIRe keeps the tables from before curation (*otuRaw*, *taxaRaw*) and
  after it (*otuFinal*, *taxaFinal*). The raw tables hold every ASV. taxaFinal lists every ASV of
  the final taxa, one per row, and otuFinal sums the reads of each taxon's ASVs under the ID of its
  most abundant ASV.

  The simplest input for these four tables is an ASV table with a column that gives each ASV's
  curated name (*Column of curated names*). From that one table, the tool writes otuRaw, taxaRaw,
  otuFinal and taxaFinal. You can also give the assay two OTU tables: the ASV table, written as
  otuRaw and taxaRaw, and a curated table with one row per taxon, written as otuFinal and taxaFinal
  (set with *Write this table as* for each). Each final row then takes the sequence of the ASV it is
  named after from the raw table. A row with more reads than that ASV holds several ASVs. In that
  case identificationRemarks says so, and the log asks for the curated name of each ASV so that
  taxaFinal can list them all.

  If your curated names are in a separate ASV table, such as one of the curated ASVs only and
  without sequences, give it as final with its *Column of curated names*, and the ASV table before
  curation as raw. The final tables then come from the curated table, and each ASV's sequence from
  the raw table.

  When neither the table nor a library table gives the libraries, the tool writes one
  experimentRunMetadata row for each sample of each OTU table, with the assay name and the run ID
  you give, and samp_name standing in for the library name in lib_id (see below).
- **Library tables** (optional). These say which sequence files belong to which sample. You can
  give the run report of your study from ENA (the *read_run* file report: on the study's ENA page,
  choose the columns library_name, run_accession, sample_accession, study_accession, fastq_ftp and
  fastq_md5) or from the SRA (RunInfo), the SRA submission sheet, or your own run sheet. A plain
  list of your fastq files also works: one name per line, with or without a header, and an md5
  column if you have the checksums. The checksum files that sequencing providers send (md5sum's output: the checksum, two
  spaces and the file name on each line) and the CSV that Windows PowerShell writes
  (`Get-FileHash -Algorithm MD5 *.fastq.gz | Export-Csv md5.csv`) are read as they are. The tool
  pairs the files by their read number (1A_16S_Fish_R1.fastq.gz and 1A_16S_Fish_R2.fastq.gz make
  library 1A_16S_Fish) and logs how many it paired. The tool
  matches each library to a sample by a sample name column, or by a library name that starts with
  the sample name (M159_16SFish_LerayCOI matches M159). Libraries of other samples are left out and
  listed in the log.

  The tool writes one experimentRunMetadata row for each library and assay, with lib_id, filename
  and filename2, checksum_filename and checksum_filename2, and associatedSequences as links to the
  run, the BioSample and the BioProject. It also fills platform, lib_layout and checksum_method in
  projectMetadata when the libraries agree, and reports the instrument for you to add with its OBI
  ID. ENA's fastq_ftp files are ENA's copies of the reads, named after the run
  (SRR33695780_1.fastq.gz), with their own checksums; submitted_ftp and submitted_md5 give the files
  as you submitted them. The library tables take the place of the run columns in your table, but
  any values in those columns that the library tables do not give are kept.
- **lib_id.** FAIRe defines a library as "an amplicon of a sample with unique MIDs", so each row of
  experimentRunMetadata is one amplicon of one sample in one sequencing run. The tool writes lib_id
  as the library name, the assay name and the run ID, joined by underscores
  (M097_16SFish_LerayCOI_Fish16S_AGRF_2024-12). When the library name already ends with the assay
  name, the assay is not repeated (1A_16S_Fish_AGRF_NovaSeq6000_SP). A library that holds the amplicons of several
  assays in one set of files, as in the SEA-MES 16S and COI data, gets a lib_id for each amplicon,
  and the rows share the files. The log lists such libraries. The names are long, but they are
  machine readable, and FAIRe2NCBI and FAIRe2ENA take the assay and run off again so that the
  archives get the library's own name.
- **A file in the wrong field.** If a file given as an OTU, taxonomy or library table looks like
  another kind of file, the run stops or warns, and says what the file looks like and which field
  it belongs in. It also warns when a table written as final has more sequences or reads than the
  raw table of the same assay, as happens when *Write this table as* is set the wrong way round.
  **Prepare files** can tell you what each of your files is before you start.

## Outputs

**Check the workbook before you submit it anywhere.** The tool matched and converted the values, and
some may need correcting. The log lists every change, and the workbook's README sheet says the same.
Run FAIRe-fier on it too: a pass means the format and the required fields are right, not that the
values are.

The README sheet opens with your progress through the seven stages of the FAIRe tools app (done, to
do or waiting, each with a symbol and a word as well as a colour) and the next step to take, with
links to the sheets it concerns. Below are what to review before you submit, a table and chart of how
complete the workbook is (the Mandatory and Highly recommended terms filled, partly filled or empty)
and the reviewer's decisions. In projectMetadata and sampleMetadata, the cells of Mandatory terms with
no value are highlighted in red until you fill them in. The *What the mapper changed* sheet, last,
lists each value of sampleMetadata it converted, beside the value as written.

The log and the README sheet also say how the values were reviewed: how many matches and values from
Find method details the reviewer accepted, changed or rejected, and how many were applied without a
decision. When every match for review, or every value to check from Find method details, was accepted
as proposed (10 or more), the tool warns that they may not all have been checked, as when a decision
is filled down a column.

Every warning in the log, and each mandatory term left empty, is also given as a WARNING line in the
job's messages (stderr), so you see them without opening the log.

- **FAIRe workbook** (.xlsx). The OTU and taxonomy tables are added as *otuFinal* and *taxaFinal*,
  or as *otuRaw* and *taxaRaw*, as set for each table. When there are several assays, the assay name
  is added to the sheet names (*otuFinal_MiFish*), as in the FAIRe examples.
- **Log**. This lists the inputs; each column written, with the conversion and an example; the
  values for the whole project; **commonly confused terms** given in those values (such as samp_size
  and samp_vol_we_dna_ext), each with the terms it is confused with and how to tell them apart;
  what was left out and why; warnings, such as values that could not
  be converted or repeated sample names; and the **mandatory terms still empty**, which are the next
  things to fill in.


## Not yet done by this tool

- The tool does not look up the ranks above a name. For a table of reads per taxon, use **edna2obis:
  match taxa** to fill them from WoRMS or GBIF. `dna_sequence` stays empty when neither the table
  nor a raw table of the same assay gives it.
- Cell comments are not added to the sheets. Drop-down lists are added, in the same way FAIRe-ator
  adds them, from the *Drop-down values* sheet.
- `checkls_ver` is kept as written when you give it (in the values for the whole project, or a
  column): a number stays a number, and text such as v2.0.0 stays text. If you do not give it, it
  is written as the checklist defines it. FAIRe checklist v1.0.2 defines it as a number, so it is
  written as 1, as the FAIRe examples have it; a checklist that defines it as text (FAIRe v2) gets
  the full version, such as v2.0.0, from the checklist's file name. Text given for a checklist that
  defines a number is kept, and the log warns that FAIRe-fier will report it. The README sheet names
  the exact checklist (*FAIRe_checklist_v1.0.2.xlsx*). FAIRe-ator writes the file name here, which
  FAIRe-fier reports as an error.
- For metabarcoding, `pcr_0_1` is written as 1 when you do not give it, as metabarcoding always uses
  PCR. For a targeted study, give it in the values for the whole project: some targeted methods, such
  as LAMP, use primers without PCR.
- Values from the table and the methods text are written to *project_level*. For values that differ
  between assays, add an `assay` column to the values for the whole project, or move the values to
  the assay columns yourself.
