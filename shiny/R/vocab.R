# The values a FAIRe term allows, for the boxes where a person corrects a workbook and for the FAIRe terms
# panel: the options of a controlled vocabulary or Boolean term (from the checklist), FAIRe's missing-value
# terms, and a search of the Environment Ontology (ENVO) for env_broad_scale, env_local_scale and env_medium.
# This follows tools/faire_mapper/faire_vocab.py, which the web page uses; keep the two in step.

# FAIRe's missing-value terms (the INSDC vocabulary, https://fair-edna.github.io/guidelines.html#missing-values)
MISSING_VALUES <- c("not applicable: control sample", "not applicable: sample group", "not applicable",
                    "missing: not collected: synthetic construct", "missing: not collected: lab stock",
                    "missing: not collected: third party data", "missing: not collected",
                    "missing: not provided: data agreement established pre-2023", "missing: not provided",
                    "missing: restricted access: endangered species", "missing: restricted access: human-identifiable",
                    "missing: restricted access")

# The env_ terms take ENVO classes, written "label [ENVO:id]": which part of ENVO each takes, and the
# branches of the bundled table that suit it
ENVO_TERMS <- c(env_broad_scale = "biomes", env_local_scale = "layers", env_medium = "environmental materials")
ENVO_FITS <- list(env_broad_scale = "biome",
                  env_local_scale = c("astronomical body part", "construction", "environmental system", "other material entity"),
                  env_medium = "environmental material")
ENVO_ROOTS <- c(env_broad_scale = "http://purl.obolibrary.org/obo/ENVO_00000428",
                env_local_scale = "http://purl.obolibrary.org/obo/ENVO_01000281",
                env_medium = "http://purl.obolibrary.org/obo/ENVO_00010483")

# The values a term's controlled_vocabulary_options allows, in the checklist's order: none for a term with no
# list, or with a link in place of one (an ontology). "numeric value" is a number, not a value to pick, and
# "other:" is offered as "other: " (FAIRe asks for the description after it).
vocab_options <- function(vocab) {
  vocab <- trimws(vocab %||% "")
  if (is.na(vocab) || !nzchar(vocab) || startsWith(vocab, "http") || grepl("[", vocab, fixed = TRUE)) return(character())
  v <- trimws(strsplit(vocab, "|", fixed = TRUE)[[1]])
  v <- v[nzchar(v) & v != "numeric value"]
  ifelse(v == "other:", "other: ", v)
}

# The values offered for a term: its options and the missing-value terms (none for the env_ terms, which search).
# samp_category has no missing-value terms: every row is a sample or a kind of control.
term_options <- function(term) {
  if (term %in% names(ENVO_TERMS)) return(character())
  t <- checklist_terms()
  o <- vocab_options(t$vocab[match(term, t$term)])
  if (!length(o)) character() else if (term == "samp_category") o else c(o, MISSING_VALUES)
}

envo_table <- local({
  cache <- NULL
  function() {
    if (is.null(cache)) {
      path <- tool_path("faire_mapper", "envo", "envo-terms.tsv")
      lines <- readLines(path, encoding = "UTF-8", warn = FALSE)
      d <- utils::read.delim(text = lines[-1], sep = "\t", quote = "", comment.char = "", colClasses = "character",
                             na.strings = character(), check.names = FALSE, encoding = "UTF-8")
      words <- function(x) lapply(regmatches(tolower(x), gregexpr("[a-z0-9]+", tolower(x))), identity)
      d$lab_w <- words(d$label)
      d$lab <- vapply(d$lab_w, paste, "", collapse = " ")
      d$syn <- lapply(strsplit(d$synonyms, " | ", fixed = TRUE), function(s) vapply(words(s), paste, "", collapse = " "))
      d$text_w <- words(paste(d$label, d$synonyms))
      d$def_w <- words(d$definition)
      cache <<- list(release = sub("^# (ENVO [^;]+);.*", "\\1", sub("releases/", "", lines[1])), rows = d)
    }
    cache
  }
})

