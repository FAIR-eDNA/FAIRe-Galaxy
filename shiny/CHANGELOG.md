# Shiny app: version history

Newest first. The app's [README](README.md) describes the current version.

## 0.21.1 (18 December 2026)

The button to press next is ringed in the next-step colour (violet) until it is pressed: a few pulses
when it is ringed, then a steady ring. It was ringed only for a moment after the next-step card or the
floating button was used. In *d. Methods and project information* the ring follows the parts in turn:
Find primers, *Add the ticked pairs*, Find method details, *Add the ticked values*, then *Add these
values* once a missing mandatory value is typed. A button in a closed section rings the section's
heading. The next-step card names each of these as it comes (Add the primer pairs you used, say).
`tests/test_journey.R` checks the order.

## 0.21.0 (14 December 2026)

Goes with the sense check 0.3.0 and the new FAIRe remove taxa 0.3.0 (at the sense check's version,
as the two are one ToolShed repository). Below the sense check on the Check page, *Taxa to remove
from the final tables* lists the taxa from people, pets or farm animals (by genus, so an ASV named
only *Bos* is listed too) and those with reads in negative controls, none ticked. The person ticks
the ones to remove, or types names, and the app takes them out of otuFinal and taxaFinal, keeps them
in the raw tables, lists them in a sheet *Taxa removed*, sets screen_contam_method and checks the
workbook again. The removal is made again whenever the workbook is written again.
`tests/flows/remove_taxa.R` and `tests/flows/remove_ticked.R` check it.

## 0.20.3 (14 December 2026)

Goes with FAIRe mapper 0.23.3 and the sense check 0.2.1: a row with a control type and no
samp_category is that kind of control, and the rest samples, so a control's samp_category is no
longer "not applicable: control sample". The list of values for samp_category no longer offers the
missing-value terms, as every row is a sample or a kind of control.

## 0.20.2 (14 December 2026)

A project value you give or change in *d.* (in the table, by hand, in the boxes for the missing
terms, from a file of values, or as a correction on the Check page) is yours: adding the primer pair
again no longer replaces it, and the message names the values kept. Under *Find method details*,
each env_ term's ENVO classes are one list in place of a radio button for each, with *None of these*
chosen until you pick one; the chosen class's ENVO definition and its sentence from the methods show
below the list. Both as on the web page.

## 0.20.1 (13 December 2026)

The sense check is drawn with each check of a workbook, as on the web page; *Draw it again* redraws
it.

## 0.20.0 (13 December 2026)

**Sense check**, under *2. Check*: the workbook's data in a few pictures (a map of the samples,
dates, reads per sample, controls with reads, what was detected, qPCR) with a list of things that
look wrong. The page shows in the app and downloads as HTML; a PDF copy is written too when
WeasyPrint is installed (`pip install weasyprint`), and printing the page gives the same.

## 0.19.0 (13 December 2026)

In d., each value for every sample (a term of sampleMetadata) has a choice of rows, under the
project values table: every sample including controls, the samples only, or none (the sample table
gives it). FAIRe's rule is the default. The choice is in the table you download, and a table you
load with an applies_to column keeps it.

## 0.18.0 (13 December 2026)

Goes with FAIRe mapper 0.22.0: a value for every assay reaches each assay without its own, and *Find
primers* no longer proposes a species as a metabarcoding pair's targetTaxonomicAssay, so the
eelgrass demonstration asks you to give *Metazoa* for LerayCOI. The Darwin Core form offers GBIF or
OBIS (whose checks include GBIF's), without GBIF and OBIS.

## 0.17.0 (12 December 2026)

Goes with FAIRe mapper 0.21.0, which also offers the ENVO classes the methods name (peatland,
seamount, waterhole). In d., each env_ term's options are one choice, with *None of these* chosen
until you pick one: several classes may fit, and the choice is yours.

## 0.16.0 (11 December 2026)

Goes with FAIRe mapper 0.20.0, whose *Find method details* offers a few ENVO classes for
env_broad_scale, env_local_scale and env_medium, from the setting the methods name. On the Check
page, the boxes for these terms show the options found in the methods as buttons, one click each,
above the ENVO search.

## 0.15.0 (11 December 2026)

. Help with the values each FAIRe term allows. On the Check page, the box for a term with a list of
values (samp_category, for example) offers FAIRe's values and the missing-value terms, and the boxes
for env_broad_scale, env_local_scale and env_medium search the Environment Ontology (ENVO) as you
type: pick a class and it is written as FAIRe needs, `label [ENVO:id]`. The value box for project
values does the same once a term is chosen. *FAIRe terms and resources*, in the menu bar, opens
every term of the checklist, searchable, with its definition, whether it is needed, its format and
allowed values (with an ENVO search for the env_ terms), and links to the FAIRe guidelines, the
checklist, ENVO, MIxS, Darwin Core, OBIS and GBIF. A term's name in the Check page's table opens it
there. The search is `R/vocab.R`, which ranks as the tools' `faire_vocab.py` does (the web page's);
`tests/vocab.R` checks that they agree.

