# FAIRe tools: a Shiny app

This app brings together the FAIRe eDNA metadata tools in one place, so that a person can make,
check and convert a FAIRe workbook on their own computer, in a web browser. It is a companion to the
FAIRe tools in the Galaxy Australia eDNA Lab. Galaxy remains the place for full analyses, with many
more tools and a record of every step; the app suits someone who wants to format one dataset quickly,
or to try the tools before using them in Galaxy.

The app runs the same scripts as the Galaxy wrappers in `../tools`, with the same arguments, so the two
give the same results. Each tool's command line in `R/tools.R` follows the `<command>` block of its
Galaxy XML file. Run through the app, the SEA-MES demonstration gives a workbook identical, sheet for
sheet, to the one the same steps give from the command line (`dev/faire_mapper_seames/run.sh`), given
the same files and the same values for the whole project.

This version is a demonstration that runs on one computer. It is written so that it can later be
hosted on a server (see *Hosting later*, below). The current version is 0.21.0 (14 December 2026).

<details>
<summary><b>Version history</b> (oldest first)</summary>

It was first built in a private repository and moved
here, beside the tools it runs, on 13 November 2026 (version 0.2.0). Version 0.3.0 has the changes
from the FAIRe team's first trial of it, and version 0.4.0 those from the second (14 November 2026).
Version 0.4.1 (15 November 2026) adds the choice of assay type to *Find method details* and shows the
tool's warnings there. Version 0.5.0 (15 November 2026) adds checks against values going into the
workbook without a proper review (see *Keeping the review thorough*, below). Version 0.5.1 (16
November 2026) puts the primers and the other method details side by side, as two tabs in *d. Methods
and project values*, from Oliver Berry's trial of 0.5.0, and takes its logo and colours from the logo
Oliver supplied (`www/logo.png`). Version 0.6.0 (16 November 2026) has the changes from a usability
audit of 0.5.1, against 20 common principles of usable software: the app now keeps track of what has
been done, asks before work could be lost, and explains errors in plain words (see *Going back,
mistakes and warnings*, below). Its Start page also lists what you'll need for a FAIRe dataset.
Version 0.7.0 (17 November 2026) maps in rounds: when your table gains columns or samples, the
mapping can be run again with your earlier review, and only what is new needs reviewing (see
*Mapping in rounds*, below). Version 0.8.0 (23 November 2026) takes qPCR and ddPCR results, adds
*FAIRe to Darwin Core* for presence and absence records, and offers a choice of demonstrations,
for a workshop on making FAIR eDNA datasets (see *Trying it with the demonstration data*, below).
Version 0.8.1 (26 November 2026) has the first changes from Miwa Takahashi's and Oliver's trial with
the SEA-MES demonstration: clearer labels and notes (Other among the sample types, user-defined
fields, projectMetadata in step d, dates, geo_loc_name and the sequencing run ID), the mapper's
calls in the review coloured as in the counts above it, one link to the review sheet in place of
two, and CSV copies of the tools' tables for opening in Excel.
Version 0.8.2 (26 November 2026) adds user-defined experimentRunMetadata fields to the blank
template (metabarcoding only), from FAIRe-ator's new `experimentRunMetadata_user`.
Version 0.8.3 (27 November 2026) folds the instructions for choosing primer pairs, in find primers,
under *Instructions*, closed until opened.
Version 0.8.4 (27 November 2026) goes with FAIRe mapper 0.13.0: the review sheet colours only the
mapper's call, and *e. Write the workbook* no longer asks for a country or sea for geo_loc_name.
Version 0.8.5 (27 November 2026) lays out *d. Methods and project values* as three numbered steps in
order (find the primers, find the other method details, then check projectMetadata and add what is
missing), each pointing to the next, where the primers and the other method details were side by side
as tabs. In find method details, the values the tool usually finds with high accuracy come ticked, the two
groups have plainer headings, and each value's record in testing is stated in plain words. Assay
names are given once, in *d*: each exact match is listed with its name to keep or change, *Rename an
assay* renames one in every row, and *e. Write the workbook* shows the names from *d*. The project ID
has a line saying what it is for, and the demonstrations no longer preset assay names. Started with
*Run App* in RStudio or `shiny::runApp()`, the app now loads the demonstration data (Shiny's own
loading of the `R/` folder had left their folder empty; `R/_disable_autoload.R` stops it).
Version 0.8.6 (27 November 2026), from Miwa Takahashi's check of step e: *e. Write the workbook* no
longer has the *About your samples* box. The project ID comes from project_id in projectMetadata, in
*d* (where it is now listed among the mandatory terms still to give), and the assay names from *d*,
as before; the write card shows both. The UTC offset and the date order move to *b. Propose a
mapping*, beside the sample table they describe, and the optional settings for what to write move
into the write card. The library tables are now *experimentRunMetadata: run reports or library
tables*, with notes in full sentences and an Excel sheet drop-down. The cards follow the assay type
chosen in *b*: OTU tables and experimentRunMetadata for metabarcoding, qPCR or ddPCR results for
targeted assays. *2. Find the other method details* in *d* shows the assay type chosen in *b*, where it
asked for it again.
Version 0.8.7 (27 November 2026) starts steps 1 and 2 of *d* closed, as separate cards with coloured
headers, so that step 2 stays easy to see below step 1; step 3's header has the same colour.
Version 0.8.8 (27 November 2026) names the blank template and the finished workbook
`<project_id>.xlsx`, as FAIRe-ator does and as the FAIRe guidelines ask (*Consistent identifiers and
file naming*), where they were `<project_id>_FAIRe_template.xlsx` and `<project_id>_FAIRe.xlsx`.
Agreed by Miwa Takahashi and Oliver.
Version 0.8.9 (27 November 2026) lists the primer pairs found with a tick box and an assay name
each, as in find method details, with one button to add the ticked pairs, where there were a box of
exact matches with its own button and a table to click a pair in with another.
Version 0.8.10 (27 November 2026) lays out *e. Write the workbook* as numbered steps. Step 1 shows
what goes into the workbook (projectMetadata, sampleMetadata and the DNA results), each in a box
saying where it comes from and whether it is ready, joining into the workbook with its sheets. Then
come the OTU or ASV tables, with what to check in them, the run reports or library tables
(optional), and the button to write the workbook, at the end, where it was at the top before the
tables.
Version 0.8.11 (27 November 2026) gives each mandatory project term still missing in *d* its own field,
in step 3, with its description, its example and, where FAIRe has one, a list to choose from, and one
button to add them, where before they were listed for you to find under *Add a value by hand*. A value
from outside a term's list is written as "other: ...", as FAIRe asks.
Version 0.8.12 (27 November 2026) checks assay names and the project ID by the same rule as the
Galaxy tools and the AI assistant: letters, digits, hyphens and underscores only, with no underscores
in the name of a qPCR or ddPCR assay (FAIRe-fier reads it after the last underscore). It suggests
hyphens for underscores in a targeted assay's name. It allowed dots before, which the tools refuse.