# The ENVO definition of a "label [ENVO:id]" value, or "" when it has none or the class is not in the release
envo_definition <- function(value) {
  m <- regmatches(value, regexec("\\[\\s*ENVO[:_]\\s*(\\d+)\\s*\\]\\s*$", value, ignore.case = TRUE))[[1]]
  if (length(m) < 2) return("")
  d <- envo_table()$rows
  k <- match(paste0("ENVO:", m[2]), d$id)
  if (is.na(k)) "" else d$definition[k]
}
envo_fits <- function(branch, term) {
  if (!term %in% names(ENVO_TERMS)) return(rep("", length(branch)))
  ok <- Reduce(`|`, lapply(ENVO_FITS[[term]], function(b) grepl(b, branch, fixed = TRUE)))
  if (term == "env_local_scale") ok <- ok & !grepl("biome", branch, fixed = TRUE)   # biomes are for env_broad_scale
  ifelse(ok, "fits", "not usually for")
}

# ENVO classes for a wording, best first: the exact label or a synonym, then the wording as a phrase, then all
# its words in the label, synonyms or definition, then their stems (the first six letters of a long word) in the
# label or synonyms. For an env_ term, the classes that suit it come first, processes and qualities last.
# Returns list(rows = data frame of id, label, value, fits, definition, found = number found).
envo_search <- function(query, term = "", limit = 8) {
  e <- envo_table(); d <- e$rows
  qw <- regmatches(tolower(query %||% ""), gregexpr("[a-z0-9]+", tolower(query %||% "")))[[1]]
  empty <- list(rows = data.frame(id = character(), label = character(), value = character(), fits = character(),
                                  definition = character()), found = 0L)
  if (!length(qw)) return(empty)
  phrase <- paste(qw, collapse = " ")
  stem <- function(w) ifelse(nchar(w) > 6, substr(w, 1, 6), w)
  pat <- paste0("\\b", gsub("([][{}()+*^$|\\\\?.])", "\\\\\\1", phrase), "\\b")
  in_lab <- grepl(pat, d$lab, perl = TRUE)
  sc <- vapply(seq_len(nrow(d)), function(i) {
    if (d$lab[i] == phrase) 100
    else if (phrase %in% d$syn[[i]]) 90
    else if (in_lab[i]) 70
    else if (any(grepl(pat, d$syn[[i]], perl = TRUE))) 60
    else if (all(qw %in% d$lab_w[[i]])) 50
    else if (all(qw %in% d$text_w[[i]])) 40
    else if (all(qw %in% c(d$text_w[[i]], d$def_w[[i]]))) 15
    else if (all(stem(qw) %in% stem(d$text_w[[i]]))) 10
    else NA_real_
  }, numeric(1))
  k <- which(!is.na(sc))
  if (!length(k)) return(empty)
  sc <- sc[k] - pmin(lengths(d$lab_w[k]) - length(qw), 8)
  fit <- if (nzchar(term)) envo_fits(d$branch[k], term) else rep("", length(k))
  group <- ifelse(!nzchar(term) | fit == "fits", 0, ifelse(grepl("not for", d$branch[k], fixed = TRUE), 2, 1))
  o <- k[order(group, -sc, d$label[k], method = "radix")]
  f <- if (nzchar(term)) envo_fits(d$branch[o], term) else rep("", length(o))
  top <- seq_len(min(limit, length(o)))
  list(rows = data.frame(id = d$id[o[top]], label = d$label[o[top]], value = paste0(d$label[o[top]], " [", d$id[o[top]], "]"),
                         fits = f[top], definition = d$definition[o[top]], stringsAsFactors = FALSE),
       found = length(o))
}

