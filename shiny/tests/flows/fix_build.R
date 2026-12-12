# The warnings from writing the workbook, corrected where they are reported: the eelgrass workbook is written
# with no sequencing run ID, which FAIRe-fier does not check (it reads projectMetadata and sampleMetadata). The
# Check page lists the mapper's warning with FAIRe-fier's findings, with a box; the run ID typed there goes
# into experimentRunMetadata and into the project values, so the workbook written again has it too.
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
  session$setInputs(ap_utc_offset = "",
                    ap_date_order = "stop", ap_include_review = FALSE, ap_req_lev = c("HR", "R", "O"),
                    ap_drop_unmapped = FALSE, run_apply = 1)
  res <- rv$res$apply
  cat("apply ok:", res$ok, "\n")
  warns <- grep("^WARNING", strsplit(res$log, "\n")[[1]], value = TRUE); cat(warns, sep = "\n")
  expect(!is.null(rv$checked) && identical(rv$checked$path, rv$workbook), "build: the workbook is checked as soon as it is written")
  fx <- issues_to_fix()
  r <- which(fx$worksheet == "experimentRunMetadata" & fx$term == "seq_run_id")
  expect(length(r) == 1 && fx$source[r] == "Writing the workbook", "build: the missing seq_run_id is listed on the Check page")
  expect(length(r) == 1 && grepl("ck-fix", fx$fix[r], fixed = TRUE) && grepl("every library", fx$fix[r], fixed = TRUE),
         "build: it has a box for every library")
  info <- which(fx$source == "Writing the workbook" & fx$kind == "info")
  cat("other warnings from writing, listed:", length(info), "\n")
  expect(length(warns) == 0 || nrow(fx[fx$source == "Writing the workbook", ]) > 0, "build: the warnings from writing are listed")
  session$setInputs(ck_fix_edit = list(i = r, value = "eelgrass_MiSeq_run1"))
  session$setInputs(ck_apply_fixes = 1)
  er <- suppressMessages(readxl::read_excel(rv$workbook, sheet = "experimentRunMetadata", col_names = FALSE, col_types = "text"))
  hr <- which(apply(er, 1, function(x) "seq_run_id" %in% x))[1]; col <- which(unlist(er[hr, ]) == "seq_run_id")
  runs <- unlist(er[(hr + 1):nrow(er), col]); libs <- unlist(er[(hr + 1):nrow(er), which(unlist(er[hr, ]) == "lib_id")])
  runs <- runs[!is.na(libs)]
  cat("libraries:", length(runs), "| with the run ID:", sum(runs == "eelgrass_MiSeq_run1", na.rm = TRUE), "\n")
  expect(length(runs) > 0 && all(runs == "eelgrass_MiSeq_run1"), "build: the run ID is in experimentRunMetadata for every library")
  expect(any(rv$pv$term == "seq_run_id" & rv$pv$value == "eelgrass_MiSeq_run1"), "build: the run ID is in the project values (d.)")
  expect(!any(issues_to_fix()$term == "seq_run_id"), "build: seq_run_id is no longer listed")
  expect(!wb_stale(), "build: the corrected workbook is not out of date")
  # written again: the run ID comes from the project values, and the mapper no longer warns of it
  session$setInputs(run_apply = 2)
  expect(!any(grepl("seq_run_id", grep("^WARNING", strsplit(rv$res$apply$log, "\n")[[1]], value = TRUE))),
         "build: written again, the workbook has the run ID")
  next_is(journey_now(), if (isTRUE(rv$checked$valid)) "Convert it, if you need to" else "Correct the errors and check again")
  # How other warnings from writing are read: given as the mapper writes them
  res <- rv$res$apply
  res$log <- paste(res$log, paste0("WARNING: ", c(
    "mandatory term with no value: targetTaxonomicAssay (projectMetadata): no value for LerayCOI",
    "mandatory term with no value: neg_cont_type (sampleMetadata; mandatory if samp_category = negative control)",
    "eventDate: the times have no UTC offset, so they are kept as local times; give the UTC offset",
    "eelgrass_otu.csv: every sample has 5000 reads, so the table is rarefied.")), sep = "\n", collapse = "\n")
  rv$res$apply <- res
  b <- build_findings()
  print(b[, c("worksheet", "record", "term", "kind")])
  expect(any(b$term == "targetTaxonomicAssay" & b$record == "LerayCOI" & b$kind == "value"), "parse: a project term missing for one assay has a box for that assay")
  expect(any(b$term == "neg_cont_type" & b$kind == "info"), "parse: a term needed in some rows only is listed, without a box")
  expect(any(b$term == "eventDate" & b$kind == "utc"), "parse: the dates' UTC offset has a box")
  expect(any(b$kind == "info" & grepl("rarefied", b$message)), "parse: other warnings are listed")
  # the UTC offset typed on the Check page: the workbook is written again with it, and checked
  fx <- issues_to_fix(); u <- which(fx$kind == "utc")
  expect(length(u) == 1 && grepl("UTC offset", fx$fix[u], fixed = TRUE), "utc: the box asks for the offset")
  written <- rv$written
  session$setInputs(ck_fix_edit = list(i = u, value = "8:00"))
  session$setInputs(ck_apply_fixes = 2)
  expect(identical(rv$written, written), "utc: an offset not written as +08:00 is refused")
  session$setInputs(ck_fix_edit = list(i = u, value = "-08:00"))
  session$setInputs(ck_apply_fixes = 3)
  expect(!identical(rv$written, written) && isTRUE(rv$res$apply$ok), "utc: the workbook is written again with the offset")
  expect(identical(rv$checked$path, rv$workbook), "utc: and checked again")
})
finish()
