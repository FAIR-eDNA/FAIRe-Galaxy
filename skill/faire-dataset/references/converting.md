# What each conversion needs

`convert check` says, for each conversion, whether the workbook is ready, what it lacks and how to add
it, or that it is not for this study (only GBIF and OBIS suit a targeted study). The conversions are
GBIF or OBIS (`convert gbif`), NCBI (`convert ncbi`), ENA samples (`convert ena`) and QIIME 2
(`convert qiime`, or `--metadata_only` without read files).

Ask for these before running `convert`, one question at a time, and never invent them. The options
are listed in full in `references/commands.md` (Converting).

- **gbif**: the licence (CC0-1.0, CC-BY-4.0 or CC-BY-NC-4.0), and the name, organisation and email
  of the dataset contact (`--licence`, `--given_name`, `--surname`, `--organisation`, `--email`,
  `--orcid`). Ask whether it is for GBIF, OBIS or both (`--publish_to`). For targeted assays,
  absence records are written unless they say otherwise (`--no_absences`). If kingdom or other
  ranks are empty, offer to make a small taxon table (name, scientificName, kingdom ...) with them
  and pass it with `--taxa`; OBIS needs WoRMS IDs in scientificNameID.
- **ncbi**: which metagenome the samples are (`--organism`, such as freshwater metagenome), and the
  BioProject accession if they have one.
- **ena**: the centre name of their ENA Webin account (`--center_name`), and the NCBI taxonomy ID
  of the metagenome (`--taxon_id`).
- **qiime**: the column that names the samples (`--sample_name_column`, default lib_id) and the
  folder of the fastq files (`--sequences_folder`), for the manifests.

If a converter stops, offer the fix: the value in the workbook (`set`, `build`, `check`), or the
option (`--mandatory_fill` with a missing-value term the researcher chooses, `--duplicates_column`
with a column that tells samples apart).

## After each conversion

`convert` prints the files it wrote, the messages to go through with the researcher, and what to do
with the files. Go through every message. A default a converter fills, such as a depth of 0, would be
wrong: tell the researcher and offer to fill the real value.

## Exports made in the FAIRe tools app

For metabarcoding data with read counts, the exports for GBIF's Metabarcoding Data Toolkit
(FAIRe2MDT) and for OBIS (edna2obis) give fuller records than `convert gbif`. They need R or online
services, so they run in the FAIRe tools app on the researcher's computer (or in Galaxy), not here.
ENA experiments and runs come after the samples are registered, as they need the receipt; they are
made in the FAIRe tools app too.