# The attributes of a box that takes a value of a term (a list, or an ENVO search), and a hint under it
vocab_attrs <- function(term) {
  paste0(if (length(term_options(term))) sprintf(" list='vl-%s' autocomplete='off'", gsub("[^A-Za-z0-9_-]", "_", term)) else "",
         if (term %in% names(ENVO_TERMS)) sprintf(" data-envo='%s'", term) else "")
}
# found: for an env_ term, the options find method details found in the methods, one click each
vocab_hint <- function(term, found = character()) {
  if (term %in% names(ENVO_TERMS))
    paste0(if (length(found))
             paste0("<div class='ck-now'>From your methods (pick one if it fits, or search):</div><div class='ck-picks'>",
                    paste(sprintf(paste0("<button type='button' class='btn btn-outline-secondary btn-sm ck-pick' onclick=\"var el = this.closest('td').",
                                         "querySelector('input.ck-fix'); el.value = this.dataset.value; el.dispatchEvent(new Event('input'));\" ",
                                         "data-value='%s'>%s</button>"), htmltools::htmlEscape(found, attribute = TRUE), htmltools::htmlEscape(found)),
                          collapse = ""), "</div>"),
           sprintf(paste0("<div class='ck-now'>Type a word, such as sea, soil or estuary, to search ENVO's %s, or ",
                          "<a href='#' class='faire-term' data-term='%s'>see the term</a>.</div>"), ENVO_TERMS[[term]], term))
  else if (length(term_options(term))) "<div class='ck-now'>FAIRe's values for this term are in the box's list (click it, or start typing).</div>"
  else ""
}
# The lists for these terms, once each, for the page
vocab_datalists <- function(terms) {
  terms <- unique(terms[vapply(terms, function(t) length(term_options(t)) > 0, logical(1))])
  tagList(lapply(terms, function(t) tags$datalist(id = paste0("vl-", gsub("[^A-Za-z0-9_-]", "_", t)),
                                                  lapply(term_options(t), function(v) tags$option(value = v)))))
}

# The hits of an ENVO search, as buttons to pick one
envo_hits_html <- function(res, term, q) {
  e <- function(x) htmltools::htmlEscape(x, attribute = TRUE)
  r <- res$rows
  if (!nrow(r))
    return(sprintf("<div class='more'>No ENVO class matches %s. Try another word, such as the material (water, soil) or the place (coast, river).</div>", e(q)))
  short <- ifelse(nchar(r$definition) > 180, paste0(substr(r$definition, 1, 177), "..."), r$definition)
  paste0(paste0(sprintf("<button type='button' class='hit' data-value='%s'><b>%s</b> <code>%s</code>%s%s</button>",
                        e(r$value), e(r$label), e(r$id),
                        ifelse(r$fits == "fits" | !nzchar(r$fits), "", sprintf(" <span class='badge text-bg-warning'>not usually for %s</span>", e(term))),
                        ifelse(nzchar(short), sprintf("<div class='why'>%s</div>", e(short)), "")), collapse = ""),
         sprintf("<div class='more'>%s<a href='%s' target='_blank' rel='noopener'>Browse ENVO's %s</a></div>",
                 if (res$found > nrow(r)) sprintf("%d ENVO classes match; the closest are shown. ", res$found) else "",
                 e(ENVO_ROOTS[[term]] %||% ""), e(ENVO_TERMS[[term]] %||% "classes")))
}

# ---------------------------------------------------------------- the FAIRe terms panel

FAIRE_LEVELS <- c(M = "Mandatory", HR = "Highly recommended", R = "Recommended", O = "Optional")

faire_resources <- function() {
  a <- function(href, text) tags$a(href = href, target = "_blank", rel = "noopener", text)
  tagList(
    tags$h5("Resources", class = "mt-3"),
    tags$ul(class = "tp-links",
      tags$li(a("https://fair-edna.github.io/guidelines.html", "The FAIRe guidelines"), ", and their ",
              a("https://fair-edna.github.io/guidelines.html#missing-values", "missing-value terms"),
              ", for a mandatory term with no value"),
      tags$li(a("https://fair-edna.github.io/download.html", "The FAIRe checklist and templates"),
              ", and example FAIRe datasets: ",
              a("https://github.com/FAIR-eDNA/FAIR-eDNA.github.io/tree/main/docs/examples/metabarcoding", "metabarcoding"), ", ",
              a("https://github.com/FAIR-eDNA/FAIR-eDNA.github.io/tree/main/docs/examples/targeted_assay", "targeted assays")),
      tags$li("ENVO, for the env_ terms: ", a(ENVO_ROOTS[["env_broad_scale"]], "biomes"), " (env_broad_scale), ",
              a(ENVO_ROOTS[["env_local_scale"]], "layers"), " (env_local_scale), ",
              a(ENVO_ROOTS[["env_medium"]], "environmental materials"), " (env_medium)"),
      tags$li(a("https://genomicsstandardsconsortium.github.io/mixs/", "MIxS"), " and ",
              a("https://dwc.tdwg.org/terms/", "Darwin Core"), " terms, for columns FAIRe does not cover"),
      tags$li("Publishing: the ", a("https://manual.obis.org/", "OBIS manual"), " and GBIF's ",
              a("https://mdt.gbif.org/", "Metabarcoding Data Toolkit"))))
}

