# FAIRe-fier errors corrected where they are reported: the same errors as corrections.R (a primer's amplicon
# size written wrongly, a mandatory project term with no value), each corrected in its box on the Check
# page. The workbook passes those checks, and the corrections are made again when it is written again.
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
  # Each error has a box, and the table keeps its links to where each value is set
  fx <- issues_to_fix()
  errs <- which(fx$level == "error")
  expect("fix" %in% names(fx) && all(grepl("ck-fix", fx$fix[errs], fixed = TRUE)), "fix boxes: every error has a box")
  expect(all(grepl("goto_pv_term", fx$correct[errs], fixed = TRUE)), "fix boxes: the links to d. stay")
  # Type the corrections, as a person would, and apply them
  val <- c(ampliconSize = "180-230", targetTaxonomicAssay = "Fish (teleosts and elasmobranchs)")
  for (i in errs[fx$term[errs] %in% names(val)]) session$setInputs(ck_fix_edit = list(i = i, value = val[[fx$term[i]]]))
  wb <- rv$checked$path
  session$setInputs(ck_apply_fixes = 1)
  cat("corrections made:", paste(vapply(rv$fixes, function(m) sprintf("%s|%s -> %s (%d)", m$record, m$term, m$new, m$cells), ""), collapse = "; "), "\n")
  pv_has <- function(term, value) any(rv$pv$term == term & rv$pv$value == value)
  expect(pv_has("ampliconSize", "180-230") && pv_has("targetTaxonomicAssay", val[["targetTaxonomicAssay"]]),
         "fix boxes: both corrections go to the project values (d.), for the next build")
  expect(sum(rv$pv$term == "ampliconSize") == 1, "fix boxes: the amplicon size given for Fish16S is replaced, not given twice")
  expect(!length(rv$fixes), "fix boxes: no correction left to make again by hand")
  expect(!wb_stale(), "fix boxes: the corrected workbook is not out of date")
  expect(identical(rv$checked$path, wb), "fix boxes: the same workbook is checked again")
  d2 <- read_tsv(rv$res$fairefier$outputs$issues)
  cat("errors after correcting:", paste(d2$term[d2$level == "error"], collapse = ", "), "\n")
  expect(!any(names(val) %in% d2$term[d2$level == "error"]), "fix boxes: the corrected values pass")
  pm <- suppressMessages(readxl::read_excel(wb, sheet = "projectMetadata", col_names = FALSE, col_types = "text"))
  tn <- which(apply(pm, 2, function(col) "term_name" %in% col))[1]
  row <- unlist(pm[which(pm[[tn]] == "ampliconSize")[1], ])
  cat("ampliconSize row:", paste(row[!is.na(row)], collapse = " | "), "\n")
  expect("180-230" %in% row, "fix boxes: the workbook holds the corrected amplicon size")
  # Written again: the corrections are made again in the new workbook
  session$setInputs(run_apply = 2)
  session$setInputs(run_fairefier = 2)
  d3 <- read_tsv(rv$res$fairefier$outputs$issues)
  cat("errors after writing again:", paste(d3$term[d3$level == "error"], collapse = ", "), "\n")
  expect(!any(names(val) %in% d3$term[d3$level == "error"]), "fix boxes: made again when the workbook is written again")
  # A box with nothing typed does nothing
  n <- length(rv$fixes)
  session$setInputs(ck_apply_fixes = 2)
  expect(length(rv$fixes) == n, "fix boxes: applying with no corrections typed changes nothing")
})
finish()
