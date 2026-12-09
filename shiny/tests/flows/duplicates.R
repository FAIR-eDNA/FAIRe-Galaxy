# A sample table with one sample name used twice: the mapper says so at step b, with the rows; FAIRe-fier
# refuses the workbook, and the app says how to correct it; adding the corrected table again under the
# same name, mapping it again and keeping the decisions, then building it gives a workbook FAIRe-fier checks.
source("tests/flows/common.R")
testServer(app, {
  set <- function(id, value) do.call(session$setInputs, setNames(list(value), id))
  session$setInputs(demo_choice = "seames", load_demo = 1)
  cat("demo:", rv$demo, "| files:", length(rv$files), "| pv:", nrow(rv$pv), "\n")
  # the sample sheet with one sample name used twice (M097 typed as M056), added in place of the demonstration's
  good <- normalizePath("demo/seames/SEA-MES_10L_samples.csv")
  bad <- file.path(tempdir(), "SEA-MES_10L_samples.csv")
  writeLines(sub("^M097,", "M056,", readLines(good)), bad)
  add <- function(path) session$setInputs(upload = data.frame(name = "SEA-MES_10L_samples.csv", size = 1, type = "text/csv",
                                                              datapath = path, stringsAsFactors = FALSE))
  add(bad)
  session$setInputs(run_identify = 1)
  session$setInputs(map_table = "SEA-MES_10L_samples.csv", map_dictionary = "", map_assay_type = "metabarcoding",
                    map_sample_types = "Water", map_header_row = 1, run_map = 1)
  ck <- read_tsv(rv$map$outputs$checks)
  cat("step b:", ck$rows[ck$check == "repeated sample names"], "\n")
  expect(identical(ck$rows[ck$check == "repeated sample names"], "M056 (rows 2 and 3)"),
         "duplicates: step b names the repeated sample and its rows in the table")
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
  cat("apply ok:", res$ok, "\n"); cat(grep("^WARNING|^INFO: wrote", strsplit(res$log, "\n")[[1]], value = TRUE), sep = "\n")
  session$setInputs(ck_wb = "__current__", ck_version = "auto", run_fairefier = 1)
  cat(grep("Success|Failed", strsplit(rv$res$fairefier$log, "\n")[[1]], value = TRUE), sep = "\n")
  expect(grepl("rows 2 and 3 of your table", res$log), "duplicates: the build warning gives the rows")
  nx <- journey_now()$next_step
  cat("after FAIRe-fier:", nx$title, "|", nx$attention, "\n")
  cat("why:", explain_error(rv$res$fairefier$log), "\n")
  expect(identical(nx$title, "Give each sample its own name"), "duplicates: the next step says to correct the names")
  expect(grepl("add it again under the same name", explain_error(rv$res$fairefier$log)), "duplicates: the error says how to correct it")
  # the remedy: add the corrected sheet under the same name, map again keeping the decisions, save, build, check
  n_pv <- nrow(rv$pv)
  add(good)
  nx <- journey_now()$next_step
  cat("after adding the corrected sheet:", nx$title, "|", nx$attention, "\n")
  expect(identical(nx$title, "Map the corrected table again"), "duplicates: a replaced table asks to map again")
  session$setInputs(run_map = 2); session$setInputs(map_keep = 1)
  kept <- sum(nzchar(review_state()$decision))
  cat("decisions kept:", kept, "| project values kept:", nrow(rv$pv), "\n")
  expect(kept > 0 && nrow(rv$pv) == n_pv, "duplicates: mapping again keeps the decisions and project values")
  expect(identical(journey_now()$next_step$stage, "build"), "duplicates: after mapping again, the next step is to rebuild")
  session$setInputs(save_review = 2)
  session$setInputs(run_apply = 2)
  session$setInputs(run_fairefier = 2)
  s <- jsonlite::fromJSON(rv$res$fairefier$outputs$summary)
  expect(isTRUE(rv$res$apply$ok) && !is.null(s), "duplicates: the corrected workbook is built and checked")
})
finish()
