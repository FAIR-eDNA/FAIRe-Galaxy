# Taxa removed from the final tables on the Check page: the sense check lists candidates (none ticked), a
# genus typed by name is removed from otuFinal and taxaFinal and kept in the raw tables, the workbook lists
# it in Taxa removed with screen_contam_method set and still passes, and the removal is made again when
# the workbook is written again. Built on the eelgrass demonstration (eelgrass.R, to the check).
source("tests/flows/common.R")
library(openxlsx)
testServer(app, {
  set <- function(id, value) do.call(session$setInputs, setNames(list(value), id))
  session$setInputs(demo_choice = "eelgrass", load_demo = 1)
  cat("demo:", rv$demo, "| files:", paste(names(rv$files), collapse = ", "), "| pv:", nrow(rv$pv), "\n")
  next_is(journey_now(), "Identify your files")
  session$setInputs(run_identify = 1)
  next_is(journey_now(), "Map your sample information")
  session$setInputs(map_table = "eelgrass_samples_prepared.csv", map_dictionary = "Dryad_README.md", map_assay_type = "metabarcoding",
                    map_sample_types = "Water", map_header_row = 1, run_map = 1)
  next_is(journey_now(), "Review the uncertain matches")
  expect(grepl("columns? needs? your decision", journey_now()$next_step$attention), "the card says how many columns need a decision")
  r <- review()$rows
  ans <- DEMOS$eelgrass$decisions
  for (i in seq_len(nrow(r))) { k <- match(r$input[i], ans$input); if (!is.na(k)) { set(dec_id(i), ans$decision[k]); set(rep_id(i), ans$replacement[k]) } }
  next_is(journey_now(), "Save your review")
  session$setInputs(save_review = 1)
  next_is(journey_now(), "Find the primers and method details")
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
  next_is(journey_now(), "Complete the mandatory project information")
  # values typed by hand
  cat("missing-terms form lists:", paste(pv_left(), collapse = ", "), "\n")
  expect(!"pcr_0_1" %in% pv_left(), "metabarcoding: pcr_0_1 is not asked for (apply mapping writes 1)")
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
  session$setInputs(ap_utc_offset = "",
                    ap_date_order = "stop", ap_include_review = FALSE, ap_req_lev = c("HR", "R", "O"),
                    ap_drop_unmapped = FALSE, run_apply = 1)
  res <- rv$res$apply
  cat("apply ok:", res$ok, "\n")
  expect(project_value(workbook_facts(rv$workbook), "pcr_0_1") == "1", "metabarcoding: the workbook has pcr_0_1 = 1")
  # checked as soon as it is written
  next_is(journey_now(), if (isTRUE(rv$checked$valid)) "Convert it, if you need to" else "Correct the errors and check again")
  cat(grep("^WARNING|^INFO: wrote", strsplit(res$log, "\n")[[1]], value = TRUE), sep = "\n")
  session$setInputs(ck_wb = "__current__", ck_version = "auto", run_fairefier = 1)
  cat(grep("Success|Error", strsplit(rv$res$fairefier$log, "\n")[[1]], value = TRUE), sep = "\n")
  next_is(journey_now(), if (isTRUE(rv$checked$valid)) "Convert it, if you need to" else "Correct the errors and check again")
  # The sense check came with the check: its candidates table is written, and nothing is ticked
  cand <- read_tsv(rv$res$sense_check$outputs$candidates)
  expect(!is.null(cand) && all(c("otu_sheet", "seq_id", "taxon", "why", "suggested") %in% names(cand)),
         "remove taxa: the sense check writes its candidates table")
  expect(!length(input$rt_listed) && !length(input$rt_controls) && !length(input$rt_both), "remove taxa: nothing is ticked to start with")
  ui <- paste(as.character(output$sense_check_result$html), collapse = "")
  expect(grepl("Taxa to remove from the final tables", ui, fixed = TRUE) && grepl("rt_remove", ui, fixed = TRUE),
         "remove taxa: the Check page shows the step")
  cat("candidates:", nrow(cand), "\n")
  # A genus in the final table, typed by name
  wb <- rv$checked$path
  sheets <- getSheetNames(wb)
  otu <- grep("^otuFinal", sheets, value = TRUE)[1]; tx <- sub("^otu", "taxa", otu)
  taxa <- read.xlsx(wb, tx, startRow = 3)
  g <- names(sort(table(taxa$genus[!is.na(taxa$genus) & nzchar(taxa$genus)])))[1]
  gone <- taxa$seq_id[!is.na(taxa$genus) & taxa$genus == g]
  n_before <- nrow(read.xlsx(wb, otu))
  cat("removing genus", g, "(", length(gone), "ASVs ) from", otu, "\n")
  session$setInputs(rt_names = g, rt_remove = 1)
  expect(isTRUE(rv$res$remove_taxa$ok), "remove taxa: the tool ran")
  after <- read.xlsx(wb, otu)
  expect(nrow(after) == n_before - length(gone) && !any(gone %in% after$seq_id), "remove taxa: the ASVs are gone from otuFinal")
  expect(!any(gone %in% read.xlsx(wb, tx, startRow = 3)$seq_id), "remove taxa: and from taxaFinal")
  raw <- grep("^otuRaw", getSheetNames(wb), value = TRUE)
  if (length(raw)) expect(all(gone %in% read.xlsx(wb, raw[1])$seq_id), "remove taxa: the raw table keeps them")
  expect("Taxa removed" %in% getSheetNames(wb), "remove taxa: the workbook lists them in Taxa removed")
  expect(grepl("removed from the final tables", project_value(workbook_facts(wb), "screen_contam_method")),
         "remove taxa: screen_contam_method says what was done")
  expect(identical(nrow(rv$taxa_removed), length(gone)) && identical(rv$taxa_names, g), "remove taxa: kept for the next build")
  expect(isTRUE(rv$checked$valid), "remove taxa: the workbook still passes FAIRe-fier")
  # Written again: the removal is made again
  session$setInputs(run_apply = 2)
  wb2 <- rv$res$apply$outputs$workbook
  expect("Taxa removed" %in% getSheetNames(wb2) && !any(gone %in% read.xlsx(wb2, otu)$seq_id),
         "remove taxa: made again when the workbook is written again")
  # Start again: forgotten
  session$setInputs(confirm_clear = 1)
  expect(is.null(rv$taxa_removed) && !nzchar(rv$taxa_names), "remove taxa: forgotten on starting again")
})
finish()