## 0.14.0 (11 December 2026)

Goes with FAIRe mapper 0.19.0. Reviewing the matches has a fourth decision, **Leave out**, for a
column not wanted in the workbook at all. Reject still keeps a column under its own heading, as a
user-defined field. *How reviewing works* now explains every choice, No decision included, and the
Check page's note on extra columns says how to drop one.

## 0.13.0 (11 December 2026)

. Everything to correct is listed in one place, the Check page, and corrected there. The workbook is
checked with FAIRe-fier as soon as it is written, and the mapper's warnings from writing it join
FAIRe-fier's findings (FAIRe-fier reads projectMetadata and sampleMetadata only, so a missing
seq_run_id in experimentRunMetadata is found by the mapper alone). Each correction also goes back to
where its value comes from, so the workbook keeps it when it is written again: a value for the
project, or for every sample or library, joins the project values (*d*); a UTC offset for the dates
goes to *e* and the workbook is written again; a value for one sample is made again after each
writing. Samples with no value for the same term share one box when one value is credible: when the
other samples share a value (offered as a suggestion) or none has one, and the term is not one that
differs by sample (identifiers, dates, coordinates, depths, file names). The findings table's header
stays over its columns, and an empty mandatory value reads as such.

## 0.12.0 (11 December 2026)

, from a trial of the app. On the Check page, each of FAIRe-fier's errors and warnings has a box for
its correction, beside the term, as on the web page: type the value (or use the one FAIRe-fier
suggests) and *Apply my corrections and check again* changes the workbook and checks it again. For a
term missing from every sample, the box takes a value for all of them. The corrections are made
again when the workbook is written again in *e*. The links to where each value is set stay beside
the boxes, for corrections that belong in your sample table, the review or the project values. A
project term written from a column of your table has no box: the match is the mistake, and its link
goes to the review. `python/apply_fixes.py` makes the corrections, as `web/engine.py` does.

## 0.11.2 (9 December 2026)

, from a trial of the app. A sample name used twice is shown in *b* with the rows of your table it
is in. If FAIRe-fier will not check the workbook for that reason, the next step says how to correct
it: add the corrected table again under the same name, map it again keeping your decisions, then
build and check. Adding a new copy of the table already mapped marks the mapping out of date and
asks you to map it again. On the Check page, every error now links to where it is corrected: a
column's row of the review in *c*, or the value in *d* (ringed in the table, or offered in *Add a
value by hand* when there is none yet). The links to *c*, which did nothing, now work. The next-step
button for FAIRe-fier's errors goes to the list of errors, and no longer leaves you where you were.

## 0.11.1 (9 December 2026)

, as in the web page: once FAIRe-fier has checked the workbook the mapper wrote, its README says
what FAIRe-fier found instead of asking you to run it; each problem on the Check page that comes
from a column of your table links to that column's row in *c*, and a project term written from a
column (a value for each sample) is explained; and the project values in *d* are grouped by the
checklist's sections, with each assay's primers and targets in a band of their own.

## 0.11.0 (9 December 2026)

, from a colleague's test of the app: the next step is easier to find and the workbook easier to
see. The next step has a colour of its own, violet, used for nothing else: the *Next step* box, the
current step in the journey bar, and a new floating button at the foot of the window. On the page of
the step, that button takes the label of the step's own button (*Build the FAIRe workbook*, say) and
presses it, so you need not scroll to the bottom of the page to find it; elsewhere it goes to that
page and rings the step's button. The workbook, the end product, is shown large with a *Download the
workbook* button once it is built (on *e*) and once it passes FAIRe-fier (on the Check page), and
the sidebar's *Workbook in use* has the same button. With FAIRe mapper 0.18.2 and FAIRe-fier
+galaxy6: readable column widths, README counts that follow your edits, and extra columns reported
as notes (blue), not warnings.

## 0.10.4 (2 December 2026)

The app reads the review sheets of FAIRe mapper 0.14.0, whose headings are below a title and a count
of the decisions still needed, as well as those of earlier versions, and writes the decisions made
on screen into them in the same way. The review sheet a person downloads from *c* is the new one:
the rows that need a decision first and highlighted, example values, and the additional checks on
the rows they concern. Workbooks gain the *What the mapper changed* sheet.

