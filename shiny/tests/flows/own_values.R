# A value the person gave or changed in d. is theirs: adding the primer pair again does not replace it, and
# the message says so. A value they did not change is still replaced by the pair's, and renaming the assay
# keeps the value theirs.
source("tests/flows/common.R")
testServer(app, {
  set <- function(id, value) do.call(session$setInputs, setNames(list(value), id))
  session$setInputs(demo_choice = "seames", load_demo = 1)
  session$setInputs(run_identify = 1)
  session$setInputs(map_table = "SEA-MES_10L_samples.csv", map_dictionary = "", map_assay_type = "metabarcoding",
                    map_sample_types = "Water", map_header_row = 1, run_map = 1)
  session$setInputs(pr_texts = DEMOS$seames$methods, pr_mode = "text", pr_source = "bundled", run_primers = 1)
  p <- rv$primers
  k <- which(p$assay_name == "Fish16S")[1]; j <- which(likely_of(p) == "exact match" & p$assay_name != "Fish16S")[1]
  add <- function(n) { a <- list(); a[[pr_id("use", k)]] <- TRUE; a[[pr_id("name", k)]] <- "Fish16S"; a[[pr_id("use", j)]] <- FALSE; a$pr_add <- n
                       do.call(session$setInputs, a) }
  add(1)
  val <- function(t, a = "Fish16S") rv$pv$value[rv$pv$term == t & rv$pv$assay == a]
  found <- val("ampliconSize"); fwd <- val("pcr_primer_forward")
  cat("from the pair: ampliconSize", found, "| pcr_primer_forward", fwd, "\n")
  # the person changes ampliconSize in the table, and changes pcr_primer_forward then adds the pair again
  r <- match(which(rv$pv$term == "ampliconSize"), pv_view()$ord)
  session$setInputs(pv_table_cell_edit = list(row = r, col = 2, value = "180-230"))
  expect(own_key("ampliconSize", "Fish16S") %in% rv$pv_own, "own values: a value changed in the table is the person's")
  pv <- rv$pv; pv$value[pv$term == "pcr_primer_reverse" & pv$assay == "Fish16S"] <- "NNNN"; rv$pv <- pv   # changed, but not by the person
  shown <- NULL
  ni <- notify_info   # the notices, kept to read here
  assign("notify_info", function(msg, ...) { shown <<- msg; ni(msg, ...) }, envir = environment(add_pair))
  add(2)
  cat("after adding the pair again:", shown, "\n")
  expect(identical(val("ampliconSize"), "180-230"), "own values: adding the pair again keeps the person's ampliconSize")
  expect(sum(rv$pv$term == "ampliconSize" & rv$pv$assay == "Fish16S") == 1, "own values: one ampliconSize for the assay")
  expect(!identical(val("pcr_primer_reverse"), "NNNN"), "own values: a value the person did not give is the pair's again")
  expect(grepl("Kept your own value for ampliconSize", shown %||% ""), "own values: the message names the value kept")
  # a value given by hand for a primer term is kept too
  session$setInputs(pv_term = "pcr_primer_forward", pv_value = "GACCCTATGGAGCTTTAGAC", pv_assay = "Fish16S", pv_add = 1)
  add(3)
  expect(identical(val("pcr_primer_forward"), "GACCCTATGGAGCTTTAGAC"), "own values: a value added by hand is kept")
  # renaming the assay keeps the value the person's
  session$setInputs(pv_rename_from = "Fish16S", pv_rename_to = "Fish16Sb", pv_rename = 1)
  expect(own_key("ampliconSize", "Fish16Sb") %in% rv$pv_own, "own values: renaming the assay keeps the value the person's")
  # loading a demonstration again clears the project values, and which are the person's
  session$setInputs(demo_choice = "seames", load_demo = 2, load_demo_ok = 1)
  expect(!length(rv$pv_own), "own values: loading a demonstration starts afresh")
})
finish()
