# Values for every sample, with a choice of rows: a value of a sampleMetadata term given once for the project
# is written to the rows chosen in step 3 (every row, the samples only, or none). samp_store_temp is given
# for the samples only (this demo has no control rows, so every row takes it), samp_store_loc for none (as if the sample table gave it), and samp_mat_process for
# every row including the controls.
source("tests/flows/common.R")
testServer(app, {
  set <- function(id, value) do.call(session$setInputs, setNames(list(value), id))
  session$setInputs(demo_choice = "eelgrass", load_demo = 1)
  cat("demo:", rv$demo, "| files:", paste(names(rv$files), collapse = ", "), "| pv:", nrow(rv$pv), "\n")
  session$setInputs(run_identify = 1)
  session$setInputs(map_table = "eelgrass_samples_prepared.csv", map_dictionary = "Dryad_README.md", map_assay_type = "metabarcoding",
                    map_sample_types = "Water", map_header_row = 1, run_map = 1)
  r <- review()$rows
  ans <- DEMOS$eelgrass$decisions
  for (i in seq_len(nrow(r))) { k <- match(r$input[i], ans$input); if (!is.na(k)) { set(dec_id(i), ans$decision[k]); set(rep_id(i), ans$replacement[k]) } }
  session$setInputs(save_review = 1)
  cat("mandatory project terms still to give:", paste(missing_terms(rv), collapse = ", "), "\n")
  # d. find primers in the README and the notes
  session$setInputs(pr_texts = DEMOS$eelgrass$methods, pr_mode = "text", pr_source = "bundled", run_primers = 1)
  p <- rv$primers; cat("primer pairs found:", nrow(p), "| first:", likely_of(p)[1], "| default name:", default_assay(p[1, , drop = FALSE]), "\n")
  a <- list(); a[[pr_id("use", 2)]] <- TRUE; a[[pr_id("name", 2)]] <- "Hidden"; a$pr_add <- 1
  do.call(session$setInputs, a); cat("pv rows after ticking only a hidden pair:", nrow(rv$pv), "\n")
  a <- list(); a[[pr_id("use", 2)]] <- FALSE; a[[pr_id("use", 1)]] <- TRUE; a[[pr_id("name", 1)]] <- "LerayCOI"; a$pr_add <- 2
  do.call(session$setInputs, a); cat("pv assays:", paste(unique(rv$pv$assay), collapse = ", "), "\n")
  # the reference table's record for this pair names the species of a targeted study, so no target taxon is
  # proposed for this metabarcoding pair: given by hand for the assay, as the steps say
  expect(!any(rv$pv$term == "targetTaxonomicAssay"), "primers: no species proposed as a metabarcoding pair's target")
  session$setInputs(pv_term = "targetTaxonomicAssay", pv_value = "Metazoa", pv_assay = "LerayCOI", pv_add = 7)
  expect(any(rv$pv$term == "targetTaxonomicAssay" & rv$pv$assay == "LerayCOI"), "primers: the target added for LerayCOI")
  # other method details: tick the reliable ones, correct sequencing_location
  session$setInputs(md_assay_type = "metabarcoding", run_details = 1)
  d <- rv$details
  rel <- which(d$confidence == "reliable")
  cat("details:", nrow(d), "found,", length(rel), "reliable:", paste(d$term[rel], collapse = ", "), "\n")
  sl <- which(d$term == "sequencing_location")
  set(paste0("md_val_", sl), "Pacific Biological Station, Fisheries and Oceans Canada, Nanaimo (samples from 2019) | The Centre for Applied Genomics, Toronto (samples from 2023)")
  session$setInputs(md_kept = rel, md_add = 1)
  cat("mandatory project terms still to give:", paste(missing_terms(rv), collapse = ", "), "\n")
  # values typed by hand
  cat("missing-terms form lists:", paste(pv_left(), collapse = ", "), "\n")
  session$setInputs(mt_value_project_id = "NS.eelgrass", mt_add = 1)
  cat("after a project_id with a space, still missing:", paste(pv_left(), collapse = ", "), "\n")
  session$setInputs(mt_value_project_id = "NS_eelgrass_eDNA", mt_value_project_contact = "Nick Jeffery (Nick.Jeffery@dfo-mpo.gc.ca)",
                    mt_value_recordedBy = "missing: not provided", mt_add = 2)
  cat("after the form, still missing:", paste(pv_left(), collapse = ", "), "\n")
  session$setInputs(pv_term = "license", pv_value = "http://creativecommons.org/publicdomain/zero/1.0/legalcode", pv_assay = "", pv_add = 1)
  cat("project values:\n"); show_pv(rv$pv)
  cat("mandatory project terms still to give:", paste(missing_terms(rv), collapse = ", "), "\n")
  bv <- rv$block_version
  for (kind in c("otu", "lib")) for (i in seq_along(DEMOS$eelgrass[[kind]])) {
    b <- DEMOS$eelgrass[[kind]][[i]]
    for (f in names(b)) set(paste0(kind, bv, "_", i, "_", f), b[[f]])
  }
  session$setInputs(pv_term = "samp_store_temp", pv_value = "-20", pv_assay = "", pv_add = 2)
  session$setInputs(pv_term = "samp_store_loc", pv_value = "DFO freezer", pv_assay = "", pv_add = 3)
  session$setInputs(pv_term = "samp_mat_process", pv_value = "filtered", pv_assay = "", pv_add = 4)
  expect(all(c("samp_store_temp", "samp_store_loc", "samp_mat_process") %in% pv_sample_terms()), "applies: the sample terms are offered a choice of rows")
  session$setInputs(pv_ap_samp_store_temp = "samples", pv_ap_samp_store_loc = "none", pv_ap_samp_mat_process = "all")
  expect(identical(unname(rv$pv_applies[c("samp_store_temp", "samp_store_loc", "samp_mat_process")]), c("samples", "none", "all")),
         "applies: the choices are kept")
  session$setInputs(ap_utc_offset = "",
                    ap_date_order = "stop", ap_include_review = FALSE, ap_req_lev = c("HR", "R", "O"),
                    ap_drop_unmapped = FALSE, run_apply = 1)
  res <- rv$res$apply
  cat("apply ok:", res$ok, "\n")
  pvt <- read.delim(file.path(sd, "project_values.tsv"), colClasses = "character")
  expect("applies_to" %in% names(pvt) && pvt$applies_to[pvt$term == "samp_store_loc"] == "none", "applies: written to the project values file")
  sm <- suppressMessages(readxl::read_excel(rv$workbook, sheet = "sampleMetadata", col_names = FALSE, col_types = "text"))
  hr <- which(apply(sm, 1, function(x) "samp_name" %in% x))[1]; h <- unlist(sm[hr, ]); rows <- sm[(hr + 1):nrow(sm), ]
  colv <- function(t) if (t %in% h) unlist(rows[, which(h == t)]) else rep(NA, nrow(rows))
  cat_ <- colv("samp_category"); ctrl <- !is.na(cat_) & grepl("control", cat_)
  cat("rows:", nrow(rows), "| controls:", sum(ctrl), "| categories:", paste(unique(cat_), collapse = "/"),
      "| store temps:", paste(unique(colv("samp_store_temp")), collapse = "/"), "| has samp_category:", "samp_category" %in% h, "\n")
  st <- colv("samp_store_temp"); mp <- colv("samp_mat_process"); sl <- colv("samp_store_loc")
  expect(all(st[!ctrl] == "-20") && all(st[ctrl] == "not applicable: control sample"), "applies: samples only gives the samples the value (this dataset has no controls; the mapper tests cover them)")
  expect(all(mp == "filtered"), "applies: every row takes the value")
  expect(!any(sl %in% "DFO freezer"), "applies: none writes no value")
})
