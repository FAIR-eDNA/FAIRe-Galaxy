<!-- The full help of "Map sample information" (FAIRe mapper), moved here from the tool's form in
Galaxy in version 0.17.0 so the form's help can stay short. Keep it in step with
tools/faire_mapper/faire_mapper.py. -->

# Map sample information: full details

This page gives the details behind the short help on the Galaxy form of **Map sample information**
(FAIRe mapper step 2). For what each kind of input file can be, see
[What inputs the FAIRe mapper can work with](faire_mapper_inputs.md).

## What it does

This tool proposes which FAIRe term each column of your table holds, so you do not have to rename
columns by hand. The result is a **crosswalk**: a table with one row for each column of your table
and the FAIRe term it matches, saved in SSSOM, a standard format for such tables. You check and
correct the crosswalk, most easily in the **review sheet** it also writes, and **Add DNA results and build the
workbook** then uses it to write your FAIRe workbook.

Give it your sample table. You run it once, for the sample table only: your other files need no
mapping. The OTU, taxonomy and library tables, and the values for the whole project, go straight to
*Add DNA results and build the workbook*.

**Mapping again.** If you add columns or samples to your table later, run the tool again on the new
table and give it your review sheet from the earlier round as the *earlier review*. Your decisions
are carried over: every rejection and change, and every acceptance where the mapper still proposes
the same term. The new review sheet has them filled in, with a last column, *Earlier review*, that
says for each row whether its decision was carried over, the column is new, or you should check it
again (you accepted its match before, but the mapper now proposes another term). The log lists the
columns left to review. A crosswalk can be given in place of the review sheet, but it records only
the matches that were confirmed, not the columns that were rejected.

For every column, the tool scores each FAIRe term on three kinds of evidence:

- **the header**, which it compares with the term's name and its common alternative names (for
  example *Lat*, *Collection date* or *Primer F seq*);
- **the values**, which it compares with what the term should hold: its type, format and allowed
  values (for example latitudes, ISO dates, primer sequences, or *sample* and *negative control*);
- **the level**: a column with the same value on every row, such as the primer sequence, suits a
  term that applies to the whole project or assay.

Each FAIRe term is given to one column at most. The tool then routes each column to one of these
outcomes, shown in the *route* column of the mapping report:

- **accept**: a strong match, clearly ahead of the alternatives;
- **review**: a plausible match that a person should check, listed with the alternatives;
- **no match**: no FAIRe term fits well enough (the column is kept under its own name, as a
  user-defined field, unless Add DNA results and build the workbook is set to leave such columns out);
- **confirmed**: a match set by a person in your answers file;
- **model**: a match chosen by a language model in your answers file (answers marked
  `"by": "model:..."`). Check these, because only a person can confirm a match: like matches for
  review, they go into the workbook only once a reviewer accepts them.

Some columns fill more than one term, and each term then has its own row in the crosswalk. Examples
are a number and its unit in one cell ("1 L"), latitude and longitude in one cell (MIxS lat_lon,
"40.57 S 148.73 E"), and a single depth for each sample, which fills both minimumDepthInMeters and
maximumDepthInMeters. A yes/no column that says which samples are controls, under a header such as
*Control_Neg*, is matched to samp_category, with yes written as *negative control* and no as
*sample*. A column of a lab's words for controls (*Field blank*, *Extraction blank*, *NTC*) is
matched to samp_category or neg_cont_type, and its review comment lists how each word will be
written in FAIRe's terms (*Extraction blank* becomes negative control, with neg_cont_type extraction
negative), for you to check. Empty columns are not matched.

**MIxS and Darwin Core terms for columns with no FAIRe term.** The FAIRe guidelines ask for a MIxS or
Darwin Core term, where one exists, before a made-up name. For a column with no FAIRe match, the tool
looks for one whose name matches the column's, and adds it to the crosswalk for review, with its own
identifier (*MIXS:0000505* for phosphate, *dwc:verbatimDepth*). The terms come with the tool
(`mixs_dwc_terms.tsv`), so Galaxy needs no web access: 745 MIxS terms (v7.0.1) and 95 Darwin Core
terms (the record-level, Event, Location and MaterialEntity terms of Simple Darwin Core) that FAIRe
does not have. Every word of the column's name must match the term's name, or be a common word such
as *sample*: *Phosphate (uM)* gets MIxS phosphate, *Ammonia* gets ammonium (close, so check it), and
*Field bottle number* gets nothing, although Darwin Core has fieldNumber. Once you confirm a row,
Add DNA results and build the workbook names the column after the term. For a MIxS number, which MIxS writes with its unit
(0.7 micromole per liter), it adds the unit from the column name, in brackets at its end, to each
value. Untick *Suggest MIxS or Darwin Core terms* to leave them out.



## Inputs

- **Your table**, as an Excel file or as text separated by commas, semicolons or tabs, and the row
  that holds its headers. Comment lines starting with # above the headers, as in NCBI and ENA
  submission sheets, are skipped. The tool reads text in Latin-1 or Windows encodings and decimal
  commas (0,45) correctly, and the *summary* output records how it read the file.
