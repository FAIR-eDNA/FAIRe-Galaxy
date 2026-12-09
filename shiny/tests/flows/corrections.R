# FAIRe-fier errors in values not from the sample table (a primer's amplicon size written wrongly, a mandatory
# project term with no value): the Check page links each to d., where it is corrected, and the workbook
# built again passes those checks.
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
  for (i in seq_len(nrow(r))) { k <- match(r$input[i], ans$input); if (!is.na(k)) { set(dec_id(i), ans$decision[k]); set(rep_id(i), ans$replacement[k]) } }
  session$setInputs(save_review = 1)
  cat("mandatory project terms still to give:", paste(missing_terms(rv), collapse = ", "), "\n")
  session$setInputs(pr_texts = DEMOS$seames$methods, pr_mode = "text", pr_source = "bundled", run_primers = 1)
  p <- rv$primers; print(data.frame(likely = likely_of(p), assay = vapply(seq_len(nrow(p)), function(i) default_assay(p[i, , drop = FALSE]), "")))
  k <- which(p$assay_name == "Fish16S")[1]; j <- which(likely_of(p) == "exact match" & p$assay_name != "Fish16S")[1]
  a <- list(); a[[pr_id("use", k)]] <- TRUE; a[[pr_id("name", k)]] <- "Fish16S"; a[[pr_id("use", j)]] <- FALSE; a$pr_add <- 1
  do.call(session$setInputs, a); cat("pv assays:", paste(unique(rv$pv$assay), collapse = ", "), "\n")
  # the table shows the values in groups: its row for this term, and its Value column (the second after Group)
  k <- match(which(rv$pv$term == "ampliconSize"), pv_view()$ord)
  session$setInputs(pv_table_cell_edit = list(row = k, col = 2, value = "~200"))   # not a number or range: an error
  session$setInputs(md_assay_type = "metabarcoding", run_details = 1)
  d <- rv$details
  rel <- which(d$confidence == "reliable")
  session$setInputs(md_kept = rel, md_add = 1)
  for (tv in list(c("recordedBy", "missing: not provided"),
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
  cat("apply ok:", res$ok, "\n"); cat(grep("^WARNING|^INFO: wrote", strsplit(res$log, "\n")[[1]], value = TRUE), sep = "\n")
  session$setInputs(ck_wb = "__current__", ck_version = "auto", run_fairefier = 1)
  d <- read_tsv(rv$res$fairefier$outputs$issues)
  cat("errors:", paste(d$term[d$level == "error"], collapse = ", "), "\n")
  # the correct column of the Check page: an error not from a column of the table goes to d.
  fx <- issues_to_fix()
  cat("correct:", paste(fx$term, "->", gsub("<[^>]+>", "", fx$correct))[fx$level == "error"], sep = "\n")
  expect(all(grepl("goto_pv_term", fx$correct[fx$level == "error"], fixed = TRUE)), "corrections: the Check page links each error to d.")
  # a value given in d., but wrong: its row is chosen
  session$setInputs(goto_pv_term = list(term = "ampliconSize", assay = "Fish16S"))
  expect(is.null(rv$pv_fix), "corrections: a value already given is corrected in its row")
  k <- match(which(rv$pv$term == "ampliconSize"), pv_view()$ord)
  session$setInputs(pv_table_cell_edit = list(row = k, col = 2, value = "180-230"))
  # a term with no value: Add a value by hand, with the term chosen
  session$setInputs(goto_pv_term = list(term = "targetTaxonomicAssay", assay = ""))
  expect(identical(rv$pv_fix, "targetTaxonomicAssay"), "corrections: a term with no value is offered in Add a value by hand")
  session$setInputs(pv_term = "targetTaxonomicAssay", pv_value = "Fish (teleosts and elasmobranchs)", pv_assay = "", pv_add = 2)
  expect(is.null(rv$pv_fix), "corrections: adding the value clears it")
  session$setInputs(run_apply = 2)
  session$setInputs(run_fairefier = 2)
  d2 <- read_tsv(rv$res$fairefier$outputs$issues)
  cat("errors after correcting:", paste(d2$term[d2$level == "error"], collapse = ", "), "\n")
  expect(!any(c("ampliconSize", "targetTaxonomicAssay") %in% d2$term[d2$level == "error"]),
         "corrections: the corrected values pass")
})
finish()
