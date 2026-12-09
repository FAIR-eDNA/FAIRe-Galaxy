<!-- The full guide to the FAIRe mapper's inputs. The help of every FAIRe mapper tool in Galaxy gives a
short version (@HELP_INPUTS@ in tools/faire_mapper/macros.xml) and links here; until mapper 0.17.0 it
held this text in full. -->

# What inputs the FAIRe mapper can work with

Start with what you have. A sample table is all you need to begin, and each other file you add will
improve the result.

If you are not sure which of your files is which, start with **Prepare files**.
It tells you what each file looks like and which field of which tool it goes in.

## The steps to create FAIRe-formatted metadata with the help of AI, in order

1. **Map sample information** proposes a FAIRe term for each column in your sample table.
2. You **review** the matches, as described under *Reviewing the matches* below. If you like,
   **Review matches with a language model** can answer the columns marked for review, and you then
   check its answers.
3. **Find primers** finds the primer pairs that your methods name, cite or give as
   sequences, such as "the MiFish primers", "Pochon et al., 2013" or
   "TAReuk454FWD1 (CCAGCASCYGCGGTAATTCC)". It lists each candidate pair with its sequences, target
   gene and reference in a review sheet, where you write Yes for each pair you used and give it the
   assay name your OTU tables use.
4. **Find method details** reads the same methods for the filtration, extraction, PCR,
   sequencing and bioinformatics, and proposes a FAIRe value for each term it recognises, with a
   snippet of text from the source so that you can check it. You accept, reject or change each one in its review sheet, and fill in what
   it did not find.
5. **Combine review sheets** (optional) puts the review sheets of steps 1, 3 and 4 in one Excel
   workbook, so you download one file, fill it in and upload it once.
6. **Add DNA results and build the workbook** writes the FAIRe workbook, based on your reviews.
7. **FAIRe-fier** checks the workbook. You can then use the submission tools to submit it to your
   chosen repository - now in a FAIR format!

The FAIRe workflows in Galaxy run these steps for you, stopping where you review: *FAIRe mapper 1*
runs steps 1, 3, 4 and 5 and gives you the review workbook, and *FAIRe mapper 2* runs steps 6 and 7
once you upload it.

Each step apart from your review uses a separate Galaxy tool, listed in the tool panel under the
name shown in bold. Search the panel for *FAIRe* to find them. In the rest of this guide, the tool names are in italics.

## The files you can provide, and the tools that work on them

**Sample table** (needed by the *Map sample information* and *Add DNA results and build the workbook* tools). This is the
spreadsheet you keep for your samples, with one row per sample or filter, including the controls,
and one row of column headers. It can be an Excel file, or text with the values separated by
commas, semicolons or tabs. Your own column names and formats are fine. If a title sits above the
headers, set the header row on the form; comment lines starting with # are skipped. The tools will
do a better job if you:

- put one value in each cell;
- give units in the header ("Volume (mL)") or with each value ("1 L");
- keep a column that says which rows are controls, and what kind of control each one is (the tools
  cannot tell controls from samples by their names);
- give the time of collection as local time (10:00), as daily cycles follow it, in its own column
  or with the date; the tool joins a time column to the dates, and asks for the UTC offset on its
  form so eventDate also gives the time zone;
- use the same sample names as in your OTU table.

**Data dictionary** (recommended, for the *Map sample information* tool). A data dictionary is a list of
the columns in your sample table with a short description of each: what it holds, its units, and
what any codes mean. Many labs already have one, as a ReadMe sheet or a table in their methods. It
is worth including: the tool reads each description as extra words for its column, so a short or
cryptic header such as "vol" or "T1" can still be matched to the right FAIRe term. On our test
tables it improved the matching, most of all for tables with short headers, and the descriptions
also go to the language model if you use one. Give it as a table, for example:

```csv
Variable,Description,Units
Days frozen,Days the water was frozen before filtering,days
Who filtered,Name of the person who filtered the sample,
```

or as one line per column, the format used in many Dryad README files, for example:

```
Days frozen: days the water was frozen before filtering
```

In each description, say what kind of thing the column holds (a person, a place, a date, a volume,
a count or a code) and what any codes mean ("NC = negative control"). You can give a whole README,
as the tool ignores lines that do not name a column in your table.

