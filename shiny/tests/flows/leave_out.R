source("tests/flows/common.R")
testServer(app, {
  set <- function(id, value) do.call(session$setInputs, setNames(list(value), id))
  session$setInputs(demo_choice = "seames", load_demo = 1)
  cat("demo:", rv$demo, "| files:", length(rv$files), "| pv:", nrow(rv$pv), "\n")
  session$setInputs(run_identify = 1)
  session$setInputs(map_table = "SEA-MES_10L_samples.csv", map_dictionary = "", map_assay_type = "metabarcoding",
                    map_sample_types = "Water", map_header_row = 1, run_map = 1)
  r <- review()$rows
  ans <- DEMOS$seames$decisions
  ans$decision[ans$input == "Location"] <- "Leave out"   # Reject in the example
  for (i in seq_len(nrow(r))) { k <- match(r$input[i], ans$input); if (!is.na(k)) { set(dec_id(i), ans$decision[k]); set(rep_id(i), ans$replacement[k]) } }
  session$setInputs(save_review = 1)
  expect(identical(rv$review_saved$leave_out, 1L), "leave out: the saved review counts one column left out")
  expect(any(grepl("1 left out", capture.output(print(output$review_saved)))), "leave out: the saved review says so")
  cat("mandatory project terms still to give:", paste(missing_terms(rv), collapse = ", "), "\n")
  session$setInputs(pr_texts = DEMOS$seames$methods, pr_mode = "text", pr_source = "bundled", run_primers = 1)
  p <- rv$primers; print(data.frame(likely = likely_of(p), assay = vapply(seq_len(nrow(p)), function(i) default_assay(p[i, , drop = FALSE]), "")))
  k <- which(p$assay_name == "Fish16S")[1]; j <- which(likely_of(p) == "exact match" & p$assay_name != "Fish16S")[1]
  a <- list(); a[[pr_id("use", k)]] <- TRUE; a[[pr_id("name", k)]] <- "Fish16S"; a[[pr_id("use", j)]] <- FALSE; a$pr_add <- 1
  do.call(session$setInputs, a); cat("pv assays:", paste(unique(rv$pv$assay), collapse = ", "), "\n")
  # the table shows the values in groups: its row for this term, and its Value column (the second after Group)
  k <- match(which(rv$pv$term == "ampliconSize"), pv_view()$ord)
  session$setInputs(pv_table_cell_edit = list(row = k, col = 2, value = "180-230"))
  session$setInputs(md_assay_type = "metabarcoding", run_details = 1)
  d <- rv$details
  rel <- which(d$confidence == "reliable")
  session$setInputs(md_kept = rel, md_add = 1)
  for (tv in list(c("targetTaxonomicAssay", "Fish (teleosts and elasmobranchs)"), c("recordedBy", "missing: not provided"),
                  c("project_contact", "Bruce Deagle"), c("institution", "CSIRO"),
                  c("license", "https://creativecommons.org/licenses/by/4.0/legalcode"), c("samp_vol_we_dna_ext_unit", "mL")))
    session$setInputs(pv_term = tv[1], pv_value = tv[2], pv_assay = "", pv_add = 1)
  cat("project values:\n"); show_pv(rv$pv)
  cat("still to give:", paste(missing_terms(rv), collapse = ", "), "\n")
  bv <- rv$block_version
  for (kind in c("otu", "lib")) for (i in seq_along(DEMOS$seames[[kind]])) {
    b <- DEMOS$seames[[kind]][[i]]
    for (f in names(b)) set(paste0(kind, bv, "_", i, "_", f), b[[f]])
  }
  session$setInputs(pv_term = "project_id", pv_value = "SEA-MES_eDNA", pv_assay = "", pv_add = 99)
  session$setInputs(ap_utc_offset = "",
                    ap_date_order = "stop", ap_include_review = FALSE, ap_req_lev = c("HR", "R", "O"),
                    ap_drop_unmapped = FALSE, run_apply = 1)
  res <- rv$res$apply
  expect(res$ok, "leave out: the workbook is written")
  wb <- Filter(function(f) grepl("\\.xlsx$", f), unlist(res$outputs))[[1]]
  heads <- unlist(readxl::read_excel(wb, sheet = "sampleMetadata", col_names = FALSE, n_max = 6, .name_repair = "minimal"))
  expect(!"Location" %in% heads, "leave out: Location is not in sampleMetadata")
  expect("replicate" %in% heads, "leave out: replicate, rejected, is kept under its own heading")
  blog <- paste(readLines(Filter(function(f) grepl("log", f), unlist(res$outputs))[[1]]), collapse = "\n")
  expect(grepl("left out of the workbook, as the reviewer decided: 'Location'", blog, fixed = TRUE),
         "leave out: the log lists Location as left out")
})
finish()