# The terms matching a search, the exact name first, then names containing it, then the rest that mention it
terms_matching <- function(q = "", sheet = "", mandatory = FALSE) {
  t <- checklist_terms()
  t <- t[!is.na(t$term) & nzchar(t$term), , drop = FALSE]
  main <- c("projectMetadata", "sampleMetadata", "experimentRunMetadata")
  if (nzchar(sheet)) t <- t[if (sheet == "other") !Reduce(`|`, lapply(main, function(m) grepl(m, t$sheet, fixed = TRUE)))
                            else grepl(sheet, t$sheet, fixed = TRUE), , drop = FALSE]
  if (isTRUE(mandatory)) t <- t[t$level %in% "M", , drop = FALSE]
  q <- tolower(trimws(q %||% ""))
  if (!nzchar(q)) return(t)
  nm <- tolower(t$term)
  said <- tolower(paste(t$description, t$vocab, t$example))
  rank <- ifelse(nm == q, 0, ifelse(grepl(q, nm, fixed = TRUE), 1, ifelse(grepl(q, said, fixed = TRUE), 2, NA)))
  t <- t[!is.na(rank), , drop = FALSE]
  t[order(rank[!is.na(rank)], method = "radix"), , drop = FALSE]
}

term_entry <- function(t) {
  a <- function(href, text) tags$a(href = href, target = "_blank", rel = "noopener", text)
  # "text (link)", with no space inside the brackets
  with_link <- function(text, href, label) HTML(sprintf("%s (<a href='%s' target='_blank' rel='noopener'>%s</a>)",
                                                         htmltools::htmlEscape(text), htmltools::htmlEscape(href, attribute = TRUE), htmltools::htmlEscape(label)))
  row <- function(k, v) if (length(v) && !is.na(v[1]) && nzchar(v[1])) tagList(tags$dt(k), tags$dd(v))
  envo <- t$term %in% names(ENVO_TERMS)
  opts <- vocab_options(t$vocab)
  vocab <- if (is.na(t$vocab)) "" else t$vocab
  tags$article(class = "tm",
    tags$h6(tags$code(t$term),
            tags$span(class = paste("badge", if (identical(t$level, "M")) "text-bg-danger" else "text-bg-secondary"),
                      FAIRE_LEVELS[[t$level]] %||% t$level),
            tags$small(class = "text-muted", paste0(t$sheet, if (!is.na(t$section) && nzchar(t$section)) paste(" \u00b7", t$section)))),
    tags$p(t$description),
    tags$dl(row("When", t$condition), row("Type", t$type), row("Format", t$format), row("Unit", t$unit),
            if (envo) row("Values", with_link(paste0("ENVO's ", ENVO_TERMS[[t$term]]), vocab, "browse"))
            else if (length(opts)) row("Values", div(class = "chips", lapply(opts, function(o) tags$span(class = "chip", trimws(o)))))
            else if (nzchar(vocab)) row("Values", if (startsWith(vocab, "http")) a(vocab, vocab) else vocab),
            row("Example", t$example),
            row("Source", if (!is.na(t$uri) && nzchar(t$uri)) with_link(t$source, t$uri, "definition") else t$source)),
    if (envo) div(class = "tp-envo", tags$label(paste("Search ENVO for", t$term),
                                               tags$input(type = "text", class = "form-control form-control-sm",
                                                          `data-envo` = t$term, placeholder = "a word, such as sea, soil or estuary"))))
}