- **The assay type and sample types**, so the tool can leave out FAIRe terms that do not apply.
- **Earlier review** (optional): your review sheet, or crosswalk, from an earlier round of mapping
  this table. See *Mapping again*, above.
- **Answers for the columns to review** (optional), as a JSON list such as
  `[{"column": "habitat", "term": "env_broad_scale"}, {"column": "notes", "term": null}]`. The
  answers can come from a person, or from **Review matches with a language model** given the *columns
  to review* output. Answers from a model should carry `"by": "model:<name>"`, so that they are
  not shown as confirmed. Run the tool again with the answers, and it matches the rest of the table
  around them.
- **Data dictionary** (optional): a description of what each column holds, as a table (column name,
  description and units) or as a README with one line per column (`Days frozen: number of days the
  water was frozen before filtering`). The tool treats a description like a header, so a FAIRe
  term that the description names gets support from it. When the description names other terms but
  not the one the header matched, the header match counts for less: for example, *Sample
  processing* described as "the person that filtered the sample" points to recordedBy. Units in a
  description ("in litres", "(µm)") are used like units in a header. The descriptions are also
  passed to the model in the *columns to review*.

## Outputs

- **mapping report**: one row for each column, giving the proposed term, its FAIRe sheet, the route,
  the score and the evidence. It also gives hints for reformatting (for example converting
  dd/mm/yyyy dates, or a unit found in a header), the shortlist of candidates (five, or ten when no
  term clearly leads), how columns combine or split, the column's description from the data
  dictionary, and, for a column with no FAIRe term, the MIxS or Darwin Core term suggested
  (*other_standard*).
- **review sheet** (Excel): the matches laid out for a person to review, one row per column: the
  input term (the column heading), the proposed FAIRe term (or a MIxS or Darwin Core term when no
  FAIRe term fits), its score, the mapper's call (accept, review or no match), the mapper's
  reasoning, the reviewer's decision (Accept, Reject or Change, from a drop-down), the replacement
  FAIRe term (a drop-down with the column's best candidates first, a blank line, then every FAIRe
  term) and what the column is kept as if the match is rejected (its own term). The mapper's call
  is coloured: yellow for review, grey for no match, green for accept. Hover over a proposed term to see its definition. It also has the additional checks to make and how to review. Give it to
  **Add DNA results and build the workbook** as the crosswalk once the decisions are made.
- **crosswalk (SSSOM)**: the proposed and confirmed matches in the
  [SSSOM](https://mapping-commons.github.io/sssom/) format, which you can reuse with later
  datasets.
- **mandatory terms not covered**: the FAIRe mandatory terms that no column provides. It leaves out
  the terms that the tool's settings supply (the assay type and checklist version) and those that
  apply only to the other assay type. Many of these are project-level values usually found in the
  methods text, and the rest are questions to ask the data provider.
- **columns to review**: the review and no-match columns, with their values and candidate terms, in
  a form that a reviewer or a language model can answer.
- **additional checks to make**: what only a person can decide before applying the mapping, each with what to
  do about it: a sample name used on more than one row; sample names that read as controls
  (*Filtration control 1 + 2*, *Extbl19_4*) when no column says which rows are controls; columns
  with values only in the first rows, which may be notes about the whole study; and times of
  collection (the column matched to verbatimEventTime or eventDate) with no time zone, or in UTC
  only (daily cycles follow local time); and columns matched to FAIRe terms that people often
  confuse (the sampling depth and the depth of the water column, the volume collected and the
  volume extracted, the taxa the primers amplify and the taxa the study set out to detect), with how
  to tell them apart; and dates that can be read day first or month first (06/09/2017) when no
  value settles which, which Add DNA results and build the workbook stops on unless told the order (this one is also given as
  a warning). The tool lists these and changes nothing. The list has only its header row when there is
  nothing to decide.
- **summary**: the number of columns in each route, and the number with a MIxS or Darwin Core term
  (*other_standard*). With an earlier review, it also lists the decisions carried over, the new
  columns, those to check again and those left to review (*earlier_review*).


## How accurate is it?

We tested the tool on tables built from a real FAIRe dataset, with headers written independently in
six lab styles. The first choice was correct for 81 to 93% of columns, and the correct term was in
the shortlist for 94 to 99%. Of the columns routed to *accept*, 98 to 100% were correct. Matching on
values alone, with headers that give nothing away, is much weaker (about 24%). The tests covered
commonly used fields, and less common FAIRe fields are likely to match less well.

Four published eDNA datasets were harder: the first choice was right for 55% of the columns that
have a FAIRe term, and 84% of accepted columns were right. A data dictionary helps. On two test
tables described column by column, the first choice rose from 81% to 91% and from 90% to 94%. Treat
*review* columns as suggestions, and check the accepted ones too.
