# Taxa ticked on the Check page, in a FAIRe workbook of the person's own: the sense check's test workbook,
# which has human reads and a negative control with reads. The candidates are listed, none ticked; the
# ones ticked go from the final tables, and the others stay.
source("tests/flows/common.R")
library(openxlsx)
testServer(app, {
  src <- normalizePath("../tools/faire_sense_check/test-data/sense_problems.xlsx")
  tmp <- file.path(tempdir(), "sense_problems.xlsx"); file.copy(src, tmp, overwrite = TRUE)
  session$setInputs(upload = data.frame(name = "sense_problems.xlsx", datapath = tmp, stringsAsFactors = FALSE))
  session$setInputs(ck_wb = "file:sense_problems.xlsx", ck_version = "auto", run_fairefier = 1)
  cand <- read_tsv(rv$res$sense_check$outputs$candidates)
  cat("candidates:\n"); print(cand[, c("seq_id", "taxon", "why", "suggested")])
  expect(identical(cand$why, c("people, pets or farm animals", "in negative controls only", "in negative controls and in samples")),
         "ticked: one candidate of each kind, in that order")
  ui <- paste(as.character(output$sense_check_result$html), collapse = "")
  expect(grepl("Homo sapiens (ASV3", ui, fixed = TRUE) && grepl("People, pets and farm animals (1)", ui, fixed = TRUE),
         "ticked: the candidates are listed by kind")
  session$setInputs(rt_listed = "otuFinal_A1|ASV3", rt_controls = "otuFinal_A1|ASV2", rt_names = "", rt_remove = 1)
  expect(isTRUE(rv$res$remove_taxa$ok), "ticked: the tool ran")
  wb <- rv$checked$path %||% picked_workbook("ck_wb")
  ids <- read.xlsx(wb, "otuFinal_A1")$seq_id
  expect(!any(c("ASV2", "ASV3") %in% ids) && "ASV1" %in% ids, "ticked: the two ticked are removed, the third stays")
  rm <- read.xlsx(wb, "Taxa removed", startRow = 2)
  expect(identical(sort(rm$seq_id), c("ASV2", "ASV3")) && "in negative controls only" %in% rm$Why,
         "ticked: Taxa removed lists them with the reason")
  expect(identical(nrow(read_tsv(rv$res$sense_check$outputs$candidates)), 1L), "ticked: the sense check, drawn again, lists the one left")
})
finish()
