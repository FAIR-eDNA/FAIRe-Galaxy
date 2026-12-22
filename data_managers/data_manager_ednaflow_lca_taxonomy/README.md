# Data Manager for eDNAFlow LCA taxonomy

A Galaxy administrator runs this once (and again for a newer snapshot) to load NCBI taxonomy for
[eDNAFlow LCA](../../tools/ednaflow_lca). It downloads NCBI's `new_taxdump.zip`
(https://ftp.ncbi.nlm.nih.gov/pub/taxonomy/new_taxdump/), checks it and registers
`rankedlineage.dmp` and `nodes.dmp` in the `ednaflow_lca_taxonomy` data table, as a snapshot named
by its date and checksum. Galaxy therefore needs access to NCBI's FTP site when it runs. An archive
uploaded to Galaxy can be given instead, which the tests use.

The source is in [csiro/ednaflow-lca](https://github.com/csiro/ednaflow-lca) (`galaxy/`). This
copy is here so that it is published to the Galaxy Tool Shed with the FAIRe tools.