## 0.10.3 (30 November 2026)

, from Oliver's use of the app: the Start page responds as soon as it appears. Its setup table
started Python five times, one after another, to check Python and each tool's packages, and the app
could not respond until it had finished, so a demonstration loaded straight away could take several
seconds on a laptop. The check now starts Python once, in the background from when the app starts,
and the table shows the result when it is ready. The app also turns off R's byte compiler while it
runs (R's setting comes back when the app stops): it recompiled every output and observer for each
new page. And start.R passes on the commit it has just found on GitHub, so the notice of a newer
version doesn't ask GitHub again. On the test computer, a demonstration loaded as soon as the page
appeared took 2 to 4.5 s, and now takes about 1 s; once the page has settled it takes 0.3 s. For
metabarcoding, *d* no longer asks for pcr_0_1: FAIRe mapper 0.13.4 writes 1, as metabarcoding always
uses PCR. A targeted study is still asked, as some targeted methods, such as LAMP, use primers
without PCR.

## 0.10.2 (28 November 2026)

The Convert page's checks reach Galaxy and the AI assistant. The ENA runs form starts at *Taken from
the workbook*, which FAIRe2ENA now does itself (its Galaxy form started at a fixed instrument). The
names edna2obis's matching changed are found by the Galaxy tool, as its *changed names* output
(`changed_names()` in `edna2obis_galaxy.py`); the app reads that table, so Galaxy and the app share
one set of rules, and `R/taxa_review.R` keeps only the choices on the page. QIIME 2 is no longer
said to need a target_subfragment for each assay on the same target gene: it converts each on its
own and names its files by assay, as `tests/conversions.R` now checks on FAIRe2QIIME's own test
workbook. The Galaxy converters' help says what each needs from the workbook, and the assistant's
`convert check` reports the same for its conversions.

## 0.10.1 (28 November 2026)

After *1. Match taxa* in the OBIS and GBIF (Darwin Core) tab, the page lists only the names the
matching changed, where it used to show the whole mapping table (every candidate for every name, in
about 20 columns). The names matched as your taxonomy tables give them (after tidying, such as `_`
to a space or dropping `sp.`) are counted. The changed ones are grouped by why, each with a plain
reason: *classification disagrees with your string* (only the name agrees, so it may be a namesake
in another group, listed first), *more than one candidate*, *not found* (incertae sedis), *matched
at a higher rank*, *accepted name used* (a synonym replaced) and *matched to another spelling*.
Nothing needs doing: a person may choose another candidate, or no match, in the row's *Use* list,
and the archive is then built from a copy of the table with those choices, which can also be
downloaded. The box above *2. Build* notes how many names were changed and how many choices will be
used. The checks are in `R/taxa_review.R` (tests in `tests/test_taxa_review.R`);
`tests/conversions.R` checks that a choice, and *no match*, reach the archive.

## 0.10.0 (28 November 2026)

The Convert page says whether each conversion can run on the workbook, and how to make it possible
when it cannot. A table at the top lists each destination, what it is for and, for the workbook
chosen, *Ready*, *Needs ...* (such as *a run ID*, *read file names* or *a centre name (on its
form)*) or *Not for a targeted study*; its links open the tab. Above each tool's button a box gives
the same verdict in full: what is missing, where to add it (in the workbook, in *Make a workbook,
e*, with a button for a workbook written here, or on the form) and any default the tool will write
that may be wrong, such as FAIRe2ENA's 0 m for samples with no depth. The verdicts follow the form:
choosing *No, metadata only* for QIIME 2, or a fill value for NCBI's empty mandatory fields, changes
them at once. The checks are in `R/convert.R`, from each converter's own requirements.
`tests/conversions.R` runs every conversion on the demonstration workbooks (SEA-MES, eelgrass and
khapra) and on copies with the missing values filled, with the page's starting settings and others,
and checks that a conversion said to be ready runs and one said to need something stops: 42 runs,
all agreeing. The ENA runs form now starts at the workbook's instrument, where it always started at
Illumina MiSeq. The run found three faults in the tools, fixed in FAIRe2NCBI (instrument names such
as *Illumina NextSeq 2000*, NCBI's *NextSeq 2000*), edna2obis (*match taxa* and *build* naming taxa
differently when verbatimIdentification is mostly empty) and FAIRe2ENA (its default depth said once
per sample, now once).

## 0.9.2 (28 November 2026)

The panel beside a step for its tool's result (the proposed mapping in *b*, the workbook in *e*,
FAIRe-fier's findings in *Check* and the template in *FAIRe-ator*) is shown once the tool has run.
Before that it was an empty box saying what would appear there, which drew the eye from the step
itself.

## 0.9.1 (28 November 2026)

, from Oliver's first look at 0.9.0: the *Make a workbook* menu no longer stays open over the page
after the Next step box, the journey bar or a Start page link opens a mapper step (Bootstrap 5.2 and
later open a menu when one of its tabs is shown). In the review, the mapper's high-confidence
matches are listed after the uncertain ones under *Show N high-confidence matches that will be
accepted by default*, a fold across the review that stays as you leave it, where a small tick box
above the review hid them. Step 2 of *e* says *Check your OTU or ASV tables* when a table is already
chosen (as a demonstration chooses its own), and *Add* when none is, and its assay, *Write as* and
run ID fields are one to a row, so a long assay name fits its box. The Make eDNA FAIR logo is at the
top right: the app is part of the Make eDNA FAIR initiative. The Convert page opens with a short
guide to which tab suits which destination, and says when the workbook has no sequencing run ID
(seq_run_id), which FAIRe-fier lets pass but FAIRe2MDT needs: FAIRe2MDT offers only the runs of the
assay chosen and, when there are none, says where to add one (step *e*, with a button to its run ID
field, for a workbook written here; the workbook's own sheet otherwise) in place of an empty box
that took any run ID and then stopped. Step *e* says what the run ID is for. The tool's messages
leave out R's notes that a package was built under a newer R, and show FAIRe2MDT's lines once. It
goes with FAIRe mapper 0.13.3, whose chart of the reviewer's decisions has its legend below the bars
and colours that read for red-green colour blindness.

## 0.9.0 (28 November 2026)

Guides first-time and occasional users through the job, from a review of the app's experience: it
says at every stage what to do next, while leaving every step open. A journey bar across the top of
every page shows seven steps (prepare files, map sample information, review matches, methods and
project information, DNA results and the workbook, check, export or convert) and the status of each,
and a *Next step* box at the top of the sidebar (at the top of the page on narrow screens) says what
was just done, what needs attention and why, with one button to go there (see *Finding your way*,
below). Both come from one status model (`R/journey.R`), which the mapper's step list and the boxes
of *e* also show, in one language of icons and words: Done, To do, Optional, Out of date, Waiting
and Not needed. Step *b* keeps the sample table, assay type and sample types in view and folds the
rest into *Table-reading settings and previous mappings*; the review in *c* starts with the
uncertain matches; and each step opens with one or two sentences, with the fuller explanation under
*More about this step*. Labels lead with the task, with the FAIRe term second, and the mapper's
steps are renamed (*a. Prepare your files*, *b. Map sample information*, *c. Review the matches*,
*d. Methods and project information*, *e. DNA results and the workbook*); the navbar is *Make a
workbook*, *Check* and *Convert*. The tools, their arguments and what they write are unchanged: the
three demonstrations give the same workbooks, FAIRe-fier findings and Darwin Core reports as 0.8.12
(`tests/compare_outputs.py`). The app before this change is 0.8.12, at commit c123241 of this
repository.

## 0.8.12 (27 November 2026)

Checks assay names and the project ID by the same rule as the Galaxy tools and the AI assistant:
letters, digits, hyphens and underscores only, with no underscores in the name of a qPCR or ddPCR
assay (FAIRe-fier reads it after the last underscore). It suggests hyphens for underscores in a
targeted assay's name. It allowed dots before, which the tools refuse.

## 0.8.11 (27 November 2026)

Gives each mandatory project term still missing in *d* its own field, in step 3, with its
description, its example and, where FAIRe has one, a list to choose from, and one button to add
them, where before they were listed for you to find under *Add a value by hand*. A value from
outside a term's list is written as "other: ...", as FAIRe asks.

## 0.8.10 (27 November 2026)

Lays out *e. Write the workbook* as numbered steps. Step 1 shows what goes into the workbook
(projectMetadata, sampleMetadata and the DNA results), each in a box saying where it comes from and
whether it is ready, joining into the workbook with its sheets. Then come the OTU or ASV tables,
with what to check in them, the run reports or library tables (optional), and the button to write
the workbook, at the end, where it was at the top before the tables.

## 0.8.9 (27 November 2026)

Lists the primer pairs found with a tick box and an assay name each, as in find method details, with
one button to add the ticked pairs, where there were a box of exact matches with its own button and
a table to click a pair in with another.

## 0.8.8 (27 November 2026)

Names the blank template and the finished workbook `<project_id>.xlsx`, as FAIRe-ator does and as
the FAIRe guidelines ask (*Consistent identifiers and file naming*), where they were
`<project_id>_FAIRe_template.xlsx` and `<project_id>_FAIRe.xlsx`. Agreed by Miwa Takahashi and
Oliver.

## 0.8.7 (27 November 2026)

Starts steps 1 and 2 of *d* closed, as separate cards with coloured headers, so that step 2 stays
easy to see below step 1; step 3's header has the same colour.

## 0.8.6 (27 November 2026)

, from Miwa Takahashi's check of step e: *e. Write the workbook* no longer has the *About your
samples* box. The project ID comes from project_id in projectMetadata, in *d* (where it is now
listed among the mandatory terms still to give), and the assay names from *d*, as before; the write
card shows both. The UTC offset and the date order move to *b. Propose a mapping*, beside the sample
table they describe, and the optional settings for what to write move into the write card. The
library tables are now *experimentRunMetadata: run reports or library tables*, with notes in full
sentences and an Excel sheet drop-down. The cards follow the assay type chosen in *b*: OTU tables
and experimentRunMetadata for metabarcoding, qPCR or ddPCR results for targeted assays. *2. Find the
other method details* in *d* shows the assay type chosen in *b*, where it asked for it again.

## 0.8.5 (27 November 2026)

Lays out *d. Methods and project values* as three numbered steps in order (find the primers, find
the other method details, then check projectMetadata and add what is missing), each pointing to the
next, where the primers and the other method details were side by side as tabs. In find method
details, the values the tool usually finds with high accuracy come ticked, the two groups have
plainer headings, and each value's record in testing is stated in plain words. Assay names are given
once, in *d*: each exact match is listed with its name to keep or change, *Rename an assay* renames
one in every row, and *e. Write the workbook* shows the names from *d*. The project ID has a line
saying what it is for, and the demonstrations no longer preset assay names. Started with *Run App*
in RStudio or `shiny::runApp()`, the app now loads the demonstration data (Shiny's own loading of
the `R/` folder had left their folder empty; `R/_disable_autoload.R` stops it).

## 0.8.4 (27 November 2026)

Goes with FAIRe mapper 0.13.0: the review sheet colours only the mapper's call, and *e. Write the
workbook* no longer asks for a country or sea for geo_loc_name.

## 0.8.3 (27 November 2026)

Folds the instructions for choosing primer pairs, in find primers, under *Instructions*, closed
until opened.

## 0.8.2 (26 November 2026)

Adds user-defined experimentRunMetadata fields to the blank template (metabarcoding only), from
FAIRe-ator's new `experimentRunMetadata_user`.

## 0.8.1 (26 November 2026)

Has the first changes from Miwa Takahashi's and Oliver's trial with the SEA-MES demonstration:
clearer labels and notes (Other among the sample types, user-defined fields, projectMetadata in step
d, dates, geo_loc_name and the sequencing run ID), the mapper's calls in the review coloured as in
the counts above it, one link to the review sheet in place of two, and CSV copies of the tools'
tables for opening in Excel.

## 0.8.0 (23 November 2026)

Takes qPCR and ddPCR results, adds *FAIRe to Darwin Core* for presence and absence records, and
offers a choice of demonstrations, for a workshop on making FAIR eDNA datasets (see *Trying it with
the demonstration data*, below).

## 0.7.0 (17 November 2026)

Maps in rounds: when your table gains columns or samples, the mapping can be run again with your
earlier review, and only what is new needs reviewing (see *Mapping in rounds*, below).

## 0.6.0 (16 November 2026)

Has the changes from a usability audit of 0.5.1, against 20 common principles of usable software:
the app now keeps track of what has been done, asks before work could be lost, and explains errors
in plain words (see *Going back, mistakes and warnings*, below). Its Start page also lists what
you'll need for a FAIRe dataset.

## 0.5.1 (16 November 2026)

Puts the primers and the other method details side by side, as two tabs in *d. Methods and project
values*, from Oliver Berry's trial of 0.5.0, and takes its logo and colours from the logo Oliver
supplied (`www/logo.png`).

## 0.5.0 (15 November 2026)

Adds checks against values going into the workbook without a proper review (see *Keeping the review
thorough*, below).

## 0.4.1 (15 November 2026)

Adds the choice of assay type to *Find method details* and shows the tool's warnings there.

## 0.3.0

Has the changes from the FAIRe team's first trial of it, and version 0.4.0 those from the second (14
November 2026).

## 0.2.0 (13 November 2026)

It was first built in a private repository and moved here, beside the tools it runs, on 13 November 2026 (version 0.2.0).
