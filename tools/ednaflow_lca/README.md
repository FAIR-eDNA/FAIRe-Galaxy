# eDNAFlow LCA (Galaxy wrapper)

Assigns taxonomy to eDNA metabarcoding features from BLAST results by the lowest common
ancestor, using NCBI taxonomy. The tool's source code, tests and documentation are in
[csiro/ednaflow-lca](https://github.com/csiro/ednaflow-lca), and the software itself comes from
the Bioconda package `ednaflow-lca`.

This folder holds a copy of the Galaxy wrapper so that it is published to the Galaxy Tool Shed
(owner `fair-edna`) with the FAIRe tools. The NCBI taxonomy it uses is loaded by the Data Manager
in [data_managers/data_manager_ednaflow_lca_taxonomy](../../data_managers/data_manager_ednaflow_lca_taxonomy).

To publish a change: make it in csiro/ednaflow-lca first, copy the `galaxy/` files here, raise the
tool version, and merge to `main`.
