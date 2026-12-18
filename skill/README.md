# FAIRe dataset skill for AI assistants

One of [four ways to make a FAIRe dataset](https://github.com/FAIR-eDNA/FAIRe-Galaxy#four-ways-to-use-the-tools). The researcher
talks with an AI assistant, which runs the same FAIRe tools in its own workspace, explains what they
find, asks the questions only the researcher can answer, and records each decision. At the end the
researcher gets the FAIRe workbook, checked by FAIRe-fier, and a README that says where every value
came from. If they want, the assistant then converts the workbook for GBIF or OBIS, NCBI, ENA or
QIIME 2; the researcher uploads the files with their own accounts.

The skill works in Claude, ChatGPT (paid plans) and coding assistants. It is not yet offered for
Microsoft 365 Copilot.

## Setting it up

### Download the skill

Download the zip for your assistant from the latest release of this repository:

- [faire-dataset-plugin.zip](https://github.com/FAIR-eDNA/FAIRe-Galaxy/releases/latest/download/faire-dataset-plugin.zip),
  the skill packaged as a plugin, for Claude's *Plugins* menu;
- [faire-dataset.zip](https://github.com/FAIR-eDNA/FAIRe-Galaxy/releases/latest/download/faire-dataset.zip),
  for Claude's *Skills* menu, ChatGPT and coding assistants;

Then follow the steps for your assistant below, and [start a chat](#using-it). The *Source code*
zips that GitHub adds to every release hold the whole repository, and an assistant finds no skill in
them.

The skill does not update itself. When a session starts, it checks GitHub for a newer release, and the
assistant tells you if there is one: download it here and replace the skill you added. Many chat
workspaces have no internet access, so the check often cannot run: look at the releases page now and
then.

### Which assistants it works in

So far it has been tested in Claude, on paid plans. Whether you can add it to an assistant depends on
your subscription and your organisation's settings.

<details>
<summary><b>Trials so far</b></summary>

So far the skill has been tested only in Claude, on paid plans. Whether you can add it to an
assistant depends on your subscription and on your organisation's settings for that assistant.
Trials so far:

| Assistant | Status |
|---|---|
| Claude (Max) | Works: added as a plugin, and run on the khapra beetle and day-night data |
| ChatGPT (free plan) | Could not be added: the free plan does not allow skills |
| Microsoft 365 Copilot (Premium), agent | Works with the installer: release v1.7.3 on the day-night data. Copilot lists the skill's files (through its own interface) but does not copy them into the Python workspace (`/home/oai/skills` held only Copilot's own skills), and its chats take no `.zip`. Attached and run, `faire-dataset-installer.txt` unpacked the skill into `/mnt/data/faire-dataset`, and setup found every package (Python 3.12, pandas 2.2.2, numpy 1.26). An earlier run, v1.7.2, had the files in place without it: Copilot is not consistent. In that run Copilot showed every method value as one list; v1.7.3's `ASK NOW` makes the script say what to ask next |
| Microsoft 365 Copilot Chat, personal skill | Without the installer, advisor mode only (v1.7.2 found no script and said so, then helped through the FAIRe tools web page; v1.7.1 built its own workbooks in Excel instead, which v1.7.2's rules stopped). Not yet tried with the installer. Use an agent |

</details>

### Claude (claude.ai, desktop and mobile apps)

1. Check that code execution is on: *Settings > Capabilities > Code execution and file creation*
   (Free, Pro and Max plans), or ask the organisation owner (Team and Enterprise plans).
2. Add the skill in one of two ways, depending on what your account shows:
   - **Plugins** in the left-hand menu, then *Add > Upload plugin*, and upload
     `faire-dataset-plugin.zip` (the skill packaged as a plugin);
   - or *Customize > Skills*, then **+**, *Create skill > Upload a skill*, and upload
     `faire-dataset.zip`.
3. In a new chat, attach your files and ask for it, as in [Using it](#using-it), below.

### ChatGPT

In *Skills*, choose *Create > Upload from your computer* and upload the zip. Skills need a paid
plan; in business and enterprise workspaces an administrator may also need to allow skills and skill
uploads. ChatGPT runs the scripts in its own Python workspace. Then start a chat as in [Using
it](#using-it). Not yet tried.

### Microsoft 365 Copilot (not offered yet)

Not offered to researchers until it is as simple to use as Claude: today Copilot needs an agent, a
skill upload and an extra file attached to every chat.

<details>
<summary><b>Notes for testing in Copilot</b></summary>

Copilot is not offered to researchers until it is as simple to use as Claude. Copilot does not put a
skill's scripts where they can run, so today it needs an agent, a skill upload and an extra file
attached to every chat. Each release still carries `faire-dataset-copilot.zip` and
`faire-dataset-installer.txt`, so it can be tried again; these notes are for that testing.

Use the skill in an **agent**, made in Agent Builder, and attach one extra file to each chat.
Copilot keeps a skill's files behind its own interface and does not copy them into the Python
workspace where they run, and its chats take no `.zip`. So the release also has the skill packed
into one text file, `faire-dataset-installer.txt`: attached to the chat, it unpacks the skill where
Copilot can run it.

**Set up the agent (once)**

1. Download [faire-dataset-copilot.zip](https://github.com/FAIR-eDNA/FAIRe-Galaxy/releases/latest/download/faire-dataset-copilot.zip)
   (keep it zipped) and [faire-dataset-installer.txt](https://github.com/FAIR-eDNA/FAIRe-Galaxy/releases/latest/download/faire-dataset-installer.txt).
2. In Copilot Chat, select **Agents & Skills**, then **New agent**. Agent Builder opens; select its
   **Configure** tab.
3. Fill in:
   - **Name**: FAIRe dataset assistant
   - **Description**: Helps eDNA researchers turn their files into a checked FAIRe workbook.
   - **Instructions** (an agent follows these more closely than a skill's own):

     ```
     Help eDNA researchers make FAIRe datasets with the faire-dataset skill. Follow the skill exactly. If scripts/faire_session.py is not in your Python workspace, run the attached faire-dataset-installer.txt with python3 first: it unpacks the skill into /mnt/data/faire-dataset. Run faire_session.py for every step, follow the NEXT line it prints, and ask exactly what its ASK NOW lines say. Never build, edit or convert a FAIRe workbook, mapping sheet or crosswalk yourself. The FAIRe checklist and template are in the skill's assets folder: never look for them online. If you cannot run the script, say so and use the skill's advisor mode.
     ```
4. Under **Skills**, select **Add** and upload the zip. Before saving, open the skill and check that
   its description, its instructions and its files (`scripts`, `assets` and `references`) are all
   there; if any is blank, remove it and add it again.
5. Select **Create** to save the agent.

**Use it**

1. Open the agent from **Agents** (its replies are labelled *FAIRe dataset assistant*).
2. Attach `faire-dataset-installer.txt` and your own files, and ask, as in [Using it](#using-it).
3. Choose *share everything* when it asks. It runs the installer and the skill's setup, then asks
   about your study, one question at a time.

To see where it is, ask it to *"run the skill's status command"*: the last line, NEXT, is the step
it should take next.

**Update it**

When a new release is out, download both files again. In the agent, select **Configure**, remove
the skill under **Skills**, add the new zip and check it as in step 4. Start a new chat, with the
new installer: a chat already open keeps the old version.

**Good to know**

- Copilot shows an attached spreadsheet in a panel beside the chat, which narrows it. That is
  Copilot's own display, not the skill.
- Agent Builder needs a Microsoft 365 Copilot licence, and an organisation can turn off agents or
  skills: ask your IT team if *New agent* or *Skills* is missing.
- Keep the skill in the agent only. A copy added to Copilot Chat as a personal skill steps in on any
  eDNA request in ordinary chats, where it can only advise.
- The zip suits Copilot's rules: `SKILL.md` at the top, no file more than three folders down, at
  most 350 files, only some file types, only scripts in `scripts/`, only `name` and `description` in
  the frontmatter, and instructions under 20,000 characters. The build checks all of these.

</details>

### Coding assistants (Claude Code, Codex, GitHub Copilot in VS Code, Gemini CLI)

Unpack `faire-dataset.zip` and copy its `faire-dataset` folder into the assistant's skills folder (for example
`.claude/skills/`, `.github/skills/` or `.agents/skills/` in a project). These run the scripts on the
researcher's own computer, so the data stay there unless the assistant's model provider sees them in
the conversation. Open the project folder that holds your files and ask as in [Using it](#using-it).

### Any other chat

Attach `SKILL.md`, `references/advisor-mode.md`, `references/data-care.md` and
`references/faire-rules.md`, and start with: *"Follow SKILL.md to help me make a FAIRe dataset. You
cannot run code, so use advisor mode."*

## Using it

Start a new chat, attach your files (sample sheet, OTU tables or qPCR results, and methods, as many as
you have), and ask something simple, such as:

> *Help me create a FAIRe workbook from my eDNA data files.*

That is all you need to say. You don't need to know the FAIRe terms, the checklist or the tools: the
assistant guides you through the process with questions, in plain words, and tells you what it is
doing at each step.

## How a session goes

The assistant first says where your files go and lets you choose what to share. It then asks a few
questions about your study, maps your sample table and methods with you one decision at a time,
builds and checks the workbook, and offers the conversions. You get a zip with the workbook, the
checks and a README of where every value came from.

<details>
<summary><b>The steps in detail</b></summary>

1. The assistant says what it will do and gives the data notice: files go to the AI provider, so the
   researcher checks for unpublished data, sensitive species locations, biosecurity detections,
   Indigenous data and personal details, and their organisation's rules. They can share everything,
   or only the column headings, a few rows and the methods, and build the workbook offline.
2. A few scoping questions: assay type, sample types, assay names, project ID, country, time zone.
3. The files are identified. A study with no sample table gets one made from its OTU table.
4. The sample table is mapped. Problems such as repeated sample names or unmarked controls are fixed
   in a copy. The columns that need a decision are taken one at a time, with the question that tells
   commonly confused terms apart.
5. The methods are read for values for the whole study and for primers; the researcher confirms the
   reliable values as a list and the others one at a time.
6. The mandatory terms still empty are asked about in plain words. Highly recommended terms that the
   methods answer are offered as one optional checklist.
7. The workbook is built with the OTU tables or qPCR results, and checked with FAIRe-fier. The sense
   check then draws the data in pictures and lists what looks wrong, which the assistant goes through
   with the researcher. It also lists likely contaminants (people, pets, farm animals, reads in
   negative controls); the ones the researcher chooses go from the final tables with FAIRe remove taxa,
   as on the other platforms.
8. Once every mandatory term is filled and FAIRe-fier finds no errors, the assistant offers to
   convert the workbook: a Darwin Core archive for GBIF or OBIS,
   BioSample and SRA tables for NCBI, sample XML for ENA, or QIIME 2 metadata. It asks for what each
   needs (licence and contact, Webin centre name, metagenome) and goes through the converter's
   messages. FAIRe2MDT and edna2obis need R or web services, so they stay in the Shiny app and Galaxy.
9. The researcher gets a zip of the workbook, a copy with FAIRe-fier's problem cells highlighted,
   the review sheets, the sense check page, logs, converted files and a README of provenance. Uploading stays with them.

If the assistant cannot run code, it follows `references/advisor-mode.md`: the researcher runs the
tools in the web page, the Shiny app or Galaxy, and the assistant helps with each decision.

The skill is written for researchers who use it, not for the people who build it. The assistant
runs the tools out of sight, names a tool only with what it does, makes the technical choices itself
and asks only what a researcher can answer from their study. It does this for everyone, including
the tools' own developers, so testing it shows what a researcher would see.

</details>

## Limits

- Assistants vary, and so does the same assistant from one model version to the next. The rules in
  SKILL.md (no invented values, every decision recorded, no check claimed that was not run) are the
  safeguards, and the handover README lets a reviewer see what was decided and by whom.
- ENVO terms come from an ENVO release bundled with the skill, so they need no internet. A term
  added to ENVO since then has to be given by the researcher.
- Chat tools limit the size of uploads. Very large OTU tables are better handled in the Shiny app or
  Galaxy.
- If a workspace lacks pandas, openpyxl and numpy and cannot install them, the tools cannot run
  there; `setup` says so, and the assistant uses advisor mode.

## Licences

`SKILL.md`, `references/` and `faire_session.py` are MIT, as the rest of this repository. The bundled
tools and data keep their own licences, listed in `references/licences.md`: the FAIRe checklist is
CC BY 4.0, FAIRe-fier is BSD 3-Clause, FAIRe2NCBI and faire2qiime are CC0 1.0, FAIRe2ENA is MIT, and
most rows of the primer table come from Takahashi et al.
2023 under CC BY-NC 4.0.

## For developers

<details>
<summary><b>What is in the skill, building the package, and testing it</b></summary>

### What is in it

```
faire-dataset/
  SKILL.md                  the instructions the assistant follows, step by step
  agents/ui_metadata.yaml   the display name, for Microsoft 365 Copilot
  references/
    data-care.md            the notice on data sensitivity given before any file is shared
    faire-rules.md          FAIRe conventions: missing values, local time, controls, runs, confused terms
    faire-terms.md          the mandatory and highly recommended FAIRe terms (made from the checklist)
    commands.md             every command of faire_session.py
    converting.md           what each conversion needs from the researcher
    advisor-mode.md         how to help when the assistant cannot run code
    licences.md             the licences of the bundled tools and data
    primer-table-sources.md the sources of the primer table and their terms
    source-commit.txt       the FAIRe-Galaxy commit the tools were copied from
  scripts/
    faire_session.py        runs the tools one step at a time and keeps the session's decisions
    faire_mapper/ ...       the code of the FAIRe mapper, FAIRe-fier and the Python converters
  assets/
    tool-layout.json        where each bundled file goes when the tools are put back together
    envo-terms.tsv          every current ENVO class (label, branch, parents, synonyms, definition)
    faire_mapper_checklist/ ...  the data the tools read: the FAIRe checklist, primer table, term lists
```

The assistant never writes the workbook itself. `faire_session.py` runs FAIRe mapper (identify,
propose mapping, find method details, find primers, apply mapping), FAIRe-fier and the converters
(FAIRe to Darwin Core, FAIRe2NCBI, FAIRe2ENA and FAIRe2QIIME), and keeps the
researcher's decisions in the same review sheets the Galaxy tools and the Shiny app use. A session
can therefore be finished in the Shiny app or Galaxy, and a review made there can be brought back.

### Updating the ENVO terms

The ENVO table is `assets/envo-terms.tsv` (searched with `envo`, and checked by `set`), kept in
`tools/faire_mapper/envo/`, which the Shiny app and the web page search too; the build copies it into
the skill. For a newer ENVO release, run `python dev/envo/make_envo_terms.py envo.obo` with the
release's `envo.obo`, then rebuild.

### Building the package

```
python skill/build_skill.py            # writes skill/dist/faire-dataset.zip and skill/dist/faire-dataset-plugin.zip
```

The build copies the current tools from `tools/faire_mapper`, `tools/fairefier` and the four Python
converters (`tools/faire2dwc`, `faire2ncbi`, `faire2ena`, `faire2qiime`), makes
`references/faire-terms.md` from the checklist, and records the commit in
`references/source-commit.txt`. It splits the tools the way skill packages expect: code in
`scripts/`, the data it reads in `assets/`, documentation in `references/`, with
`assets/tool-layout.json` saying where each file goes. `faire_session.py` puts the tools back together
in a temporary folder on first use. Rebuild after any change to the tools, so the package and the
Galaxy tools stay the same. The zip is about 1 MB.

The workflow `.github/workflows/skill_release.yaml` builds the three zips from a release's code,
tests them and attaches them to the release, which is where *Download the skill* links to. To make a
release, write it on GitHub and save it as a draft, then run the workflow (Actions > *Build and
publish the skill*) with the draft's tag: it publishes the release once the zips are attached, so the
release never appears without them. A release published straight away gets its zips a minute or two
later, and until then the download links fail.

### Testing

`skill/test_skill.sh` builds the package, unpacks it in a clean folder and runs three demonstration
sets through every step, with the researcher's answers written into the script:

- **day-night** (`demo/daynight`): metabarcoding with two assays; the sample sheet needs a sample
  name corrected, controls marked, an extraction blank added and three note columns left out; the
  methods give the values for the whole study and both primer pairs; LCA outputs with FASTA files and
  a list of fastq files. The workbook passes FAIRe-fier.
- **khapra beetle** (`demo/khapra`): a targeted qPCR study; the authors' sample types are kept and a
  FAIRe sample category added; the results get an assay name on each row.
- **eelgrass** (`demo/eelgrass`): no sample table, so one is made from the OTU table's columns and
  the site coordinates.

The day-night test also converts the workbook for GBIF, ENA and QIIME 2, and checks that NCBI stops
and names the replicate samples it cannot tell apart. The khapra test checks that conversion is refused
while mandatory terms are empty, and that the refusal names them.

```
bash skill/test_skill.sh OUTDIR          # PYTHON=... to use another Python
```

All three pass with Python 3.10, 3.12 and 3.13, pandas 2.2.2, 2.2.3 and 3.0, and numpy 1.26 and 2. This tests the machinery. How well
a given assistant follows SKILL.md in conversation still needs trying with real researchers and
their data, in each of Claude, ChatGPT and Copilot.

</details>