**Methods text** (for the *find primers* and *find method details* tools). This is the methods
section of your paper or protocol, or the whole paper, as plain text or a PDF. (A PDF of scanned pages
holds images of the text, which the tools can't read: save it as text first.) *Find primers* finds the
primer pairs it names, cites or gives as sequences, and lists them with their sequences for you to
check in a review sheet. Write Yes in *Use this pair* for each pair you used, with the assay name your
OTU tables use, and give the sheet to *Add DNA results and build the workbook* with your other values for
the whole project (pairs that match your methods exactly come with Yes already). You can also type
primer names or citations into it, one per line.

*Find method details* reads the methods for the other values for the whole study: the filters and
storage, the extraction kit, the PCR conditions, master mix and thermocycler, the sequencing
instrument and kit, and the software, settings and reference databases of the bioinformatics. Given a
whole paper, it reads only the Methods section and any supplementary methods. It proposes each value
with a snippet of text from the source, in a review sheet. Choose Accept, Reject or Change for each, and write
in *Your value* any of the terms it lists as not found that you know. Then give the sheet to *apply
mapping* with your other values for the whole project. The tool works by rules, not a language model,
so it can miss values written in unusual ways, and it can't tell which assay a value belongs to unless
the sentence names it. The *mandatory terms not covered* output of *Map sample information* lists the terms
FAIRe needs that are still to give.

**Values for the whole project** (for the *Add DNA results and build the workbook* tool). These are things that are true of
the whole study, such as the primers, the extraction kit or the sequencing platform. Give them as one
or more tables of FAIRe term names and values, in Excel, CSV or tab-separated files, along with the
review sheets from *find primers* and *find method details* once you have filled them in. A term given
in two of them keeps the value of the first. If you give a review workbook from *Combine review sheets*
as the review sheet, it already holds the primers and method values, so you need not give them here. A table looks like this:

```csv
term,value
pcr_primer_forward,GTCGGTAAAACTCGTGCCAGC
nucl_acid_ext_kit,DNeasy Blood and Tissue Kit (QIAGEN)
```

If you have more than one assay, add an `assay` column for the values that differ between them,
such as the primers. Rows without an assay apply to the whole project.

To see which terms you still need to find, look at the *mandatory terms not covered* output of the
*Map sample information* tool. Its *additional checks to make* output lists what only you can settle before applying
the mapping: a sample name used on more than one row, controls named but not marked in a column,
columns of notes, and times with no time zone.

**OTU or ASV table** (for the *Add DNA results and build the workbook* tool), one for each assay. This table holds the reads
of each sequence or taxon in each sample. The samples can be columns (as in an ASV table, or DADA2's
table with the sequences as row names) or rows (as in a published matrix of reads per taxon), or
the table can be in long form, with one row per sample and sequence. A table that holds several
assays, such as Wilderlab's, can be given once, together with the column that names each row's
assay. The sample names must match those in your sample table, or be their Illumina file names
(M108_S7_L001 for M108), or carry a prefix that every sample column has (S_M108 for M108).

If you curated the taxonomy, add a column to your ASV table that gives each ASV its curated name,
and choose that column on the form (*Column of curated names*). The tool then writes FAIRe's raw
tables, with every ASV, and its final tables: taxaFinal with one row per ASV, and otuFinal with each
taxon's reads summed under its most abundant ASV.

**ASV sequences** (for the *Add DNA results and build the workbook* tool), if your OTU table names its sequences (ASV_1,
ASV_2 ...) but does not hold them, as LCA outputs such as eDNAFlow's do: the FASTA file from your
pipeline, whose headers are those names. FAIRe needs each sequence (dna_sequence).

**Library table** (optional, for the *Add DNA results and build the workbook* tool). This table says which sequence files
belong to which sample. It can be your study's run report from ENA or the SRA, the SRA submission
sheet, or your own run sheet. A list of your fastq files also works: one name per line, with or
without a header, and an md5 column if you have the checksums. The checksum file a sequencing provider sends (md5sum's output,
with the checksum and the file name on each line) is read as it is, and so is the CSV from Windows
PowerShell (`Get-FileHash -Algorithm MD5 *.fastq.gz | Export-Csv md5.csv`, run in the folder of
reads). The tool pairs the forward and reverse files by their read number (1A_16S_Fish_R1.fastq.gz
and 1A_16S_Fish_R2.fastq.gz are library 1A_16S_Fish), and matches each library to a sample by its
sample name, or by a library name that starts with the sample name (M159_16SFish matches M159).
Where the files name a sample differently from your table (FB1 for *Field blank 1*), add a sample
name column to the list and fill it for those rows. The tool then fills in the
library IDs, file names, checksums and links to the archive records in experimentRunMetadata. FAIRe
treats a library as one amplicon of a sample, so each lib_id is made of the library name, the assay
and the run (M159_16SFish_LerayCOI_Fish16S_RUN1), and a library that holds the amplicons of two
assays gets two lib_ids.

**Taxonomy table** (for the *Add DNA results and build the workbook* tool), if your OTU table keeps its taxonomy in a separate
file. The tool reads rank columns (Kingdom ... Species), FAIRe columns, or a single lineage column
(`k__Animalia; p__Chordata; ...`, or PR2 and SILVA lineages such as
`Eukaryota(100);Obazoa(100);...`). The ASV ID or sequence should be in the first column.

FAIRe's taxonomy terms (kingdom to species) are Linnaean ranks, so the tool fills them fully only if
you've provided Linnaean classifications, such as NCBI or BOLD taxonomy, whose names typically carry
Linnaean ranks. For other classifications, such as PR2, it keeps the genus and species, notes on
each row that PR2 was used, keeps the full lineage, and leaves the higher rank terms empty. Add the
PR2 version you used (for example PR2 v5.0.0) as otu_db in your values for the whole project.

**Your own primers** (for the *build primer table* tool), if they are not already in the reference
table of primers built into the tools.

## Reviewing the matches

The *Map sample information* tool writes a **review sheet**, an Excel workbook with one row for each
column of the table you gave it: the input term (the column heading), a few of its values, the
proposed FAIRe term, its score, the mapper's call (accept, review or no match), your decision, a
replacement term, anything else to check for that column, and the mapper's reasoning. The mapper's
call is coloured: yellow for review, grey for no match and green for accept. The rows that need a
decision come first, highlighted in orange until you choose one, and a count at the top says how
many are left. The rows the mapper accepted follow, in lighter text. For each row, choose a decision
from the
drop-down:

- **Accept**: the proposed term is right. Rows the mapper accepted are marked Accept already. When
  no FAIRe term fits, the mapper may propose a MIxS or Darwin Core term instead, as the FAIRe
  guidelines ask (*silicate (MIxS term)*): accept it to use it.
- **Reject**: no proposed term is right. The column is kept as your own term (its heading), as a
  user-defined field.
- **Change**: another term is right. Pick it in *Replacement FAIRe term*: the drop-down lists the
  column's five best candidates first (with a MIxS or Darwin Core term first, when the mapper found
  one for a column it matched to a FAIRe term), then a blank line, then every FAIRe term.