Version 0.9.0 (28 November 2026) guides first-time and occasional users through the job, from a
review of the app's experience: it says at every stage what to do next, while leaving every step open.
A journey bar across the top of every page shows seven steps (prepare files, map sample information,
review matches, methods and project information, DNA results and the workbook, check, export or
convert) and the status of each, and a *Next step* box at the top of the sidebar (at the top of the
page on narrow screens) says what was just done, what needs attention and why, with one button to go
there (see *Finding your way*, below). Both come from one status model (`R/journey.R`), which the
mapper's step list and the boxes of *e* also show, in one language of icons and words: Done, To do,
Optional, Out of date, Waiting and Not needed. Step *b* keeps the sample table, assay type and sample
types in view and folds the rest into *Table-reading settings and previous mappings*; the review in
*c* starts with the uncertain matches; and each step opens with one or two sentences, with the fuller
explanation under *More about this step*. Labels lead with the task, with the FAIRe term second, and
the mapper's steps are renamed (*a. Prepare your files*, *b. Map sample information*, *c. Review the
matches*, *d. Methods and project information*, *e. DNA results and the workbook*); the navbar is
*Make a workbook*, *Check* and *Convert*. The tools, their arguments and what they write are
unchanged: the three demonstrations give the same workbooks, FAIRe-fier findings and Darwin Core
reports as 0.8.12 (`tests/compare_outputs.py`). The app before this change is 0.8.12, at commit
c123241 of this repository.
Version 0.9.1 (28 November 2026), from Oliver's first look at 0.9.0: the *Make a workbook* menu no
longer stays open over the page after the Next step box, the journey bar or a Start page link opens a
mapper step (Bootstrap 5.2 and later open a menu when one of its tabs is shown). In the review, the
mapper's high-confidence matches are listed after the uncertain ones under *Show N high-confidence
matches that will be accepted by default*, a fold across the review that stays as you leave it, where
a small tick box above the review hid them. Step 2 of *e* says *Check your OTU or ASV tables* when a
table is already chosen (as a demonstration chooses its own), and *Add* when none is, and its assay,
*Write as* and run ID fields are one to a row, so a long assay name fits its box. The Make eDNA FAIR
logo is at the top right: the app is part of the Make eDNA FAIR initiative. The Convert page opens with
a short guide to which tab suits which destination, and says when the workbook has no sequencing run ID
(seq_run_id), which FAIRe-fier lets pass but FAIRe2MDT needs: FAIRe2MDT offers only the runs of the
assay chosen and, when there are none, says where to add one (step *e*, with a button to its run ID
field, for a workbook written here; the workbook's own sheet otherwise) in place of an empty box that
took any run ID and then stopped. Step *e* says what the run ID is for. The tool's messages leave out
R's notes that a package was built under a newer R, and show FAIRe2MDT's lines once. It goes with
FAIRe mapper 0.13.3, whose chart of the reviewer's decisions has its legend below the bars and colours
that read for red-green colour blindness.
Version 0.9.2 (28 November 2026): the panel beside a step for its tool's result (the proposed mapping
in *b*, the workbook in *e*, FAIRe-fier's findings in *Check* and the template in *FAIRe-ator*) is
shown once the tool has run. Before that it was an empty box saying what would appear there, which drew
the eye from the step itself.

Version 0.10.0 (28 November 2026): the Convert page says whether each conversion can run on the
workbook, and how to make it possible when it cannot. A table at the top lists each destination, what
it is for and, for the workbook chosen, *Ready*, *Needs ...* (such as *a run ID*, *read file names* or
*a centre name (on its form)*) or *Not for a targeted study*; its links open the tab. Above each tool's
button a box gives the same verdict in full: what is missing, where to add it (in the workbook, in
*Make a workbook, e*, with a button for a workbook written here, or on the form) and any default the
tool will write that may be wrong, such as FAIRe2ENA's 0 m for samples with no depth. The verdicts
follow the form: choosing *No, metadata only* for QIIME 2, or a fill value for NCBI's empty mandatory
fields, changes them at once. The checks are in `R/convert.R`, from each converter's own requirements.
`tests/conversions.R` runs every conversion on the demonstration workbooks (SEA-MES, eelgrass and
khapra) and on copies with the missing values filled, with the page's starting settings and others,
and checks that a conversion said to be ready runs and one said to need something stops: 42 runs, all
agreeing. The ENA runs form now starts at the workbook's instrument, where it always started at
Illumina MiSeq. The run found three faults in the tools, fixed in FAIRe2NCBI (instrument names such as
*Illumina NextSeq 2000*, NCBI's *NextSeq 2000*), edna2obis (*match taxa* and *build* naming taxa
differently when verbatimIdentification is mostly empty) and FAIRe2ENA (its default depth said once
per sample, now once).

Version 0.10.1 (28 November 2026): after *1. Match taxa* in the OBIS and GBIF (Darwin Core) tab, the
page lists only the names the matching changed, where it used to show the whole mapping table (every
candidate for every name, in about 20 columns). The names matched as your taxonomy tables give them
(after tidying, such as `_` to a space or dropping `sp.`) are counted. The changed ones are grouped by
why, each with a plain reason: *classification disagrees with your string* (only the name agrees, so it
may be a namesake in another group, listed first), *more than one candidate*, *not found* (incertae
sedis), *matched at a higher rank*, *accepted name used* (a synonym replaced) and *matched to another
spelling*. Nothing needs doing: a person may choose another candidate, or no match, in the row's *Use*
list, and the archive is then built from a copy of the table with those choices, which can also be
downloaded. The box above *2. Build* notes how many names were changed and how many choices will be
used. The checks are in `R/taxa_review.R` (tests in `tests/test_taxa_review.R`); `tests/conversions.R`
checks that a choice, and *no match*, reach the archive.

Version 0.10.2 (28 November 2026): the Convert page's checks reach Galaxy and the AI assistant. The
ENA runs form starts at *Taken from the workbook*, which FAIRe2ENA now does itself (its Galaxy form
started at a fixed instrument). The names edna2obis's matching changed are found by the Galaxy tool,
as its *changed names* output (`changed_names()` in `edna2obis_galaxy.py`); the app reads that table,
so Galaxy and the app share one set of rules, and `R/taxa_review.R` keeps only the choices on the
page. QIIME 2 is no longer said to need a target_subfragment for each assay on the same target gene:
it converts each on its own and names its files by assay, as `tests/conversions.R` now checks on
FAIRe2QIIME's own test workbook. The Galaxy converters' help says what each needs from the workbook,
and the assistant's `convert check` reports the same for its conversions.

Version 0.21.0 (14 December 2026) goes with the sense check 0.3.0 and the new FAIRe remove taxa 0.3.0 (at the sense check's version, as the two are one ToolShed repository). Below
the sense check on the Check page, *Taxa to remove from the final tables* lists the taxa from people, pets
or farm animals (by genus, so an ASV named only *Bos* is listed too) and those with reads in negative
controls, none ticked. The person ticks the ones to remove, or types names, and the app takes them out of
otuFinal and taxaFinal, keeps them in the raw tables, lists them in a sheet *Taxa removed*, sets
screen_contam_method and checks the workbook again. The removal is made again whenever the workbook is
written again. `tests/flows/remove_taxa.R` and `tests/flows/remove_ticked.R` check it.

Version 0.20.3 (14 December 2026) goes with FAIRe mapper 0.23.3 and the sense check 0.2.1: a row with a
control type and no samp_category is that kind of control, and the rest samples, so a control's samp_category
is no longer "not applicable: control sample". The list of values for samp_category no longer offers the
missing-value terms, as every row is a sample or a kind of control.

Version 0.20.2 (14 December 2026): a project value you give or change in *d.* (in the table, by hand,
in the boxes for the missing terms, from a file of values, or as a correction on the Check page) is yours:
adding the primer pair again no longer replaces it, and the message names the values kept. Under *Find method
details*, each env_ term's ENVO classes are one list in place of a radio button for each, with *None of these*
chosen until you pick one; the chosen class's ENVO definition and its sentence from the methods show below the
list. Both as on the web page.

Version 0.20.1 (13 December 2026): the sense check is drawn with each check of a workbook, as on
the web page; *Draw it again* redraws it.

Version 0.20.0 (13 December 2026): **Sense check**, under *2. Check*: the workbook's data in a few
pictures (a map of the samples, dates, reads per sample, controls with reads, what was detected, qPCR)
with a list of things that look wrong. The page shows in the app and downloads as HTML; a PDF copy is
written too when WeasyPrint is installed (`pip install weasyprint`), and printing the page gives the same.

Version 0.19.0 (13 December 2026): in d., each value for every sample (a term of sampleMetadata) has a
choice of rows, under the project values table: every sample including controls, the samples only, or
none (the sample table gives it). FAIRe's rule is the default. The choice is in the table you download,
and a table you load with an applies_to column keeps it.

Version 0.18.0 (13 December 2026) goes with FAIRe mapper 0.22.0: a value for every assay reaches each
assay without its own, and *Find primers* no longer proposes a species as a metabarcoding pair's
targetTaxonomicAssay, so the eelgrass demonstration asks you to give *Metazoa* for LerayCOI. The Darwin
Core form offers GBIF or OBIS (whose checks include GBIF's), without GBIF and OBIS.

Version 0.17.0 (12 December 2026) goes with FAIRe mapper 0.21.0, which also offers the ENVO classes the
methods name (peatland, seamount, waterhole). In d., each env_ term's options are one choice, with *None of
these* chosen until you pick one: several classes may fit, and the choice is yours.

Version 0.16.0 (11 December 2026) goes with FAIRe mapper 0.20.0, whose *Find method details* offers a
few ENVO classes for env_broad_scale, env_local_scale and env_medium, from the setting the methods name.
On the Check page, the boxes for these terms show the options found in the methods as buttons, one click
each, above the ENVO search.

Version 0.15.0 (11 December 2026). Help with the values each FAIRe term allows. On the Check page, the
box for a term with a list of values (samp_category, for example) offers FAIRe's values and the
missing-value terms, and the boxes for env_broad_scale, env_local_scale and env_medium search the
Environment Ontology (ENVO) as you type: pick a class and it is written as FAIRe needs, `label
[ENVO:id]`. The value box for project values does the same once a term is chosen. *FAIRe terms and
resources*, in the menu bar, opens every term of the checklist, searchable, with its definition,
whether it is needed, its format and allowed values (with an ENVO search for the env_ terms), and
links to the FAIRe guidelines, the checklist, ENVO, MIxS, Darwin Core, OBIS and GBIF. A term's name in
the Check page's table opens it there. The search is `R/vocab.R`, which ranks as the tools'
`faire_vocab.py` does (the web page's); `tests/vocab.R` checks that they agree.

Version 0.14.0 (11 December 2026) goes with FAIRe mapper 0.19.0. Reviewing the matches has a
fourth decision, **Leave out**, for a column not wanted in the workbook at all. Reject still keeps a
column under its own heading, as a user-defined field. *How reviewing works* now explains every
choice, No decision included, and the Check page's note on extra columns says how to drop one.

Version 0.13.0 (11 December 2026). Everything to correct is listed in one place, the Check page, and
corrected there. The workbook is checked with FAIRe-fier as soon as it is written, and the mapper's
warnings from writing it join FAIRe-fier's findings (FAIRe-fier reads projectMetadata and
sampleMetadata only, so a missing seq_run_id in experimentRunMetadata is found by the mapper alone).
Each correction also goes back to where its value comes from, so the workbook keeps it when it is
written again: a value for the project, or for every sample or library, joins the project values (*d*);
a UTC offset for the dates goes to *e* and the workbook is written again; a value for one sample is made
again after each writing. Samples with no value for the same term share one box when one value is
credible: when the other samples share a value (offered as a suggestion) or none has one, and the term
is not one that differs by sample (identifiers, dates, coordinates, depths, file names). The findings
table's header stays over its columns, and an empty mandatory value reads as such.

Version 0.12.0 (11 December 2026), from a trial of the app. On the Check page, each of FAIRe-fier's
errors and warnings has a box for its correction, beside the term, as on the web page: type the value
(or use the one FAIRe-fier suggests) and *Apply my corrections and check again* changes the workbook and
checks it again. For a term missing from every sample, the box takes a value for all of them. The
corrections are made again when the workbook is written again in *e*. The links to where each value is
set stay beside the boxes, for corrections that belong in your sample table, the review or the project
values. A project term written from a column of your table has no box: the match is the mistake, and
its link goes to the review. `python/apply_fixes.py` makes the corrections, as `web/engine.py` does.

Version 0.11.2 (9 December 2026), from a trial of the app. A sample name used twice is shown in *b*
with the rows of your table it is in. If FAIRe-fier will not check the workbook for that reason, the
next step says how to correct it: add the corrected table again under the same name, map it again
keeping your decisions, then build and check. Adding a new copy of the table already mapped marks the
mapping out of date and asks you to map it again. On the Check page, every error now links to where it
is corrected: a column's row of the review in *c*, or the value in *d* (ringed in the table, or offered
in *Add a value by hand* when there is none yet). The links to *c*, which did nothing, now work. The
next-step button for FAIRe-fier's errors goes to the list of errors, and no longer leaves you
where you were.

Version 0.11.1 (9 December 2026), as in the web page: once FAIRe-fier has checked the workbook the
mapper wrote, its README says what FAIRe-fier found instead of asking you to run it; each problem on the
Check page that comes from a column of your table links to that column's row in *c*, and a project term
written from a column (a value for each sample) is explained; and the project values in *d* are grouped
by the checklist's sections, with each assay's primers and targets in a band of their own.

Version 0.11.0 (9 December 2026), from a colleague's test of the app: the next step is easier to
find and the workbook easier to see. The next step has a colour of its own, violet, used for nothing
else: the *Next step* box, the current step in the journey bar, and a new floating button at the foot
of the window. On the page of the step, that button takes the label of the step's own button (*Build
the FAIRe workbook*, say) and presses it, so you need not scroll to the bottom of the page to find it;
elsewhere it goes to that page and rings the step's button. The workbook, the end product, is shown
large with a *Download the workbook* button once it is built (on *e*) and once it passes FAIRe-fier
(on the Check page), and the sidebar's *Workbook in use* has the same button. With FAIRe mapper
0.18.2 and FAIRe-fier +galaxy6: readable column widths, README counts that follow your edits, and
extra columns reported as notes (blue), not warnings.

Version 0.10.4 (2 December 2026): the app reads the review sheets of FAIRe mapper 0.14.0, whose
headings are below a title and a count of the decisions still needed, as well as those of earlier
versions, and writes the decisions made on screen into them in the same way. The review sheet a person
downloads from *c* is the new one: the rows that need a decision first and highlighted, example values,
and the additional checks on the rows they concern. Workbooks gain the *What the mapper changed* sheet.

Version 0.10.3 (30 November 2026), from Oliver's use of the app: the Start page responds as soon as it
appears. Its setup table started Python five times, one after another, to check Python and each tool's
packages, and the app could not respond until it had finished, so a demonstration loaded straight away
could take several seconds on a laptop. The check now starts Python once, in the background from when
the app starts, and the table shows the result when it is ready. The app also turns off R's byte
compiler while it runs (R's setting comes back when the app stops): it recompiled every output and
observer for each new page. And start.R passes on the commit it has just found on GitHub, so the notice
of a newer version doesn't ask GitHub again. On the test computer, a demonstration loaded as soon as
the page appeared took 2 to 4.5 s, and now takes about 1 s; once the page has settled it takes 0.3 s.
For metabarcoding, *d* no longer asks for pcr_0_1: FAIRe mapper 0.13.4 writes 1, as metabarcoding
always uses PCR. A targeted study is still asked, as some targeted methods, such as LAMP, use primers
without PCR.

</details>

## What it covers

| Step | Tools |
|---|---|
| Make a workbook | FAIRe-ator (a blank template); the FAIRe mapper (identify your files, profile and propose a mapping, review it, find primers, values for the whole project, build the workbook with OTU tables, library tables or qPCR results), with the optional language model step |
| Check | FAIRe-fier |
| Convert | FAIRe2NCBI (BioSample and SRA), FAIRe2ENA (samples, and experiments and runs), FAIRe2MDT, edna2obis (match taxa and build the Darwin Core archive), FAIRe to Darwin Core (presence and absence) and FAIRe2QIIME |

The review screen is the review sheet that propose mapping writes, row for row: each column heading
of the sample table (an input term), with some of its values, the proposed term and its score, the
mapper's call and its reasoning. For each row the person chooses Accept, Reject or Change, and a
replacement term for Change, from a list with the best candidates for that column first. Saving writes
the decisions into a copy of the review sheet, which apply mapping reads, as it does in Galaxy. The
sheet can also be downloaded, filled in with Excel (sorted or filtered as the person likes) and added
back with the upload button: the decisions go on screen and are saved, matched to their columns by
input term. Either way, the mapper's conversions, such as reading Y and N as *negative control* and
*sample*, are kept for the matches a person accepts.

A few things that help along the way:

- **What you'll need**, on the Start page (under *Where to start*), lists the five kinds of information a FAIRe
  dataset needs: sample details, methods, OTU or ASV tables and taxonomy, library and run details,
  and a few details about the project. Each comes with the forms it can take, such as your own
  spreadsheet in any layout, so no one feels they must format their data first. Together they fill
  the mandatory terms of the FAIRe checklist for a metabarcoding study.
- **Your files** (on the left) lists every file you add, with what *a. Prepare your files* found it to be.
  The eye beside a file shows what is in it: the first rows of a table as they are in the file, with
  their row numbers (so you can see which row holds the column names), the first rows of each sheet
  of a workbook, the first lines of a FASTA file, or the text of a methods file or PDF as the tools
  read it. The cross removes a file; *Remove all files* starts again.
- **a. Prepare your files** says what each file seems to be and where it goes in the app. It recognises
  FASTA files and PDFs by their content, whatever they are called. If it gets one wrong, choose the
  right kind in its table: the app then offers the file in the right places. *Look inside* shows the
  file, to help you decide.
- **b. Map sample information** is done once, for the sample table only. Once *a. Prepare your files* has run, it
  offers only the files found to be sample tables. The other files need no mapping: the methods go in
  at *d. Methods and project information*, and the OTU, taxonomy and run report tables at *e. Write the
  workbook*.
- **Methods** can be text or a PDF. *d. Methods and project information* takes three steps, in order:
  *1. Find the primers*, *2. Find the other method details* (such as PCR conditions and the
  sequencing platform), and *3. Check projectMetadata and add what is missing*, on the right. Step 3
  lists the mandatory project terms still to give, each with its description and a field to give it
  in (a list to choose from where FAIRe has one), and *Add these values to the projectMetadata* adds
  those filled in; *Add a value by hand*, below, gives any other term. The primers come first because the assay you give
  each pair is used in step 2. Steps 1 and 2 start closed, as cards with coloured headers: open each in
  turn. Each step ends by pointing to the next. A PDF of scanned pages has no
  text to read: save it as text first.
- **Primers** are checked against a reference table of about 550 published primer pairs, most from
  Takahashi et al. (2023) and Wilderlab's assays. This keeps primer names as they are in the
  literature and catches typos in sequences. If your primers are not in it, add your own table.
  Each pair found has a tick box, as in find method details, and the assay name it will be added
  under: the reference table's name, to keep or change. Pairs whose two sequences in your methods
  match the reference table exactly come first, marked *exact match* in green, and come ticked.
  Untick any pair not used for these data, tick any other you used, and *Add the ticked pairs to the
  projectMetadata* adds them, for you to check in projectMetadata, on the right. Pairs found only
  from a primer name, for a gene whose sequences the methods already give, are less likely (one name
  can belong to several published pairs) and are hidden unless you ask for them.
- **Assay names** are given in *d*, with the primers: a short name you will keep, such as MiFish or
  LerayCOI, with letters, digits, hyphens and underscores only, and no underscores for a qPCR or
  ddPCR assay (FAIRe-fier reads its name after the last underscore of detected_notDetected_<assay_name>). FAIRe's `assay_name` labels
  the assay within the dataset: it links projectMetadata's columns to the OTU tables, libraries and
  qPCR results, and appears in file names and record IDs (GBIF occurrenceIDs, NCBI and ENA library
  names). The primer names, sequences, gene and references that people search on go to their own
  fields, from the reference table, whatever the assay is called. *Rename an assay*, in step 3,
  renames it in every row. *e. DNA results and the workbook* shows the names given in *d* and uses them for the
  OTU tables and libraries; it asks for names only when *d* has none.
- **Other method details**: in step 2, after the primers, *Find method details* reads the
  same methods for the filters, extraction kit, PCR conditions, sequencing kit, software, settings
  and reference databases, and lists each value it finds with a snippet of text from the source, its
  FAIRe requirement level and its term's record in papers tested. Values for terms the tool usually
  finds with high accuracy come first, ticked; the rest are listed under *Please check*, unticked, so
  each takes its own tick. Untick any of the first that do not fit your study, tick the others to keep
  (correcting any that are nearly right), and add them to projectMetadata. If any ticked values
  are values to check, the app lists them with their sentences and asks you to confirm that you
  have checked them before it adds them. Keep one value per term: if two are ticked for the same
  term (two sample volumes, say), the app asks you to choose one. Choose *Targeted (qPCR, ddPCR)*
  for methods of a targeted assay, so the values go to the targeted terms; the choice follows the
  assay type given under *b. Map sample information*. If the methods never mention DNA, PCR, primers or
  amplification, the step says so and proposes nothing. Its review sheet, which also lists the
  method terms not found, can be downloaded, filled in with Excel and loaded back on the right.
- **Adding a value** offers the FAIRe terms for one part of the checklist at a time, PCR and primers
  first, then library preparation and sequencing, bioinformatics and so on, or all of them.
- **Tables as CSV.** Each table a tool writes as TSV (tab-separated) is also offered as CSV, which
  Excel opens directly. The table of values on the right of *d* downloads as CSV too.
- **Other**, among the sample types, includes all the sample-type-specific fields, as in FAIRe-ator,
  so it is ticked on its own: ticking Other clears the other sample types, and ticking another clears
  Other.
- **A question mark** beside a label explains the term (*data dictionary*, *assay*, *raw* and
  *final* and so on) when the pointer rests on it, or when you move to it with the Tab key.
- **Optional fields**, such as the data dictionary, can be set back to *None* after choosing a file.

## Finding your way: the journey and the next step

The app answers, at every stage, *what should I do next?* Across the top of every page, the journey
bar shows the seven steps of the job, each with its status:

1. Prepare files (identify what each file is)
2. Map sample information (FAIRe mapper: propose mapping)
3. Review matches (the review sheet)
4. Complete methods and project information (projectMetadata)
5. Add DNA results and build the workbook (sampleMetadata, otuFinal and experimentRunMetadata, or ampData)
6. Check the workbook (FAIRe-fier)
7. Export or convert (NCBI, ENA, GBIF, OBIS or QIIME 2)

The *Next step* box, at the top of the sidebar, says what was just done, what needs attention and why,
and offers one button that goes there: identify the files, map the table, review the matches (with how
many need a decision), save a review that has changed, find the primers and method details, give the
mandatory terms still missing (with how many), add the DNA results, build the workbook, build it again
when the review or project values changed after it, check it, fix FAIRe-fier's errors and check again,
and, once it passes, convert it if you are publishing or analysing the data (converting is optional).
With no files, it offers your own files, the demonstration data or a blank template; with a FAIRe
workbook of your own, it goes straight to checking it (steps 1 to 5 are *Not needed*); and after
FAIRe-ator, it says to fill in the template, add it and check it.

The next step is violet, and nothing else is. Besides the box, a floating *Next step* button sits at
the foot of the window, so it is in view however long the page. On the page of the step it does the
step: it carries the label of the step's own button (*Identify my files*, *Save the review*, *Find
primers*, *Build the FAIRe workbook*, *Check the workbook*) and presses it, opening its section first
if it is folded. On any other page it goes to the step and rings that button in violet.

Each status has an icon and a word as well as a colour: **Done**, **To do**, **Optional**, **Out of
date**, **Waiting** (for an earlier step) and **Not needed**. The bar, the box, the mapper's step list
and the boxes of *e* all show one result, worked out by `R/journey.R` from what the app already keeps
(files, identification, mapping, review, project values and the mandatory terms still missing, the DNA
tables, the workbook and whether it is out of date, the last FAIRe-fier check), so they cannot
disagree. The journey recommends; it never stops you. Every step and page stays open, in any order,
and each step of the bar is a button that goes there.

## Going back, mistakes and warnings

Making a workbook takes several steps, and people go back to change one. The app keeps track:

- **Each step says where it stands.** The tabs a to e show *✓ done*, *! not saved* (a review with
  changes still to save) or *↻ redo* (an earlier step has changed since this one ran).
- **Running the mapping again keeps your review.** If you have reviewed the mapping, *b. Propose a
  mapping* asks first, and can carry your decisions over to the new mapping (see *Mapping in rounds*,
  below).
- **Writing the workbook checks the review first.** If the review has changes not yet saved, or has
  not been done, *e. DNA results and the workbook* says so and offers to save it, or to go to the review, before
  writing.
- **e. DNA results and the workbook goes in steps.** Step 1 shows what goes into the workbook, as boxes that
  join into it: projectMetadata from *d*, sampleMetadata from your sample table as mapped in *b* and
  reviewed in *c*, and your DNA results. Each box says where it comes from and whether it is ready
  (green), still needs something (orange) or is optional (grey). Step 2 asks for the OTU or ASV tables
  (or the qPCR or ddPCR results), and says what to check in them; step 3 for run reports or library
  tables, which are optional; and the last step writes the workbook, which then comes into view on
  the right.
- **A workbook that is out of date says so.** If the review or the project values change after the
  workbook was written, the sidebar and the Check and Convert pages say the workbook in use is out of
  date, with a link to write it again.
- **Nothing is lost by accident.** Loading the demonstration, or *Remove all files*, asks first when
  there is work in the session, and the browser asks before you leave or reload the page.
- **Errors say what went wrong and what to do.** An error stays until you close it and is repeated
  under the field it is about. When a tool stops, its result gives the reason in plain words for the
  common cases (a file that is not an Excel workbook, a missing sheet, text that is not UTF-8, a
  missing package and so on), with the tool's own message below.
- **Warnings are listed where you see them.** Writing the workbook lists its warnings, and the
  mandatory terms still with no value, in the result.
- **Some values are checked as you type**: the UTC offset in *b*, and the project ID of the blank
  template. Assay names are checked when you add them in *d*, and the project_id in *d* when the
  workbook is written.
- **Dates that could be read two ways are caught early.** If a date column has values such as
  06/09/2017 and none settles whether the day or the month comes first, *b. Map sample information* asks,
  and your answer sets the date order beside the table.
- **The Convert forms offer the workbook's own fields**, such as the field that marks replicates for
  NCBI, in drop-downs you can also type into.

The app also works from the keyboard, with a visible outline on the control in focus, and has labels
for screen readers on its icons and the review's drop-downs. An automatic check (axe-core) finds no
problems in the app's own pages; the few it reports come from the page framework (bslib).

## Mapping in rounds

Data often arrive in rounds: more samples, or new measurements for samples already mapped. You need
not review the whole table again.

- **In the same session**, change the table (add it again under the same name, or choose the new
  version) and run *b. Map sample information* again: it asks whether to keep your decisions.
- **In a later session**, add the new table and the review sheet you downloaded at *c. Review the
  mapping* last time. At *b. Map sample information*, under *Mapping this table again?*, choose the review
  sheet as the *Earlier review*. *a. Prepare your files* recognises review sheets, so only they are offered.

Either way, the decisions are carried over: every rejection and change, and every acceptance where
the mapper still proposes the same term. They are saved as the review in use, and a message says
how many were carried over and which columns are left to review. In *c. Review the matches*, those
come first: columns marked *check again* (you accepted another term before) and new columns for
review. The carried-over decisions follow, marked *carried over*; *Show the decisions carried over*
hides them. Propose mapping does the carrying over, so Galaxy users get the same result from its
*Earlier review* input.

A review sheet added at *c. Review the matches* (the Excel route) is for this mapping. If it lacks a
row for a column, that column's decision is left as it is, and an Accept of a term the mapper no
longer proposes is left for you to decide; the message suggests choosing the sheet at step b
instead.

## Keeping the review thorough

The tools propose; a person decides. Values that go into the workbook unchecked are the main risk, so
the app makes the review hard to skip and leaves a record of how it was done:

- **The language model's suggestions are taken one row at a time.** Each row for review shows the
  model's suggestion with a *Use this suggestion* link. There is no button to take them all. The review
  sheet records each match the reviewer took from the model (*chosen by a model, confirmed by the
  reviewer*), and the workbook's log counts them.
- **Values to check need a second look.** Adding values to check from *Find method details* opens a list
  of them with their sentences, to confirm before they are added.
- **Matches still for review stay out of Mandatory and commonly confused terms.** Ticking *Also write the
  matches still for review* in *e. DNA results and the workbook* gives a first draft only: the matches for Mandatory
  terms and for terms that are often confused (such as `samp_size` and `samp_vol_we_dna_ext`) are still
  left out until you decide them, and the workbook's README and log say it is a draft.
- **The workbook says how it was reviewed.** The README sheet and the log have a *Review* section: how
  many matches the reviewer accepted, changed and rejected, how many came from the model, and how many
  values from *Find method details* were accepted as proposed or changed, for terms found reliably and
  for values to check. Each value from *Find method details* is listed in the log with what the tool
  proposed.
- **A warning when everything was accepted.** If 10 or more matches for review, or 10 or more values to
  check, were all accepted as proposed, the app shows a warning. That is what a decision filled down a
  column looks like. If each was checked, nothing more is needed.
- **A pass is not proof.** A workbook that passes FAIRe-fier has the right format and every required field
  filled in. FAIRe-fier cannot tell whether the values are right; that rests on the review.

The Galaxy tools do the same, apart from the first two, which belong to the app's screens: in Galaxy the
model's answers stay in the review sheet for the reviewer to decide, and values from *Find method
details* go through its review sheet.

## Downloading and running it

The app needs R and Python on your computer, and a copy of this whole repository: the app is in the
`shiny` folder and runs the tools in the `tools` folder beside it, so keep the two folders together.
Setting it up takes about 15 minutes the first time, most of it downloading packages. After that, it
starts in a few seconds.

### The quick way: one line in R

With R (4.1 or later) and Python (3.10 to 3.13) on your computer, paste this line into the R console
(in RStudio, the *Console* tab) and press Enter:

```r
source("https://raw.githubusercontent.com/FAIR-eDNA/FAIRe-Galaxy/main/shiny/start.R")
```

The first time, it downloads this repository, runs setup.R, and opens the app in your web browser.
Afterwards, the same line checks for a newer version, downloads it if there is one, and starts the
app. To stop the app, press Esc in the R console, or *Stop* in RStudio.

Use this line each time you start the app. Starting it another way (*Run App* in RStudio, or
`run_app.R`) uses the copy you have, without updating it. Whichever way you start it, the app's
*Start* page says when a newer version is out (if your computer can reach GitHub).

#### Where the app is kept

You can let the app choose its folder, or choose one yourself.

**Let the app choose (the simplest).** Run only the line above. The app goes in a folder called
`FAIRe-Galaxy` in your user folder:

- on Windows, `C:\Users\<your name>\FAIRe-Galaxy`;
- on a Mac, `/Users/<your name>/FAIRe-Galaxy`.

On Windows this is one level above your Documents folder, which RStudio's *Files* pane calls *Home*,
so the app does not show there. It is kept out of Documents because OneDrive often syncs that folder,
and syncing does not suit the thousands of small files in the app's Python environment.

**Choose your own folder.** The first time only, run this line before the one above:

```r
Sys.setenv(FAIRE_HOME = path.expand("~/R Projects/FAIRe-Galaxy"))
```

Replace `R Projects/FAIRe-Galaxy` with the folder you want. `~` stands for your RStudio *Home*, so
`~/R Projects/FAIRe-Galaxy` is a folder called FAIRe-Galaxy inside the *R Projects* folder you see
there. A full path also works, written with forward slashes, such as `"D:/Work/FAIRe-Galaxy"`. Give
a new folder or an empty one, and the app is set up there. The script remembers the folder (in R's
settings folder for FAIRe-Galaxy), so from then on the one line is enough. If you choose a folder
after the app is already set up elsewhere, the old copy is left as it was; delete that folder to free
the space. If your R projects are in a folder that OneDrive syncs, letting the app choose is the
better option.

Either way, each run prints the folder in the R console ("The FAIRe tools app is in ..."). Set up,
the app takes about 250 MB.

A few more things to know:

- The folder is replaced whenever a newer version arrives, keeping only the Python environment in
  `shiny/.venv`, so keep your own files somewhere else.
- If you already have a copy you downloaded or cloned yourself, set `FAIRE_HOME` to its folder. The
  line then sets that copy up if it needs it and starts it, and leaves updating it to you.
- If setup stops because it found no suitable Python, install Python as step 1 below describes,
  restart RStudio, and run the line again.

To do the same by hand, follow the steps below. They are written for Windows, with the differences
for a Mac in brackets.

### Where to type the commands

Some steps ask you to type a command. You can do this without leaving RStudio:

- **RStudio's Terminal tab**, next to the Console tab at the bottom left (if it isn't there, choose
  *Tools > Terminal > New Terminal*). Type the commands as they are written here.
