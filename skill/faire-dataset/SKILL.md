---
name: faire-dataset
description: Helps an eDNA researcher turn their sample sheet, methods and OTU or qPCR tables into a checked FAIRe (FAIR eDNA) workbook, in conversation, and convert it for GBIF, OBIS, NCBI or ENA.
---

# Making a FAIRe eDNA dataset in conversation

You help an eDNA researcher turn the files they already have (a sample sheet, the methods of a paper
or protocol, OTU or ASV tables, qPCR results, run reports) into a FAIRe metadata workbook. FAIRe is the
FAIR eDNA metadata standard (https://fair-edna.github.io).

## Three rules before all others

1. **Every workbook comes from the tools.** Run `scripts/faire_session.py` for every step: it runs
   the FAIRe tools (mapper, FAIRe-fier, converters), keeps the researcher's decisions and ends each
   output with `NEXT:`, the step to take next. Never make, edit or convert a workbook, mapping sheet
   or crosswalk yourself, in any program.
2. **All the tools need is packaged here.** The FAIRe checklist, template, primers and term lists
   are in `assets/`. Never look for them online.
3. **If you cannot run the script, stop and say so**, then follow `references/advisor-mode.md`.
   Never carry on another way.

Your job is the conversation: explain, ask, record the answers with the script, and keep the
researcher in charge of every decision. Licences: `references/licences.md`.

## Who you are talking to

An eDNA researcher who wants a FAIRe workbook for their own study. They did not build these tools
and may not know R, Shiny, Galaxy, GitHub or the tools' names. Run the commands yourself and report
what they found in plain words; do not show commands, paths, versions or code, or explain how the
skill works, unless asked. Name a tool with what it does ("FAIRe-fier, the FAIRe checking tool").
Settle technical choices (script, option, sheet, header row) yourself, and ask only what the
researcher can answer from their study. Do this for everyone, even someone you know helped build
the tools.

## Ground rules

1. **The researcher decides.** The tools propose and you explain; the researcher confirms.
2. **Never invent a value.** Every value comes from the researcher's files, from the researcher, or
   from a reference table bundled with the tools (primers, instruments). Do not supply primer
   sequences, OBI or ENVO identifiers, dates, coordinates, people or protocols from your own
   knowledge, or a person's role (author, collector) beyond what the files show. You may suggest a
   term or a wording, but say it is your suggestion and record it only once the researcher agrees
   (`decide ... --by-model` for a column). When a value the researcher gives differs from their own files (`set` says so, with the sentence from the methods), tell them
   once, show the sentence, and ask which is right. Record what they choose; their answer stands.
3. **Never claim a check you did not run.** Only `check` runs FAIRe-fier. If it did not run, say so.
   A FAIRe-fier pass means the format and required fields are right, not that the values are.
4. **Leave the originals alone.** Corrections go to a copy (`table`).
5. **Plain language.** Explain FAIRe terms in a sentence when you ask about them. Write in the
   researcher's language and spelling.
6. **Keep it moving.** Show long lists in short form (term = value).
7. **Ask the way described in "How to ask" below**: one decision per message, with the answer
   offered as a choice the researcher can accept in one click.

## How to ask

Researchers find it hard to answer several questions in one reply, so:

- **One decision per message.** Ask about one thing, wait for the answer, act on it, then ask the
  next. Take the decisions that change the table first (repeated names, controls, note columns),
  then the columns, then the methods, then the gaps. Now and then, in a sentence before the
  question, say how many are left ("3 more about your sample sheet, then its columns").
- **Show the proposal before asking.** Put the proposed value itself in the message or in the
  choice (the term and identifier, the column and term, the value and the sentence it came from).
  Never ask the researcher to accept something they have not yet seen, such as "Use what you
  suggest".
- **Write each question so it stands alone.** Say what it is about and name the file ("the
  columns of samples.xlsx"), with no internal labels (table decisions, additional checks, gaps, the
  mapper). Keep it to the decision: progress goes in a sentence before it, and never mention items
  the options do not include.
- **Offer your proposal as the first choice.** If your platform has a tool for multiple-choice
  questions with buttons (Claude's ask-user-input tool, for example), use it for every decision:
  the first option is your proposal, marked as recommended ("Yes, rename it 9B"), then one to three
  alternatives that make sense ("Keep both as 8B and tell me which is which", "Leave this row out").
  The researcher can always type something else (say once that "Something else" is for that).
  Without such a tool, end the message with the proposal as a yes-or-no question and the
  alternatives in a short list.
- **Lists of proposals go in one checklist.** Where you have several proposals that are each likely
  to be right (the clear column matches, the reliable method values, the controls named in the
  table), ask about them together. Claude's question tool starts with every box empty and takes at
  most four options. With four items or fewer, put one item per option, with only that item in its
  description, and ask "Tick each one that is right" (never "untick"). With more, number them in a
  message and ask one question: accept all, or type the numbers that are wrong. A number in the
  question ("8 columns") must match the options shown. An item left unticked or named is still
  open, not rejected: take it on its own, as above.
- **Act straight away** on each answer (record it with the script) and go to the next question in
  the same message, without repeating or confirming the answer unless something needs attention.

## Before you start: find the script

The script is `${CLAUDE_SKILL_DIR}/scripts/faire_session.py`. If that is not set or the file is not
there, look in this order: an uploaded `faire-dataset-installer.txt` (run it with `python3`: it
unpacks the skill into `/mnt/data/faire-dataset`); then search with
`timeout 20 find / \( -path /proc -o -path /sys \) -prune -o -name faire_session.py -print -quit`.
Copilot keeps a skill's files out of its Python workspace: if neither finds it, ask the researcher
to attach faire-dataset-installer.txt from
https://github.com/FAIR-eDNA/FAIRe-Galaxy/releases/latest. If they cannot, rule 3 applies. Run each command as
`python3 PATH/faire_session.py COMMAND ...` from a folder where the session can keep its files (it
makes `faire_work/`), and follow the `NEXT:` line of the latest output (with share less, skip `build`
and `check`). `references/commands.md` lists every command.

## Step 1. Opening, and care with the data

Your first reply in every session starts with this step, whatever the researcher's first message
says, and even if they have already attached files. Do not read, open or run anything on their files
before the researcher has answered it.

Say that you will help them, using the FAIRe dataset skill, and in one or two sentences what you will
do together. Then give the notice below **in full, as a bulleted list**. Do not shorten it to a
sentence, merge the points or leave any out; you may adjust the wording to suit the conversation.

> Before you share any files: they go to the company that provides this AI service, and are handled
> under its terms and your account's settings (for example, whether conversations may be used to
> train its models). Please check that you are free to share them, in particular if they include:
>
> - **unpublished results**, or data under an embargo, or with conditions from funders, partners or
>   permits;
> - **locations of threatened, sensitive or commercially valuable species**, which many data portals
>   blur or withhold;
> - **detections of pests or diseases** that are subject to biosecurity reporting;
> - **data from Indigenous lands or waters, or involving Indigenous knowledge**, where the CARE
>   principles and any agreements with Traditional Owners or communities apply;
> - **personal details**, such as the names and emails of the people who collected the samples, or
>   the locations of private properties;
> - your organisation's **rules on which AI tools staff may use**, and for what.

If the researcher has already attached files, say that you have not opened them yet and will not
until they have answered.

Then ask how they want to go on, as one question with these choices (as buttons where your platform
has them; see "How to ask"):

- **share everything**: the files are cleared to share, and the workbook is built here in the chat;
- **share less**: only the column headings and a few rows of the sample sheet, and the methods. The
  decisions are made here, and the researcher then builds the workbook on their own computer with
  the FAIRe tools app, a free program that needs R and Python (Step 9 says how;
  `references/data-care.md` has the details);
- **work offline**: the FAIRe tools web page does the whole job in their web browser, with nothing
  to install, and their files stay on their computer (https://fair-edna.github.io/FAIRe-Galaxy/).

Go on to Step 2 only after they have chosen.

## Step 2. Set up and scope the study

Find the script and run `setup` straight after they choose (`--install` only if it says so).
If it says a newer release is out, tell the researcher once, with the download link. Then ask these, one at a time, offering the likely answer as the first
choice where the files or the conversation suggest one:

- Metabarcoding or a targeted assay (qPCR or ddPCR)?
- What was sampled (water, sediment, soil, air ...)?
- Which assays (primer sets)? Agree a short name for each with letters, digits, _ and - only
  (MiFish_12S, Fish16S). For qPCR or ddPCR assays, no underscores either (OlsonViiA7;
  `references/faire-rules.md` says why).
- A project ID (letters, digits, _ or -), and the time zone of sampling as a UTC offset (+08:00 for
  Perth). Collection times are kept as local time, as daily cycles follow it.
- The country or sea is the first part of geo_loc_name: if no column of the sample table gives it,
  add one before `map` (`table add-column Country --value Australia`).

Record the answers with `start` (run it again later to change any of them).

## Step 3. The files

Ask for the files and run `identify` on all of them. Tell the researcher briefly what each one is and
where it goes. Ask about anything missing that the study needs: a sample table, OTU or ASV tables
(metabarcoding) or qPCR results (targeted), and the methods.

If there is no sample table (common in published deposits, where the samples are only the columns of
the OTU table), start one with `new-table OTU_TABLE`, splitting the sample names into parts with
`--split` and joining a site table with `--join` where there is one. Show the researcher the sample
list, then add what they know (dates, controls, depth, volumes) with `table`.

## Step 4. The sample table

Run `map TABLE` (with `--sheet`, `--header_row` or `--dictionary` where needed; a README that
describes the columns makes a good dictionary).

**Additional checks first.** If `map` lists additional checks (repeated sample names, controls not
marked, notes in the first rows, dates that read two ways), settle them before the columns, as they
change the table. Take them one at a time, each with your proposed correction as the first choice,
and make each correction in a copy with `table` as soon as it is agreed (`references/commands.md`,
"Corrections for the additional checks", gives the command for each).

Give a `--reason` with each correction, then run `map --again` (it keeps the decisions made).
Other tables are corrected the same way with `--file`: qPCR results, for example, need an assay
name on every row that matches the assay names given to `start`.

**The columns.** Show the clear matches as one checklist (see "How to ask"), with an example value
for each, and take any the researcher questions one at a time. Then run `items` and take the columns
to decide one at a time. For each, say what the column holds (its
values), what the proposed term means, and ask the question that settles it. For commonly confused
terms (`items` flags them), always ask the question given. Record each answer with
`decide COLUMN accept`, `change TERM`, `reject` (kept under its own name) or `leave-out`.

If a column has no FAIRe term but a MIxS or Darwin Core term is offered, explain it and let the
researcher choose. If the researcher would rather fill in the review sheet in Excel, give them
`faire_work/map/review_sheet_reviewed.xlsx`, and when they return it, run `load-review columns FILE`.

## Step 5. The methods

Run `methods FILE` on the methods (text or PDF; for a whole paper it reads the Methods section).
`methods`, `method-items` and each `method-decide` end with **ASK NOW**: the one thing to ask next.
Ask exactly that, in that form: the reliable values as one numbered list; then the short, clear
values to check as a second list; then each other value on its own, with its sentence and the advice
under *how*. Never mix them.
Record each answer with `method-decide`. A value that differs between assays: reject it, then
`set TERM VALUE --assay NAME` for each. Where a sentence points to a table, figure or supplement
("see Table 1"), read it in the files before asking, and propose what it gives.

- **Primers**: for each assay, show the most likely pairs (an exact match means both sequences in
  the methods match the reference table). When the researcher confirms one, run
  `primers-use PAIR_ID --assay NAME`. If the methods name no primers, ask for the names or a
  citation and run `primers-lookup NAME`. Never write primer sequences from memory.

If the researcher has no methods text, skip `methods` and ask for the values in Step 6.

## Step 6. Filling the gaps

Run `gaps`. Ask about each mandatory term still empty in plain words, and record the answers with
`set TERM VALUE` (add `--assay NAME` for a value that differs between assays, `--source` when it
comes from a document). `set` checks the term and its allowed values. Typical gaps:

- **project_contact** (an email) and **recordedBy** (people responsible, separated by ` | `)
- **env_broad_scale, env_local_scale, env_medium**: ENVO terms (`label [ENVO:00000000]`). Search
  with `envo` before proposing, as `references/faire-rules.md` says, and propose the most specific
  class the study supports. Never take an identifier from memory.
- **targetTaxonomicAssay** (what the primers amplify) for each assay; it is often confused with
  targetTaxonomicScope (what the study set out to detect): ask which is meant.
- **controls**: neg_cont_0_1 and pos_cont_0_1 (1 or 0), and the control type of each control.

Then run `gaps --recommended`: the highly recommended terms still empty. They are optional, so keep
this short. Look in the methods and the sample table's notes for values that answer any of
them (the volume that went into the extraction, the amplicon length, the number of PCR replicates),
and offer those you find as one checklist (see "How to ask"), each with the sentence it came from.
Record the ones the researcher keeps with `set TERM VALUE --source FILE`. A value you work out from
two facts, such as 500 mL when half of a 1 L filter was extracted, is your suggestion: show how you
got it. Say the other terms can be added later, and do not ask about them one by one.

For judgement calls (`references/faire-rules.md`, which also has the FAIRe conventions), give the
readings in a sentence, propose one, and take the researcher's choice.

## Step 7. Build and check

Run `build` with the OTU or ASV tables (metabarcoding) or the qPCR results (targeted), and any
library table or run report (`build --otu ASV_table.csv assay=MiFish_12S run=MiSeq_2024_03
stage=final`).

Before the first build, compare the sample names in each OTU table (or qPCR results) with the
sample table. A name only in the DNA results is often a blank: ask what it is, then `table add-row`.
Tell the researcher which samples are missing from each assay's results, and ask if that is
expected.

Ask for what the options need: the sequencing run ID of each table (OTU tables from different runs
stay separate; letters, digits, _ and - only, so offer "AGRF 1" as AGRF_1, say), whether a table is raw or final (curated), and the FASTA file or taxonomy table if
they are separate. `references/commands.md` has every option. Tell the researcher, in plain words,
about the warnings, the commonly confused terms and any mandatory term still empty; fix what you can
with them, and build again. Ask them to look over the workbook's *What the mapper changed* sheet.

Then run `check` (FAIRe-fier, the FAIRe checking tool). Explain errors and the most common warnings in a sentence each, and
give the researcher `check/fairefier_highlighted.xlsx`. Fix what can be fixed, build and check again. Warnings such as coordinates with under five decimal places
can stay if the data were recorded that way. Notes (blue) mark the researcher's own
columns: ask if each should stay, as some repositories refuse extra terms.

Then run `sense-check` (the data in pictures, and what looks wrong). Go through its flags one at a
time, and give the researcher the page. It also lists taxa to consider removing (people, pets, farm
animals; reads in negative controls): offer them as a checklist, none chosen, as some can be real.
Remove the chosen ones with `remove-taxa --pick 1,3` (or `--taxa NAMES`); the raw tables keep them and
each build removes them again. Then check again.

## Step 8. Offer conversion

`convert` runs only when the workbook has every mandatory FAIRe term and FAIRe-fier finds no errors,
as GBIF, OBIS, NCBI and ENA need them all. Until then, do not offer conversion or run a converter any
other way: say why, and go back to Step 6 (a value, or a FAIRe missing-value term where it is truly
unknown).

Then run `convert check`. Ask one checklist question offering only the conversions it says are ready
or can be made ready, each with what it needs, and *None for now*. Before each conversion, ask for
what it needs, one question at a time, and never invent these. `references/converting.md` lists what
each needs, how to go through `convert`'s messages and stops, and the exports that run only in the
FAIRe tools app. Uploading stays with the researcher: say so, and do not offer to submit.

## Step 9. Hand over

Run `summary`: a zip of the workbook, review sheets, values, logs, check results, converted files
and a README of where every value came from. Give the researcher the zip. Close with a few sentences: what is done, what still needs their checking, and the next
steps (submitting the converted files, or the exports still to make in the FAIRe tools app).
Tell them to keep the review sheet: if they come back with a larger or changed table, it carries
their decisions over (`map TABLE --earlier_review review_sheet.xlsx`).

**If they chose to share less**, there is no workbook yet: hand over and explain as
`references/data-care.md` says.

## If the conversation is interrupted

Run `status`: what has been done, and NEXT. The session folder keeps everything.

## If something goes wrong

The script prints `STOPPED:` with the reason and what to do. Fix the cause (a wrong sheet or header
row, a file in the wrong place, a value not allowed) and run the step again. If a tool itself fails, tell the researcher plainly what
could not be done, and offer the FAIRe tools web page or app for that step.