A row with no decision is applied as the mapper called it. You can sort or filter the rows, but
don't delete any, and don't delete or rename the sheets. Hover over a proposed term to see what it
means. The workbook also lists the additional checks to make, and notes them on the rows they
concern. Save it as Excel and upload it as the input for the *Add DNA results and build the workbook* tool.

The review sheet is built from the **crosswalk**, the table of matches in SSSOM, a standard format,
which the tool writes too. Each of its matches is rated for how certain it is:
`skos:exactMatch` marks accepted and confirmed matches, and `skos:closeMatch` marks those to
review. You can review the crosswalk instead of the review sheet: open it in a spreadsheet or text
editor. To confirm a match, change its row to
`skos:exactMatch` by typing it over `skos:closeMatch` in the `predicate_id` column. To correct a
match, change the term in `object_label`. To stop a column being matched, delete its row. Then save
the crosswalk as Excel, CSV or tab-separated text, and upload it as the input for the
*Add DNA results and build the workbook* tool.

**Keep your review sheet.** If you add columns or samples to your table later, run *propose
mapping* on the new table and give it the review sheet from the earlier round as the *Earlier
review*. Your decisions are carried over: every rejection and change, and every acceptance where the
mapper still proposes the same term. The new review sheet has them filled in, and a last column,
*Earlier review*, says for each row whether its decision was carried over, the column is new, or you
should check it again because the mapper now proposes another term. Only the rows without a decision
(new columns, and those marked *check again*) need your attention.

Any column without a `skos:exactMatch` row is kept as a user-defined field at the end of
sampleMetadata, unless you tick *Leave out columns that are not matched to a FAIRe term* in the
*Add DNA results and build the workbook* tool. The *mapping report* output shows the evidence and the other candidates for
each column.

For a column with no FAIRe term, the review sheet and the crosswalk may suggest a MIxS or Darwin
Core term instead, as the FAIRe guidelines ask for one before a made-up name. Accept it to name the
column after the term, or reject it to keep your own name. In the crosswalk, its row has the term's
own identifier in `object_id`, such as `MIXS:0000505` for phosphate.

Some FAIRe terms are often confused, even by people who know FAIRe:

- the depth a sample was taken from (`minimumDepthInMeters` and `maximumDepthInMeters`) and the
  depth of the water column at the site (`tot_depth_water_col`);
- the amount of sample collected (`samp_size`) and the amount that went into the DNA extraction
  (`samp_vol_we_dna_ext`);
- the taxa the primers amplify (`targetTaxonomicAssay`) and the taxa the study set out to detect
  (`targetTaxonomicScope`).

When the tool proposes one of these terms, it always marks the row for review, however good the
match, and the comment names the terms it is confused with, what each one means, and a question that
tells them apart. The *additional checks to make* output lists these rows too. If you give one of these terms
in your values for the whole project, the log of *Add DNA results and build the workbook* gives the same note. The terms are
listed in `commonly_confused_terms.tsv`, which comes with the tool.

## What you may still need to add

The mapper matches columns in your sample table to any FAIRe term, including the ones listed below.
For example, it matches *Collected by* to `recordedBy` and *Run* to `seq_run_id`. It does not search
the methods text for these terms, as the methods rarely give them. For habitats, it matches
a column such as *Habitat* but keeps the values as you wrote them. FAIRe needs ENVO labels and IDs,
such as `sea water [ENVO:00002149]`, so you will need to add these yourself.

The terms most often missing from sample tables are who collected the data and who to contact, the
project ID, ENVO terms for habitats, library and run IDs (unless you give a library table), and
anything else that is not in your files. The *mandatory terms not covered* output of
*Map sample information* and the log of *Add DNA results and build the workbook* list what is still missing.
