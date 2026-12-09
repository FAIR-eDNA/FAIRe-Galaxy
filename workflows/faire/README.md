# FAIRe workflows

Three Galaxy workflows that chain the FAIRe tools in this repository, in the order a lab uses them.
Each folder holds the workflow to import (`.ga`), its source in Galaxy's YAML format
(`.gxwf.yml`), a test (`-tests.yml`) and its test data. All three tests pass in Galaxy 25.0
(5 November 2026; updated for FAIRe mapper 0.18.0, 8 December 2026).

| Workflow | Inputs | Steps | Outputs |
|---|---|---|---|
| `faire-propose-mapping`: FAIRe mapper 1: map sample information and make the review workbook | your sample table; the methods as text or PDF; the assay names (optional) | Profile sample sheet columns; Map sample information; Find primers; Find method details; Combine review sheets | the review workbook to fill in; the mapping report; the mandatory terms not yet covered |
| `faire-write-workbook`: FAIRe mapper 2: write and check a FAIRe workbook | the sample table; the filled-in review workbook (or a review sheet or reviewed crosswalk); other values for the whole project (optional); an OTU or ASV table; project ID; assay name | Add DNA results and build the workbook; FAIRe-fier | FAIRe workbook; its log; FAIRe-fier problems, summary and workbooks |
| `faire-submission-tables`: FAIRe: check a workbook and make submission tables | a FAIRe workbook; ENA centre name | FAIRe-fier; FAIRe2NCBI BioSample; FAIRe2NCBI SRA; FAIRe2ENA samples; FAIRe2QIIME | FAIRe-fier problems and summary; NCBI BioSample and SRA tables; ENA SAMPLE and SUBMISSION XML; QIIME 2 metadata and manifests |

Each workflow stops where a person has something to do, and its report (shown when a run finishes)
says what that is and which workflow comes next:

1. **FAIRe mapper 1** ends with one review workbook. Download it, fill in its *Review*, *Primers* and
   *Method details* sheets (it opens on a *Start here* sheet that explains them), and upload it.
2. **FAIRe mapper 2** writes the FAIRe workbook and checks it. Fix what FAIRe-fier finds and check
   again with the FAIRe-fier tool until the workbook passes.
3. **FAIRe: check a workbook and make submission tables** makes the files to upload. After submitting
   the samples to ENA, run *FAIRe2ENA: experiments and runs* with the receipt.

The datasets a person needs are renamed in the history to say what they are for, such as *Review
workbook: download, fill in and upload*. Nothing is submitted by these workflows.

For library tables, a raw and a final OTU table, or several assays, run *Add DNA results and build the
workbook* on its own: the workflow keeps to the common case of one assay and one OTU table.

The steps name the tools by their bare IDs (`faire_mapper_apply`). This lets planemo test them with
the tool folders loaded locally, and Galaxy matches a bare ID to the installed Tool Shed tool (the
newest version) when the workflow is imported. The workflows need FAIRe mapper 0.18.0 or later,
which has *Combine review sheets* and the primer review sheet.

To test (planemo, with the tool folders loaded as extra tools):

```bash
planemo test --galaxy_branch release_25.0 $(for t in tools/*/; do echo --extra_tools $t; done) \
    workflows/faire/*/*.ga
```

To edit, change the `.gxwf.yml` file and convert it: `gxwf-to-native NAME.gxwf.yml NAME.ga`
(from the gxformat2 package).
