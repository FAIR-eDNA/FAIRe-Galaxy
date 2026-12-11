# Several samples with no value for one term: one box for all of them when one value is credible. The
# eelgrass demonstration's workbook, written here, with env_medium emptied in every sample, samp_category in
# five samples (the others all say 'sample') and geo_loc_name in five (the others name different sites).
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
  # the reference table's target taxon for this pair is wrong for this study: change it, as the steps say
  # the table shows the values in groups: its row for this term, and its Value column (the second after Group)
  k <- match(which(rv$pv$term == "targetTaxonomicAssay"), pv_view()$ord)
  session$setInputs(pv_table_cell_edit = list(row = k, col = 2, value = "Metazoa"))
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
  wb <- rv$workbook
  sm <- suppressMessages(readxl::read_excel(wb, sheet = "sampleMetadata", col_names = FALSE, col_types = "text"))
  hr <- which(apply(sm, 1, function(x) "samp_name" %in% x))[1]; h <- unlist(sm[hr, ])
  nm <- unlist(sm[-seq_len(hr), match("samp_name", h)]); nm <- nm[!is.na(nm)]
  env <- unique(unlist(sm[-seq_len(hr), match("env_medium", h)])); env <- env[!is.na(env)]
  blanks <- c(lapply(env, function(v) list(sheet = "sampleMetadata", record = "ALL", term = "env_medium", old = v, new = "")),
              lapply(nm[1:5], function(x) list(sheet = "sampleMetadata", record = x, term = "geo_loc_name", old = "", new = "")),
              lapply(nm[11:15], function(x) list(sheet = "sampleMetadata", record = x, term = "samp_category", old = "", new = "")))
  apply_fixes_to(wb, blanks)
  session$setInputs(ck_wb = "__current__", ck_version = "auto", run_fairefier = 2)
  fx <- issues_to_fix()
  show <- function(t) print(fx[fx$term == t, c("record", "suggested", "records")], row.names = FALSE)
  for (t in c("env_medium", "samp_category", "geo_loc_name")) { cat("--", t, "\n"); show(t) }
  em <- which(fx$term == "env_medium"); sc <- which(fx$term == "samp_category"); gl <- which(fx$term == "geo_loc_name")
  expect(length(em) == 1 && fx$record[em] == "ALL" && grepl("every sample", fx$fix[em]), "group: an empty column has one box, for every sample")
  expect(length(sc) == 1 && grepl("^5 samples", fx$record[sc]) && fx$suggested[sc] == "sample" && grepl("these 5 samples", fx$fix[sc]),
         "group: five samples missing a value the others share have one box, with that value offered")
  expect(length(gl) == 5 && all(grepl("differs between your other samples", fx$message[gl])),
         "group: five samples missing a value that differs between the others keep a box each, and say why")
  expect(!any(grepl("^[0-9]+ samples", fx$record[fx$term %in% c("decimalLatitude", "decimalLongitude")])),
         "group: coordinates are never grouped")
  session$setInputs(ck_fix_edit = list(i = em, value = "coastal sea water [ENVO:00002150]"))
  session$setInputs(ck_fix_edit = list(i = sc, value = "sample"))
  session$setInputs(ck_apply_fixes = 1)
  d2 <- read_tsv(rv$res$fairefier$outputs$issues)
  cat("errors after correcting:", paste(unique(d2$term[d2$level == "error"]), collapse = ", "), "\n")
  expect(!any(c("env_medium", "samp_category") %in% d2$term[d2$level == "error"]), "group: both corrected with two values typed")
  expect(any(rv$pv$term == "env_medium"), "group: the value for every sample goes to the project values")
  expect(sum(grepl("\\|samp_category$", names(rv$fixes))) == 5, "group: the value for five samples is kept for each of them")
})
finish()
