# The values a FAIRe term allows (R/vocab.R): the lists from the checklist, the FAIRe terms panel, and the
# ENVO search, which must rank as the tools' faire_vocab.py does (the web page uses that one).
#   Rscript tests/vocab.R          (FAIRE_PYTHON chooses the Python, python3 by default)
source("tests/flows/common.R")

expect(identical(vocab_options("sample | negative control | positive control | PCR standard | other:"),
                 c("sample", "negative control", "positive control", "PCR standard", "other: ")), "options: a list")
expect(identical(vocab_options("numeric value | ambient temperature | other:"), c("ambient temperature", "other: ")),
       "options: a number or a list")
expect(!length(vocab_options("http://purl.obolibrary.org/obo/ENVO_00000428")) && !length(vocab_options("INSTRUMENT NAME [OBI_xxxx]")),
       "options: none for an ontology or a format")
expect("missing: not collected" %in% term_options("pcr_0_1") && "not applicable: control sample" %in% term_options("neg_cont_type"),
       "a term's values: its list and the missing-value terms")
expect(identical(head(term_options("samp_category"), 1), "sample") && !any(MISSING_VALUES %in% term_options("samp_category")),
       "samp_category: its list, with no missing-value terms (every row is a sample or a kind of control)")
expect(!length(term_options("env_medium")) && grepl("data-envo='env_medium'", vocab_attrs("env_medium")),
       "env_medium: an ENVO search, not a list")

# The same hits as faire_vocab.py, in the same order
py <- Sys.getenv("FAIRE_PYTHON", "python3")
queries <- list(c("env_broad_scale", "estuary"), c("env_broad_scale", "marine"), c("env_medium", "sea water"),
                c("env_medium", "freshwater"), c("env_local_scale", "pelagic"), c("env_local_scale", "coastal"),
                c("env_broad_scale", "temperate forest"), c("env_medium", "soil"), c("env_local_scale", "reef"))
script <- paste0("import sys; sys.path.insert(0, ", shQuote(tool_path("faire_mapper"), type = "sh"), "); import faire_vocab as v\n",
                 paste(vapply(queries, function(q) sprintf("print('|'.join(r['value'] for r in v.search(%s, %s, 8)[0]))",
                                                           shQuote(q[2], type = "sh"), shQuote(q[1], type = "sh")), ""),
                       collapse = "\n"))
f <- tempfile(fileext = ".py"); writeLines(script, f)
want <- system2(py, f, stdout = TRUE)
for (i in seq_along(queries)) {
  got <- paste(envo_search(queries[[i]][2], queries[[i]][1], 8)$rows$value, collapse = "|")
  expect(identical(got, want[i]), sprintf("ENVO search, %s '%s': as faire_vocab.py", queries[[i]][1], queries[[i]][2]))
}
expect(identical(envo_search("estuary", "env_broad_scale", 1)$rows$value, "estuarine biome [ENVO:01000020]"),
       "ENVO search: estuary finds estuarine biome first, for env_broad_scale")

# The panel: the exact term first, and every term's entry renders
expect(identical(terms_matching("env_medium")$term[1], "env_medium"), "panel: the exact term first")
t <- checklist_terms(); t <- t[!is.na(t$term) & nzchar(t$term), ]
ok <- all(vapply(seq_len(nrow(t)), function(i) nzchar(as.character(term_entry(t[i, ]))), logical(1)))
expect(ok, sprintf("panel: all %d terms render", nrow(t)))
expect(grepl("data-envo=\"env_broad_scale\"", as.character(term_entry(t[t$term == "env_broad_scale", ]))),
       "panel: env_broad_scale has its ENVO search")
finish()
