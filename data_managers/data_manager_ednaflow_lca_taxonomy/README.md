# Data Manager for eDNAFlow LCA taxonomy

A Galaxy administrator runs this once (and again for a newer snapshot) to load NCBI taxonomy for
[eDNAFlow LCA](../../tools/ednaflow_lca). It takes an NCBI `new_taxdump` archive uploaded to
Galaxy (from https://ftp.ncbi.nlm.nih.gov/pub/taxonomy/new_taxdump/), checks it and registers
`rankedlineage.dmp` and `nodes.dmp` in the `ednaflow_lca_taxonomy` data table.

The source is in [csiro/ednaflow-lca](https://github.com/csiro/ednaflow-lca) (`galaxy/`). This
copy is here so that it is published to the Galaxy Tool Shed with the FAIRe tools.