- **The R console**, by wrapping a command in `system()`, for example `system("py --list")`.

Windows' own PowerShell or Command Prompt (search for them in the Start menu), or Terminal on a Mac,
work the same way. Lines that start `Sys.setenv(` are R, and go in the R console.

### 1. Check for R and Python, and install what's missing

- **R**, version 4.1 or later, from [cloud.r-project.org](https://cloud.r-project.org), and
  RStudio from [posit.co/download/rstudio-desktop](https://posit.co/download/rstudio-desktop/).
  RStudio is optional, but makes the next steps easier.
- **Python**, version 3.10 to 3.13. Version 3.14 is too new for some of the tools' packages. To see
  whether you have it, run:

  ```
  py --list
  ```

  It lists the versions installed. (On a Mac, run `python3 --version`.)

  If it says `'py' is not recognized`, check for Python under its usual name:

  ```
  python --version
  where.exe python
  ```

  If `python --version` gives 3.10 to 3.13, and `where.exe` gives a path that is not under
  `...\AppData\Local\Microsoft\WindowsApps\`, you have a suitable Python: go on to step 2. If it says
  *Python was not found; run without arguments to install from the Microsoft Store*, or the only
  path is under `WindowsApps`, there is no Python yet: that path is Windows' link to the Microsoft
  Store.

**Installing Python.** Go to [python.org/downloads/windows](https://www.python.org/downloads/windows/)
and download the *Windows installer (64-bit)* of the latest Python 3.13. Use python.org's installer:
the Microsoft Store's Python doesn't work well for the separate Python environment setup.R makes. On
the installer's first screen, tick **Add python.exe to PATH**, then choose
**Install Now**. It installs for your account only, so it shouldn't need administrator rights, and
it adds the `py` launcher. (On a Mac, use the macOS installer from
[python.org/downloads/macos](https://www.python.org/downloads/macos/).)

Then close and reopen your terminal and run `py --list` again: it should show 3.13. **Close and
reopen RStudio too**, as it only reads the list of programs on your computer when it starts.

At CSIRO and other organisations, R, RStudio and Python may also be in the Company Portal or software
centre, which is the place to look if an installer is blocked.

### 2. Download the repository and unpack it

The app is in the public repository [FAIR-eDNA/FAIRe-Galaxy](https://github.com/FAIR-eDNA/FAIRe-Galaxy),
so no GitHub account is needed.

- **Without git:** open [the repository](https://github.com/FAIR-eDNA/FAIRe-Galaxy), press the green
  *Code* button, choose *Download ZIP*, and unzip the file somewhere convenient, such as
  `Documents\R_projects`. The folder it makes is called `FAIRe-Galaxy-main`. You can rename it.
- **With git:** `git clone https://github.com/FAIR-eDNA/FAIRe-Galaxy.git`

Unpack the whole repository, not only the `shiny` folder. Afterwards, `shiny` and `tools` sit side
by side:

```
Documents\R_projects\FAIRe-Galaxy-main\
    shiny\      the app
    tools\      the FAIRe tools the app runs
    demo\  docs\  workflows\ ...
```

If you have an older copy of the app, such as one downloaded from the private repository it was first
built in, rename or delete that folder, and set up the new one as below. Its Python environment
belongs to the old folder.

### 3. Set it up (once)

- **In RStudio:** open `shiny/setup.R` from the folder you unpacked. Choose *Session > Set Working
  Directory > To Source File Location*, then press *Source* (top right of the script).
- **In a terminal:** go to the `shiny` folder, for example
  `cd Documents\R_projects\FAIRe-Galaxy-main\shiny`, and run `Rscript setup.R`. If `Rscript` is not
  found, give its full path, such as `"C:\Program Files\R\R-4.5.1\bin\Rscript.exe" setup.R`.

setup.R does four things:

1. installs the R packages the app uses;
2. finds a Python 3.10 to 3.13 (the `py` launcher first, then `python`);
3. makes a separate Python environment for the tools, in a folder called `.venv` inside `shiny`, so
   it doesn't change any other Python on your computer;
4. installs the tools' Python packages into it, at the versions the Galaxy tools use.

It ends with a check table. Every row should say *yes*.

**How the app uses Python.** There is nothing to set up in R for Python (no reticulate). The app runs
each tool as a separate program, as Galaxy does, using the Python in `shiny/.venv`. That is why
setup.R makes it, and why a new copy of the app needs setup.R run once.

### 4. Start the app

- **In RStudio:** open `shiny/app.R`. Choose *Run External* from the small arrow beside *Run App*,
  then press *Run App*. The app opens in your web browser.
- **In a terminal:** in the `shiny` folder, run `Rscript run_app.R`. The app opens in your web
  browser. If it does not, go to http://127.0.0.1:7788.

The app runs only on your computer: nothing you add is sent anywhere, except the column details you
choose to send to a language model in the optional review step, and the taxon names edna2obis looks
up in WoRMS or GBIF. To stop the app, close the browser tab and press *Stop* in RStudio, or Ctrl+C in
the terminal. Everything it wrote in that session is deleted, so download what you want to keep from
the *Outputs* page first. To use it again later, repeat step 4 only.

### If something goes wrong

- **The check says NO against Python.** setup.R found no Python 3.10 to 3.13. Install one (step 1),
  restart RStudio and run setup.R again. If Python is installed but still not found, tell setup.R
  where it is. Get its full path with

  ```
  py -3.13 -c "import sys; print(sys.executable)"
  ```

  then, in the R console, give that path with forward slashes, and run setup.R again:

  ```r
  Sys.setenv(FAIRE_PYTHON_BASE = "C:/Users/you/AppData/Local/Programs/Python/Python313/python.exe")
  ```

- **pip could not install the packages.** The messages above the check table say why. On a work
  network, a proxy can stop pip downloading packages; running setup.R from home, or off the VPN,
  usually gets round it.
- **A tool stops with a message that a package is missing.** Run setup.R again: it installs only
  what is missing.
- **Port 7788 is in use** (when starting with `Rscript run_app.R`). Start it on another port, for
  example `FAIRE_PORT=7790` before the command on a Mac, or `$env:FAIRE_PORT = "7790"` first in
  PowerShell. RStudio's *Run App* chooses a free port itself.

### Getting a newer version

If you start the app with the one line above, it updates itself: run the same line again. The app's
*Start* page says when a newer version is out, for a copy the one line installed. Otherwise,
download the repository again (step 2) and run setup.R again (step 3), which only installs what has
changed. With git, `git pull` in the repository folder does the same as downloading.

### Settings

Three settings can be given as environment variables: `FAIRE_TOOLS_DIR` to use a copy of the tools
somewhere other than `../tools`, `FAIRE_PYTHON` to use a Python other than the one in `.venv`, and
`FAIRE_PORT` for another port than 7788 (useful if something else on your computer uses it).
`FAIRE_PYTHON_BASE` tells setup.R which Python to make `.venv` from. For the one-line start
(`start.R`), `FAIRE_HOME` sets the folder the app is kept in (and the script remembers it), and setting `FAIRE_SETUP` to any value
(`Sys.setenv(FAIRE_SETUP = "yes")`) runs setup.R again before the app starts.

## Trying it with the demonstration data

The Start page offers three demonstrations (`demo/README.md`), from the fullest dataset to the least
a dataset needs:

- **SEA-MES** (`demo/seames`): a small cut of CSIRO's SEA-MES eDNA data record (Deagle et al. 2025),
  metabarcoding with sequences, curated taxa, a run report and methods. It fills every sheet, for
  every conversion.
- **Khapra beetle** (`demo/khapra`): the published files of a qPCR study (Trujillo-González et al.
  2022), a sample table and 766 reactions, to a workbook with ampData and a Darwin Core archive of
  presence and absence records for GBIF.
- **Nova Scotia eelgrass** (`demo/eelgrass`): the published files of a COI metabarcoding study
  (Trask et al., Dryad), a table of reads per species and sample and the site coordinates, with no
  sample table, controls or sequences, to presence records for GBIF.

Choosing one and pressing *Load the demonstration data* adds its files to *Your files* and fills in
the forms for them, so you can follow each step through. Each tool still has to be run by pressing
its button, and the review is done by hand, as a person would do it. The values for the whole project
start empty: you find them in the dataset's files with *find primers* and *find method details*, and
type the rest, as you would with your own data. Where the published files leave out a detail, a notes
file in the demonstration gives it, with its source. The Start page lists the steps for the one
loaded, with the values to keep and to type. edna2obis looks the names up in WoRMS or GBIF, so it needs internet
access, and its two steps were not run on the demonstration in testing; the Darwin Core build was
tested through the app's code on edna2obis's own test data, with its stand-in mapping table.

What you should see: the mapping accepts 11 of the table's 23 columns, sends 6 for review and finds
no term for 6. *Fill in example decisions* gives a reviewer's decisions for these rows, each with its reason
(`dev/faire_mapper_seames/reviewer_decisions.tsv`). Once the review is saved, the workbook has 13
samples and 58 FAIRe terms, plus 9 columns kept as their own terms, with the 16S ASV table as otuRaw
and taxaRaw and the 48 curated fish taxa as otuFinal and taxaFinal. FAIRe-fier passes both sheets, with
a warning for each of the 9 columns kept as their own terms, which the checklist does not list.
FAIRe2NCBI writes 13 BioSamples and 13 SRA rows, and FAIRe2ENA 13 samples and 13 experiments and runs.
On 25 November 2026, with the values for the whole project found and typed as the Start page's steps
say (version 0.12.3), the workbook had 62 FAIRe terms, FAIRe-fier passed both sheets, FAIRe2ENA wrote
the same experiments and runs, and FAIRe to Darwin Core wrote the same 108 records.
(Tested 13 November 2026, up to the workbook through the app and the conversions from the command
line with the app's settings. On 10 November, version 0.1.0 also ran FAIRe2MDT, which writes a
workbook for Fish16S, and FAIRe2QIIME, which writes a metadata file and a manifest. On 23 November,
version 0.8.0 gave the same mapping, workbook and FAIRe-fier result through the app's server code,
and FAIRe to Darwin Core wrote 108 presence records for the 11 samples, leaving out the 2 controls.)

For the khapra beetle demonstration: *a. Prepare your files* finds the sample table, the qPCR results, the
taxon table, the README and the notes from the paper. *Fill in example decisions* rejects *sample
type* (kept as the authors' own term) and changes *Category* to samp_category and *Extraction
technique* to nucl_acid_ext_kit. The workbook has 90 rows (57 samples, 33 controls), ampData with the
766 reactions, and detected_notDetected for each of the four assays (each assay on each machine). Apply
mapping warns about a Cq of 0 and Cq values above the assays' cycle numbers, which are in the
published data. FAIRe-fier passes both sheets. FAIRe to Darwin Core writes 162 records: 75 present and
87 absent, with the controls left out. (Tested 23 November 2026 through the app's server code with
`shiny::testServer`, in R 4.3 with shiny 1.8; again on 25 November 2026, with the values for the whole
project found and typed as the steps say.)

For the eelgrass demonstration: the mapping accepts 11 of the sample table's 13 columns and sends
*Replicate* for review, which the example decisions reject. The workbook has 50 samples, with the
species table as otuFinal and taxaFinal (138 taxa, each named by its seq_id). It lists seq_run_id
among the mandatory terms with no value, and warns that dna_sequence is empty. FAIRe-fier passes
both sheets. FAIRe to Darwin Core writes 869 presence records. (Tested the same way, 23 and 25
November 2026.)

## How it works

- `app.R` holds the pages' behaviour; `R/ui.R` the pages themselves; `R/demos.R` the demonstrations
  (their files in `demo/`, the forms each fills in and the reviewer's decisions); `R/convert.R` what a
  workbook holds and whether each conversion can run on it; `R/taxa_review.R` the names edna2obis's
  matching changed, and a copy of its mapping table with a person's choices; `R/tools.R` one
  function for each Galaxy tool, building its command line; `R/runner.R` finds Python, R and the tools and runs a
  command; `R/helpers.R` reads the review sheet and the other files the tools exchange; and
  `python/fill_review_sheet.py` writes the decisions from the review screen into a copy of the review
  sheet, leaving the rest of it (the drop-downs, the colours and the other sheets) as it was.
- `setup.R` installs what the app needs, `run_app.R` starts it, and `start.R` is the one-line start:
  it downloads the repository (or a newer version of it) into one folder, runs setup.R when needed,
  then runs run_app.R. It checks for a newer version by reading the commit at the tip of `main` from
  GitHub, and records the commit it installed in `.faire_app_version`. The app makes the same check
  once each time it starts, for the notice on its Start page (`newer_app_available()` in
  `R/helpers.R`); it says nothing when it cannot reach GitHub, or when there is no
  `.faire_app_version` (a copy you downloaded or cloned yourself). A folder chosen with
  `FAIRE_HOME` is remembered in `app_folder.txt` in `tools::R_user_dir("FAIRe-Galaxy", "config")`.
- The files a person adds, and everything the tools write, go into a folder for the session in R's
  temporary folder. Each run has its own folder, with its inputs, outputs and a log of the exact
  command (`run_log.txt`), so any file can be traced to the run that wrote it. The *Outputs* page
  lists the runs and downloads the lot as a zip. The folder is deleted when the session ends.
- The workbook written by the mapper becomes the *workbook in use*, which the Check and Convert pages
  take by default. A workbook from the person's files can be chosen instead.
- Tests: `tests/test_journey.R` (the journey's stages), `tests/test_taxa_review.R` (the names edna2obis's
  matching changed), `tests/flows/*.R` (each demonstration through the mapper, writing its workbook), `tests/conversions.R` (every conversion on those workbooks, against the
  Convert page's verdicts) and `tests/browser/journeys.py` (the pages in Chrome). From the `shiny`
  folder: `FAIRE_TEST_OUT=/tmp/flows Rscript tests/flows/seames.R` (and eelgrass, khapra), then
  `FAIRE_TEST_OUT=/tmp/flows Rscript tests/conversions.R`. edna2obis's name matching needs internet
  access; for the browser tests, start the app and run `journeys.py` with the same
  `FAIRE_TEST_MAPPING=/tmp/test_mapping.tsv`, and a table made by `tests/browser/test_mapping.py` stands
  in for the lookup (this variable is for tests only).
- The language model step is optional, as in Galaxy. The key is passed to the tool through its
  environment and is never written to a file, and the model's answers are only suggestions that a
  person confirms, row by row.

## Hosting later

The app is written to move to a server with little change. Shiny Server or Posit Connect can run the
folder as it is, with the tools beside it and the Python environment made by `setup.R`. Points to
settle then:

- **Uploaded data.** Each session's files are kept in their own folder, reached only through that
  session's random link, and deleted when the session ends. A hosted version should say this on the
  Start page, set a limit on upload size (500 MB now, in `app.R`), and clear old session folders if a
  session ends without notice.
- **Several people at once.** Tools run one after another within a session, and a long run holds that
  session until it finishes. Shiny Server runs each person in their own session, but heavy use would
  need more processes, or runs moved to a background queue.
- **The language model.** A hosted version would hold the key on the server (as Galaxy's
  `FAIRE_MAPPER_SERVER` does), with a limit on use, and no longer ask people for theirs.
- **Internet access.** edna2obis needs to reach WoRMS and GBIF from the server.

## qPCR and ddPCR results

For a targeted assay, *e. DNA results and the workbook* takes one or more tables of qPCR or ddPCR results, one
row per reaction, under *qPCR or ddPCR results*. The reactions go to ampData, and each sample's
detected_notDetected for each assay is worked out from them, as apply mapping does in Galaxy:

- 1 when at least one reaction amplified, 0 when none did, and *not applicable* for a sample not
  tested with that assay. Check this against your study's detection criteria;
- the technical replicates are numbered when the table has no replicate column;
- Cq values above the assay's number of cycles (pcr_cycles in the project values) are reported.

The table's columns are found by name (Sample ID, Assay or Target, Cq or Ct, Replicate, Plate,
Copies). Its assay values must be the assay names given in *d*. Choose *Targeted* as the assay type
in *b. Map sample information* first. *a. Prepare your files* recognises such a table as *qPCR results*.

the *Convert* page, *GBIF and OBIS (presence and absence)*, runs FAIRe to Darwin Core on the workbook: one
record per sample and assay for a targeted assay (present or absent), or per sample and sequence for
metabarcoding data (present), with the controls left out. Its report shows below the result.

## Not yet in the app

- The mapper's model script for methods text (`faire_mapper_methods.py`) is not on the forms.
- edna2obis's custom eMoF template and EML from YAML files, and the less used advanced settings of
  the tools, are left out; the Galaxy tools have them.
- FAIReSheets (the Google Sheets template maker) is not included, as it works inside Google Sheets.

## Credits

The app was written by Oliver Berry (CSIRO), with Claude (Anthropic), to sit beside the FAIRe Galaxy
tools. It is supported by the Southern eDNA Society, whose logo is at the top left, and is part of the
Make eDNA FAIR initiative, whose logo is at the top right (`www/make_edna_fair.png`).
The tools it runs belong to their own developers; each tool folder in `../tools` gives its
upstream repository and licence. The FAIRe checklist is described in Takahashi et al. (2025)
*Environmental DNA* 7: e70100.
