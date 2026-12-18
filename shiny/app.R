# FAIRe tools: a Shiny app that brings together the FAIRe eDNA metadata tools (FAIRe-ator, the
# FAIRe mapper, FAIRe-fier, FAIRe2NCBI, FAIRe2ENA, FAIRe2MDT, edna2obis and FAIRe2QIIME).
#
# The app runs the same scripts, with the same arguments, as the Galaxy wrappers in ../tools, so
# it and the Galaxy eDNA Lab give the same results. Start it with run_app.R (see README.md).

suppressPackageStartupMessages({
  library(shiny)
  library(bslib)
  library(DT)
})

if (is.null(getOption("faire.app_dir"))) options(faire.app_dir = normalizePath("."))
for (f in c("runner.R", "tools.R", "helpers.R", "vocab.R", "demos.R", "journey.R", "convert.R", "taxa_review.R", "ui.R"))
  source(file.path(getOption("faire.app_dir"), "R", f), local = FALSE)

options(shiny.maxRequestSize = 500 * 1024^2, DT.fillContainer = FALSE)
# Checked in the background while the page loads; the start page shows the result when it is ready
setup_check$start()
# R compiles each function the first time it runs, and Shiny makes a new function of every output and
# observer in each session, so compiling them held up the first page by a second or two. The work is done
# by the tools, outside R, so the app runs as fast without it. R's own setting comes back when the app stops.
local({
  jit <- compiler::enableJIT(0)
  shiny::onStop(function() compiler::enableJIT(jit))
})

APP_VERSION <- "0.21.1"

# Colours from the logo: petrol, teal, navy, red, orange and yellow (darkened where white text sits
# on them, to keep it readable).
theme <- bs_theme(version = 5, primary = "#186c78", secondary = "#5b6770", success = "#1d7f74",
                  danger = "#c81e36", warning = "#f0cc3c", info = "#0c2a6c",
                  "font-size-base" = "0.95rem", base_font = font_collection("Segoe UI", "Helvetica Neue", "Arial", "sans-serif"))

ui <- page_navbar(
  id = "main",
  lang = "en",
  fillable = FALSE,
  title = tags$span(class = "brand", tags$img(src = "logo.png", alt = "", class = "brand-logo"), "FAIRe tools"),
  window_title = "FAIRe tools",
  theme = theme,
  header = tagList(
    tags$head(tags$link(rel = "icon", type = "image/png", href = "favicon.png"),
              tags$link(rel = "stylesheet", href = "styles.css"), tags$script(src = "app.js")),
    # The journey across the top of every page, and the next step at the top of the page on narrow screens,
    # where the sidebar is folded away
    uiOutput("journey_bar"),
    div(class = "ns-narrow", uiOutput("next_step_top")),
    # the next step, floating at the foot of the window
    uiOutput("next_float")),
  sidebar = sidebar(
    width = 300, open = "desktop",
    uiOutput("next_step_side"),
    tags$h6("Workbook in use"),
    uiOutput("current_workbook"),
    tags$hr(),
    tags$h6("Your files"),
    fileInput("upload", NULL, multiple = TRUE, buttonLabel = "Add files", placeholder = "sample tables, OTU tables, ..."),
    uiOutput("file_list")
  ),
  start_page(),
  nav_menu(
    "Make a workbook", value = "1. Make a workbook", icon = icon("table"),
    faireator_panel(),
    mapper_panel()
  ),
  check_page(),
  convert_page(),
  outputs_page(),
  nav_spacer(),
  nav_item(tags$button(type = "button", class = "btn btn-sm btn-outline-primary faire-terms-btn",
                       onclick = "Shiny.setInputValue('open_terms', {term: '', n: Math.random()}, {priority: 'event'})",
                       icon("book-open"), " FAIRe terms and resources")),
  nav_item(tags$span(class = "version", paste("version", APP_VERSION))),
  # The app is part of the Make eDNA FAIR initiative (the logo at the left is the Southern eDNA Society's)
  nav_item(tags$img(src = "make_edna_fair.png", alt = "Make eDNA FAIR", class = "partner-logo",
                    title = "Part of the Make eDNA FAIR initiative"))
)

server <- function(input, output, session) {
  # ------------------------------------------------------------ the session's folder
  sd <- file.path(tempdir(), paste0("faire_", substr(session$token, 1, 12)))
  dir.create(sd, recursive = TRUE, showWarnings = FALSE)
  sd <- normalizePath(sd, winslash = "/")
  prefix <- paste0("files_", substr(session$token, 1, 16))
  addResourcePath(prefix, sd)
  session$onSessionEnded(function() {
    try(removeResourcePath(prefix), silent = TRUE)
    unlink(sd, recursive = TRUE)
  })

  rv <- reactiveValues(pr_run = 0, checked = NULL, files = character(), workbook = NULL, workbook_from = "", res = list(), runs = list(),
                       taxa_removed = NULL, taxa_names = "",
                       identify = NULL, map = NULL, map_args = NULL, profile = NULL, crosswalk = NULL,
                       crosswalk_from = "", review_version = 0, review_saved = NULL, review_saved_d = NULL, changed = NULL, written = NULL,
                       model = NULL, model_used = character(),
                       primers = NULL, details = NULL,
                       pv = data.frame(term = character(), value = character(), assay = character()), pv_applies = character(),
                       pv_own = character(),
                       md_prov = data.frame(term = character(), assay = character(), value = character(),
                                            proposed = character(), tier = character()),
                       otu_n = 1, lib_n = 1, amp_n = 0, block_version = 0, demo = "", eo_mapping = NULL, eo_changes = NULL,
                       fixes = list(), build_done = character())
  # What has been typed in the Check page's correction boxes and not yet applied, by sheet|record|term: kept
  # outside rv, so that typing does not draw the table again
  fix_drafts <- new.env()

  # ------------------------------------------------------------ shared helpers
  file_href <- function(path) {
    p <- normalizePath(path, winslash = "/")
    rel <- substring(p, nchar(sd) + 2)
    paste0(prefix, "/", paste(vapply(strsplit(rel, "/")[[1]], utils::URLencode, character(1), reserved = TRUE),
                              collapse = "/"))
  }
  file_link <- function(path, label = basename(path)) tags$a(href = file_href(path), download = basename(path), label)

  # The FAIRe workbook, the end product of making a workbook, shown large with its download button
  workbook_card <- function(path, note, passes = NA) {
    div(class = paste("final-wb", if (isTRUE(passes)) "passes"),
        div(class = "fw-icon", icon("file-excel", `aria-hidden` = "true")),
        div(class = "fw-text",
            div(class = "fw-eyebrow", "Your FAIRe workbook"),
            div(class = "fw-name", basename(path)),
            div(class = "fw-note", note)),
        tags$a(class = "btn btn-primary btn-lg fw-dl", href = file_href(path), download = basename(path),
               icon("download"), "Download the workbook"))
  }

  record <- function(res) {
    rv$runs[[length(rv$runs) + 1]] <- res
    res
  }

  # Messages in three kinds, each with its own icon and word. An error stays until it is closed and, when
  # it is about a field, is repeated under that field, which is scrolled into view (app.js). Warnings and
  # information close themselves.
  notify_error <- function(msg, field = NULL) {
    showNotification(tagList(icon("circle-xmark"), tags$b("Error: "), msg), type = "error", duration = NULL)
    if (!is.null(field)) session$sendCustomMessage("field_error", list(id = field, msg = msg))
    invisible(NULL)
  }
  notify_warning <- function(msg, duration = 10)
    showNotification(tagList(icon("triangle-exclamation"), tags$b("Warning: "), msg), type = "warning", duration = duration)
  notify_info <- function(msg, duration = 6)
    showNotification(tagList(icon("circle-info"), msg), type = "message", duration = duration)

  # Run a tool with a progress message; record and return its result.
  with_run <- function(message, expr) {
    res <- withProgress(message = message, value = 0.3, expr)
    record(res)
    if (!res$ok) notify_error(paste(res$label, "stopped. The result says why and what to do."))
    res
  }

  set_workbook <- function(path, from) {
    rv$workbook <- path
    rv$workbook_from <- from
  }

  # The result of a run: whether it worked, its files, and the tool's own messages.
  result_ui <- function(res, extra = NULL, show_files = TRUE, show_warnings = TRUE) {
    if (is.null(res)) return(NULL)
    # the tool's warnings are shown, not left among its messages (unless they are shown elsewhere)
    warn <- if (show_warnings) sub("^WARNING:\\s*", "", grep("^WARNING:", strsplit(res$log %||% "", "\n")[[1]], value = TRUE)) else character()
    status <- if (res$ok) {
      div(class = "res-ok", icon("circle-check"),
          paste0(res$label, " finished at ", res$time,
                 if (length(warn)) sprintf(", with %d %s (below)", length(warn), if (length(warn) == 1) "warning" else "warnings"), "."))
    } else {
      why <- explain_error(res$log)
      div(class = "res-fail", icon("circle-xmark"), tags$b("Error: "),
          paste0(res$label, " stopped at ", res$time, "."),
          if (nzchar(why)) tags$div(class = "res-why", why),
          tags$div(class = "res-why", HTML("The tool's own message is under <em>The tool's messages</em>, below.")))
    }
    files <- NULL
    if (show_files && length(res$outputs)) {
      files <- tags$ul(class = "file-out", lapply(names(res$outputs), function(nm) {
        p <- res$outputs[[nm]]
        csv <- csv_copy(p)
        tags$li(icon("file"), file_link(p), tags$span(class = "size", fmt_bytes(file.size(p))),
                if (!is.null(csv)) tags$span(class = "csv-copy", "(", file_link(csv, "as CSV, for Excel"), ")"))
      }))
    }
    warn_ui <- if (length(warn)) div(class = "res-warn", icon("triangle-exclamation"),
                                     tags$b(if (length(warn) == 1) "Warning:" else "Warnings:"),
                                     tags$ul(lapply(head(warn, 8), tags$li)),
                                     if (length(warn) > 8) sprintf("And %d more among the tool's messages.", length(warn) - 8))
    tagList(status, warn_ui, extra, files,
            tags$details(open = if (!res$ok) NA else NULL, tags$summary("The tool's messages"),
                         tags$pre(class = "log", short_log(res$log, 60))))
  }

  table_dt <- function(df, page = 10, ...) {
    datatable(df, rownames = FALSE, class = "compact stripe",
              options = list(scrollX = TRUE, pageLength = page, dom = if (nrow(df) > page) "ftip" else "t", ...))
  }

  # Choices from the files the person added: those whose names end as the pattern says, and those
  # a. Prepare your files found to be of one of the kinds (a FASTA file need not end in .fa, say).
  file_names <- function(pattern = NULL, kinds = NULL) {
    n <- names(rv$files)
    if (is.null(pattern) && is.null(kinds)) return(n)
    by_name <- if (is.null(pattern)) rep(FALSE, length(n)) else grepl(pattern, n, ignore.case = TRUE)
    by_kind <- if (is.null(kinds)) rep(FALSE, length(n)) else vapply(n, function(f) any(kind_of(f) %in% kinds), logical(1))
    n[by_name | by_kind]
  }
  # What a file was found to be: one kind per sheet of a workbook.
  kind_of <- function(name) {
    idf <- rv$identify
    if (is.null(idf)) return("")
    k <- unique(idf$kind[idf$file == name])
    if (length(k)) k else ""
  }
  guess_file <- function(kind) {
    idf <- rv$identify
    if (is.null(idf)) return("")
    f <- idf$file[idf$kind == kind]
    if (length(f)) f[1] else ""
  }
  fpath <- function(name) if (blank(name) || !name %in% names(rv$files)) NULL else unname(rv$files[[name]])
  keep_or <- function(id, default) {
    v <- isolate(input[[id]])
    if (is.null(v) || (length(v) == 1 && !nzchar(v))) default else v
  }

  # ------------------------------------------------------------ start page
  output$setup_table <- renderUI({
    s <- setup_check$result()
    if (is.null(s)) {
      invalidateLater(300)
      return(div(class = "text-muted small", icon("spinner", class = "fa-spin"), " Checking Python and the tools' packages ..."))
    }
    tags$table(class = "table table-sm setup", tags$tbody(lapply(seq_len(nrow(s)), function(i) tags$tr(
      tags$td(if (s$ok[i]) icon("circle-check", class = "text-success", role = "img", `aria-label` = "ready")
              else icon("circle-xmark", class = "text-danger", role = "img", `aria-label` = "missing")),
      tags$td(s$item[i]), tags$td(tags$small(s$detail[i]))))))
  })

  has_work <- reactive(length(rv$files) > 0 || length(rv$runs) > 0 || nrow(rv$pv) > 0)
  observe(session$sendCustomMessage("has_work", has_work()))
  observeEvent(input$start_faireator, nav_select("main", "FAIRe-ator: a blank template"))
  observeEvent(input$start_mapper, {
    nav_select("main", "FAIRe mapper: from your own tables"); nav_select("mapper_steps", "a. Your files")
  })
  observeEvent(input$start_check, nav_select("main", "2. Check"))
  # A newer version on GitHub: said on the Start page, with how to get it
  output$update_notice <- renderUI({
    if (!newer_app_available()) return(NULL)
    div(class = "res-warn", icon("circle-up"), tags$b(" A newer version of this app is available."),
        " To update it, download what you want to keep from Outputs, close the app (press Esc in the R",
        "console, or Stop in RStudio), and run the start line again:",
        tags$pre(class = "mb-0 mt-1", tags$code(
          'source("https://raw.githubusercontent.com/FAIR-eDNA/FAIRe-Galaxy/main/shiny/start.R")')))
  })
  observeEvent(input$load_demo, {
    id <- input$demo_choice %||% names(DEMOS)[1]
    if (!has_work()) return(load_demo(id))
    showModal(modalDialog(
      title = "Load the demonstration data?",
      tags$p("It adds the demonstration's files to Your files (replacing any with the same names), clears the",
             "values for the whole project, and fills in the forms with the demonstration's settings. Files from",
             "another demonstration stay in Your files: Remove all files first to start clean."),
      footer = tagList(modalButton("Cancel"), actionButton("load_demo_ok", "Load it", class = "btn-primary"))))
  })
  observeEvent(input$load_demo_ok, { removeModal(); load_demo(input$demo_choice %||% names(DEMOS)[1]) })
  load_demo <- function(id) {
    demo <- DEMOS[[id]]
    for (f in list.files(file.path(DEMO_ROOT, demo$dir), full.names = TRUE)) {
      if (basename(f) == "README.md") next
      rv$files <- c(rv$files[names(rv$files) != basename(f)], add_to_library(file.path(sd, "files"), basename(f), f))
    }
    rv$demo <- id; rv$demo_examples <- FALSE
    rv$fixes <- list(); rm(list = ls(fix_drafts), envir = fix_drafts)   # corrections were for the earlier data
    # The values for the whole project start empty: the person finds them in the demonstration's files
    # with find primers and find method details, and types the rest, as with their own data.
    rv$pv <- rv$pv[0, , drop = FALSE]; rv$pv_own <- character()
    rv$md_prov <- rv$md_prov[0, , drop = FALSE]
    rv$otu_n <- length(demo$otu); rv$lib_n <- length(demo$lib); rv$amp_n <- length(demo$amp)
    rv$block_version <- rv$block_version + 1
    updateCheckboxGroupInput(session, "map_sample_types", selected = demo$sample_types)
    updateRadioButtons(session, "map_assay_type", selected = demo$assay_type)
    updateTextInput(session, "fa_project_id", value = demo$project_id)
    updateTextInput(session, "fa_assay_name", value = demo$assay_name)
    updateSelectInput(session, "ap_date_order", selected = demo$date_order)
    if (length(demo$dwc)) {
      w <- demo$dwc
      updateTextInput(session, "dw_title", value = w$title); updateTextAreaInput(session, "dw_abstract", value = w$abstract)
      updateTextInput(session, "dw_keywords", value = w$keywords)
      updateTextInput(session, "dw_given", value = w$given); updateTextInput(session, "dw_surname", value = w$surname)
      updateTextInput(session, "dw_org", value = w$org); updateTextInput(session, "dw_email", value = w$email)
      updateSelectInput(session, "dw_licence", selected = w$licence)
    }
    if (id == "seames") seames_forms()
    rv$changed <- Sys.time()
    notify_info("The demonstration files are in Your files. The Next step box, on the left, says what to do first.", duration = 6)
  }
  # The conversion forms for the SEA-MES demonstration, which has reads in the SRA
  seames_forms <- function() {
    updateTextInput(session, "nb_bioproject", value = "PRJNA1263580")
    updateSelectInput(session, "nb_mandatory_fill", selected = "not applicable")
    updateSelectizeInput(session, "nb_duplicates", choices = "replicate", selected = "replicate")
    updateSelectInput(session, "ns_instrument", selected = "NextSeq 2000")
    updateRadioButtons(session, "ns_link", selected = "accessions")
    updateTextInput(session, "es_center", value = "CSIRO")
    updateTextInput(session, "er_center", value = "CSIRO")
    updateTextInput(session, "er_study", value = "PRJNA1263580")
    updateSelectInput(session, "er_instrument", selected = "from_workbook")
    updateRadioButtons(session, "eo_taxa_source", selected = "mapping")
  }

  output$demo_status <- renderUI({
    if (!nzchar(rv$demo)) return(NULL)
    div(class = "demo-steps",
        tags$p(tags$b(paste0("Demonstration loaded: ", DEMOS[[rv$demo]]$title, ".")), " To follow it through:"),
        DEMOS[[rv$demo]]$steps())
  })

  # ------------------------------------------------------------ your files
  observeEvent(input$upload, {
    up <- input$upload
    for (i in seq_len(nrow(up))) {
      rv$files <- c(rv$files[names(rv$files) != sub("\\.gz$", "", up$name[i])],
                    add_to_library(file.path(sd, "files"), up$name[i], up$datapath[i]))
      # A corrected copy of the sample table already mapped replaces it: the mapping, and the workbook built
      # from it, still have the old values until the table is mapped again
      if (!is.null(rv$map) && identical(sub("\\.gz$", "", up$name[i]), rv$map_args$table_name))
        rv$table_replaced <- rv$map_args$table_name
    }
  })

  output$file_list <- renderUI({
    if (!length(rv$files)) return(help_text("No files yet. Add yours, or load the demonstration data on the Start page."))
    tagList(
      tags$ul(class = "lib", lapply(names(rv$files), function(n) {
        k <- kind_of(n)
        k1 <- if (length(k) > 1) sprintf("%d kinds of sheet", length(k)) else k
        ic <- if (grepl("xlsx$", n, ignore.case = TRUE)) "file-excel" else if (grepl("pdf$", n, ignore.case = TRUE)) "file-pdf"
              else if ("sequences (FASTA)" %in% k || grepl("\\.(fa|fasta|fna|fas)$", n, ignore.case = TRUE)) "dna"
              else if (grepl("txt$|md$", n, ignore.case = TRUE)) "file-lines" else "file-csv"
        tags$li(title = n, icon(ic),
                tags$span(class = "fname", n,
                          if (nzchar(k1[1])) tags$span(class = "kind", title = paste(k, collapse = ", "), k1)),
                preview_button(n),
                tags$button(type = "button", class = "rm-file", title = paste("Remove", n), `aria-label` = paste("Remove", n),
                            onclick = sprintf("Shiny.setInputValue('remove_file', %s, {priority: 'event'})",
                                              jsonlite::toJSON(n, auto_unbox = TRUE)),
                            icon("xmark")))
      })),
      actionLink("clear_files", "Remove all files", icon = icon("xmark")))
  })
  observeEvent(input$clear_files, {
    showModal(modalDialog(
      title = sprintf("Remove all %d files?", length(rv$files)),
      tags$p("They are removed from Your files. Results already written keep their own copies."),
      footer = tagList(modalButton("Cancel"), actionButton("clear_files_ok", "Remove them", class = "btn-danger"))))
  })
  observeEvent(input$clear_files_ok, { removeModal(); rv$files <- character(); rv$identify <- NULL })
  # One file at a time. The run folders keep their copies, so results already written are not affected.
  observeEvent(input$remove_file, {
    n <- input$remove_file
    if (!n %in% names(rv$files)) return()
    rv$files <- rv$files[names(rv$files) != n]
    if (!is.null(rv$identify)) {
      rv$identify <- rv$identify[rv$identify$file != n, , drop = FALSE]
      if (!nrow(rv$identify)) rv$identify <- NULL
    }
    notify_info(paste("Removed", n), duration = 3)
  })

  # ------------------------------------------------------------ a look inside a file
  preview_button <- function(n, label = NULL) {
    tags$button(type = "button", class = if (is.null(label)) "look-file" else "look-file with-label",
                title = paste("Look inside", n), `aria-label` = paste("Look inside", n),
                onclick = sprintf("Shiny.setInputValue('preview_file', %s, {priority: 'event'})",
                                  jsonlite::toJSON(n, auto_unbox = TRUE)),
                icon("eye"), label)
  }
  col_letters <- function(j) vapply(j, function(i) {
    s <- ""
    while (i > 0) { r <- (i - 1) %% 26; s <- paste0(LETTERS[r + 1], s); i <- (i - 1) %/% 26 }
    s
  }, character(1))
  raw_table_ui <- function(t, letters = FALSE) {
    if (is.null(t)) return(help_text("The app could not read this as a table."))
    d <- t$rows
    cut <- function(x) if (nchar(x) > 40) paste0(substr(x, 1, 39), "\u2026") else x
    tagList(
      div(class = "table-responsive preview-raw", tabindex = "0", `aria-label` = "The file's first rows",
          tags$table(class = "table table-sm table-bordered",
                     tags$thead(tags$tr(tags$th("Row"), lapply(seq_along(d), function(j)
                       tags$th(if (letters) col_letters(j) else j)))),
                     tags$tbody(lapply(seq_len(nrow(d)), function(i)
                       tags$tr(tags$th(i), lapply(d[i, ], function(x) tags$td(title = if (nchar(x) > 40) x, cut(x)))))))),
      if (t$more_cols) help_text(sprintf("And %d more columns.", t$more_cols)))
  }
  preview_body <- function(n, p) {
    kind <- sniff_file(p)
    table_note <- help_text("The first rows as they are in the file. Check which row holds the column names: if it",
                            "is not row 1, give its number as the row holding the column headers when you map the table.")
    switch(kind,
      pdf = {
        wd <- file.path(sd, "preview")
        dir.create(wd, showWarnings = FALSE)
        out <- file.path(wd, "pdf.json")
        run_python(file.path(app_dir(), "python", "pdf_preview.py"), c(tool_path("faire_mapper"), p, out), wd, timeout = 120)
        j <- if (file.exists(out)) jsonlite::fromJSON(out) else list(error = "the PDF could not be read")
        tagList(
          tags$p(tags$a(href = file_href(p), target = "_blank", icon("file-pdf"), "Open the PDF"),
                 if (!is.null(j$pages)) sprintf(" (%d pages)", j$pages)),
          if (!is.null(j$error)) div(class = "res-fail", icon("circle-xmark"), tags$b("Error: "), j$error)
          else if (!nzchar(trimws(j$text))) div(class = "res-warn", icon("triangle-exclamation"), tags$b("Warning: "),
                                                "This PDF has no text to read: its pages are",
                                                "pictures (a scan). Save it as text first, or type the primer names.")
          else tagList(help_text(paste0("Its text as the tools read it", if (isTRUE(j$cut)) " (the first part)", ".")),
                       tags$pre(class = "preview-text", tabindex = "0", j$text)))
      },
      workbook = {
        sh <- xlsx_sheets(p)
        if (!length(sh)) return(help_text("The app could not read this workbook."))
        shown <- head(sh, 10)
        tagList(
          help_text(sprintf("A workbook with %d sheet%s.", length(sh), if (length(sh) > 1) "s" else ""),
                    "The first rows of each sheet as they are in the file. Check which row holds the column names:",
                    "if it is not row 1 (FAIRe workbooks have them in row 3), give its number as the row holding the",
                    "column headers when you map the table."),
          do.call(bslib::navset_tab, lapply(shown, function(x)
            bslib::nav_panel(x, raw_table_ui(preview_raw_table(p, "workbook", sheet = x), letters = TRUE)))),
          if (length(sh) > length(shown)) help_text(sprintf("And %d more sheets.", length(sh) - length(shown))))
      },
      fasta = {
        l <- preview_lines(p, 12)
        l <- ifelse(nchar(l) > 100, paste0(substr(l, 1, 99), "\u2026"), l)
        tagList(help_text("A FASTA file of sequences: each starts with a line beginning with >. Its first lines:"),
                tags$pre(class = "preview-text", tabindex = "0", paste(l, collapse = "\n")))
      },
      tab = , csv = tagList(
        help_text(if (kind == "tab") "A table with tabs between its columns." else "A table with commas between its columns."),
        table_note, raw_table_ui(preview_raw_table(p, kind))),
      {
        l <- preview_lines(p, 120)
        txt <- paste(l, collapse = "\n")
        cut <- nchar(txt) > 6000
        tagList(help_text("Text. Its first", if (cut || length(l) == 120) "part" else "lines", "as they are in the file:"),
                tags$pre(class = "preview-text", tabindex = "0", if (cut) paste0(substr(txt, 1, 6000), "\u2026") else txt))
      })
  }
  observeEvent(input$preview_file, {
    n <- input$preview_file
    p <- fpath(n)
    if (is.null(p)) return()
    idf <- rv$identify
    said <- if (!is.null(idf) && n %in% idf$file) {
      i <- which(idf$file == n)
      tags$p(class = "preview-kind", tags$b("Identify your files says: "),
             paste(unique(idf$kind[i]), collapse = ", "), if (nzchar(idf$why[i[1]])) paste0(" (", idf$why[i[1]], ")"))
    }
    body <- withProgress(message = "Opening the file", value = 0.5, preview_body(n, p))
    showModal(modalDialog(
      title = tagList(icon("eye"), " ", n), size = "xl", easyClose = TRUE, footer = modalButton("Close"),
      tags$p(class = "preview-kind", fmt_bytes(file.size(p))), said, body))
  })

  # The workbook the mapper wrote is out of date once the review or the project values change after it.
  # (A correction from the Check page goes into the workbook and the project values at once: that change
  # leaves the workbook as it is, so sync$pv skips it.)
  sync <- new.env(); sync$pv <- FALSE
  observeEvent(rv$pv, { if (isTRUE(sync$pv)) { sync$pv <- FALSE; return() }; rv$changed <- Sys.time() }, ignoreInit = TRUE)
  wb_stale <- reactive(identical(rv$workbook_from, "written by the FAIRe mapper") && !is.null(rv$written) &&
                         !is.null(rv$changed) && rv$changed > rv$written)
  stale_note <- function(link_id) {
    div(class = "res-warn stale-note", status_tag("stale"),
        " It was built before your latest changes to the review or the project values. ",
        actionLink(link_id, "Build it again"))
  }
  goto_write <- function() {
    nav_select("main", "FAIRe mapper: from your own tables")
    nav_select("mapper_steps", "e. Write the workbook")
  }
  output$current_workbook <- renderUI({
    if (is.null(rv$workbook)) return(help_text("None yet. Build one with the FAIRe mapper, or choose one of your files on the Check page."))
    tagList(div(class = "wb-card", icon("file-excel"), file_link(rv$workbook), tags$br(), tags$small(rv$workbook_from),
                tags$a(class = "btn btn-primary btn-sm wb-dl", href = file_href(rv$workbook), download = basename(rv$workbook),
                       icon("download"), "Download the workbook")),
            if (wb_stale()) stale_note("goto_write_sidebar"))
  })
  observeEvent(input$goto_write_sidebar, goto_write())

  # Checks made as you type: a note under the field, gone once the value is fine.
  field_check <- function(id, msg) session$sendCustomMessage("field_check", list(id = id, msg = msg))
  for (pid_field in c("fa_project_id")) local({
    id <- pid_field
    observeEvent(input[[id]], {
      v <- trimws(input[[id]] %||% "")
      field_check(id, if (nzchar(v) && !grepl("^[A-Za-z0-9_-]+$", v))
        "Use letters, digits, hyphens and underscores only (no spaces)." else "")
    }, ignoreInit = TRUE)
  })
  observeEvent(input$ap_utc_offset, {
    v <- trimws(input$ap_utc_offset %||% "")
    field_check("ap_utc_offset", if (nzchar(v) && !grepl("^(Z|[+-](0[0-9]|1[0-4]):[0-5][0-9])$", v))
      "Give it as +10:00, -04:00 or Z (hours and minutes, with the sign)." else "")
  }, ignoreInit = TRUE)

  # The status of each mapper step, from the journey, shown beside its name in the step list (app.js puts
  # it there) with the same icon and word as in the journey bar.
  observe({
    st <- journey_now()$stages
    keys <- c(a = "files", b = "map", c = "review", d = "project", e = "build")
    session$sendCustomMessage("step_status", lapply(keys, function(k) {
      s <- st$status[st$id == k]
      list(status = s, word = STATUS_WORD[[s]], detail = st$detail[st$id == k])
    }))
  })

  # Workbook pickers on the Check and Convert pages: the workbook in use, or one of your files.
  workbook_choices <- reactive({
    ch <- c()
    if (!is.null(rv$workbook)) ch <- c(ch, setNames("__current__", paste("Workbook in use:", basename(rv$workbook))))
    xl <- file_names("\\.xlsx$")
    if (length(xl)) ch <- c(ch, setNames(paste0("file:", xl), paste("Your files:", xl)))
    ch
  })
  for (pid in c("ck_wb", "cv_wb")) local({
    id <- pid
    output[[paste0(id, "_stale")]] <- renderUI(if (wb_stale() && identical(input[[id]], "__current__"))
      stale_note(paste0("goto_write_", id)))
    observeEvent(input[[paste0("goto_write_", id)]], goto_write())
    output[[paste0(id, "_ui")]] <- renderUI({
      ch <- workbook_choices()
      if (!length(ch)) return(help_text("No workbook yet. Build one with the FAIRe mapper, or add a FAIRe workbook to your files."))
      cur <- isolate(input[[id]])
      selectInput(id, "Workbook", ch, selected = if (!is.null(cur) && cur %in% ch) cur else ch[1])
    })
  })
  picked_workbook <- function(id) {
    v <- input[[id]]
    if (is.null(v)) return(NULL)
    if (v == "__current__") return(rv$workbook)
    fpath(sub("^file:", "", v))
  }

  # ------------------------------------------------------------ FAIRe-ator
  observeEvent(input$run_faireator, {
    pid <- trimws(input$fa_project_id)
    if (!nzchar(pid) || grepl("[^A-Za-z0-9_-]", pid))
      return(notify_error("Give a project ID with letters, digits, hyphens and underscores only (no spaces).", "fa_project_id"))
    if (blank(input$fa_assay_name)) return(notify_error("Give at least one assay name.", "fa_assay_name"))
    fa_targeted <- identical(input$fa_assay_type, "targeted")
    if (length(bad_assay_names(split_assays(input$fa_assay_name), fa_targeted)))
      return(notify_error(paste0(assay_name_rule(fa_targeted), "."), "fa_assay_name"))
    if (!length(input$fa_sample_type)) return(notify_error("Choose at least one sample type.", "fa_sample_type"))
    rv$res$faireator <- with_run("Making the template", run_faireator(
      sd, pid, input$fa_assay_type, input$fa_assay_name, input$fa_sample_type, input$fa_req_lev,
      input$fa_project_fields, input$fa_sample_fields, input$fa_run_fields %||% ""))
  })
  # Whether each side panel has a result to show (result_panel): set once its tool has run
  for (k in c("faireator", "map", "apply", "fairefier", "sense_check")) local({
    tool <- k
    flag <- paste0("has_", tool)
    output[[flag]] <- reactive(!is.null(rv$res[[tool]]))
    outputOptions(output, flag, suspendWhenHidden = FALSE)
  })
  output$faireator_result <- renderUI({
    res <- rv$res$faireator
    if (is.null(res)) return(help_text("The template appears here."))
    result_ui(res, extra = if (res$ok) help_text(
      "Download the template and fill it in, in Excel or another spreadsheet program. The requirement levels are",
      "colour coded, and a Drop-down values sheet holds the allowed values. Then add it to your files and check it",
      "with FAIRe-fier."))
  })

  # ------------------------------------------------------------ mapper a: identify
  observeEvent(input$run_identify, {
    if (!length(rv$files)) return(notify_error("Add your files first."))
    res <- with_run("Looking at your files", run_identify(sd, as.list(rv$files)))
    rv$res$identify <- res
    if (res$ok) rv$identify <- read_tsv(res$outputs$report)
  })
  output$identify_result <- renderUI({
    res <- rv$res$identify
    if (is.null(res)) return(NULL)
    tagList(result_ui(res, show_files = FALSE), if (!is.null(rv$identify)) uiOutput("identify_table"))
  })
  # Each file, what it seems to be (which the person can correct) and where it goes in this app.
  output$identify_table <- renderUI({
    d <- rv$identify; req(d)
    rows <- lapply(seq_len(nrow(d)), function(i) {
      k <- d$kind[i]
      ch <- unique(c(names(KIND_PLACE), k))
      tags$tr(
        tags$td(tags$b(d$file[i]), if (!is.na(d$sheet[i] %||% NA) && nzchar(d$sheet[i])) tags$div(class = "examples", paste("sheet", d$sheet[i])),
                tags$div(preview_button(d$file[i], "Look inside"))),
        tags$td(tags$select(class = "form-select form-select-sm kind-select",
                            `aria-label` = paste("What", d$file[i], "is"),
                            onchange = sprintf("Shiny.setInputValue('set_kind', {row: %d, kind: this.value}, {priority: 'event'})", i),
                            lapply(ch, function(x) tags$option(value = x, selected = if (identical(x, k)) NA, x))),
                if (isTRUE(d$set_by_you[i])) tags$div(class = "examples", "set by you")),
        tags$td(d$why[i]),
        tags$td(KIND_PLACE[[k]] %||% ""))
    })
    tagList(
      help_text("Check what each file seems to be. If one is wrong, choose the right kind: the app then offers the",
                "file in the right places. Look inside a file to see its first rows or its text."),
      div(class = "table-responsive",
          tags$table(class = "table table-sm identify",
                     tags$thead(tags$tr(tags$th("File"), tags$th(term_label("Kind", "file_kind")), tags$th("Why"),
                                        tags$th("Where it goes in this app"))),
                     tags$tbody(rows))))
  })
  observeEvent(input$set_kind, {
    s <- input$set_kind
    d <- rv$identify
    if (is.null(d) || s$row > nrow(d) || !s$kind %in% names(KIND_PLACE)) return()
    d$kind[s$row] <- s$kind
    if (!"set_by_you" %in% names(d)) d$set_by_you <- FALSE
    d$set_by_you[s$row] <- TRUE
    rv$identify <- d
  })

  # ------------------------------------------------------------ mapper b: propose
  # The sample table: once a. Prepare your files has run, only the files it found to be sample tables are
  # offered, with a note saying where the choice came from.
  output$map_table_ui <- renderUI({
    idf <- rv$identify
    found <- if (is.null(idf)) character() else intersect(unique(idf$file[idf$kind == "sample table"]), names(rv$files))
    ch <- if (length(found)) found else file_names("\\.(csv|tsv|txt|tab|xlsx)$", kinds = "sample table")
    demo_table <- if (nzchar(rv$demo)) DEMOS[[rv$demo]]$sample_table else ""
    default <- if (demo_table %in% ch) demo_table else guess_file("sample table")
    note <- if (length(found) == 1) {
      help_text("This is the file ", tags$em("a. Prepare your files"), " identified as your sample table. If that is wrong,",
                "change its kind there.")
    } else if (length(found) > 1) {
      help_text(tags$em("a. Prepare your files"), " found ", length(found), " files that look like sample tables. The mapping",
                "is for one table: choose the one that holds your sample details. If they are parts of one",
                "table, combine them into one file first.")
    } else {
      help_text("Choose the file that holds your sample details. Running ", tags$em("a. Prepare your files"),
                " first finds it for you.")
    }
    tagList(selectInput("map_table", term_label("Sample table", "sample_table"), c("Choose a file" = "", ch),
                        selected = keep_or("map_table", default)),
            note)
  })
  output$map_sheet_ui <- renderUI({
    p <- fpath(input$map_table)
    if (is.null(p) || galaxy_ext(p) != "xlsx") return(NULL)
    sh <- xlsx_sheets(p)
    selectInput("map_sheet", "Excel sheet", sh)
  })
  output$map_dictionary_ui <- renderUI({
    ch <- file_names()
    # a plain drop-down, so None can be chosen again after a file
    demo_dict <- if (nzchar(rv$demo)) DEMOS[[rv$demo]]$dictionary else ""
    selectInput("map_dictionary", term_label("Data dictionary (optional)", "data_dictionary"), c("None" = "", ch),
                selected = keep_or("map_dictionary", if (demo_dict %in% ch) demo_dict else ""), selectize = FALSE)
  })

  # An earlier review sheet (or crosswalk) of this table, to carry its decisions over. None by default: it
  # is used only when chosen. a. Prepare your files finds review sheets and crosswalks (kind "crosswalk").
  output$map_earlier_ui <- renderUI({
    idf <- rv$identify
    found <- if (is.null(idf)) character() else intersect(unique(idf$file[idf$kind == "crosswalk"]), names(rv$files))
    # before a. Prepare your files has run, any workbook or tab-separated file; after, only those it found
    ch <- if (!is.null(idf)) found else file_names("\\.(xlsx|tsv)$")
    tagList(
      selectInput("map_earlier", term_label("Earlier review (optional)", "earlier_review"), c("None" = "", ch),
                  selected = keep_or("map_earlier", ""), selectize = FALSE),
      help_text(if (length(found)) tagList(tags$em("a. Prepare your files"),
                                           sprintf("found %d %s.", length(found),
                                                   if (length(found) == 1) "review sheet or crosswalk" else "review sheets or crosswalks")),
                "If you mapped this table before and kept the review sheet, choose it here. Your decisions are",
                "carried over, so you review only the new columns and any whose proposed term has changed."))
  })

  # These two are in the folded Table-reading settings: drawn even while folded, so a demonstration's data
  # dictionary is used and an earlier review is offered whether or not the fold has been opened.
  outputOptions(output, "map_dictionary_ui", suspendWhenHidden = FALSE)
  outputOptions(output, "map_earlier_ui", suspendWhenHidden = FALSE)
  # How the folded settings are set, in one line, so they can be seen without opening the fold
  output$map_settings_summary <- renderUI({
    order <- c(stop = "ask me when unclear", dmy = "day first", mdy = "month first")[[input$ap_date_order %||% "stop"]]
    utc <- trimws(input$ap_utc_offset %||% "")
    parts <- c(paste("header row", input$map_header_row %||% 1),
               paste("dates", order),
               if (nzchar(utc)) paste("UTC offset", utc),
               paste("data dictionary:", if (nzchar(input$map_dictionary %||% "")) input$map_dictionary else "none"),
               paste("MIxS and Darwin Core suggestions", if (isTRUE(input$map_other_terms)) "on" else "off"),
               paste("earlier review:", if (nzchar(input$map_earlier %||% "")) input$map_earlier else "none"))
    div(class = "settings-summary", icon("sliders"), tags$span(paste0("Settings: ", paste(parts, collapse = "; "), ".")))
  })

  # Running the mapping again replaces the review, so it asks first when there is one, and offers to keep
  # the decisions for columns that are still there (an Accept only when the mapper still proposes the same term).
  observeEvent(input$run_map, {
    if (is.null(fpath(input$map_table))) return(notify_error("Choose your sample table.", "map_table"))
    if (!is.null(rv$map) && (!is.null(rv$review_saved_d) || review_status() == "unsaved")) {
      d <- review_state(); base <- review_defaults()
      n <- sum(paste(d$decision, d$replacement) != paste(base$decision, base$replacement))
      showModal(modalDialog(
        title = "Run the mapping again?",
        tags$p(sprintf(paste("You have reviewed this mapping (%d %s from the mapper's proposals). Running it again",
                             "replaces the proposals. You can keep your decisions for the columns that are still in the",
                             "table, or start the review afresh."), n, if (n == 1) "decision differs" else "decisions differ")),
        footer = tagList(modalButton("Cancel"), actionButton("map_fresh", "Start the review afresh"),
                         actionButton("map_keep", "Run it again, keeping my decisions", class = "btn-primary"))))
    } else do_map(FALSE)
  })
  observeEvent(input$map_keep, { removeModal(); do_map(TRUE) })
  observeEvent(input$map_fresh, { removeModal(); do_map(FALSE) })

  do_map <- function(keep) {
    tab <- fpath(input$map_table)
    if (is.null(tab)) return(notify_error("Choose your sample table.", "map_table"))
    # The decisions to carry over: this session's review (saved as a review sheet first, with any changes
    # on screen), or a review sheet chosen at "Mapping this table again?"
    earlier <- NULL; earlier_name <- ""
    if (keep && !is.null(rv$map)) {
      dir <- new_run_dir(sd, "review")
      out <- file.path(dir, "review_in_this_session.xlsx")
      write_review_decisions(rv$map$outputs$review_sheet, mark_model(review_state()), out, dir)
      if (file.exists(out)) { earlier <- out; earlier_name <- "your review in this session" }
    } else if (!is.null(fpath(input$map_earlier))) {
      earlier <- fpath(input$map_earlier); earlier_name <- input$map_earlier
    }
    sheet <- if (galaxy_ext(tab) == "xlsx") input$map_sheet %||% "" else ""
    args <- list(table = tab, table_name = input$map_table, sheet = sheet, header_row = input$map_header_row %||% 1,
                 assay_type = input$map_assay_type,
                 # Other means every sample type's fields, which the tools take as no sample types given
                 sample_types = if ("other" %in% input$map_sample_types) character() else input$map_sample_types %||% character(),
                 dictionary = fpath(input$map_dictionary))
    withProgress(message = "Proposing a mapping", value = 0.3, {
      prof <- record(run_profile(sd, tab, sheet, args$header_row))
      res <- record(run_map(sd, tab, sheet, args$header_row, args$assay_type, args$sample_types,
                            dictionary = args$dictionary, other_terms = isTRUE(input$map_other_terms),
                            table_name = args$table_name, earlier_review = earlier, earlier_review_name = earlier_name))
    })
    rv$res$map <- res
    rv$profile <- if (prof$ok) read_tsv(prof$outputs$profile) else NULL
    if (res$ok) {
      rv$map <- res; rv$map_args <- args; rv$table_replaced <- NULL
      rv$crosswalk <- res$outputs$review_sheet; rv$crosswalk_from <- "proposed, not yet reviewed"
      rv$review_version <- rv$review_version + 1; rv$review_saved <- NULL; rv$review_saved_d <- NULL
      rv$model <- NULL; rv$model_used <- character()
      rv$changed <- Sys.time()
      if (!is.null(earlier)) {
        # The tool filled in the decisions it carried over; saving them makes them the review in use
        e <- jsonlite::fromJSON(res$outputs$summary)$earlier_review
        save_review(review_state(), paste("carried over from", earlier_name))
        listed <- function(x) paste(unlist(x), collapse = ", ")
        kept <- sprintf("%d %s carried over from %s and saved.", e$carried,
                        if (e$carried == 1) "decision" else "decisions", earlier_name)
        todo <- unlist(e$to_review)
        msg <- c(kept,
                 if (!e$carried && length(unlist(e$new)) == nrow(review()$rows))
                   sprintf("None of the columns of this table is in %s: is it the review of another table?", earlier_name),
                 if (length(todo)) sprintf("%d %s to review in c. Review the matches: %s.", length(todo),
                                           if (length(todo) == 1) "column" else "columns", listed(todo))
                 else "Nothing new needs reviewing.",
                 if (length(unlist(e$not_in_table)))
                   sprintf("In the earlier review but not in this table: %s.", listed(e$not_in_table)))
        if (length(todo) || !e$carried) notify_warning(paste(msg, collapse = " "), duration = NULL)
        else notify_info(paste(msg, collapse = " "), duration = 10)
      }
    }
  }

  map_summary <- reactive({
    req(rv$map)
    jsonlite::fromJSON(rv$map$outputs$summary)
  })
  output$map_result <- renderUI({
    res <- rv$res$map
    if (is.null(res)) return(help_text("The proposed match for each column appears here."))
    if (!res$ok) return(result_ui(res))
    s <- map_summary()
    checks <- read_tsv(rv$map$outputs$checks)
    repeated <- if (!is.null(checks) && nrow(checks)) checks[checks$check == "repeated sample names", ] else NULL
    tagList(
      if (!is.null(rv$table_replaced)) div(
        class = "res-warn", icon("rotate"), tags$b("You added a new copy of ", rv$table_replaced, ". "),
        "The mapping below is of the old copy. Map it again (the button above) and choose to keep your decisions."),
      if (!is.null(repeated) && nrow(repeated)) div(
        class = "res-fail", icon("triangle-exclamation"), tags$b("Repeated sample names: "),
        sprintf("%s in column %s, counting rows as your table does (the header is row 1). ", repeated$rows[1], repeated$columns[1]),
        "FAIRe-fier will not check a workbook until each sample has its own name. Correct the names in your table,",
        "add it again under the same name (it replaces this copy), then map it again and keep your decisions.",
        "You can carry on with the review meanwhile: your decisions are kept."),
      div(class = "stats",
          stat_tile(s$accept, "accepted", "accepted"), stat_tile(s$review, "for review", "for-review"),
          stat_tile(s$no_match, "no match", "no-match"),
          stat_tile(s$missing_mandatory, "mandatory terms not covered", "missing")),
      if (length(s$read_notes)) help_text(tags$b("How the table was read: "), paste(s$read_notes, collapse = "; ")),
      if (length(s$ambiguous_dates)) div(
        class = "res-warn date-order", icon("triangle-exclamation"), tags$b("Warning: "),
        sprintf("dates such as %s in %s can be read day first or month first, and no value settles it. Which is it?",
                s$ambiguous_dates$example[1], paste(unique(s$ambiguous_dates$column), collapse = ", ")),
        radioButtons("map_date_order", NULL, inline = TRUE, selected = isolate(input$ap_date_order) %||% "stop",
                     c("Day first (dd/mm/yyyy)" = "dmy", "Month first (mm/dd/yyyy)" = "mdy", "Not sure yet" = "stop")),
        tags$small("This sets the date order in e. DNA results and the workbook.")),
      tags$p("Next, go to ", actionLink("goto_review", "c. Review the matches"), " to confirm or correct the matches."),
      navset_underline(
        nav_panel("Mapping report", DTOutput("map_report_table")),
        nav_panel("Additional checks to make", help_text(
          "Things only a person can settle before the workbook is written, such as a sample name used twice or",
          "controls named but not marked, with what to do about each."), DTOutput("map_checks_table")),
        nav_panel("Mandatory terms not covered", help_text(
          "These mandatory FAIRe terms are not in your table. Some come from the values for the whole project",
          "(step d), the OTU tables or the library tables (step e); the rest are questions to ask the data provider."),
          DTOutput("map_missing_table")),
        nav_panel("Column profiles", DTOutput("map_profile_table"))),
      result_ui(res))
  })
  observeEvent(input$goto_review, nav_select("mapper_steps", "c. Review the mapping"))
  observeEvent(input$map_date_order, updateSelectInput(session, "ap_date_order", selected = input$map_date_order))
  output$map_report_table <- renderDT({
    d <- read_tsv(rv$map$outputs$report); req(d)
    table_dt(d[, intersect(c("column", "proposed_term", "route", "score", "evidence", "transform_hint", "shortlist"), names(d))])
  })
  output$map_checks_table <- renderDT({
    d <- read_tsv(rv$map$outputs$checks); req(d)
    table_dt(d)
  })
  output$map_missing_table <- renderDT({
    d <- read_tsv(rv$map$outputs$missing); req(d)
    table_dt(d[, intersect(c("term", "sheet", "condition", "description", "example"), names(d))])
  })
  output$map_profile_table <- renderDT({
    d <- rv$profile; req(d)
    table_dt(d[, intersect(c("column", "summary", "n_values", "n_unique", "examples", "min", "max", "date_format"), names(d))])
  })

  # ------------------------------------------------------------ mapper c: review
  # The screen is the review sheet propose mapping writes: the same rows, columns and choices. Saving
  # writes the decisions into a copy of that sheet, which apply mapping reads, so a sheet filled in here
  # and one filled in with Excel (and added back with the upload button) give the same workbook.
  review <- reactive({
    req(rv$map, rv$map$outputs$review_sheet)
    s <- read_review_sheet(rv$map$outputs$review_sheet)
    prof <- rv$profile
    s$rows$examples <- vapply(s$rows$input, function(col) {
      e <- if (is.null(prof)) character() else prof$examples[prof$column == col]
      if (length(e)) e[1] else ""
    }, character(1), USE.NAMES = FALSE)
    s$rows$kind <- ifelse(grepl("^review", s$rows$call), "review",
                          ifelse(s$rows$call == "no match", "no-match", "accept"))
    # From an earlier review: carried (its decision is filled in), check (accepted before, but the proposed
    # term has changed), new, or none
    e <- s$rows$earlier
    s$rows$earlier_kind <- ifelse(startsWith(e, "carried over"), "carried", ifelse(startsWith(e, "check again"), "check",
                                  ifelse(nzchar(e), "new", "")))
    s
  })

  dec_id <- function(i) paste0("rvd", rv$review_version, "_", i)
  rep_id <- function(i) paste0("rvr", rv$review_version, "_", i)

  # A row's starting decision: the sheet's own (with any carried over from an earlier review filled in).
  init_choice <- function(r, i, field) r[[field]][i]
  # The decisions as they stand on screen (the starting ones until a person changes them).
  review_state <- function() {
    r <- review()$rows
    n <- seq_len(nrow(r))
    data.frame(input = r$input,
               decision = vapply(n, function(i) input[[dec_id(i)]] %||% init_choice(r, i, "decision"), character(1)),
               replacement = vapply(n, function(i) input[[rep_id(i)]] %||% init_choice(r, i, "replacement"), character(1)),
               stringsAsFactors = FALSE)
  }
  review_defaults <- function() {
    r <- review()$rows
    data.frame(input = r$input, decision = r$decision, replacement = r$replacement, stringsAsFactors = FALSE)
  }
  same_decisions <- function(a, b) identical(paste(a$input, a$decision, a$replacement), paste(b$input, b$decision, b$replacement))
  # "unsaved": decisions on screen that are not saved; "unreviewed": nothing changed or saved yet; "" otherwise
  review_status <- function() {
    if (is.null(rv$map)) return("")
    cur <- review_state()
    if (!is.null(rv$review_saved_d)) return(if (same_decisions(cur, rv$review_saved_d)) "" else "unsaved")
    if (!identical(rv$crosswalk_from, "proposed, not yet reviewed")) return("")
    if (same_decisions(cur, review_defaults())) "unreviewed" else "unsaved"
  }

  # Put decisions on screen: a data frame with input, decision and replacement.
  show_decisions <- function(d) {
    r <- review()$rows
    for (i in seq_len(nrow(r))) {
      k <- match(r$input[i], d$input)
      if (is.na(k)) next
      updateSelectInput(session, dec_id(i), selected = d$decision[k])
      updateSelectInput(session, rep_id(i), selected = d$replacement[k])
    }
  }

  # The uncertain rows come first. The mapper's accepted matches, and the decisions carried over, follow in
  # their own folds, closed at first when there is anything to decide (open when there is not).
  hide_first <- reactive({
    r <- review()$rows
    any(r$kind != "accept" & r$earlier_kind != "carried")
  })
  # Whether a fold is open: as the person last set it, or as it starts
  show_group <- function(id) isTRUE(isolate(input[[id]]) %||% !isolate(hide_first()))
  output$review_toolbar <- renderUI({
    if (is.null(rv$map)) return(help_text("Map your sample table first (step b)."))
    r <- review()$rows
    tagList(
      div(class = "review-toolbar",
          tags$span(class = "badge text-bg-warning", sum(r$kind == "review"), "for review"),
          tags$span(class = "badge text-bg-secondary", sum(r$kind == "no-match"), "no match"),
          tags$span(class = "badge text-bg-success", sum(r$kind == "accept"), "accepted by the mapper"),
          if (any(r$earlier_kind == "carried"))
            tags$span(class = "badge text-bg-info", sum(r$earlier_kind == "carried"), "carried over from your earlier review"),
          if (any(r$earlier_kind == "check" | (r$earlier_kind == "new" & r$kind == "review")))
            tags$span(class = "badge text-bg-warning", sum(r$earlier_kind == "check" | (r$earlier_kind == "new" & r$kind == "review")),
                      "new or changed to review"),
          if (nzchar(rv$demo) && identical(rv$map_args$table_name, DEMOS[[rv$demo]]$sample_table))
            actionButton("demo_answers", "Fill in example decisions", icon = icon("flask"), class = "btn-sm"),
          actionButton("save_review", "Save the review", icon = icon("floppy-disk"), class = "btn-primary btn-sm")),
      # once the example decisions are filled in, each with its reason
      if (isTRUE(rv$demo_examples) && nzchar(rv$demo)) {
        ex <- DEMOS[[rv$demo]]$decisions
        div(class = "example-decisions",
            tags$p(tags$b("The example decisions are filled in."), "They are the review from our trial of this dataset,",
                   "based on the authors' files and answers to our questions. Look them over, then save the review."),
            tags$ul(lapply(seq_len(nrow(ex)), function(i) {
              e <- htmltools::htmlEscape
              tags$li(HTML(paste0("<b>", e(ex$input[i]), "</b>: ", e(ex$decision[i]),
                                  if (nzchar(ex$replacement[i])) paste0(" to <code>", e(ex$replacement[i]), "</code>"),
                                  ". ", e(ex$reason[i]))))
            })))
      },
      help_text(paste0("The decisions in use: ", rv$crosswalk_from, ".")),
      tags$details(class = "review-excel more-about",
          tags$summary("Review in Excel instead"),
          div(help_text("If you would rather do the review in Excel, download the review sheet, fill in the decisions",
                        "(sorting or filtering the rows is fine, but keep every row), then add it back here when you",
                        "have finished. Its decisions then show in the rows below, and are saved."),
              div(class = "review-files",
                  downloadButton("review_download", "Download the review sheet", class = "btn-sm"),
                  fileInput("review_upload", NULL, accept = ".xlsx", buttonLabel = "Add the review sheet you filled in",
                            placeholder = "Excel (.xlsx)", width = "440px")))))
  })

  # The mapper's call in each row, coloured as in the counts above the review
  call_badge <- c(review = "text-bg-warning", "no-match" = "text-bg-secondary", accept = "text-bg-success")
  output$review_table <- renderUI({
    s <- review()
    r <- s$rows
    model <- rv$model
    show <- order(r$earlier_kind == "carried", r$earlier_kind != "check",
                  match(r$kind, c("review", "no-match", "accept")), seq_len(nrow(r)))
    # three groups: the rows to decide; the mapper's accepted matches; the decisions carried over
    group <- ifelse(r$earlier_kind == "carried", "carried",
                    ifelse(r$kind == "accept" & r$earlier_kind != "check", "accepted", "decide"))
    row_ui <- function(i) {
      x <- r[i, ]
      has_term <- nzchar(x$proposed)
      dec_choices <- c("No decision" = "", if (has_term) c("Accept" = "Accept"), "Reject" = "Reject", "Change" = "Change",
                       "Leave out" = "Leave out")
      dsel <- isolate(input[[dec_id(i)]]) %||% init_choice(r, i, "decision")
      rsel <- isolate(input[[rep_id(i)]]) %||% init_choice(r, i, "replacement")
      lists <- s$choices[[x$input]] %||% list(best = character(), rest = character())
      other <- setdiff(rsel, c("", lists$best, lists$rest))
      opt <- function(v) lapply(v, function(t) tags$option(value = t, selected = if (identical(t, rsel)) NA, t))
      rep_select <- tags$select(
        id = rep_id(i), class = "form-select form-select-sm", `aria-label` = paste("Replacement FAIRe term for", x$input),
        # choosing a replacement sets the decision to Change
        onchange = sprintf("if (this.value) { var d = document.getElementById('%s'); d.value = 'Change'; $(d).trigger('change'); }", dec_id(i)),
        tags$option(value = "", selected = if (!nzchar(rsel)) NA, "No replacement"),
        if (length(other)) opt(other),
        if (length(lists$best)) tags$optgroup(label = "Best candidates for this column", opt(lists$best)),
        if (length(lists$rest)) tags$optgroup(label = "Every other term", opt(lists$rest)))
      m <- if (!is.null(model)) model[model$column == x$input, , drop = FALSE] else NULL
      changed <- !identical(dsel, init_choice(r, i, "decision")) || !identical(rsel, init_choice(r, i, "replacement"))
      tags$div(
        class = paste("rv-row", paste0("call-", x$kind), if (nzchar(x$earlier_kind)) paste0("earlier-", x$earlier_kind),
                      if (changed) "rv-changed"),
        div(class = "rv-col", tags$b(x$input), tags$div(class = "examples", x$examples)),
        div(class = "rv-proposed", if (has_term) x$proposed else tags$span(class = "muted", "none"),
            if (nzchar(x$score)) tags$small(class = "score", paste0(" ", x$score))),
        div(class = "rv-status", tags$span(class = paste("badge", if (x$kind %in% names(call_badge)) call_badge[[x$kind]] else "text-bg-secondary"), x$call),
            if (nzchar(x$earlier_kind)) tags$span(
              class = paste("earlier", x$earlier_kind), title = x$earlier,
              switch(x$earlier_kind, carried = "carried over", check = "check again",
                     new = if (startsWith(x$earlier, "no decision")) "no decision before" else "new"))),
        div(class = "rv-evidence", x$reasoning,
            if (!is.null(m) && nrow(m)) tags$div(class = "model-says", icon("robot"),
                                                  paste0(" Model suggests ", if (is.na(m$term[1]) || !nzchar(m$term[1])) "no term" else m$term[1],
                                                         if (nzchar(m$reason[1] %||% "")) paste0(": ", m$reason[1]) else ""),
                                                  " ", tags$a(href = "#", class = "use-model",
                                                              onclick = sprintf("Shiny.setInputValue('use_model_row', {i: %d, n: Math.random()}); return false;", i),
                                                              "Use this suggestion"))),
        div(class = "rv-choice",
            tagAppendAttributes(selectInput(dec_id(i), NULL, dec_choices, selected = dsel, selectize = FALSE, width = "100%"),
                                `aria-label` = paste("Reviewer's decision for", x$input), .cssSelector = "select"),
            tags$small(class = "kept-as", "If rejected, kept as ", x$kept_as)),
        div(class = "rv-replace", rep_select))
    }
    # A fold of rows: a button across the grid saying what it holds, then its rows. A row whose decision is
    # changed stays in view when the fold is closed.
    fold <- function(id, which, show_label, hide_label, note) {
      if (!length(which)) return(NULL)
      open <- show_group(id)
      tagList(
        tags$button(type = "button", class = "rv-group-head", id = paste0(id, "_btn"),
                    `aria-expanded` = if (open) "true" else "false", `aria-controls` = paste0(id, "_rows"),
                    onclick = sprintf("faireToggleGroup('%s')", id),
                    icon("chevron-right", class = "rv-chev"),
                    tags$span(class = "rv-show", show_label), tags$span(class = "rv-hide", hide_label),
                    tags$small(class = "rv-note", note)),
        div(class = paste("rv-group", if (!open) "collapsed"), id = paste0(id, "_rows"), lapply(which, row_ui)))
    }
    n_acc <- sum(group == "accepted"); n_car <- sum(group == "carried")
    tagList(
      div(id = "review-grid",
        div(class = "rv-row rv-head", div(term_label("Your column", "input_term"), " and some values (grey text)"),
            div("Proposed FAIRe term and score"), div(term_label("Mapper's call", "mappers_call")),
            div("Evidence: the mapper's reasoning"), div(term_label("Your decision", "decision")), div("Replacement FAIRe term")),
        lapply(show[group[show] == "decide"], row_ui),
        fold("rv_show_accepted", show[group[show] == "accepted"],
             sprintf("Show %s that will be accepted by default", plural(n_acc, "high-confidence match", "high-confidence matches")),
             sprintf("Hide the %s", plural(n_acc, "high-confidence match", "high-confidence matches")),
             "The mapper is confident of these and has accepted them. Open them to see what it did; change any that is wrong."),
        fold("rv_show_carried", show[group[show] == "carried"],
             sprintf("Show %s carried over from your earlier review", plural(n_car, "decision")),
             sprintf("Hide the %s carried over", plural(n_car, "decision")),
             "As you decided them before. Change any that no longer fits.")),
      div(class = "review-foot",
          actionButton("save_review_bottom", "Save the review", icon = icon("floppy-disk"), class = "btn-primary"),
          help_text("Saves the decisions above. You can also save at the top of the review.")))
  })

  # Save decisions into a copy of the review sheet and use it for the workbook.
  # Decisions that still follow a model's suggestion, marked so the review sheet records them
  mark_model <- function(d) {
    d$chosen_by <- ""
    for (i in which(d$input %in% rv$model_used)) {
      got <- model_decision(match(d$input[i], review()$rows$input))
      if (!is.null(got) && identical(got$decision, d$decision[i]) && identical(got$replacement, d$replacement[i]))
        d$chosen_by[i] <- "model"
    }
    d
  }
  save_review <- function(d, from) {
    d <- mark_model(d)
    dir <- new_run_dir(sd, "review")
    stem <- sub("\\.[^.]*$", "", rv$map_args$table_name %||% "table")
    out <- file.path(dir, paste0(stem, "_review_sheet.xlsx"))
    s <- write_review_decisions(rv$map$outputs$review_sheet, d, out, dir)
    res <- record(run_result("review", "FAIRe mapper: review the mapping", dir, list(s), list(review_sheet = out)))
    if (!res$ok || !file.exists(out)) {
      notify_error("The review could not be saved. See the log of this step under Outputs.")
      return(invisible(NULL))
    }
    r <- review()$rows
    k <- r$kind[match(d$input, r$input)]
    rv$crosswalk <- out; rv$crosswalk_from <- from
    rv$review_saved_d <- d[, c("input", "decision", "replacement")]; rv$changed <- Sys.time()
    rv$review_saved <- list(accept = sum(d$decision == "Accept"), reject = sum(d$decision == "Reject"),
                            change = sum(d$decision == "Change"), leave_out = sum(d$decision == "Leave out"),
                            open = sum(d$decision == "" & k == "review", na.rm = TRUE),
                            bad = d$input[d$decision == "Change" & !nzchar(d$replacement)],
                            model = sum(d$chosen_by == "model"), time = format(Sys.time(), "%H:%M:%S"))
    invisible(out)
  }

  observeEvent(input$save_review, {
    req(rv$map)
    save_review(review_state(), "reviewed here")
  })
  observeEvent(input$save_review_bottom, {
    req(rv$map)
    if (!is.null(save_review(review_state(), "reviewed here")))
      notify_info(sprintf("Review saved at %s.", rv$review_saved$time), duration = 5)
  })

  output$review_download <- downloadHandler(
    filename = function() paste0(sub("\\.[^.]*$", "", rv$map_args$table_name %||% "table"), "_review_sheet.xlsx"),
    content = function(file) {
      dir <- new_run_dir(sd, "review_download")
      s <- write_review_decisions(rv$map$outputs$review_sheet, mark_model(review_state()), file.path(dir, "review_sheet.xlsx"), dir)
      file.copy(file.path(dir, "review_sheet.xlsx"), file, overwrite = TRUE)
    })

  # A review sheet filled in with Excel: its decisions go on screen and are saved, row by row by input
  # term, so the rows can be in any order. A column with no row is kept as its own term (Reject), as
  # apply mapping does with a row deleted from the sheet.
  observeEvent(input$review_upload, {
    f <- input$review_upload
    req(f, rv$map)
    up <- tryCatch(read_review_sheet(f$datapath), error = function(e) e)
    if (inherits(up, "error"))
      return(notify_error(paste("That file could not be read:", conditionMessage(up))))
    d <- review_state()
    now <- review()$rows
    got <- up$rows[!duplicated(up$rows$input), , drop = FALSE]
    k <- match(d$input, got$input)
    # an Accept of a term the mapper no longer proposes (a sheet from an earlier mapping) is not taken
    stale <- !is.na(k) & got$decision[pmax(k, 1)] == "Accept" &
      nzchar(got$proposed[pmax(k, 1)]) & got$proposed[pmax(k, 1)] != now$proposed[match(d$input, now$input)]
    use <- !is.na(k) & !stale
    d$decision[use] <- got$decision[k[use]]
    d$replacement[use] <- got$replacement[k[use]]
    show_decisions(d)
    save_review(d, paste("from", f$name))
    gone <- d$input[is.na(k)]
    extra <- setdiff(got$input, d$input)
    notes <- c(
      if (length(gone)) sprintf("%s no row in the sheet, so %s unchanged: %s.",
                                if (length(gone) == 1) "1 column has" else paste(length(gone), "columns have"),
                                if (length(gone) == 1) "its decision is" else "their decisions are",
                                paste(gone, collapse = ", ")),
      if (any(stale)) sprintf("%s accepted a term the mapper no longer proposes, so %s: %s.",
                              if (sum(stale) == 1) "1 row of the sheet" else paste(sum(stale), "rows of the sheet"),
                              if (sum(stale) == 1) "it is left for you to decide" else "they are left for you to decide",
                              paste(d$input[stale], collapse = ", ")),
      if (length(extra)) sprintf("%s not %s of this table and %s left out: %s.",
                                 if (length(extra) == 1) "1 row is" else paste(length(extra), "rows are"),
                                 if (length(extra) == 1) "a column" else "columns",
                                 if (length(extra) == 1) "was" else "were", paste(extra, collapse = ", ")),
      if (any(duplicated(up$rows$input))) "Some input terms are in the sheet twice; their first rows were used.",
      if (length(gone) || length(extra) || any(stale))
        "If it is from an earlier mapping, choose it at b. Map sample information, under Mapping this table again?, instead.")
    msg <- paste(c(sprintf("The decisions in %s are on screen and saved.", f$name), notes), collapse = " ")
    if (length(notes)) notify_warning(msg, duration = 15) else notify_info(msg)
  })

  # The example decisions for the demonstration's sample table, with their reasons (DEMOS in R/demos.R).
  observeEvent(input$demo_answers, {
    rv$demo_examples <- TRUE
    req(nzchar(rv$demo))
    ans <- DEMOS[[rv$demo]]$decisions
    d <- review_state()
    k <- match(d$input, ans$input)
    d$decision[!is.na(k)] <- ans$decision[k[!is.na(k)]]
    d$replacement[!is.na(k)] <- ans$replacement[k[!is.na(k)]]
    show_decisions(d)
    notify_info("Filled in, with the reason for each above the table. Look them over, then save the review.")
  })

  # A model's answer for a column for review: its term is the proposed one (Accept), another one (Change)
  # or none (Reject).
  # The decision a model's suggestion makes for row i: its term is the proposed one (Accept), another one
  # (Change) or none (Reject).
  model_decision <- function(i) {
    r <- review()$rows
    a <- rv$model[rv$model$column == r$input[i], , drop = FALSE]
    if (!nrow(a)) return(NULL)
    term <- if (is.na(a$term[1])) "" else a$term[1]
    proposed <- trimws(sub("\\s*\\(.*\\)\\s*$", "", r$proposed[i]))
    if (!nzchar(term)) return(list(decision = "Reject", replacement = ""))
    if (term == proposed || term == r$proposed[i]) return(list(decision = "Accept", replacement = ""))
    lists <- review()$choices[[r$input[i]]]
    all <- c(lists$best, lists$rest)
    hit <- all[trimws(sub("\\s*\\(.*\\)\\s*$", "", all)) == term]
    list(decision = "Change", replacement = if (length(hit)) hit[1] else term)
  }
  # A model's suggestion becomes a decision only row by row, when the person chooses it after checking it
  observeEvent(input$use_model_row, {
    req(rv$model)
    i <- as.integer(input$use_model_row$i)
    got <- model_decision(i); req(got)
    d <- review_state()
    d$decision[i] <- got$decision; d$replacement[i] <- got$replacement
    show_decisions(d[i, , drop = FALSE])
    rv$model_used <- union(rv$model_used, review()$rows$input[i])
  })

  output$review_saved <- renderUI({
    s <- rv$review_saved
    if (is.null(s)) return(NULL)
    div(class = "res-ok", icon("circle-check"),
        sprintf("Review saved at %s: %d accepted, %d rejected, %d changed%s.", s$time, s$accept, s$reject, s$change,
                if (isTRUE(s$leave_out > 0)) sprintf(", %d left out", s$leave_out) else ""),
        if (isTRUE(s$model > 0)) sprintf(" %d of these follow%s the model's suggestions, which the review sheet records.",
                                        s$model, if (s$model == 1) "s" else ""),
        if (s$open) tags$span(sprintf(" %s for review %s no decision, so %s kept as %s own term%s, unless you tick 'Also write the matches still for review' in step e.",
                                      if (s$open == 1) "1 row" else paste(s$open, "rows"), if (s$open == 1) "has" else "have",
                                      if (s$open == 1) "it is" else "they are", if (s$open == 1) "its" else "their",
                                      if (s$open == 1) "" else "s")),
        if (length(s$bad)) tags$span(class = "text-danger", sprintf(" Change with no replacement term for %s: these are kept as their own terms.", paste(s$bad, collapse = ", "))),
        tags$br(), inline("Next, ", actionLink("goto_primers", "d. Methods and project information"), "."))
  })
  observeEvent(input$goto_primers, nav_select("mapper_steps", "d. Methods and project values"))
  # d. Methods and project information goes in three steps: the primers, the other method details, then the
  # values on the right; steps 1 and 2 start closed, and each step ends by pointing to the next
  observeEvent(input$goto_details, accordion_panel_set("methods_steps", "details"))
  observeEvent(input$goto_write, nav_select("mapper_steps", "e. Write the workbook"))

  run_model_step <- function(preview) {
    req(rv$map)
    res <- with_run(if (preview) "Preparing the requests" else "Asking the model",
                    run_model(sd, rv$map$outputs$requests, input$model_api, trimws(input$model_name),
                              trimws(input$model_url), input$model_key, preview))
    rv$res$model <- res
    if (res$ok && !preview && file.exists(res$outputs$answers)) {
      a <- tryCatch(jsonlite::fromJSON(res$outputs$answers, simplifyDataFrame = TRUE), error = function(e) NULL)
      if (is.data.frame(a) && nrow(a)) {
        if (!"reason" %in% names(a)) a$reason <- ""
        rv$model <- a[, c("column", "term", "reason")]
      }
    }
    updateTextInput(session, "model_key", value = "")
  }
  observeEvent(input$run_model_preview, run_model_step(TRUE))
  observeEvent(input$run_model, run_model_step(FALSE))
  output$model_result <- renderUI({
    res <- rv$res$model
    if (is.null(res)) return(NULL)
    tagList(result_ui(res), if (!is.null(rv$model)) help_text("The suggestions now show beside each row for review. Check",
                                                               "each against its column, then choose", tags$em("Use this suggestion"),
                                                               "on that row to make it your decision."))
  })

  output$own_crosswalk_ui <- renderUI({
    selectInput("own_crosswalk", "Crosswalk from your files", c("Choose a file" = "", file_names("\\.(tsv|csv|txt)$", kinds = "crosswalk")))
  })
  observeEvent(input$use_own_crosswalk, {
    p <- fpath(input$own_crosswalk)
    if (is.null(p)) return(notify_error("Choose the crosswalk from your files.", "own_crosswalk"))
    rv$crosswalk <- p; rv$crosswalk_from <- "your own crosswalk"
    notify_info("The workbook will be written with your crosswalk.")
  })

  # ------------------------------------------------------------ mapper d: methods and project values
  output$pr_texts_ui <- renderUI({
    ch <- file_names("\\.(txt|md|pdf)$", kinds = "text")
    sel <- isolate(input$pr_texts) %||% (if (nzchar(rv$demo)) intersect(DEMOS[[rv$demo]]$methods, ch) else ch[vapply(ch, function(f) identical(kind_of(f), "text"), logical(1))])
    tagList(
      selectInput("pr_texts", term_label("Your methods (text or PDF)", "methods"), ch, selected = sel, multiple = TRUE),
      if (!length(ch)) help_text("Add your methods to Your files (left), as text or a PDF."))
  })
  # Links to the chosen methods, to open beside the project values
  output$pr_texts_open <- renderUI({
    f <- input$pr_texts
    if (!length(f)) return(NULL)
    help_text("Open:", lapply(f, function(n) tags$span(file_link(fpath(n)), " ")))
  })
  output$pr_own_ui <- renderUI(selectInput("pr_own", term_label("My own primer table", "own_primer_table"),
                                           c("Choose a file" = "", file_names("\\.(tsv|tab|txt)$", kinds = "primer table"))))
  observeEvent(input$run_primers, {
    texts <- unname(unlist(lapply(input$pr_texts, fpath)))
    if (input$pr_mode == "text" && !length(texts)) return(notify_error("Choose your methods (text or PDF) at the top of this step.", "pr_texts"))
    if (input$pr_mode == "names" && blank(input$pr_names)) return(notify_error("Type at least one name."))
    res <- with_run("Looking for primers", run_primers(sd, input$pr_mode, texts, input$pr_names, input$pr_gene,
                                                      input$pr_source, fpath(input$pr_own)))
    rv$pr_run <- rv$pr_run + 1
    rv$res$primers <- res
    rv$primers <- if (res$ok) read_tsv(res$outputs$candidates) else NULL
    rv$pr_added <- FALSE
  })
  primer_fields <- c("targetTaxonomicAssay", "targetTaxonomicScope", "target_gene", "target_subfragment",
                     "pcr_primer_name_forward", "pcr_primer_forward", "pcr_primer_reference_forward",
                     "pcr_primer_name_reverse", "pcr_primer_reverse", "pcr_primer_reference_reverse",
                     "ampliconSize", "annealingTemp", "pcr_cycles")
  output$primers_result <- renderUI({
    res <- rv$res$primers
    if (is.null(res)) return(NULL)
    d <- rv$primers
    tagList(
      result_ui(res, show_files = TRUE),
      if (!is.null(d) && nrow(d)) tagList(
        # The instructions fold away under one line, open when wanted
        tags$details(tags$summary("Instructions"), div(class = "how-to",
            tags$b("Tick the primer pairs you used, one for each assay"),
            tags$ol(
              tags$li("Each row is a published primer pair that matches your methods (or the names you typed).",
                      "When both sequences in your methods match a pair in the reference table, it is an exact",
                      "match and comes ticked: usually these are the pairs you used, one for each assay. Untick any",
                      "pair not used for these data (methods sometimes give the sequences of primers from a pilot",
                      "comparison, or of blocking primers)."),
              tags$li("Tick any other pair you used, after checking it against the paper it cites. Pairs found only",
                      "from a primer name, for a gene whose sequences your methods already give, are less likely",
                      "(one name can belong to several published pairs), so they are hidden. Show them if a pair",
                      "you used is missing."),
              tags$li("Each pair's assay name starts as the reference table's name for it. Keep it or change it to",
                      "the name you call the assay. For a pair used in several assays, give their names separated by",
                      "commas."),
              tags$li("Press Add the ticked pairs to the projectMetadata. The pairs' names, sequences, gene, target",
                      "taxon and references go into the table on the right: check them there, and change any that do",
                      "not fit your study. e. DNA results and the workbook uses the assay names you give here.")))),
        primer_list(d),
        help_text("Give each assay a short name you will keep, with letters, digits, hyphens and underscores only,",
                  if (md_assay_type() == "targeted") "and no underscores for a qPCR or ddPCR assay,",
                  "such as MiFish or LerayCOI. It labels the assay in this dataset's sheets, file names and record IDs.",
                  "The primer names, sequences and gene that people search on come from the reference table, whatever",
                  "you call the assay."),
        div(class = "btn-row",
            actionButton("pr_add", "Add the ticked pairs to the projectMetadata", icon = icon("arrow-right")))))
  })
  # How likely each pair is, as the start of its how_likely: "exact match", "as written", "possible",
  # "less likely", or nothing for pairs looked up by name
  likely_of <- function(d) {
    if (!"how_likely" %in% names(d)) return(rep("", nrow(d)))
    trimws(sub(":.*", "", ifelse(is.na(d$how_likely), "", as.character(d$how_likely))))
  }
  # Each run of find primers has its own input IDs, so no tick or name is carried over from an earlier run
  pr_id <- function(what, i) paste0("pr_", what, "_", rv$pr_run, "_", i)
  # One pair: a tick box, its names, gene and how likely it is, its reference and sequences, and the assay
  # name it will be added under
  primer_item <- function(d, i, assay, ticked) {
    v <- function(x) if (x %in% names(d) && !is.na(d[[x]][i])) trimws(as.character(d[[x]][i])) else ""
    nm <- c(v("pcr_primer_name_forward"), v("pcr_primer_name_reverse"))
    title <- if (any(nzchar(nm))) paste(nm[nzchar(nm)], collapse = " / ") else "No primer names given"
    seqs <- c(v("pcr_primer_forward"), v("pcr_primer_reverse"))
    refs <- unique(c(v("pcr_primer_reference_forward"), v("pcr_primer_reference_reverse")))
    lk <- likely_of(d[i, , drop = FALSE])
    why <- sub("^[^:]*:\\s*", "", v("how_likely"))
    found <- trimws(paste0(v("query"), if (nzchar(v("matched_by"))) paste0(" (", v("matched_by"), ")")))
    div(class = "md-item pr-item",
        div(class = "md-head",
            tags$input(type = "checkbox", id = pr_id("use", i), class = "pr-use", checked = if (ticked) NA,
                       `aria-label` = paste("Use", title)),
            tags$label(`for` = pr_id("use", i), tags$b(title)),
            if (nzchar(v("target_gene"))) tags$span(class = "md-section", v("target_gene")),
            if (nzchar(lk)) tags$span(class = if (lk == "exact match") "likely-exact" else "likely-other", lk)),
        div(class = "pr-body",
            if (lk != "exact match" && nzchar(why)) div(class = "pr-why", paste0(toupper(substr(why, 1, 1)), substring(why, 2), ".")),
            if (any(nzchar(refs))) div(class = "pr-ref", paste(refs[nzchar(refs)], collapse = "; ")),
            if (any(nzchar(seqs))) div(class = "pr-seq", paste(seqs[nzchar(seqs)], collapse = " / ")),
            textInput(pr_id("name", i), "Assay name", assay, placeholder = "for example Fish16S"),
            if (nzchar(found) || nzchar(v("notes")))
              tags$details(class = "md-evidence", tags$summary("More about this pair"),
                           if (nzchar(found)) div("Found from: ", found),
                           if (nzchar(v("notes"))) div("Notes: ", v("notes")))))
  }
  # The pairs found, in groups: exact matches (ticked), the others to check, and the less likely ones,
  # hidden unless asked for
  primer_list <- function(d) {
    lk <- likely_of(d)
    exact <- which(lk == "exact match")
    less <- which(lk == "less likely")
    other <- setdiff(seq_len(nrow(d)), c(exact, less))
    assay <- vapply(seq_len(nrow(d)), function(i) default_assay(d[i, , drop = FALSE]), "")
    assay[exact] <- make.unique(assay[exact], sep = "_")
    item <- function(i) primer_item(d, i, assay[i], i %in% exact)
    other_head <- if (all(!nzchar(lk))) {
      sprintf("Found %s for the names or citations you typed. Tick the ones you used, after checking them",
              count_of(length(other), "pair"))
    } else {
      sprintf("Please check. Found %s in your methods that %s not match the reference table exactly",
              count_of(length(other), if (length(exact)) "other pair" else "pair"), if (length(other) == 1) "does" else "do")
    }
    div(class = "pr-list",
        if (length(exact)) tagList(div(class = "md-part md-part-reliable", sprintf(
          "Found %s whose sequences in your methods match the reference table exactly. These are usually the pairs you used",
          count_of(length(exact), "pair"))), lapply(exact, item)),
        if (length(other)) tagList(div(class = "md-part md-part-check", other_head), lapply(other, item)),
        if (length(less)) tagList(
          checkboxInput("pr_show_all", sprintf("Show the %d less likely %s", length(less), if (length(less) == 1) "pair" else "pairs")),
          conditionalPanel("input.pr_show_all", div(class = "md-part md-part-check", sprintf(
            "Less likely: %s found only from a primer name, for a gene whose sequences your methods already give",
            count_of(length(less), "pair"))), lapply(less, item))))
  }
  # An assay name FAIRe can use, as the tools check it: letters, digits, hyphens and underscores, and for a
  # targeted assay no underscore, as FAIRe-fier reads the assay name after the last underscore of
  # detected_notDetected_<assay_name>
  bad_assay_names <- function(a, targeted = md_assay_type() == "targeted") {
    ok <- grepl("^[A-Za-z0-9_-]+$", a) & !(targeted & grepl("_", a, fixed = TRUE))
    a[nzchar(a) & !ok]
  }
  assay_name_rule <- function(targeted = md_assay_type() == "targeted")
    paste0("Use letters, digits, hyphens and underscores only in an assay name (no spaces)",
           if (targeted) ", and no underscores for a qPCR or ddPCR assay, as FAIRe-fier reads the name after the last underscore")
  # The project values the person gave or changed (by hand, from a file of values, or as a correction on the
  # Check page), as term|assay. Adding a primer pair again does not replace them.
  own_key <- function(term, assay) paste(term, ifelse(is.na(assay), "", assay), sep = "|")
  mark_own <- function(term, assay) rv$pv_own <- union(rv$pv_own, own_key(term, assay))
  # Puts a pair's values into the project values for an assay, replacing what that assay had, except a value
  # the person gave themselves. Returns the terms kept as the person gave them.
  add_pair <- function(r, assay) {
    f <- intersect(primer_fields, names(r))
    v <- trimws(ifelse(is.na(unlist(r[f])), "", unlist(r[f])))
    f <- f[nzchar(v)]; v <- v[nzchar(v)]
    pv <- rv$pv
    had <- pv$value[match(own_key(f, assay), own_key(pv$term, pv$assay))]
    keep <- own_key(f, assay) %in% rv$pv_own & !is.na(had) & trimws(had) != v
    pv <- pv[!(pv$term %in% f[!keep] & pv$assay == assay), , drop = FALSE]
    rv$pv <- rbind(pv, data.frame(term = f[!keep], value = v[!keep], assay = rep(assay, sum(!keep))))
    f[keep]
  }
  # The assay name for a pair: the reference table's name for it, as a FAIRe assay_name (letters, digits,
  # hyphens and underscores, with hyphens for underscores in a targeted assay), or its gene when it has none.
  default_assay <- function(r) {
    a <- if ("assay_name" %in% names(r) && !is.na(r$assay_name)) trimws(r$assay_name) else ""
    if (!nzchar(a) && "target_gene" %in% names(r) && !is.na(r$target_gene)) a <- sub("\\s.*", "", r$target_gene)
    a <- gsub("^_+|_+$", "", gsub("[^A-Za-z0-9_-]+", "_", a))
    if (md_assay_type() == "targeted") gsub("_", "-", a, fixed = TRUE) else a
  }
  observeEvent(input$pr_add, {
    d <- rv$primers; req(d)
    # the ticked pairs that are in view: the less likely ones count only while they are shown
    shown <- if (isTRUE(input$pr_show_all)) seq_len(nrow(d)) else which(likely_of(d) != "less likely")
    use <- shown[vapply(shown, function(i) isTRUE(input[[pr_id("use", i)]]), logical(1))]
    if (!length(use)) return(notify_error("Tick the pairs to add first."))
    names <- vapply(use, function(i) trimws(input[[pr_id("name", i)]] %||% ""), "")
    if (!all(nzchar(names))) return(notify_error("Give each ticked pair an assay name.", pr_id("name", use[!nzchar(names)][1])))
    assays <- lapply(names, split_assays)
    bad <- vapply(assays, function(a) length(bad_assay_names(a)) > 0, logical(1))
    if (any(bad)) return(notify_error(sprintf("%s: %s.", assay_name_rule(),
      paste(bad_assay_names(unlist(assays)), collapse = ", ")), pr_id("name", use[bad][1])))
    all <- unlist(assays)
    if (anyDuplicated(all)) return(notify_error(sprintf(
      "Give each pair its own assay name: %s is given to more than one ticked pair.", all[duplicated(all)][1])))
    kept <- character()
    for (j in seq_along(use)) for (a in assays[[j]]) kept <- c(kept, add_pair(d[use[j], , drop = FALSE], a))
    kept <- unique(kept)
    notify_info(sprintf("%s added, for %s.%s Check %s in the table on the right.",
                        if (length(use) == 1) "1 pair" else paste(length(use), "pairs"), paste(all, collapse = " and "),
                        if (length(kept)) sprintf(" Kept your own value%s for %s.", if (length(kept) == 1) "" else "s",
                                                  paste(kept, collapse = ", ")) else "",
                        if (length(use) == 1) "it" else "them"), duration = 8)
    for (i in use) updateCheckboxInput(session, pr_id("use", i), value = FALSE)
    rv$pr_added <- TRUE
  })

  # The project terms of the chosen section of the checklist (PCR and primers first), or all of them
  # grouped by section.
  observe({
    t <- checklist_terms()
    t <- t[grepl("projectMetadata", t$sheet), , drop = FALSE]
    sec <- input$pv_section %||% "PCR"
    order <- c("PCR", "Library preparation sequencing", "Bioinformatics", "Project", "Data management",
               "Targeted assay detection", "Sample collection")
    if (sec != "all") t <- t[t$section == sec, , drop = FALSE]
    groups <- intersect(c(order, setdiff(unique(t$section), order)), unique(t$section))
    ch <- setNames(lapply(groups, function(g) { x <- t$term[t$section == g]; setNames(as.list(x), x) }), groups)
    # a term to correct, from the Check page: offered first and chosen (a term of the samples too, which a
    # value here gives every sample)
    fix <- rv$pv_fix %||% ""
    if (nzchar(fix)) ch <- c(setNames(list(setNames(list(fix), fix)), "To correct, from the Check page"), ch)
    updateSelectizeInput(session, "pv_term", choices = ch, selected = if (nzchar(fix)) fix else character(), server = FALSE)
  })
  # The values in groups, by the checklist's sections, so a long list is easy to move through: each group's
  # name on its first row, with a line above it, and the primers and targets of each assay in a band of
  # their own. ord gives the row of rv$pv shown in each row of the table, for editing and deleting.
  PV_GROUPS <- list("Project and data management" = c("Project", "Data management"),
                    "Sampling" = c("Sample information", "Sample relations", "Sample collection", "Sample storage", "Environment"),
                    "Primers and targets" = character(),
                    "Lab methods" = c("Sample preparation", "Nucleic acid extraction", "PCR", "Targeted assay detection"),
                    "Library preparation and sequencing" = "Library preparation sequencing",
                    "Bioinformatics" = c("Bioinformatics", "OTU/ASV"), "Other terms" = character())
  pv_view <- reactive({
    pv <- rv$pv
    if (!nrow(pv)) return(list(df = data.frame(group = character(), pv, first = integer(), band = integer()), ord = integer()))
    ct <- checklist_terms()
    sec <- ct$section[match(pv$term, ct$term)]
    primer <- grepl("^(pcr_primer_|target)", pv$term) | pv$term == "ampliconSize"
    g <- vapply(seq_len(nrow(pv)), function(i) {
      if (primer[i]) return(3L)
      k <- which(vapply(PV_GROUPS, function(x) sec[i] %in% x, logical(1)))
      if (length(k)) k[1] else length(PV_GROUPS)
    }, integer(1))
    a <- ifelse(is.na(pv$assay), "", pv$assay)
    ord <- order(g, ifelse(g == 3, a, ""), match(pv$term, ct$term), a)
    g <- g[ord]; a <- a[ord]
    first <- as.integer(!duplicated(g))
    # the bands of the primers and targets: a new band at each assay
    band <- integer(length(g)); b <- 0L
    for (i in seq_along(g)) {
      if (g[i] == 3 && i > 1 && g[i - 1] == 3 && a[i] != a[i - 1]) b <- 1L - b
      if (g[i] != 3) b <- 0L
      band[i] <- if (g[i] == 3) 1L + b else 0L
    }
    list(df = data.frame(group = ifelse(first == 1, names(PV_GROUPS)[g], ""), pv[ord, , drop = FALSE],
                         first = first, band = band, stringsAsFactors = FALSE, row.names = NULL), ord = ord)
  })
  output$pv_table <- renderDT({
    v <- pv_view()
    datatable(v$df, rownames = FALSE, class = "compact pv-grouped",
              editable = list(target = "cell", disable = list(columns = c(0, 4, 5))),
              options = list(paging = FALSE, dom = "t", scrollY = "420px", scrollCollapse = TRUE, autoWidth = FALSE,
                             ordering = FALSE,
                             columnDefs = list(list(width = "18%", targets = 0), list(width = "30%", targets = 1),
                                               list(width = "36%", targets = 2), list(width = "16%", targets = 3),
                                               list(visible = FALSE, targets = c(4, 5)))),
              colnames = c("Group", "FAIRe term", "Value", "Assay", "first", "band")) |>
      formatStyle("first", target = "row", borderTop = styleEqual(1, "2px solid #9fc4c8")) |>
      formatStyle("band", target = "row", backgroundColor = styleEqual(c(1, 2), c("#eef7f7", "#e7eefb"))) |>
      formatStyle("group", fontWeight = "700", color = "#186c78")
  })
  observeEvent(input$pv_table_cell_edit, {
    e <- input$pv_table_cell_edit
    pv <- rv$pv
    k <- pv_view()$ord[e$row]   # the table's row, in rv$pv
    pv[k, e$col] <- as.character(e$value)   # columns 1 to 3 of the table are term, value and assay
    rv$pv <- pv
    mark_own(pv$term[k], pv$assay[k])
  })
  observeEvent(input$pv_delete, {
    i <- pv_view()$ord[input$pv_table_rows_selected]
    if (length(i)) {
      gone <- paste(rv$pv$term[i], rv$pv$assay[i])
      rv$md_prov <- rv$md_prov[!paste(rv$md_prov$term, rv$md_prov$assay) %in% gone, , drop = FALSE]
      rv$pv <- rv$pv[-i, , drop = FALSE]
    }
  })
  observeEvent(input$pv_add, {
    if (blank(input$pv_term) || blank(input$pv_value)) return(notify_error("Choose a term and give a value.", "pv_term"))
    if (input$pv_term == "project_id" && !grepl("^[A-Za-z0-9_-]+$", trimws(input$pv_value)))
      return(notify_error("Give project_id with letters, digits, hyphens and underscores only (no spaces).", "pv_value"))
    if (length(bad_assay_names(split_assays(input$pv_assay))))
      return(notify_error(paste0(assay_name_rule(), "."), "pv_assay"))
    rv$pv <- rbind(rv$pv, data.frame(term = input$pv_term, value = input$pv_value, assay = split_assays(input$pv_assay)))
    mark_own(input$pv_term, split_assays(input$pv_assay))
    if (identical(input$pv_term, rv$pv_fix)) rv$pv_fix <- NULL
    updateTextInput(session, "pv_value", value = "")
  })
  # Values for every sample (terms of sampleMetadata given once for the project): which rows take each. FAIRe
  # leaves some out of the controls; the person can choose every row, the samples only, or none (the sample
  # table gives them). The choice goes to the mapper as applies_to.
  pv_ap_id <- function(t) paste0("pv_ap_", gsub("[^A-Za-z0-9_]", "_", t))
  pv_sample_terms <- reactive({
    ct <- checklist_terms()
    t <- unique(rv$pv$term)
    t[ct$sheet[match(t, ct$term)] %in% "sampleMetadata" & !grepl("^(pcr_primer_|target)", t) & t != "ampliconSize"]
  })
  pv_ap_default <- function(t) {
    ct <- checklist_terms(); cond <- tolower(ct$condition[match(t, ct$term)] %||% "")
    if (!is.na(cond) && grepl("unless", cond) && grepl("negative control", cond)) "samples" else "all"
  }
  output$pv_applies <- renderUI({
    t <- pv_sample_terms()
    if (!length(t)) return(NULL)
    ap <- isolate(rv$pv_applies) %||% character()
    div(class = "pv-applies",
        tags$h6("Values for every sample: which rows take each"),
        help_text("A value here is written to every row of sampleMetadata. FAIRe leaves some terms out of the",
                  "negative controls. Choose None if your sample table gives the term."),
        lapply(t, function(x) selectInput(pv_ap_id(x), x, width = "100%",
          c("Every sample, including controls" = "all", "Samples only, not controls" = "samples", "None" = "none"),
          selected = if (is.na(ap[x])) pv_ap_default(x) else ap[x])))
  })
  observe({
    t <- pv_sample_terms()
    ap <- isolate(rv$pv_applies) %||% character()
    for (x in t) { v <- input[[pv_ap_id(x)]]; if (!is.null(v)) ap[x] <- v }
    rv$pv_applies <- ap
  })
  # applies_to for each row of the project values: the choice made for a sample term, else empty
  pv_applies_col <- function(terms) {
    ap <- rv$pv_applies %||% character()
    v <- unname(ap[terms]); v[is.na(v)] <- ""; v
  }
  output$pv_file_ui <- renderUI(selectInput("pv_file", NULL, c("Choose a file" = "", file_names("\\.(tsv|tab|txt|csv|xlsx)$", kinds = "project values"))))
  observeEvent(input$pv_load, {
    p <- fpath(input$pv_file); req(p)
    if (galaxy_ext(p) == "xlsx") {
      if (!"Method details" %in% xlsx_sheets(p))
        return(notify_error("This workbook is not a review sheet from find method details."))
      d <- read_method_review(p)
    } else {
      d <- if (galaxy_ext(p) == "csv") read_csv(p) else read_tsv(p)
      if (is.null(d) || !all(c("term", "value") %in% names(d)))
        return(notify_error("The table needs columns named term and value."))
      if (!"assay" %in% names(d)) d$assay <- ""
    }
    # the values a file adds are the person's own
    new <- setdiff(own_key(trimws(as.character(d$term)), trimws(as.character(d$assay))), own_key(rv$pv$term, rv$pv$assay))
    add_values(d[, c("term", "value", "assay")])
    rv$pv_own <- union(rv$pv_own, intersect(new, own_key(rv$pv$term, rv$pv$assay)))
    if ("applies_to" %in% names(d)) {
      a <- tolower(trimws(as.character(d$applies_to))); ok <- a %in% c("all", "samples", "none")
      ap <- rv$pv_applies %||% character(); ap[as.character(d$term[ok])] <- a[ok]; rv$pv_applies <- ap
      for (x in as.character(d$term[ok])) updateSelectInput(session, pv_ap_id(x), selected = ap[x])
    }
  })
  # Values added to the project values; a term already there for the same assay keeps its value.
  add_values <- function(d) {
    d[] <- lapply(d, function(x) trimws(as.character(x)))
    d <- d[nzchar(d$term) & nzchar(d$value), , drop = FALSE]
    have <- paste(rv$pv$term, rv$pv$assay)
    dup <- paste(d$term, d$assay) %in% have
    rv$pv <- rbind(rv$pv, d[!dup, , drop = FALSE])
    notify_info(paste0(sum(!dup), " values added", if (any(dup)) paste0("; ", sum(dup), " left out, as their terms ",
                            "already have a value (delete it first to replace it)") else "", "."), duration = 6)
  }

  # ------------------------------------------------------------ mapper d: other method details
  observeEvent(input$run_details, {
    texts <- unname(unlist(lapply(input$pr_texts, fpath)))
    if (!length(texts)) return(notify_error("Choose your methods (text or PDF) at the top of this step.", "pr_texts"))
    assays <- unique(rv$pv$assay[nzchar(rv$pv$assay)])
    res <- with_run("Reading the methods", run_method_details(sd, texts, input$pr_texts, paste(assays, collapse = ","),
                                                              md_assay_type()))
    rv$res$details <- res
    rv$details <- if (res$ok) read_tsv(res$outputs$proposals) else NULL
    rv$md_added <- FALSE
  })
  # Method details are read with the terms of the assay type chosen in b. Map sample information (the one the
  # mapping was run with, or the one on b's form before then); it is shown here, not asked again.
  md_assay_type <- reactive({
    t <- if (!is.null(rv$map_args)) at_of(rv$map_args) else input$map_assay_type %||% "metabarcoding"
    if (t %in% c("metabarcoding", "targeted")) t else "metabarcoding"
  })
  output$md_assay_type_ui <- renderUI(help_text(
    tags$b("Assay type: "), if (md_assay_type() == "targeted") "Targeted (qPCR, ddPCR)" else "Metabarcoding",
    inline(", as chosen in ", actionLink("goto_map_type", "b. Map sample information"), ".")))
  observeEvent(input$goto_map_type, nav_select("mapper_steps", "b. Propose a mapping"))
  output$details_result <- renderUI({
    res <- rv$res$details
    if (is.null(res)) return(NULL)
    d <- rv$details
    tbl <- NULL
    if (!is.null(d) && nrow(d)) {
      ck <- checklist_terms()
      tier <- if ("confidence" %in% names(d)) d$confidence else rep("check", nrow(d))
      item <- function(i) {
        desc <- ck$description[match(d$term[i], ck$term)]
        div(class = "md-item",
            div(class = "md-head",
                # the values found reliably come ticked; the others each need their own tick
                tags$input(type = "checkbox", id = paste0("md_keep_", i), class = "md-keep", `data-tier` = tier[i],
                             checked = if (tier[i] == "reliable") NA, `aria-label` = paste("Keep", d$term[i])),
                tags$label(`for` = paste0("md_keep_", i), tags$b(d$term[i])),
                if ("level" %in% names(d) && nzchar(d$level[i]))
                  tags$span(class = paste("md-level", if (d$level[i] %in% c("Mandatory", "Highly recommended")) "md-level-high"),
                            d$level[i]),
                tags$span(class = "md-section", d$section[i]),
                if (!is.na(desc) && nzchar(desc)) bslib::tooltip(
                  tags$span(class = "term-help", tabindex = "0", role = "button", `aria-label` = paste("What is", d$term[i]),
                            icon("circle-question")), desc)),
            div(class = "md-fields",
                tagAppendAttributes(textAreaInput(paste0("md_val_", i), NULL, d$value[i], rows = if (nchar(d$value[i]) > 70) 3 else 1),
                                    `aria-label` = paste("Value for", d$term[i]), .cssSelector = "textarea"),
                tagAppendAttributes(textInput(paste0("md_assay_", i), NULL, d$assay[i], placeholder = "assay (all)"),
                                    `aria-label` = paste("Assay for", d$term[i]), .cssSelector = "input")),
            if ("tested" %in% names(d) && nzchar(d$tested[i])) div(class = "md-tested", d$tested[i]),
            if (nzchar(d$note[i])) div(class = "md-note", d$note[i]),
            tags$details(class = "md-evidence", tags$summary(substr(d$evidence[i], 1, 140),
                                                             if (nchar(d$evidence[i]) > 140) "…"),
                         if (nchar(d$evidence[i]) > 140) d$evidence[i]))
      }
      # An env_ term's ENVO classes are one list, with None of these chosen until the person picks one. The
      # chosen class's ENVO definition and its sentence from the methods show below the list (app.js).
      env_item <- function(term) {
        k <- which(d$term == term)
        desc <- ck$description[match(term, ck$term)]
        def <- vapply(d$value[k], envo_definition, "")
        div(class = "md-item md-env-item",
            div(class = "md-head",
                tags$label(`for` = paste0("md_env_", term), tags$b(term)),
                if ("level" %in% names(d) && nzchar(d$level[k[1]]))
                  tags$span(class = paste("md-level", if (d$level[k[1]] %in% c("Mandatory", "Highly recommended")) "md-level-high"),
                            d$level[k[1]]),
                tags$span(class = "md-section", d$section[k[1]]),
                if (!is.na(desc) && nzchar(desc)) bslib::tooltip(
                  tags$span(class = "term-help", tabindex = "0", role = "button", `aria-label` = paste("What is", term),
                            icon("circle-question")), desc)),
            tags$select(id = paste0("md_env_", term), class = "md-env form-select", `data-term` = term,
                        tags$option(value = "", `data-none` = paste0("Leave ", term, " for now, and give your own ENVO class",
                                                                   " under Add a value by hand or on the Check page, where you can search ENVO."),
                                    "None of these: I will give my own later"),
                        lapply(seq_along(k), function(j) tags$option(value = k[j], title = def[j], `data-def` = def[j],
                                                                     `data-evidence` = substr(d$evidence[k[j]], 1, 300), d$value[k[j]]))),
            div(class = "md-env-about", id = paste0("md_env_about_", term)))
      }
      # each env_ term once, where its first class is
      items <- function(idx) lapply(idx, function(i) {
        if (!d$term[i] %in% names(ENVO_TERMS)) return(item(i))
        if (i == min(which(d$term == d$term[i]))) env_item(d$term[i])
      })
      env <- d$term %in% names(ENVO_TERMS)
      rel <- which(tier == "reliable" & !env)
      chk <- which(tier != "reliable" | env)   # the env_ terms are always the person's choice
      tbl <- tagList(
        help_text("The values found reliably come ticked. Check each against its sentence (open a sentence to read",
                  "all of it) and untick any that do not fit your study. Tick the others you want to keep, after",
                  "checking them. Correct a value in its box if it is nearly right. When a term has several values",
                  "(two storage temperatures, say), keep the one for your eDNA samples. Give the assay only for a",
                  "value that holds for some assays and not others; separate several with commas (Fish16S, MiFish).",
                  if (any(d$term %in% names(ENVO_TERMS)))
                    paste("For env_broad_scale, env_local_scale and env_medium the tool offers a few ENVO classes from",
                          "the setting your methods describe. Several may fit, and the choice is yours: choose the one",
                          "that best describes your samples from its list (its ENVO definition shows below the list),",
                          "or leave None of these and give your own later.")),
        div(class = "md-list",
            if (length(rel)) tagList(div(class = "md-part md-part-reliable", sprintf(
              "Found %s in your methods that the tool usually finds with high accuracy",
              count_of(length(rel), "term"))), items(rel)),
            if (length(chk)) tagList(div(class = "md-part md-part-check", sprintf(
              "Please check. Found %s in your methods that the tool finds less accurately, or where it has identified a problem",
              count_of(sum(!env[chk]) + length(unique(d$term[chk][env[chk]])), "term"))), items(chk))),
        div(class = "btn-row",
            actionButton("md_add", "Add the ticked values to the projectMetadata", icon = icon("arrow-right")),
            if (length(rel)) actionLink("md_all", "Tick all reliable values"), actionLink("md_none", "Untick all")),
        help_text("Or download the review sheet, fill it in with Excel and load it on the right; it also lists the",
                  "method terms not found, to fill in."))
    } else if (res$ok) {
      tbl <- help_text("No method details found in these files.")
    }
    tagList(result_ui(res), tbl)
  })
  observeEvent(input$md_all, session$sendCustomMessage("md_tick", "reliable"))
  observeEvent(input$md_none, session$sendCustomMessage("md_tick", FALSE))
  md_pending <- reactiveVal(NULL)
  md_add_now <- function(vals) {
    vals[] <- lapply(vals, function(x) trimws(as.character(x)))
    # one row for each assay of a value given for several
    vals <- do.call(rbind, lapply(seq_len(nrow(vals)), function(j) {
      a <- split_assays(vals$assay[j])
      v <- vals[rep(j, length(a)), , drop = FALSE]
      v$assay <- a
      v
    }))
    added <- !paste(vals$term, vals$assay) %in% paste(rv$pv$term, rv$pv$assay) & nzchar(vals$value)
    add_values(vals[, c("term", "value", "assay")])
    # where each value added came from, for the workbook's log: what the tool proposed and how reliable its term is
    prov <- vals[added, c("term", "assay", "value", "proposed", "tier"), drop = FALSE]
    keep <- !paste(rv$md_prov$term, rv$md_prov$assay) %in% paste(prov$term, prov$assay)
    rv$md_prov <- rbind(rv$md_prov[keep, , drop = FALSE], prov)
    session$sendCustomMessage("md_tick", FALSE)
    rv$md_added <- TRUE
  }
  observeEvent(input$md_add, {
    d <- rv$details; req(d)
    keep <- as.integer(input$md_kept %||% integer())
    keep <- keep[keep >= 1 & keep <= nrow(d)]
    if (!length(keep)) return(notify_error("Tick the values to keep first."))
    tier <- if ("confidence" %in% names(d)) d$confidence else rep("check", nrow(d))
    assay <- vapply(keep, function(i) trimws(input[[paste0("md_assay_", i)]] %||% ""), character(1))
    each <- unlist(lapply(seq_along(keep), function(j) paste(d$term[keep[j]], split_assays(assay[j]))))
    twice <- unique(sub(" .*", "", each[duplicated(each)]))
    if (length(twice))
      return(notify_error(paste0("More than one value is ticked for ", paste(twice, collapse = ", "),
                                     ". Keep one value per term (or give each its assay).")))
    vals <- data.frame(term = d$term[keep],
                       value = vapply(keep, function(i) input[[paste0("md_val_", i)]] %||% d$value[i], character(1)),
                       assay = vapply(keep, function(i) input[[paste0("md_assay_", i)]] %||% "", character(1)),
                       proposed = d$value[keep], tier = tier[keep], stringsAsFactors = FALSE)
    chk <- which(tier[keep] != "reliable")
    if (!length(chk)) return(md_add_now(vals))
    # Values to check: one look at them all, with their sentences, before they are added
    md_pending(vals)
    showModal(modalDialog(
      title = sprintf("%d of the ticked values %s to check", length(chk), if (length(chk) == 1) "is a value" else "are values"),
      help_text("These terms are less reliable, or a check found a problem with the value. Add them if you have",
                "compared each with its sentence; otherwise go back and check them."),
      tags$ul(class = "md-confirm", lapply(chk, function(j) {
        i <- keep[j]
        tags$li(tags$b(d$term[i]), " = ", vals$value[j],
                if (nzchar(d$note[i] %||% "")) tags$div(class = "md-note", d$note[i]),
                tags$div(class = "md-confirm-sentence", substr(d$evidence[i], 1, 300),
                         if (nchar(d$evidence[i]) > 300) "…"))
      })),
      footer = tagList(modalButton("Go back and check them"),
                       actionButton("md_add_confirm", "I have checked them: add them", class = "btn-primary")),
      size = "l", easyClose = TRUE))
  })
  observeEvent(input$md_add_confirm, {
    removeModal()
    vals <- md_pending(); req(vals)
    md_pending(NULL)
    md_add_now(vals)
  })
  # The mandatory project terms no file covers yet (propose mapping's list), less those given here.
  # project_id is given here (e. DNA results and the workbook takes it from projectMetadata); the tools fill the rest
  pv_missing_map <- reactive(if (!is.null(rv$map)) read_tsv(rv$map$outputs$missing) else NULL)
  pv_left <- reactive({
    m <- pv_missing_map()
    if (is.null(m) || !nrow(m)) return(character())
    setdiff(m$term[m$sheet == "projectMetadata"], c(rv$pv$term, "assay_name", "assay_type", "checkls_ver"))
  })
  # The mandatory project terms still missing, each with a field to give it in, so they are given here
  # rather than searched for under Add a value by hand
  mt_id <- function(term, what = "value") paste0("mt_", what, "_", term)
  # A term's allowed values, and whether others may be given (as "other: ..."), or NULL for free text
  mt_options <- function(t) {
    ct <- checklist_terms(); v <- ct$vocab[match(t, ct$term)]
    if (is.na(v) || !nzchar(trimws(v))) return(NULL)
    o <- trimws(strsplit(v, "|", fixed = TRUE)[[1]])
    list(options = setdiff(o[nzchar(o)], "other:"), other = "other:" %in% o)
  }
  output$pv_missing <- renderUI({
    m <- pv_missing_map()
    if (is.null(m) || !nrow(m)) return(NULL)
    left <- pv_left()
    if (!length(left)) return(div(class = "res-ok", icon("circle-check"),
                                  "Every mandatory project term the mapping found missing has a value here."))
    ct <- checklist_terms()
    many <- length(pv_assays()) > 1
    cell <- function(x) if (length(x) && !is.na(x) && nzchar(trimws(x))) trimws(x) else ""
    row <- function(t) {
      k <- match(t, m$term)
      desc <- cell(m$description[k]); ex <- cell(m$example[k]); cond <- cell(m$condition[k])
      first <- if (nchar(desc) > 180) sub("^(.{40,180}?[.;:])\\s.*$", "\\1", desc) else desc
      old <- isolate(input[[mt_id(t)]]) %||% ""
      opt <- mt_options(t)
      field <- if (is.null(opt)) {
        textInput(mt_id(t), NULL, old, width = "100%", placeholder = if (nzchar(ex)) paste("for example", ex) else "")
      } else {
        selectizeInput(mt_id(t), NULL, c("", opt$options, if (nzchar(old) && !old %in% opt$options) old), old, width = "100%",
                       options = list(create = opt$other, placeholder = if (opt$other) "choose, or type another" else "choose"))
      }
      sec <- ct$section[match(t, ct$term)]
      div(class = "mt-row",
          div(class = "mt-term",
              tags$label(`for` = mt_id(t), tags$b(t)),
              if (nzchar(first)) div(class = "mt-desc", title = desc, first),
              if (nzchar(cond)) div(class = "mt-cond", paste("Mandatory", sub("^If", "if", cond)))),
          div(class = "mt-field", field,
              if (many && !sec %in% c("Project", "Data management"))
                selectizeInput(mt_id(t, "assay"), NULL, pv_assays(), isolate(input[[mt_id(t, "assay")]]), multiple = TRUE,
                               width = "100%", options = list(placeholder = "every assay"))))
    }
    primers <- intersect(left, c("pcr_primer_forward", "pcr_primer_reverse"))
    div(class = "missing-terms",
        div(class = "mt-head", tags$b(sprintf("Give the mandatory terms still missing (%d)", length(left))),
            " The mapping found no value for these in your files. Give each one here, or leave it empty to give later."),
        if (length(primers)) div(class = "mt-cond", "The primer sequences usually come from ",
                                 actionLink("mt_goto_primers", "1. Find the primers"), "."),
        lapply(left, row),
        div(class = "btn-row", actionButton("mt_add", "Add these values to the projectMetadata", icon = icon("plus"))))
  })
  observeEvent(input$mt_goto_primers, {
    accordion_panel_set("methods_steps", "primers")
    session$sendCustomMessage("scroll_to", "methods_steps")
  })
  observeEvent(input$mt_add, {
    left <- pv_left(); req(length(left))
    vals <- vapply(left, function(t) trimws(paste(input[[mt_id(t)]] %||% "", collapse = "")), "")
    give <- left[nzchar(vals)]
    if (!length(give)) return(notify_error("Give a value for at least one of the terms first.", mt_id(left[1])))
    type <- checklist_terms()$type[match(give, checklist_terms()$term)]
    # checked before any is added, so a mistake adds nothing
    for (j in seq_along(give)) {
      t <- give[j]; v <- vals[[t]]
      if (t == "project_id" && !grepl("^[A-Za-z0-9_-]+$", v))
        return(notify_error("Give project_id with letters, digits, hyphens and underscores only (no spaces).", mt_id(t)))
      if (identical(type[j], "numeric") && is.na(suppressWarnings(as.numeric(v))))
        return(notify_error(sprintf("Give %s as a number.", t), mt_id(t)))
    }
    for (t in give) {
      v <- vals[[t]]; opt <- mt_options(t)
      # FAIRe writes a value from outside a term's list as "other: ..."
      if (!is.null(opt) && opt$other && !v %in% opt$options && !startsWith(v, "other:")) v <- paste0("other: ", v)
      a <- input[[mt_id(t, "assay")]]
      rv$pv <- rbind(rv$pv, data.frame(term = t, value = v, assay = if (length(a)) a else ""))
      mark_own(t, if (length(a)) a else "")
    }
    notify_info(sprintf("Added %s: %s.", if (length(give) == 1) "1 value" else paste(length(give), "values"),
                        paste(give, collapse = ", ")))
  })
  output$pv_download <- downloadHandler("project_values.csv", function(file) {
    pv <- rv$pv; pv$applies_to <- pv_applies_col(pv$term); write_csv(pv, file)
  })

  # ------------------------------------------------------------ mapper e: write the workbook
  # Step 1 of e: what goes into the workbook, as boxes that join into it, each led by what it holds (with
  # its FAIRe sheet second), saying where it comes from and its status, in the journey's icons and words
  e_box <- function(title, sheet, holds, from, state, status) {
    div(class = paste("e-src", paste0("st-", state)),
        div(class = "e-src-head", tags$span(class = "e-src-title", title), status_tag(state)),
        div(class = "e-src-sheet", sheet),
        div(class = "e-src-holds", holds),
        div(class = "e-src-from", from),
        div(class = "e-src-status", tags$span(status)))
  }
  # The files chosen in e's blocks of one kind (otu, lib or amp)
  e_files <- function(kind, n) {
    f <- vapply(seq_len(n), function(i) input[[bid(kind, i, "file")]] %||% demo_block(kind, i)$file %||% "", "")
    f[nzchar(f)]
  }
  output$e_flow <- renderUI({
    targeted <- identical(input$map_assay_type, "targeted")
    pv <- rv$pv; pid <- e_project_id(); assays <- pv_assays(); left <- pv_left()
    st <- journey_now()$stages
    jst <- function(id) { x <- st$status[st$id == id]; if (x %in% c("done", "todo")) x else "todo" }
    proj <- e_box(
      "Methods and project information", "projectMetadata", "Values for the whole project: the primers, methods and contacts",
      tagList("From ", actionLink("e_goto_d", "d. Methods and project information")),
      jst("project"),
      if (!nrow(pv)) "No values yet" else paste(c(
        if (nrow(pv) == 1) "1 value" else paste(nrow(pv), "values"),
        if (nzchar(pid)) paste("project ID", pid) else "project_id not given yet",
        if (length(assays)) paste(if (length(assays) == 1) "assay" else "assays", paste(assays, collapse = ", "))
        else "no assay names yet",
        if (length(left)) sprintf("%s still to give, listed in d", count_of(length(left), "mandatory term"))),
        collapse = "; "))
    a <- rv$map_args
    samp <- e_box(
      "Sample information", "sampleMetadata", "One row per sample: where, when and how it was collected",
      tagList("Your sample table, mapped in ", actionLink("e_goto_b", "b"), " and reviewed in ", actionLink("e_goto_c", "c")),
      if (jst("map") == "done" && jst("review") == "done") "done" else "todo",
      if (is.null(a)) "No mapping yet: map your sample table in b" else paste0(a$table_name, "; ",
        if (review_status() == "unsaved") "the review has changes not saved"
        else if (identical(rv$crosswalk_from, "proposed, not yet reviewed")) "mapping not reviewed yet"
        else if (identical(rv$crosswalk_from, "your own crosswalk")) "mapped with your own crosswalk"
        else "mapping reviewed"))
    if (targeted) {
      amps <- e_files("amp", rv$amp_n)
      dna <- list(e_box("DNA results", "qPCR or ddPCR results, written to ampData",
                        "One row per reaction: the sample, the assay and the Cq or copies",
                        "From your files, in step 2 below", if (length(amps)) "done" else "todo",
                        if (length(amps)) paste(amps, collapse = ", ") else "None chosen yet"))
      sheets <- c("projectMetadata", "sampleMetadata", "ampData")
      step <- "3"
    } else {
      otus <- e_files("otu", rv$otu_n); libs <- e_files("lib", rv$lib_n)
      stage <- vapply(seq_len(rv$otu_n), function(i) input[[bid("otu", i, "stage")]] %||% "final", "")
      stage <- unique(stage[nzchar(vapply(seq_len(rv$otu_n), function(i) input[[bid("otu", i, "file")]] %||% "", ""))])
      dna <- list(
        e_box("DNA results", "OTU or ASV tables, written to otuFinal and taxaFinal",
              "The DNA sequences found, their reads in each sample, and their taxonomy",
              "From your files, in step 2 below", if (length(otus)) "done" else "todo",
              if (length(otus)) paste(otus, collapse = ", ") else "None chosen yet"),
        e_box("Sequencing libraries and runs", "experimentRunMetadata",
              "One row per sequencing library: its sequence files and checksums",
              "From your files, in step 3 below", if (length(libs)) "done" else "optional",
              if (length(libs)) paste(libs, collapse = ", ") else "None given"))
      sheets <- c("projectMetadata", "sampleMetadata", "experimentRunMetadata",
                  if (!length(stage) || "final" %in% stage) c("otuFinal", "taxaFinal"),
                  if ("raw" %in% stage) c("otuRaw", "taxaRaw"))
      step <- "4"
    }
    div(class = "e-flow",
        div(class = "e-sources", proj, samp, dna),
        div(class = "e-join", icon("arrow-down"), " built together into"),
        div(class = "e-workbook",
            div(class = "e-wb-name", icon("file-excel"), tags$b(" Your FAIRe workbook: "),
                if (nzchar(pid)) paste0(pid, ".xlsx") else tags$span("<project_id>.xlsx")),
            div(class = "e-wb-sheets", "Sheets: ", lapply(sheets, function(s) tags$span(class = "e-sheet", s))),
            div(class = "e-src-from", sprintf("Built in step %s below, and shown on the right", step))))
  })
  observeEvent(input$e_goto_b, nav_select("mapper_steps", "b. Propose a mapping"))
  observeEvent(input$e_goto_c, nav_select("mapper_steps", "c. Review the mapping"))
  observeEvent(input$e_goto_d, nav_select("mapper_steps", "d. Methods and project values"))

  observeEvent(input$otu_add, rv$otu_n <- rv$otu_n + 1)
  observeEvent(input$otu_remove, rv$otu_n <- max(0, rv$otu_n - 1))
  observeEvent(input$lib_add, rv$lib_n <- rv$lib_n + 1)
  observeEvent(input$lib_remove, rv$lib_n <- max(0, rv$lib_n - 1))
  observeEvent(input$amp_add, rv$amp_n <- rv$amp_n + 1)
  observeEvent(input$amp_remove, rv$amp_n <- max(0, rv$amp_n - 1))

  demo_block <- function(kind, i) {
    if (!nzchar(rv$demo)) return(list())
    blocks <- DEMOS[[rv$demo]][[kind]]
    if (i <= length(blocks)) blocks[[i]] else list()
  }
  bid <- function(kind, i, field) paste0(kind, rv$block_version, "_", i, "_", field)
  bval <- function(kind, i, field, default = "") {
    v <- isolate(input[[bid(kind, i, field)]])
    if (!is.null(v)) return(v)
    demo_block(kind, i)[[field]] %||% default
  }

  # The assay names given in d. Methods and project information, offered wherever e asks for an assay, so the
  # names stay the same and the project values link to the right OTU tables and libraries.
  pv_assays <- reactive({ a <- unique(trimws(rv$pv$assay)); a[!is.na(a) & nzchar(a)] })
  assay_input <- function(id, label, value) {
    if (!nzchar(value) && length(pv_assays()) == 1) value <- pv_assays()
    ch <- unique(c(pv_assays(), if (nzchar(value)) value))
    selectizeInput(id, label, c("", ch), selected = value,
                   options = list(create = TRUE, placeholder = if (length(ch)) "choose or type" else "type a name"))
  }
  # e. DNA results and the workbook takes the assay names from projectMetadata in d. With none there, it passes none,
  # and the OTU tables and libraries name their own assays.
  e_assays <- reactive(paste(pv_assays(), collapse = ", "))
  # The project ID: the project-level project_id in projectMetadata, in d
  e_project_id <- reactive({
    pv <- rv$pv
    v <- trimws(pv$value[pv$term == "project_id" & (is.na(pv$assay) | !nzchar(trimws(pv$assay)))])
    if (length(v)) v[1] else ""
  })
  # Renaming an assay in d renames it in every row of projectMetadata
  observe(updateSelectInput(session, "pv_rename_from", choices = pv_assays()))
  observeEvent(input$pv_rename, {
    from <- input$pv_rename_from %||% ""; to <- trimws(input$pv_rename_to %||% "")
    if (!nzchar(from)) return(notify_error("Choose the assay to rename."))
    if (!nzchar(to)) return(notify_error("Give the new name.", "pv_rename_to"))
    if (length(bad_assay_names(to))) return(notify_error(paste0(assay_name_rule(), "."), "pv_rename_to"))
    if (to %in% setdiff(pv_assays(), from)) return(notify_error(sprintf("There is already an assay named %s.", to), "pv_rename_to"))
    pv <- rv$pv; pv$assay[pv$assay == from] <- to; rv$pv <- pv
    rv$pv_own <- sub(paste0("\\|", from, "$"), paste0("|", to), rv$pv_own)
    if (nrow(rv$md_prov)) { m <- rv$md_prov; m$assay[m$assay == from] <- to; rv$md_prov <- m }
    updateTextInput(session, "pv_rename_to", value = "")
    notify_info(sprintf("Renamed %s to %s.", from, to))
  })
  # The sheets of a file chosen in an OTU table block, for its Excel sheet drop-downs. The first choice
  # (empty) uses the first sheet, as the tools do when no sheet is given.
  sheet_choices <- function(file) {
    p <- fpath(file)
    sh <- if (!is.null(p) && galaxy_ext(p) == "xlsx") xlsx_sheets(p) else character()
    c(stats::setNames("", if (length(sh)) "First sheet" else "Not an Excel workbook"), sh)
  }
  # When a block's OTU table or taxonomy table changes, its sheet list follows: a sheet the new file
  # does not have goes back to the first sheet.
  observe({
    blocks <- c(rep("otu", rv$otu_n), rep("lib", rv$lib_n))
    nums <- c(seq_len(rv$otu_n), seq_len(rv$lib_n))
    for (k in seq_along(blocks)) {
      kind <- blocks[k]; i <- nums[k]
      pairs <- if (kind == "otu") list(c("file", "sheet"), c("taxa", "taxa_sheet")) else list(c("file", "sheet"))
      for (pair in pairs) {
        f <- input[[bid(kind, i, pair[1])]]
        if (is.null(f)) next
        id <- bid(kind, i, pair[2])
        ch <- sheet_choices(f)
        cur <- isolate(input[[id]]) %||% ""
        updateSelectInput(session, id, choices = ch, selected = if (cur %in% ch) cur else "")
      }
    }
  })

  # Step 2 of e says what to do: check the tables already chosen (as a demonstration chooses its own), or
  # add them when none is chosen
  output$otu_head <- renderUI({
    task_header(if (length(e_files("otu", rv$otu_n))) "2. Check your OTU or ASV tables" else "2. Add your OTU or ASV tables",
                "otuFinal and taxaFinal")
  })
  output$otu_intro <- renderUI({
    n <- length(e_files("otu", rv$otu_n))
    if (n) help_text(sprintf(paste(
      "%s already chosen below. Check that %s the right file and assay, and whether it holds the reads you report",
      "(final) or the reads before filtering (raw). Add another table if you have more."),
      if (n == 1) "A table is" else paste(n, "tables are"), if (n == 1) "it is" else "each is"))
    else help_text("Choose each OTU or ASV table: the file, the assay it belongs to, and whether it holds the reads",
                   "you report (final) or the reads before filtering (raw).")
  })
  output$amp_head <- renderUI({
    task_header(term_label(if (length(e_files("amp", rv$amp_n))) "2. Check your qPCR or ddPCR results"
                           else "2. Add your qPCR or ddPCR results", "amp_table"), "ampData")
  })
  output$amp_intro <- renderUI({
    n <- length(e_files("amp", rv$amp_n))
    if (n) help_text(sprintf("%s already chosen below. Check that %s the right file. Add another if you have more.",
                             if (n == 1) "A results table is" else paste(n, "results tables are"), if (n == 1) "it is" else "each is"))
    else help_text("Choose the table of your qPCR or ddPCR results.")
  })

  output$otu_blocks <- renderUI({
    n <- rv$otu_n
    if (!n) return(help_text("No OTU tables. The workbook will hold the sample and project metadata only."))
    ch <- c("Choose a file" = "", file_names("\\.(csv|tsv|tab|txt|xlsx)$", kinds = "OTU or ASV table"))
    # A demonstration can add a sentence to the run ID's note, saying where its run ID came from
    run_note <- if (nzchar(rv$demo)) DEMOS[[rv$demo]]$run_note
    lapply(seq_len(n), function(i) {
      b <- function(field) bid("otu", i, field)
      div(class = "block",
          tags$h6(paste("OTU table", i)),
          selectInput(b("file"), term_label("OTU or ASV table", "otu_table"), ch, selected = bval("otu", i, "file")),
          # one to a row, so an assay name such as mlCOIintF_jgHCO2198 fits its box in this narrow column
          assay_input(b("assay"), term_label("Assay", "assay"),
                      bval("otu", i, "assay", if (length(pv_assays()) == 1) pv_assays() else "")),
          selectInput(b("stage"), term_label("Write as", "stage"), c("final (otuFinal, taxaFinal)" = "final", "raw (otuRaw, taxaRaw)" = "raw"),
                      selected = bval("otu", i, "stage", "final")),
          textInput(b("run"), term_label("Sequencing run ID", "run_id", run_note), bval("otu", i, "run")),
          help_text("FAIRe makes it mandatory, and GBIF's MDT needs it. If your data record does not",
                    "name the run, use the sequencing facility and month, such as AGRF_2024-12."),
          accordion(open = FALSE, accordion_panel(
            "More settings for this table (optional)",
            help_text(GLOSSARY[["more_for_table"]]),
            # plain drop-downs, so 'In the OTU table' can be chosen again after a file
            selectInput(b("taxa"), term_label("Taxonomy table (optional)", "taxonomy_table"),
                        c("In the OTU table" = "", file_names("\\.(csv|tsv|tab|txt|xlsx)$", kinds = "taxonomy table")),
                        selected = bval("otu", i, "taxa"), selectize = FALSE),
            selectInput(b("sequences"), term_label("Sequences of this table (FASTA, optional)", "sequences"),
                        # FASTA files by name, or a .txt file only when a. Prepare your files found it holds sequences
                        c("In the OTU table" = "", file_names("\\.(fa|fasta|fna|fas)$", kinds = "sequences (FASTA)")),
                        selected = bval("otu", i, "sequences"), selectize = FALSE),
            help_text("Choose a taxonomy table if this OTU table does not hold the taxonomy itself. Choose a FASTA",
                      "file if the table names its sequences (ASV_1, ASV_2 and so on) without holding the DNA",
                      "sequences; the names in the FASTA file must match those in the table.",
                      "Both files must first be added in a. Prepare your files."),
            help_text("If the OTU table or the taxonomy table is an Excel workbook with more than one sheet,",
                      "choose the sheet that holds it. The lists show the sheets of the files chosen above, and",
                      "the first sheet is used if you leave them as they are."),
            layout_columns(
              col_widths = c(6, 6),
              selectInput(b("sheet"), "Excel sheet (OTU table)",
                          sheet_choices(bval("otu", i, "file")), selected = bval("otu", i, "sheet"), selectize = FALSE),
              selectInput(b("taxa_sheet"), "Excel sheet (taxonomy table)",
                          sheet_choices(bval("otu", i, "taxa")), selected = bval("otu", i, "taxa_sheet"), selectize = FALSE)),
            selectInput(b("layout"), term_label("Layout", "layout"), c("Work it out" = "detect", "Samples as columns" = "columns",
                                                 "Samples as rows" = "rows", "Long (one row per sample and OTU)" = "long"),
                        selected = bval("otu", i, "layout", "detect")),
            help_text("The last three boxes name columns of the OTU table, and are needed only for some tables. If one",
                      "table holds the reads of several assays, give the column that says which assay each row",
                      "belongs to. If the table has a column giving each ASV's taxon name after your own checking",
                      "and curation (which can differ from the name the classifier assigned), give that column: the",
                      "app keeps every ASV in the raw tables, and builds the final tables from the ASVs that have a",
                      "curated name. If the table has more than one lineage column (from SILVA and PR2, say), give",
                      "the one to use."),
            layout_columns(
              col_widths = c(4, 4, 4),
              textInput(b("assay_column"), "Column that gives each row's assay", bval("otu", i, "assay_column")),
              textInput(b("curated_column"), term_label("Column of curated names", "curated_column"), bval("otu", i, "curated_column")),
              textInput(b("lineage"), term_label("Lineage column to use", "lineage"), bval("otu", i, "lineage"))))))
    })
  })

  output$lib_blocks <- renderUI({
    n <- rv$lib_n
    if (!n) return(help_text("No run reports or library tables."))
    ch <- c("Choose a file" = "", file_names("\\.(csv|tsv|tab|txt|xlsx)$", kinds = "library table"))
    lapply(seq_len(n), function(i) {
      b <- function(field) bid("lib", i, field)
      div(class = "block",
          tags$h6(paste("Run report or library table", i)),
          selectInput(b("file"), term_label("Run report or library table", "library_table"), ch, selected = bval("lib", i, "file")),
          selectInput(b("sheet"), "Excel sheet", sheet_choices(bval("lib", i, "file")),
                      selected = bval("lib", i, "sheet"), selectize = FALSE),
          layout_columns(
            col_widths = c(4, 4, 4),
            textInput(b("assay"), "Assays of these libraries", bval("lib", i, "assay", paste(pv_assays(), collapse = ", "))),
            textInput(b("filter"), "Only libraries whose name contains (optional)", bval("lib", i, "filter")),
            textInput(b("run"), term_label("Sequencing run ID", "run_id"), bval("lib", i, "run"))),
          help_text("If the file lists libraries of other assays too, as a run report for a whole project can, give",
                    "a part of the library names that only this assay's libraries have, for example 16SFish, and",
                    "only those rows are used. Leave it empty to use every row."))
    })
  })

  at_of <- function(a) if (a$assay_type == "any") "metabarcoding" else a$assay_type
  output$amp_blocks <- renderUI({
    n <- rv$amp_n
    if (!n) return(help_text("No qPCR or ddPCR results. Add a table for a targeted assay."))
    ch <- c("Choose a file" = "", file_names("\\.(csv|tsv|tab|txt|xlsx)$"))
    lapply(seq_len(n), function(i) {
      b <- function(field) bid("amp", i, field)
      div(class = "block",
          tags$h6(paste("Results table", i)),
          selectInput(b("file"), term_label("qPCR or ddPCR results", "amp_table"), ch, selected = bval("amp", i, "file")),
          layout_columns(
            col_widths = c(6, 6),
            textInput(b("assay_column"), "Column that gives the assay (optional)", bval("amp", i, "assay_column"),
                      placeholder = "assay_name, Assay or Target"),
            textInput(b("sheet"), "Excel sheet (optional)", bval("amp", i, "sheet"))),
          help_text("Give the column only when it is not called assay_name, Assay or Target, or when the table has",
                    "several such columns. Its values must be the assay names above."))
    })
  })

  do_apply <- function(utc = NULL) {
    a <- rv$map_args
    if (is.null(a)) return(notify_error("Map your sample table first (step b)."))
    pid <- e_project_id()
    if (!nzchar(pid))
      return(notify_error(paste("Give project_id in projectMetadata, in d. Methods and project information (Add a value by",
                                "hand): a short ID for the project, with letters, digits, hyphens and underscores only.")))
    if (!grepl("^[A-Za-z0-9_-]+$", pid))
      return(notify_error(sprintf(paste("The project_id in d. Methods and project information, %s, can only hold letters,",
                                        "digits, hyphens and underscores. Correct it there."), pid)))
    g <- function(kind, i, field) { v <- input[[bid(kind, i, field)]]; if (is.null(v)) "" else trimws(v) }
    otus <- list()
    for (i in seq_len(rv$otu_n)) {
      p <- fpath(g("otu", i, "file")); if (is.null(p)) next
      otus[[length(otus) + 1]] <- list(path = p, name = g("otu", i, "file"), sheet = g("otu", i, "sheet"),
                                       assay = g("otu", i, "assay"), run = g("otu", i, "run"),
                                       stage = g("otu", i, "stage"), layout = g("otu", i, "layout") %||% "detect",
                                       assay_column = g("otu", i, "assay_column"), curated_column = g("otu", i, "curated_column"),
                                       lineage = g("otu", i, "lineage"), taxa = fpath(g("otu", i, "taxa")),
                                       taxa_sheet = g("otu", i, "taxa_sheet"), sequences = fpath(g("otu", i, "sequences")))
    }
    libs <- list()
    for (i in seq_len(rv$lib_n)) {
      p <- fpath(g("lib", i, "file")); if (is.null(p)) next
      libs[[length(libs) + 1]] <- list(path = p, name = g("lib", i, "file"), sheet = g("lib", i, "sheet"),
                                       assay = g("lib", i, "assay"), filter = g("lib", i, "filter"), run = g("lib", i, "run"))
    }
    amps <- list()
    for (i in seq_len(rv$amp_n)) {
      p <- fpath(g("amp", i, "file")); if (is.null(p)) next
      amps[[length(amps) + 1]] <- list(path = p, name = g("amp", i, "file"), sheet = g("amp", i, "sheet"),
                                       assay_column = g("amp", i, "assay_column"))
    }
    if (length(amps) && at_of(a) != "targeted")
      return(notify_error(paste("qPCR and ddPCR results are for targeted assays: choose Targeted as the assay type in",
                                "b. Map sample information and run it again, or remove the results tables.")))
    # The assay names used here should be the ones the project values were given for in d.
    used <- trimws(unlist(strsplit(c(e_assays(), vapply(otus, `[[`, "", "assay"),
                                     vapply(libs, `[[`, "", "assay")), ",")))
    odd <- setdiff(unique(used[nzchar(used)]), pv_assays())
    if (length(pv_assays()) && length(odd))
      return(notify_error(sprintf(paste(
        "The assay name%s %s %s not among the assays in d. Methods and project information (%s). Use the same names,",
        "so the project values go with the right OTU tables and libraries."),
        if (length(odd) == 1) "" else "s", paste(odd, collapse = ", "), if (length(odd) == 1) "is" else "are",
        paste(pv_assays(), collapse = ", "))))
    pv_path <- NULL
    # project_id goes to the tool as --project_id, so it is not given twice
    if (nrow(rv$pv[rv$pv$term != "project_id", , drop = FALSE])) {
      pv_path <- file.path(sd, "project_values.tsv")
      pv <- rv$pv[rv$pv$term != "project_id", , drop = FALSE]
      k <- match(paste(pv$term, pv$assay, trimws(pv$value)), paste(rv$md_prov$term, rv$md_prov$assay, rv$md_prov$value))
      pv$source <- ifelse(is.na(k), "", "find method details")
      pv$proposed <- ifelse(is.na(k), "", rv$md_prov$proposed[k])
      pv$tier <- ifelse(is.na(k), "", rv$md_prov$tier[k])
      pv$applies_to <- pv_applies_col(pv$term)
      write_tsv(pv, pv_path)
    }
    utc <- trimws(utc %||% input$ap_utc_offset %||% "")
    if (nzchar(utc) && !grepl("^(Z|[+-](0[0-9]|1[0-4]):[0-5][0-9])$", utc))
      return(notify_error("Give the UTC offset as +10:00, -04:00 or Z, or leave it empty.", "ap_utc_offset"))
    at <- at_of(a)
    res <- with_run("Writing the FAIRe workbook", run_apply(
      sd, a$table, a$sheet, a$header_row, rv$crosswalk, at, a$sample_types, pid,
      assay_name = e_assays(), utc_offset = utc, date_order = input$ap_date_order,
      include_review = input$ap_include_review, project_values = pv_path, req_lev = input$ap_req_lev,
      drop_unmapped = input$ap_drop_unmapped, otu_tables = otus, library_tables = libs, amp_tables = amps,
      table_name = a$table_name))
    if (!is.null(pv_path)) file.copy(pv_path, res$dir)
    rv$res$apply <- res
    # the button is below the tables, so the result on the right is brought into view
    session$sendCustomMessage("scroll_to", "apply_result")
    if (res$ok && file.exists(res$outputs$workbook)) {
      set_workbook(res$outputs$workbook, "written by the FAIRe mapper")
      rv$written <- Sys.time()
      rv$build_done <- character()
      # The corrections made on the Check page, made again in the new workbook
      if (length(rv$fixes)) {
        ans <- apply_fixes_to(res$outputs$workbook, lapply(rv$fixes, function(m) m[c("sheet", "record", "term", "old", "new")]))
        n <- length(ans$made)
        if (!is.null(ans) && n) notify_info(sprintf("Your %d correction%s from the Check page %s made again in the new workbook.",
                                                    n, if (n == 1) "" else "s", if (n == 1) "was" else "were"), duration = 10)
      }
      # The taxa removed on the Check page, removed again from the new workbook's final tables
      if (!is.null(rv$taxa_removed) || nzchar(rv$taxa_names)) {
        rt <- remove_taxa_from(res$outputs$workbook, rv$taxa_removed, rv$taxa_names)
        if (!is.null(rt) && rt$ok) notify_info("The taxa you removed on the Check page were removed again from the new workbook.",
                                               duration = 10)
      }
      # Checked straight away, so what is wrong is listed (with what the mapper found) where it is corrected
      do_check(res$outputs$workbook)
      nav_select("main", "2. Check")
    }
  }
  observeEvent(input$run_apply, apply_clicked())
  apply_clicked <- function() {
    st <- review_status()
    if (st == "unsaved") {
      showModal(modalDialog(
        title = "Your review has changes that are not saved",
        tags$p("The workbook is written from the saved review. Save your changes first, or write it without them."),
        footer = tagList(modalButton("Cancel"), actionButton("apply_without", "Write without these changes"),
                         actionButton("apply_save_first", "Save the review, then write", class = "btn-primary"))))
    } else if (st == "unreviewed") {
      n <- sum(review()$rows$kind == "review")
      showModal(modalDialog(
        title = "The mapping has not been reviewed",
        tags$p(sprintf(paste("Only the mapper's accepted matches will be written. The %d %s for review will be kept as",
                             "your own terms, so their values will not be under FAIRe terms."), n, if (n == 1) "row" else "rows")),
        footer = tagList(modalButton("Cancel"), actionButton("apply_without", "Write it anyway"),
                         actionButton("apply_goto_review", "Go to the review", class = "btn-primary"))))
    } else do_apply()
  }
  observeEvent(input$apply_save_first, { removeModal(); save_review(review_state(), "reviewed here"); do_apply() })
  observeEvent(input$apply_without, { removeModal(); do_apply() })
  observeEvent(input$apply_goto_review, { removeModal(); nav_select("mapper_steps", "c. Review the mapping") })
  apply_log <- reactive({
    res <- rv$res$apply
    if (is.null(res) || is.null(res$outputs$log)) return(NULL)
    paste(readLines(res$outputs$log, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  })
  output$apply_result <- renderUI({
    res <- rv$res$apply
    if (is.null(res)) return(help_text("The workbook appears here, with the mapper's notes on what it wrote."))
    tagList(
      if (res$ok && file.exists(res$outputs$workbook %||% ""))
        workbook_card(res$outputs$workbook, tagList(
          "The end product of the FAIRe mapper, and now the workbook in use. It was checked with FAIRe-fier as soon",
          "as it was written: ", actionLink("goto_check", "see the result on the Check page"),
          ", where anything to correct has a box for its correction.")),
      {
        nw <- length(grep("^WARNING:", strsplit(res$log %||% "", "\n")[[1]]))
        if (res$ok && nw) div(class = "res-warn", icon("triangle-exclamation"),
                              sprintf("Writing the workbook raised %d %s. %s listed on the Check page with FAIRe-fier's findings,",
                                      nw, if (nw == 1) "warning" else "warnings", if (nw == 1) "It is" else "They are"),
                              "each with a box to correct it where that can be done.")
      },
      result_ui(res, show_warnings = FALSE),
      if (res$ok) tagList(
        tags$details(tags$summary("What the mapper wrote, and what is still empty"), tags$pre(class = "log", apply_log()))))
  })
  observeEvent(input$goto_check, nav_select("main", "2. Check"))
  wb_preview_server("apply_preview", reactive(if (!is.null(rv$res$apply) && rv$res$apply$ok) rv$res$apply$outputs$workbook))

  # ------------------------------------------------------------ check
  observeEvent(input$run_fairefier, {
    wb <- picked_workbook("ck_wb")
    if (is.null(wb)) return(notify_error("Choose a workbook.", "ck_wb"))
    do_check(wb)
  })
  do_check <- function(wb) {
    res <- with_run("Checking the workbook", run_fairefier(sd, wb, input$ck_version %||% "auto"))
    rv$res$fairefier <- res
    # Which workbook was checked, when, and with what result: the journey's check stage reads it
    s <- if (file.exists(res$outputs$summary %||% "")) tryCatch(jsonlite::fromJSON(res$outputs$summary), error = function(e) NULL)
    # The workbook the mapper wrote here says, in its README, to run FAIRe-fier: now it has been run, the
    # README says what it found (faire_workbook_cells.py, as the web page and the AI assistant do)
    if (!is.null(s) && identical(rv$workbook_from, "written by the FAIRe mapper") && !is.null(rv$workbook) &&
        identical(normalizePath(wb, winslash = "/", mustWork = FALSE), normalizePath(rv$workbook, winslash = "/", mustWork = FALSE)))
      run_python(tool_path("faire_mapper", "faire_workbook_cells.py"),
                 c("readme-checked", wb, res$outputs$summary, "--by", "the FAIRe tools app",
                   "--fix", "on the Check page of the app, where each has a box for its correction, or where its value is set, then check it again"),
                 dirname(wb), timeout = 120)
    dup <- regmatches(res$log %||% "", regexec("Duplicate samp_name in sampleMetadata worksheet: '([^']+)'", res$log %||% ""))[[1]]
    rv$checked <- if (length(dup)) list(path = wb, time = Sys.time(), valid = FALSE, errors = NA, repeated_name = dup[2])
      else if (is.null(s)) NULL else list(
      path = wb, time = Sys.time(), valid = isTRUE(s$valid),
      errors = sum(vapply(intersect(c("projectMetadata", "sampleMetadata", "experimentRunMetadata"), names(s)),
                          function(sh) as.numeric(s[[sh]]$errors %||% 0), numeric(1))))
    # the sense check of the same workbook, drawn with each check, as on the web page
    rv$res$sense_check <- with_run("Drawing the data", run_sense_check(sd, wb))
    invisible(res)
  }
  # Repositories refuse a dataset without every mandatory term: said on the Convert page, more strongly
  # when the last FAIRe-fier check in this session did not pass
  output$cv_mandatory_warning <- renderUI({
    res <- rv$res$fairefier
    s <- if (!is.null(res) && file.exists(res$outputs$summary %||% "")) jsonlite::fromJSON(res$outputs$summary) else NULL
    failed <- !is.null(s) && !isTRUE(s$valid)
    div(class = if (failed) "res-fail" else "res-warn", icon("triangle-exclamation"),
        tags$b("Before you convert: "),
        "GBIF, OBIS, NCBI and ENA accept a dataset only when every mandatory FAIRe term has a value, or a FAIRe",
        "missing-value term where it is truly unknown (such as 'missing: not collected' or 'not applicable').",
        if (failed) tags$b("The last FAIRe-fier check did not pass: fix its errors and the mandatory terms with no value,",
                           "then check again, or the files written here are likely to be refused.")
        else "Check the workbook with FAIRe-fier first (6. Check), and fix its errors and any mandatory term with no value.")
  })
  observeEvent(input$run_sense_check, {
    wb <- picked_workbook("ck_wb")
    if (is.null(wb)) return(notify_error("Choose a workbook.", "ck_wb"))
    rv$res$sense_check <- with_run("Drawing the data", run_sense_check(sd, wb))
  })
  output$sense_check_result <- renderUI({
    res <- rv$res$sense_check
    if (is.null(res)) return(NULL)
    page <- res$outputs$page %||% ""
    fl <- if (file.exists(res$outputs$flags %||% "")) utils::read.delim(res$outputs$flags, colClasses = "character") else NULL
    n <- function(lv) if (is.null(fl)) 0 else sum(fl$level == lv)
    tagList(
      result_ui(res),
      if (!is.null(fl)) help_text(sprintf("%s, %s to check, %s.", count_of(n("problem"), "problem"),
                                          count_of(n("check"), "thing"), count_of(n("note"), "note"))),
      remove_taxa_ui(read_tsv(res$outputs$candidates)),
      if (file.exists(page))
        tags$iframe(class = "sense-frame", title = "Sense check of the workbook", sandbox = "allow-scripts",
                    srcdoc = paste(readLines(page, warn = FALSE, encoding = "UTF-8"), collapse = "\n")))
  })
  # Taxa to remove from the final tables (likely contaminants): the sense check lists people, pets and farm
  # animals, and taxa with reads in negative controls. Nothing is ticked: the person decides each one.
  RT_GROUPS <- list(
    list(why = "people, pets or farm animals", id = "rt_listed", title = "People, pets and farm animals",
         note = "Often from people, food or the lab. Some can be real detections (dingoes, feral pigs, cattle in a farmed catchment)."),
    list(why = "in negative controls only", id = "rt_controls", title = "Only in negative controls",
         note = "Reads in a negative control and in no sample: most likely contamination."),
    list(why = "in negative controls and in samples", id = "rt_both", title = "In negative controls and in samples",
         note = paste("Shown for a look. Removing these, or subtracting the control's reads, is a choice about the analysis,",
                      "best made with the study's own rules.")))
  RT_SHOW <- 60   # the most of each group listed
  taxa_count <- function(n) paste(n, if (n == 1) "taxon" else "taxa")
  remove_taxa_ui <- function(cand) {
    has <- !is.null(cand) && nrow(cand) > 0
    label <- function(i) sprintf("%s (%s, %s): %s reads in samples, %s in negative controls", cand$taxon[i],
                                 cand$seq_id[i], cand$otu_sheet[i], format(as.numeric(cand$reads_in_samples[i]), big.mark = ","),
                                 format(as.numeric(cand$reads_in_negative_controls[i]), big.mark = ","))
    groups <- if (has) lapply(RT_GROUPS, function(g) {
      k <- which(cand$why == g$why)
      if (!length(k)) return(NULL)
      shown <- head(k, RT_SHOW)
      tagList(tags$h6(sprintf("%s (%d)", g$title, length(k))), help_text(g$note),
              checkboxGroupInput(g$id, NULL, choiceNames = lapply(shown, label),
                                 choiceValues = paste(cand$otu_sheet[shown], cand$seq_id[shown], sep = "|"), selected = character()),
              if (length(k) > RT_SHOW) help_text(sprintf("The first %d of %d, by reads. The sense check's candidates.tsv lists them all.",
                                                         RT_SHOW, length(k))))
    })
    div(class = "remove-taxa mt-2",
        tags$h5("Taxa to remove from the final tables"),
        help_text(if (has) "Tick each taxon to remove, if any." else
          "The sense check found no taxa from people, pets or farm animals, and no reads in negative controls.",
          "Removed taxa go from the final tables (otuFinal and taxaFinal) and stay in the raw tables. The workbook",
          "lists them in a sheet, Taxa removed, and screen_contam_method says what was done."),
        groups,
        textInput("rt_names", "Other taxa to remove, by name (optional)", placeholder = "Homo, Bos, Canis",
                  value = isolate(rv$taxa_names)),
        help_text("Any rank or the name itself, separated by commas. Every ASV with that genus, family or name goes."),
        actionButton("rt_remove", "Remove these taxa and check again", class = "btn-primary", icon = icon("filter-circle-xmark")),
        if (!is.null(rv$taxa_removed)) help_text(sprintf("Removed so far: %s. They are removed again whenever the workbook is written again.",
                                                         taxa_count(nrow(rv$taxa_removed)))))
  }
  # Removes the taxa from a workbook (in place); the run's result, or NULL
  remove_taxa_from <- function(wb, picks, names) {
    tsv <- NULL
    if (!is.null(picks) && nrow(picks)) {
      tsv <- tempfile("remove_", tmpdir = dirname(wb), fileext = ".tsv")
      on.exit(unlink(tsv), add = TRUE)
      write_tsv(picks, tsv)
    }
    res <- with_run("Removing the taxa", run_remove_taxa(sd, wb, tsv, names %||% ""))
    rv$res$remove_taxa <- res
    res
  }
  observeEvent(input$rt_remove, {
    wb <- rv$checked$path %||% picked_workbook("ck_wb") %||% ""
    if (!file.exists(wb)) return(notify_error("Check the workbook first."))
    cand <- read_tsv(rv$res$sense_check$outputs$candidates)
    keys <- unlist(lapply(RT_GROUPS, function(g) input[[g$id]]))
    names_typed <- trimws(input$rt_names %||% "")
    if (!length(keys) && !nzchar(names_typed)) return(notify_warning("Tick a taxon, or type a name, first."))
    picks <- NULL
    if (length(keys) && !is.null(cand)) {
      k <- paste(cand$otu_sheet, cand$seq_id, sep = "|") %in% keys
      picks <- cand[k, c("otu_sheet", "seq_id", "taxon", "why"), drop = FALSE]
    }
    res <- remove_taxa_from(wb, picks, names_typed)
    if (!isTRUE(res$ok)) return()
    # kept, to be removed again when the workbook is written again
    done <- read_tsv(res$outputs$removed)
    if (!is.null(done) && nrow(done)) {
      done <- done[, c("otu_sheet", "seq_id", "taxon", "why")]
      rv$taxa_removed <- unique(rbind(rv$taxa_removed, done))
    }
    if (nzchar(names_typed)) {
      nm <- trimws(unlist(strsplit(c(rv$taxa_names, names_typed), ",")))
      rv$taxa_names <- paste(unique(nm[nzchar(nm)]), collapse = ", ")
    }
    do_check(wb)
    notify_info(sprintf("Removed %s from the final tables, and checked the workbook again.",
                        taxa_count(if (is.null(done)) 0 else nrow(done))), duration = 10)
  })
  output$fairefier_result <- renderUI({
    res <- rv$res$fairefier
    if (is.null(res)) return(help_text("FAIRe-fier's findings appear here."))
    s <- if (file.exists(res$outputs$summary %||% "")) jsonlite::fromJSON(res$outputs$summary) else NULL
    sheets <- if (!is.null(s)) intersect(c("projectMetadata", "sampleMetadata", "experimentRunMetadata"), names(s)) else character()
    checked_wb <- rv$checked$path %||% ""
    tagList(
      if (!is.null(s) && isTRUE(s$valid) && file.exists(checked_wb))
        workbook_card(checked_wb, "It passes FAIRe-fier: this is the file to keep, share and convert.", passes = TRUE),
      if (!is.null(s)) tagList(
        div(class = if (isTRUE(s$valid)) "res-ok big" else "res-fail big",
            icon(if (isTRUE(s$valid)) "circle-check" else "circle-xmark"),
            if (isTRUE(s$valid)) "The workbook passes." else tagList(tags$b("Error: "), "the workbook does not pass yet.")),
        if (isTRUE(s$valid)) help_text("A pass means the format and the required fields are right, not that the values",
                                       "are: those rest on your review of the mapping and the method details.")
        else help_text("GBIF, OBIS, NCBI and ENA will not accept the dataset until it passes: every mandatory term needs",
                       "a value, or a FAIRe missing-value term (such as 'missing: not collected') where it is truly unknown."),
        div(class = "stats", lapply(sheets, function(sh) {
          x <- s[[sh]]
          stat_tile(if (isTRUE(x$valid)) "passes" else sprintf("%d errors", x$errors),
                    sprintf("%s, %d warnings%s", sh, x$warnings,
                            if (isTRUE(x$notes > 0)) sprintf(", %d notes", x$notes) else ""),
                    if (isTRUE(x$valid)) "accepted" else "failed")
        })),
        if (!is.null(s$checklist_note)) help_text(s$checklist_note)),
      if (file.exists(res$outputs$issues %||% "")) tagList(
        tags$h6("Errors, warnings and notes"),
        help_text("Errors must be fixed. Warnings are worth a look. Notes mark columns kept under your own headings,",
                  "which don't map to FAIRe or MIxS: check you want to include each, as some repositories will not",
                  "accept extra terms. To drop one, choose Leave out for it when you review the matches, then",
                  "write the workbook again. fairefier_highlighted.xlsx, below, is your workbook with each problem cell",
                  "filled yellow (warning), red (error) or blue (an extra column, kept under your own heading)",
                  "and a note on the cell giving the message."),
        div(style = "overflow-x: auto", DTOutput("fairefier_issues")), uiOutput("ck_lists"),
        if ("fix" %in% names(tryCatch(issues_to_fix(), error = function(e) NULL))) tagList(
          div(class = "mt-2", actionButton("ck_apply_fixes", "Apply my corrections and check again",
                                           class = "btn-primary", icon = icon("pen"))),
          help_text("Type a correction in the box beside a problem, or use the value FAIRe-fier suggests, then apply.",
                    "Each correction goes into the workbook and back to where the value comes from, so the workbook",
                    "keeps it when it is written again: a value for the project, or for every sample or library, joins",
                    "the project values (d.); a UTC offset goes to e. and the workbook is written again. A value for one",
                    "sample is made again each time the workbook is written: to keep it for good, correct your sample table too."))),
      result_ui(res))
  })
  # The column of the sample table a FAIRe term was written from, by the review as it stands: an accepted
  # match (or one the mapper accepted, with no decision), or a change to that term. "" if none.
  source_column <- function(term) {
    if (is.null(rv$map)) return("")
    r <- tryCatch(review()$rows, error = function(e) NULL)
    if (is.null(r)) return("")
    d <- review_state()
    proposed <- lapply(r$proposed, function(x) trimws(strsplit(sub("\\s*\\(.*\\)\\s*$", "", x), "\\s*\\+\\s*")[[1]]))
    hit <- vapply(seq_len(nrow(r)), function(i) {
      dec <- d$decision[i] %||% ""
      if (identical(dec, "Change")) return(identical(d$replacement[i], term))
      if (identical(dec, "Accept") || (!nzchar(dec) && r$kind[i] == "accept")) return(term %in% proposed[[i]])
      FALSE
    }, logical(1))
    if (any(hit)) r$input[which(hit)[1]] else ""
  }
  # The FAIRe mapper's warnings from writing the workbook now checked, as rows of the Check page's table: a
  # mandatory term it found no value for gets a box (projectMetadata, or every sample or library when the
  # term applies to all of them), the dates' missing UTC offset a box for the offset, and the rest are listed.
  # FAIRe-fier reads projectMetadata and sampleMetadata only, so experimentRunMetadata is checked here alone.
  FINDING_COLS <- c("worksheet", "level", "record", "term", "input", "message", "suggested", "source", "kind")
  build_findings <- function() {
    none <- as.data.frame(setNames(replicate(length(FINDING_COLS), character(), simplify = FALSE), FINDING_COLS))
    res <- rv$res$apply
    same <- function(a, b) identical(normalizePath(a %||% "", winslash = "/", mustWork = FALSE),
                                     normalizePath(b %||% "", winslash = "/", mustWork = FALSE))
    if (is.null(res) || !isTRUE(res$ok) || !identical(rv$workbook_from, "written by the FAIRe mapper") ||
        !same(rv$checked$path, res$outputs$workbook)) return(none)
    w <- unique(sub("^WARNING:\\s*", "", grep("^WARNING:", strsplit(res$log %||% "", "\n")[[1]], value = TRUE)))
    rows <- list()
    add <- function(worksheet, level, record, term, message, kind, input = "")
      rows[[length(rows) + 1]] <<- data.frame(worksheet = worksheet, level = level, record = record, term = term,
                                              input = input, message = message, suggested = "",
                                              source = "Writing the workbook", kind = kind)
    for (x in w) {
      m <- regmatches(x, regexec(paste0("^mandatory term with no value: (\\S+) \\((projectMetadata|sampleMetadata|",
                                        "experimentRunMetadata)(; [^)]*)?\\)(: (.*))?$"), x))[[1]]
      if (length(m)) {
        term <- m[2]; sheet <- m[3]; cond <- sub("^; ", "", m[4]); extra <- m[6]
        msg <- paste0("Mandatory, and no value was found when the workbook was written",
                      if (nzchar(cond)) paste0(" (", cond, ")") else "", if (nzchar(extra)) paste0(": ", extra) else "", ".")
        if (sheet == "projectMetadata") {
          given <- if (grepl("^no value for ", extra)) trimws(strsplit(sub("^no value for ", "", extra), ",")[[1]]) else "ALL"
          for (a in given) add(sheet, "error", a, term, msg, "value")
        } else {
          # a box only when one value can go to every sample (or library): not for a term needed in some rows
          add(sheet, "error", "ALL", term, msg, if (!nzchar(cond) && !nzchar(extra)) "value" else "info")
        }
      } else if (grepl("^eventDate: the times (have no UTC offset|are in UTC)", x)) {
        add("sampleMetadata", "warning", "ALL", "eventDate", paste0(toupper(substr(x, 1, 1)), substring(x, 2)), "utc",
            input = trimws(input$ap_utc_offset %||% ""))
      } else {
        add("", "warning", "", "", paste0(toupper(substr(x, 1, 1)), substring(x, 2)), "info")
      }
    }
    b <- if (length(rows)) do.call(rbind, rows) else none
    # corrected here since the workbook was written: no longer listed
    b[!paste(b$worksheet, b$record, b$term, sep = "|") %in% rv$build_done | b$kind == "info", , drop = FALSE]
  }
  # FAIRe-fier's findings and the mapper's from writing the workbook, each with a box for its correction
  # where it can be corrected here, and where it is set (the correct column)
  issues_to_fix <- reactive({
    d <- read_tsv(rv$res$fairefier$outputs$issues); req(d)
    for (col in c("input", "suggested")) if (!col %in% names(d)) d[[col]] <- ""
    d <- d[, intersect(c("worksheet", "level", "record", "term", "input", "message", "suggested"), names(d))]
    d[] <- lapply(d, function(x) ifelse(is.na(x), "", as.character(x)))
    d$source <- "FAIRe-fier"; d$kind <- ifelse(d$level == "note", "info", "value")
    plain <- !nzchar(trimws(d$input)) & grepl("valid string", d$message)
    d$message[plain] <- "No value given, and this term is mandatory."
    b <- build_findings()
    # what FAIRe-fier also found (an empty mandatory term of projectMetadata, say) is listed once, as it found it
    b <- b[!paste(b$worksheet, b$term) %in% paste(d$worksheet, d$term) | !nzchar(b$term) | b$kind == "utc", , drop = FALSE]
    d <- rbind(b[b$level == "error", FINDING_COLS, drop = FALSE], d[, FINDING_COLS],
               b[b$level != "error", FINDING_COLS, drop = FALSE])
    d <- group_missing(d, rv$checked$path)
    # Where to correct it: the review row of the column a term came from, in c.; and, for a project term
    # written from a column (a value for each sample, joined), that the match is the mistake
    from <- vapply(seq_len(nrow(d)), function(i) if (identical(d$level[i], "note")) "" else source_column(d$term[i]), character(1))
    e <- htmltools::htmlEscape
    js <- function(input, value) sprintf("Shiny.setInputValue('%s', %s, {priority: 'event'}); return false;", input,
                                         e(jsonlite::toJSON(value, auto_unbox = TRUE), attribute = TRUE))
    d$correct <- vapply(seq_len(nrow(d)), function(i) {
      if (!nzchar(from[i])) {
        # Not from a column of the table: a project value (from the methods, or given in d.), or a term no
        # column gives. Corrected in d., where a value given for a term of the samples goes to every sample.
        if (!identical(d$level[i], "error") || is.null(rv$map)) return("")
        term <- d$term[i]
        assay <- if (identical(d$worksheet[i], "projectMetadata") && !d$record[i] %in% c("project_level", "ALL", "")) d$record[i] else ""
        given <- which(rv$pv$term == term & (!nzchar(assay) | is.na(rv$pv$assay) | rv$pv$assay %in% c("", assay)))
        go <- function(text) sprintf("<a href='#' onclick=\"%s\">%s</a>", js("goto_pv_term", list(term = term, assay = assay)), text)
        if (length(given))
          return(paste0(go("Correct it in d."), " Double-click its Value cell to type the new value, then build again."))
        if (identical(d$worksheet[i], "sampleMetadata"))
          return(paste0("No sample has a value. ", go("Give one for every sample in d."),
                        ", or, if a column of your table holds it, ",
                        sprintf("<a href='#' onclick=\"%s\">match that column to it in c.</a>", js("journey_go", "review")),
                        " Then build again."))
        return(paste0("No value given. ", go("Give it in d."), ", then build again."))
      }
      link <- sprintf("<a href='#' onclick=\"Shiny.setInputValue('goto_review_column', %s, {priority: 'event'}); return false;\">%s</a>",
                      e(jsonlite::toJSON(from[i], auto_unbox = TRUE), attribute = TRUE), paste0("Change ", e(from[i]), " in c."))
      if (identical(d$worksheet[i], "projectMetadata"))
        paste0("From your column <b>", e(from[i]), "</b>, which has a value for each sample, but ", e(d$term[i]),
               " is one value for the whole project: reject the match (its values stay as your own column), ",
               "build again, and give the project value in d. ", link)
      else paste0("From your column <b>", e(from[i]), "</b>. If the match is wrong: ", link)
    }, character(1))
    # The box for a correction, typed here: for one sample (or the project), the value to write; for every
    # sample, the value for the empty cells, or the value to replace the one shown in every sample. None for
    # a note, or for a project term written from a column of the table (there the match is the mistake).
    now <- trimws(if ("input" %in% names(d)) ifelse(is.na(d$input), "", as.character(d$input)) else rep("", nrow(d)))
    sug <- trimws(if ("suggested" %in% names(d)) ifelse(is.na(d$suggested), "", as.character(d$suggested)) else rep("", nrow(d)))
    made <- isolate(rv$fixes)
    # the values find method details found, for the env_ terms' boxes
    md <- isolate(rv$details) %||% data.frame(term = character(), value = character())
    d$fix <- vapply(seq_len(nrow(d)), function(i) {
      if (identical(d$kind[i], "info") || (nzchar(from[i]) && identical(d$worksheet[i], "projectMetadata"))) return("")
      key <- fix_key(d, i)
      all <- identical(d$record[i], "ALL") && d$worksheet[i] %in% c("sampleMetadata", "experimentRunMetadata")
      what <- if (identical(d$worksheet[i], "experimentRunMetadata")) "library" else "sample"
      n_group <- if (nzchar(d$records[i])) length(strsplit(d$records[i], "\t")[[1]]) else 0
      label <- if (identical(d$kind[i], "utc")) "UTC offset of the sites, such as +08:00"
               else if (n_group) sprintf("One value for these %d samples", n_group)
               else if (all) { if (nzchar(now[i])) paste("Replace", now[i], "in every", what, "with") else paste("Value for every", what) }
               else "Correct value"
      had <- if (exists(key, envir = fix_drafts, inherits = FALSE)) get(key, envir = fix_drafts) else made[[key]]$new %||% ""
      paste0(
        sprintf(paste0("<input type='text' class='form-control form-control-sm ck-fix' data-i='%d' value='%s' placeholder='%s' ",
                       "aria-label='%s: %s'%s oninput=\"Shiny.setInputValue('ck_fix_edit', {i: %d, value: this.value}, {priority: 'event'})\">"),
                i, e(had, attribute = TRUE), e(label, attribute = TRUE), e(label, attribute = TRUE), e(d$term[i], attribute = TRUE),
                if (identical(d$kind[i], "utc")) "" else vocab_attrs(d$term[i]), i),
        if (!identical(d$kind[i], "utc")) vocab_hint(d$term[i], found = unique(md$value[md$term == d$term[i]])),
        if (nzchar(sug[i]))
          sprintf(paste0("<button type='button' class='btn btn-link btn-sm p-0 ck-use' onclick=\"var el = this.parentNode.querySelector('input.ck-fix'); ",
                         "el.value = %s; el.dispatchEvent(new Event('input'));\">Use %s</button>"),
                  e(jsonlite::toJSON(sug[i], auto_unbox = TRUE), attribute = TRUE), e(sug[i])),
        if (nzchar(now[i]) && (!all || identical(d$kind[i], "utc"))) sprintf("<div class='ck-now'>Now: %s</div>", e(now[i])))
    }, character(1))
    if (!any(nzchar(d$fix))) d$fix <- NULL
    if (!any(nzchar(d$correct))) d$correct <- NULL
    d
  })
  # Terms that hold a different value for each sample (or library), so one value for several is not offered
  PER_SAMPLE <- c("samp_name", "materialSampleID", "sample_id", "lib_id", "eventDate", "eventTime", "decimalLatitude",
                  "decimalLongitude", "verbatimLatitude", "verbatimLongitude", "verbatimCoordinates", "depth",
                  "minimumDepthInMeters", "maximumDepthInMeters", "minimumElevationInMeters", "maximumElevationInMeters",
                  "filename", "filename2", "tube_id", "samp_collect_device", "habitat_natural_artificial_0_1")
  # Several samples with no value for one term, from FAIRe-fier (one row each): one row and one box for all of
  # them when one value is credible, that is, when the samples that have a value share it (it is then offered)
  # or none has one. Not for a term that holds a value for each sample, nor when the other samples' values differ.
  group_missing <- function(d, wb) {
    d$records <- ""
    k <- which(d$source == "FAIRe-fier" & d$worksheet == "sampleMetadata" & !d$record %in% c("ALL", "") &
                 !nzchar(d$input) & d$kind == "value" & d$level != "note" & !d$term %in% PER_SAMPLE &
                 !grepl("_id$", d$term))
    if (!length(k) || !file.exists(wb %||% "")) return(d)
    sm <- tryCatch(suppressMessages(readxl::read_excel(wb, sheet = "sampleMetadata", col_names = FALSE, col_types = "text")),
                   error = function(e) NULL)
    if (is.null(sm)) return(d)
    hr <- which(apply(sm, 1, function(x) "samp_name" %in% x))[1]
    if (is.na(hr)) return(d)
    head <- unlist(sm[hr, ]); body <- sm[-seq_len(hr), , drop = FALSE]
    names_col <- unlist(body[, match("samp_name", head)])
    drop <- integer(); add <- list()
    for (term in unique(d$term[k])) {
      rows <- k[d$term[k] == term]
      if (length(rows) < 2 || !term %in% head) next
      vals <- unlist(body[, match(term, head)])
      others <- unique(trimws(vals[!is.na(names_col) & !names_col %in% d$record[rows] & !is.na(vals) & nzchar(trimws(vals))]))
      if (length(others) > 1) {
        # the samples that have a value differ: each keeps its own box, and says why
        d$message[rows] <- paste0(d$message[rows], " (", term, " differs between your other samples, so each sample has its own box.)")
        next
      }
      g <- d[rows[1], , drop = FALSE]
      g$records <- paste(d$record[rows], collapse = "\t")
      g$record <- sprintf("%d samples: %s%s", length(rows), paste(head(d$record[rows], 4), collapse = ", "),
                          if (length(rows) > 4) ", ..." else "")
      if (length(others) == 1) g$suggested <- others
      drop <- c(drop, rows); add[[length(add) + 1]] <- g
    }
    if (!length(add)) return(d)
    out <- d[-drop, , drop = FALSE]
    rbind(do.call(rbind, add), out)
  }
  # A problem's key, sheet|record|term: the same problem keeps its typed correction when the table is drawn again
  fix_key <- function(d, i) paste(d$worksheet[i], d$record[i], d$term[i], sep = "|")
  output$fairefier_issues <- renderDT({
    d <- issues_to_fix()
    d$kind <- NULL; d$records <- NULL
    # The box for a correction straight after the term, so it is in view without scrolling the table sideways
    first <- intersect(c("level", "worksheet", "record", "term", "fix"), names(d))
    d <- d[, c(first, setdiff(setdiff(names(d), "correct"), first), intersect("correct", names(d))), drop = FALSE]
    heads <- c("Your correction" = "fix", "Found by" = "source", "Or correct it where it is set" = "correct")
    datatable(d, rownames = FALSE, class = "compact stripe", escape = which(!names(d) %in% c("correct", "fix")),   # by position: colnames renames some
              colnames = heads[heads %in% names(d)],
              options = list(scrollX = FALSE, pageLength = 10, autoWidth = FALSE,
                             columnDefs = list(list(className = "ck-msg", targets = which(names(d) == "message") - 1),
                                               list(className = "ck-term", targets = which(names(d) == "term") - 1)))) |>
      formatStyle("level", target = "row",
                  backgroundColor = styleEqual(c("error", "warning", "note"), c("#fde2e1", "#fff4d6", "#e3eefa")))
  })

  # A correction typed in a box on the Check page, kept until it is applied
  # The lists of FAIRe's values for the terms in the table, once each (the boxes name them)
  output$ck_lists <- renderUI({
    d <- tryCatch(issues_to_fix(), error = function(e) NULL)
    if (is.null(d) || !nrow(d)) return(NULL)
    vocab_datalists(d$term)
  })

  # A search of ENVO from a box for env_broad_scale, env_local_scale or env_medium (www/app.js sends it as
  # the person types); the hits go back to that box
  observeEvent(input$envo_q, {
    q <- input$envo_q
    term <- as.character(q$term %||% "")
    if (!term %in% names(ENVO_TERMS)) return()
    res <- envo_search(as.character(q$q %||% ""), term, 8)
    session$sendCustomMessage("envo_hits", list(id = q$id, q = q$q, html = envo_hits_html(res, term, q$q)))
  })

  # The FAIRe terms panel: every checklist term, searchable, with the values it allows, and the resources.
  # Opened from the menu bar, or from a term's name (www/app.js), at that term.
  observeEvent(input$open_terms, {
    term <- as.character(input$open_terms$term %||% "")
    showModal(modalDialog(
      title = "FAIRe terms and resources", size = "xl", easyClose = TRUE, footer = modalButton("Close"),
      tags$p(class = "text-muted", "Every term of the FAIRe checklist (v1.0.2): what it means, whether it is needed, and the",
             "values it allows. For env_broad_scale, env_local_scale and env_medium, search ENVO beside the term."),
      layout_columns(col_widths = c(6, 3, 3),
        textInput("tp_q", "Search terms", value = term, placeholder = "a term or a word, such as filter or biome", width = "100%"),
        selectInput("tp_sheet", "Sheet", c("Every sheet" = "", "projectMetadata", "sampleMetadata", "experimentRunMetadata",
                                            "The other sheets" = "other"), width = "100%"),
        div(class = "pt-4", checkboxInput("tp_mand", "Mandatory only", FALSE))),
      uiOutput("tp_out"),
      faire_resources()))
  })
  output$tp_out <- renderUI({
    req(!is.null(input$tp_q))
    t <- terms_matching(input$tp_q, input$tp_sheet %||% "", input$tp_mand)
    shown <- head(t, 40)
    tagList(
      tags$p(class = "text-muted", if (nrow(t)) sprintf("%d term%s%s.", nrow(t), if (nrow(t) == 1) "" else "s",
                                                     if (nrow(t) > nrow(shown)) sprintf("; the first %d are shown, so narrow the search to see others", nrow(shown)) else "")
             else "No term matches. Try a shorter word."),
      lapply(seq_len(nrow(shown)), function(i) term_entry(shown[i, ])))
  })

  # The project value box's list: FAIRe's values for the chosen term (www/app.js names it on the box)
  output$pv_list <- renderUI(if (!is.null(input$pv_term) && nzchar(input$pv_term)) vocab_datalists(input$pv_term))

  observeEvent(input$ck_fix_edit, {
    d <- tryCatch(issues_to_fix(), error = function(e) NULL)
    i <- as.integer(input$ck_fix_edit$i %||% NA)
    if (is.null(d) || is.na(i) || i < 1 || i > nrow(d)) return()
    assign(fix_key(d, i), as.character(input$ck_fix_edit$value %||% ""), envir = fix_drafts)
  })
  # Correct cells of a workbook (python/apply_fixes.py, as the web page does); the result, or NULL
  apply_fixes_to <- function(wb, fixes) {
    fj <- tempfile("fixes_", tmpdir = dirname(wb), fileext = ".json")
    oj <- tempfile("fixed_", tmpdir = dirname(wb), fileext = ".json")
    on.exit(unlink(c(fj, oj)), add = TRUE)
    writeLines(jsonlite::toJSON(unname(fixes), auto_unbox = TRUE), fj, useBytes = TRUE)
    r <- run_python(file.path(app_dir(), "python", "apply_fixes.py"), c(tool_path("faire_mapper"), wb, fj, oj),
                    dirname(wb), timeout = 120)
    if (!identical(as.numeric(r$status), 0) || !file.exists(oj)) {
      notify_error(paste("The corrections could not be made:", tail(strsplit(r$output %||% "", "\n")[[1]], 1)))
      return(NULL)
    }
    jsonlite::fromJSON(oj, simplifyVector = FALSE)
  }
  # A value in the project values (d.), added or changed: for the whole project, or for one assay
  # (A correction for the whole project replaces every value given for the term: with one assay, a value
  # given for that assay is written to the project column, and FAIRe-fier reports it for the whole project.)
  pv_upsert <- function(pv, term, assay, value) {
    a <- ifelse(is.na(pv$assay), "", pv$assay)
    k <- which(pv$term == term & (a == assay | !nzchar(assay)))
    if (length(k)) { pv$value[k] <- value; return(pv) }
    row <- pv[NA_integer_, , drop = FALSE]
    row$term <- term; row$value <- value; row$assay <- assay
    rownames(row) <- NULL
    rbind(pv, row)
  }
  observeEvent(input$ck_apply_fixes, {
    wb <- rv$checked$path %||% ""
    if (!file.exists(wb)) return(notify_error("Check the workbook first."))
    d <- issues_to_fix()
    if (!"fix" %in% names(d)) return()
    asked <- list(); utc <- NULL
    for (i in which(nzchar(d$fix))) {
      key <- fix_key(d, i)
      v <- if (exists(key, envir = fix_drafts, inherits = FALSE)) trimws(get(key, envir = fix_drafts)) else ""
      if (!nzchar(v)) next
      if (identical(d$kind[i], "utc")) { utc <- v; next }
      if (nzchar(d$records[i])) {
        for (r in strsplit(d$records[i], "\t")[[1]])
          asked[[paste(d$worksheet[i], r, d$term[i], sep = "|")]] <- list(sheet = d$worksheet[i], record = r, term = d$term[i], old = "", new = v)
        if (exists(key, envir = fix_drafts, inherits = FALSE)) rm(list = key, envir = fix_drafts)
        next
      }
      old <- if (identical(d$record[i], "ALL")) trimws(d$input[i]) else ""
      asked[[key]] <- list(sheet = d$worksheet[i], record = d$record[i], term = d$term[i], old = old, new = v)
    }
    if (!length(asked) && is.null(utc)) return(notify_warning("Type a correction in a box first."))
    if (!is.null(utc) && !grepl("^(Z|[+-](0[0-9]|1[0-4]):[0-5][0-9])$", utc))
      return(notify_error("Give the UTC offset as +10:00, -04:00 or Z (for times already in UTC)."))
    cells <- 0; not <- character()
    if (length(asked)) {
      ans <- withProgress(message = "Correcting the workbook", value = 0.5, apply_fixes_to(wb, asked))
      if (is.null(ans)) return()
      # Each correction also goes back to where the value comes from, so the workbook keeps it when it is
      # written again: a value for the project, or for every sample or library, to the project values (d.),
      # which the mapper writes to every sample or library; a value for one sample, to the corrections made
      # again after writing (the sample table is the person's own file)
      pv <- rv$pv; fixes <- rv$fixes
      for (m in ans$made) {
        key <- paste(m$sheet, m$record, m$term, sep = "|")
        if (identical(m$sheet, "projectMetadata") || identical(m$record, "ALL")) {
          assay <- if (identical(m$sheet, "projectMetadata") && !m$record %in% c("ALL", "project_level", "")) m$record else ""
          pv <- pv_upsert(pv, m$term, assay, as.character(m$new))
          a <- ifelse(is.na(pv$assay), "", pv$assay)   # a correction for the project changes every assay's value
          mark_own(m$term, unique(a[pv$term == m$term & (a == assay | !nzchar(assay))]))
          fixes[[key]] <- NULL
        } else fixes[[key]] <- m
        if (exists(key, envir = fix_drafts, inherits = FALSE)) rm(list = key, envir = fix_drafts)
      }
      if (!identical(pv, rv$pv)) { sync$pv <- TRUE; rv$pv <- pv }   # the workbook holds them already, or is written again
      rv$build_done <- union(rv$build_done, vapply(ans$made, function(m) paste(m$sheet, m$record, m$term, sep = "|"), ""))
      rv$fixes <- fixes
      cells <- sum(vapply(ans$made, function(m) as.numeric(m$cells), numeric(1)))
      not <- vapply(ans$not_made, function(m) sprintf("%s (%s)", m$term, m$why), character(1))
    }
    done <- paste0(sprintf("Corrected %d cell%s", cells, if (cells == 1) "" else "s"),
                   if (length(not)) paste0(" (not made: ", paste(not, collapse = "; "), ")") else "")
    if (!is.null(utc)) {
      # The dates are written again with the offset: the workbook is written again, then checked
      updateTextInput(session, "ap_utc_offset", value = utc)
      if (exists("sampleMetadata|ALL|eventDate", envir = fix_drafts, inherits = FALSE)) rm(list = "sampleMetadata|ALL|eventDate", envir = fix_drafts)
      notify_info(paste0(done, ". The UTC offset ", utc, " is set in e., and the workbook is being written again."), duration = 10)
      do_apply(utc = utc)
    } else {
      do_check(wb)
      notify_info(paste0(done, ", and checked again. Each correction is also kept where its value comes from."), duration = 10)
    }
  })

  # From a problem on the Check page to the review row of the column it came from, in c.: brought into
  # view (its fold opened), ringed and its decision focused (app.js)
  observeEvent(input$goto_review_column, {
    r <- review()$rows
    i <- match(input$goto_review_column, r$input)
    if (is.na(i)) return()
    nav_select("main", "FAIRe mapper: from your own tables")
    nav_select("mapper_steps", "c. Review the mapping")
    session$sendCustomMessage("ring_review", dec_id(i))
  })

  # From a problem on the Check page to its value in d.: the row of the table brought into view and ringed
  # (app.js); or, with no value given yet, Add a value by hand opened with the term chosen (and its assay)
  observeEvent(input$goto_pv_term, {
    term <- input$goto_pv_term$term; assay <- input$goto_pv_term$assay %||% ""
    go_step("d. Methods and project values")
    a <- ifelse(is.na(rv$pv$assay), "", rv$pv$assay)
    k <- which(rv$pv$term == term & (a == assay | a == "" | !nzchar(assay)))
    if (length(k)) {
      session$sendCustomMessage("ring_pv", list(term = term, assay = a[k[1]]))
    } else {
      rv$pv_fix <- term
      accordion_panel_open("pv_more", "Add a value by hand")
      updateTextInput(session, "pv_assay", value = assay)
      session$sendCustomMessage("after_go", "pv_value")
    }
  })

  # ------------------------------------------------------------ convert
  cv_wb <- reactive(picked_workbook("cv_wb"))
  need_wb <- function() {
    wb <- cv_wb()
    if (is.null(wb)) notify_error("Choose the workbook to convert, at the top of the page.", "cv_wb")
    wb
  }
  wb_info <- reactive(workbook_facts(cv_wb()))

  # ------------------------------------------------ whether each conversion can run on the workbook
  # convert_readiness() (R/convert.R) reads the workbook's facts and the choices on each form
  rd_settings <- function(id) {
    info <- wb_info()
    switch(id,
      ncbi_biosample = list(mandatory_fill = input$nb_mandatory_fill, associated = input$nb_associated,
                            duplicates_column = input$nb_duplicates %||% ""),
      ncbi_sra = list(runs_by = input$ns_runs_by, runs_values = input$ns_runs_values, associated = input$ns_associated,
                      instrument = input$ns_instrument, link = input$ns_link, accessions = input$ns_accessions %||% ""),
      ena_sample = list(center = input$es_center %||% ""),
      ena_run = list(receipt = input$er_receipt %||% "", study = input$er_study %||% "", center = input$er_center %||% "",
                     instrument = input$er_instrument %||% "",
                     assay = if (identical(input$er_assay, "one")) input$er_assay_name %||% "" else "",
                     seq_runs = input$er_seq_runs),
      mdt = list(assay = input$mdt_assay %||% (info$assays[1] %||% ""),
                 tables_chosen = !blank(input$mdt_otu) && !blank(input$mdt_taxa)),
      eo_build = list(tables_chosen = length(info$assays) > 0 && all(vapply(seq_along(info$assays), function(i)
                        !blank(input[[paste0("eo_tax_", i)]]) && !blank(input[[paste0("eo_abund_", i)]]), logical(1))),
                      taxa_source = input$eo_taxa_source %||% "mapping",
                      mapping = if (identical(input$eo_mapping, "__last__")) rv$eo_mapping %||% "" else
                        fpath(sub("^file:", "", input$eo_mapping %||% "")) %||% "",
                      text_dates = input$eo_text_dates %||% "stop",
                      changed = if (identical(input$eo_taxa_source %||% "mapping", "mapping") && identical(input$eo_mapping, "__last__"))
                        length(eo_changes()$changes) else 0,
                      picked = length(eo_picks())),
      dwc = list(assays = input$dw_assays),
      qiime = list(sample_col = input$qi_sample_col %||% "lib_id", manifests = !identical(input$qi_manifests, "no"),
                   suffix = identical(input$qi_suffix, "yes"), suffix_col = input$qi_suffix_col %||% "seq_run_id"),
      list())
  }
  readiness <- reactive({
    f <- wb_info()
    sapply(names(CONVERTERS), function(id) convert_readiness(f, id, rd_settings(id)), simplify = FALSE)
  })
  from_mapper <- reactive(identical(input$cv_wb, "__current__") && identical(rv$workbook_from, "written by the FAIRe mapper"))
  # Opening a Convert tab from the table at the top, with the page moved to the tool's box
  open_tab_js <- function(tab, id = "") sprintf("Shiny.setInputValue('cv_open', %s, {priority: 'event'}); return false;",
                                                 jsonlite::toJSON(c(tab, id)))
  observeEvent(input$cv_open, {
    nav_select("cv_tabs", input$cv_open[1])
    session$sendCustomMessage("after_go", if (length(input$cv_open) > 1) input$cv_open[2] else "")
  })
  # The box above each conversion's button: ready, what to do first (and where), or not for this study
  readiness_box <- function(id) {
    r <- readiness()[[id]]
    box <- function(cls, ...) div(class = paste("rd-box", cls), id = paste0("rdbox_", id), role = "status", ...)
    btn <- function(label, js) tags$button(type = "button", class = "btn btn-sm btn-outline-primary ms-1", onclick = js,
                                           icon("arrow-right"), label)
    cautions <- if (length(r$cautions)) tags$ul(class = "rd-cautions", lapply(r$cautions, tags$li))
    switch(r$status,
      no_workbook = NULL,
      not_suited = box("rd-not", icon("circle-minus"), tags$b("Not for this study: "), r$why,
                       "Its detections go to GBIF and OBIS as presence and absence records.",
                       btn("Open that tab", open_tab_js("GBIF and OBIS (presence and absence)", "rdbox_dwc"))),
      ready = box("rd-ready", icon("circle-check"), tags$b("Ready: "),
                  "the workbook and the choices here give this conversion what it needs.", cautions),
      needs = box("rd-needs", icon("triangle-exclamation"),
                  tags$b(if (length(r$needs) == 1) "Not ready yet. Before you run it:" else
                           sprintf("Not ready yet: %d things to do before you run it.", length(r$needs))),
                  tags$ul(lapply(r$needs, function(n) tags$li(
                    class = if (n$form) "rd-form" else "rd-workbook",
                    tags$span(class = "rd-what", n$what), " ", n$fix,
                    if (n$key == "run_id" && from_mapper()) btn("Add the run ID in step e", go_js("run_id")),
                    if (n$key == "filenames" && from_mapper()) btn("Add a library table in step e", go_js("lib_table"))))),
                  cautions))
  }
  for (id in names(CONVERTERS)) local({
    k <- id
    output[[paste0("rd_", k)]] <- renderUI(readiness_box(k))
  })
  # The table at the top of the page: each destination, what it is for, and whether this workbook is ready for it
  output$cv_readiness_table <- renderUI({
    r <- readiness()
    have <- !is.null(cv_wb())
    rows <- list(
      list("NCBI", "raw reads not yet in a public archive: the BioSample and SRA tables", c(BioSample = "ncbi_biosample", SRA = "ncbi_sra")),
      list("ENA", "the same, as XML for ENA", c(Samples = "ena_sample", Runs = "ena_run")),
      list("GBIF (MDT)", "read counts, through GBIF's Metabarcoding Data Toolkit", c("mdt")),
      list("OBIS and GBIF (Darwin Core)", "read counts, through an IPT, with names matched to WoRMS or GBIF", c("eo_build")),
      list("GBIF and OBIS (presence and absence)", "qPCR and ddPCR results, or metabarcoding as presence only", c("dwc")),
      list("QIIME 2", "metadata and manifests, to analyse the data", c("qiime")))
    chip <- function(rr, part) {
      ic <- switch(rr$status, ready = "circle-check", needs = "triangle-exclamation", not_suited = "circle-minus", "circle")
      tags$span(class = paste0("rd-chip rd-chip-", rr$status), icon(ic), if (!is.null(part)) tags$b(paste0(part, ":")),
                readiness_phrase(rr))
    }
    tags$table(class = "rd-table",
      tags$thead(tags$tr(tags$th("Where the data goes"), tags$th("For"), if (have) tags$th("This workbook"))),
      tags$tbody(lapply(rows, function(x) {
        ids <- x[[3]]
        tags$tr(tags$td(tags$a(href = "#", onclick = open_tab_js(x[[1]], paste0("rdbox_", ids[[1]])), x[[1]])),
                tags$td(x[[2]]),
                if (have) tags$td(lapply(seq_along(ids), function(k) chip(r[[ids[[k]]]], if (length(ids) > 1) names(ids)[k]))))
      })))
  })
  # The Convert fields that name the workbook's fields, assays or runs offer them, and still take typing.
  offer <- function(id, choices) {
    cur <- isolate(input[[id]])
    updateSelectizeInput(session, id, choices = unique(c(cur, choices)), selected = cur)
  }
  observe({
    w <- wb_info()
    offer("nb_duplicates", w$sample_fields)
    offer("nb_exclude", w$sample_fields)
    offer("eo_location", w$sample_fields)
    offer("er_assay_name", w$assays)
    offer("dw_assays", w$assays)
    offer("er_seq_runs", w$runs)
    offer("qi_suffix_col", w$run_fields)
    offer("ns_runs_values", switch(input$ns_runs_by %||% "all", assay = w$assays, seq_run = w$runs, lib_id = w$libs,
                                   character()))
  })
  joined <- function(x) paste(x %||% character(), collapse = ", ")

  output$ns_accessions_ui <- renderUI({
    ch <- file_names("\\.(tsv|tab|txt|csv)$")
    selectInput("ns_accessions", "BioSample accession table (from NCBI)", c("Choose a file" = "", ch),
                selected = keep_or("ns_accessions", if (nzchar(rv$demo)) DEMOS[[rv$demo]]$accessions else ""))
  })
  output$er_receipt_ui <- renderUI({
    ch <- file_names("\\.xml$")
    selectInput("er_receipt", "ENA sample receipt", c("Choose a file" = "", ch),
                selected = keep_or("er_receipt", if (nzchar(rv$demo)) DEMOS[[rv$demo]]$receipt else ""))
  })

  table_result <- function(slot, table_key) {
    res <- rv$res[[slot]]
    if (is.null(res)) return(NULL)
    tagList(result_ui(res), if (res$ok && !is.null(res$outputs[[table_key]])) DTOutput(paste0(slot, "_table")))
  }
  for (spec in list(c("ncbi_biosample", "biosample_table"), c("ncbi_sra", "sra_table"))) local({
    slot <- spec[1]; key <- spec[2]
    output[[paste0(slot, "_result")]] <- renderUI(table_result(slot, key))
    output[[paste0(slot, "_table")]] <- renderDT({
      res <- rv$res[[slot]]; req(res, res$ok)
      lines <- readLines(res$outputs[[key]], warn = FALSE, encoding = "UTF-8")
      d <- tryCatch(utils::read.delim(text = lines[!startsWith(lines, "#")], colClasses = "character",
                                      check.names = FALSE, quote = ""), error = function(e) NULL)
      req(d); table_dt(d, page = 5)
    })
  })

  observeEvent(input$run_ncbi_biosample, {
    wb <- need_wb(); req(wb)
    org <- if (input$nb_organism == "other") input$nb_organism_other else input$nb_organism
    rv$res$ncbi_biosample <- with_run("Writing the BioSample table", run_ncbi_biosample(
      sd, wb, org, input$nb_bioproject, input$nb_mandatory_fill, input$nb_associated, input$nb_duplicates,
      input$nb_convert_dates, input$nb_mixs_units, input$nb_title, input$nb_title_columns, input$nb_extra, joined(input$nb_exclude)))
  })
  observeEvent(input$run_ncbi_sra, {
    wb <- need_wb(); req(wb)
    acc <- if (input$ns_link == "accessions") fpath(input$ns_accessions) else NULL
    if (input$ns_link == "accessions" && is.null(acc)) return(notify_error("Choose the BioSample accession table.", "ns_accessions"))
    org <- if (input$nb_organism == "other") input$nb_organism_other else input$nb_organism
    rv$res$ncbi_sra <- with_run("Writing the SRA table", run_ncbi_sra(
      sd, wb, input$ns_runs_by, joined(input$ns_runs_values), input$ns_associated, input$ns_instrument, acc, org))
  })
  observeEvent(input$run_ena_sample, {
    wb <- need_wb(); req(wb)
    if (blank(input$es_center)) return(notify_error("Give your centre name.", "es_center"))
    taxon <- if (input$es_taxon == "other") input$es_taxon_id else input$es_taxon
    rv$res$ena_sample <- with_run("Writing the sample XML", run_ena_sample(sd, wb, trimws(input$es_center), taxon, input$es_convert_dates))
  })
  observeEvent(input$run_ena_run, {
    wb <- need_wb(); req(wb)
    rec <- fpath(input$er_receipt)
    if (is.null(rec)) return(notify_error("Choose ENA's sample receipt from your files.", "er_receipt"))
    if (blank(input$er_study) || blank(input$er_center)) return(notify_error("Give the study accession and centre name.", if (blank(input$er_study)) "er_study" else "er_center"))
    rv$res$ena_run <- with_run("Writing the experiment and run XML", run_ena_run(
      sd, wb, rec, trimws(input$er_study), trimws(input$er_center), input$er_instrument,
      if (input$er_assay == "one") input$er_assay_name %||% "" else "", input$er_assay_suffix, joined(input$er_seq_runs), input$er_ftp))
  })
  output$ena_sample_result <- renderUI(result_ui(rv$res$ena_sample))
  output$ena_run_result <- renderUI(result_ui(rv$res$ena_run))

  # GBIF MDT: the OTU and taxonomy tables come from the workbook's sheets, or from your files.
  output$mdt_assay_ui <- renderUI({
    info <- wb_info()
    layout_columns(
      col_widths = c(6, 6),
      selectizeInput("mdt_assay", "Assay name", choices = info$assays, selected = info$assays[1], options = list(create = TRUE)),
      uiOutput("mdt_run_ui"))
  })
  # The runs of the chosen assay in the workbook: FAIRe2MDT picks the libraries by assay and run, so a
  # run the workbook does not give would find none
  mdt_runs <- reactive({
    p <- wb_info()$run_pairs
    a <- trimws(input$mdt_assay %||% "")
    if (is.null(p) || !nrow(p)) return(character())
    unique(p$run[nzchar(p$run) & (p$assay == a | !nzchar(p$assay))])
  })
  output$mdt_run_ui <- renderUI({
    runs <- mdt_runs()
    if (length(runs))
      return(selectInput("mdt_run", term_label("Sequencing run ID", "run_id"), runs,
                         selected = if (keep_or("mdt_run", "") %in% runs) keep_or("mdt_run", "") else runs[1]))
    # no run ID for the assay: the box above the button says where to add one
    NULL
  })
  table_source_ui <- function(id, label, sheets, default_sheet) {
    ch <- c(setNames(paste0("sheet:", sheets), paste("Workbook sheet:", sheets)),
            setNames(paste0("file:", file_names("\\.(csv|tsv|tab|txt|xlsx)$")), paste("Your files:", file_names("\\.(csv|tsv|tab|txt|xlsx)$"))))
    sel <- keep_or(id, if (default_sheet %in% sheets) paste0("sheet:", default_sheet) else "")
    selectInput(id, label, c("Choose" = "", ch), selected = sel)
  }
  output$mdt_tables_ui <- renderUI({
    info <- wb_info()
    a <- input$mdt_assay %||% ""
    pick <- function(base) { s <- c(paste0(base, "_", a), base); s[s %in% info$sheets][1] %||% "" }
    tagList(table_source_ui("mdt_otu", "OTU table (otuFinal)", info$sheets, pick("otuFinal")),
            table_source_ui("mdt_taxa", "Taxonomy table (taxaFinal)", info$sheets, pick("taxaFinal")))
  })
  source_of <- function(v, wb) {
    if (blank(v)) return(NULL)
    if (startsWith(v, "sheet:")) return(list(path = wb, sheet = sub("^sheet:", "", v)))
    list(path = fpath(sub("^file:", "", v)), sheet = "")
  }
  observeEvent(input$run_mdt, {
    wb <- need_wb(); req(wb)
    if (blank(input$mdt_assay)) return(notify_error("Give the assay name.", "mdt_assay"))
    if (!length(mdt_runs()))
      return(notify_error("The workbook gives no sequencing run ID for this assay, and FAIRe2MDT needs one: see the box above the button."))
    o <- source_of(input$mdt_otu, wb); t <- source_of(input$mdt_taxa, wb)
    if (is.null(o) || is.null(t)) return(notify_error("Choose the OTU and taxonomy tables.", if (is.null(o)) "mdt_otu" else "mdt_taxa"))
    sheet_or <- function(x, default) if (nzchar(x$sheet)) x$sheet else default
    rv$res$mdt <- with_run("Writing the MDT workbook", run_mdt(sd, wb, input$mdt_assay, input$mdt_run, o$path,
                                                              sheet_or(o, "otuFinal"), t$path, sheet_or(t, "taxaFinal"),
                                                              input$mdt_controls))
  })
  output$mdt_result <- renderUI({
    res <- rv$res$mdt
    if (is.null(res)) return(help_text("The MDT workbook appears here. Upload it to GBIF's MDT (mdt.gbif.org)."))
    tagList(result_ui(res), if (res$ok) wb_preview_ui("mdt_preview"))
  })
  wb_preview_server("mdt_preview", reactive(if (!is.null(rv$res$mdt) && rv$res$mdt$ok) rv$res$mdt$outputs$mdt_workbook),
                    faire = FALSE)

  # edna2obis: one taxonomy and abundance table for each assay, from the workbook's sheets.
  output$eo_tables_ui <- renderUI({
    info <- wb_info()
    if (!length(info$assays)) return(help_text("Choose a workbook with assays at the top of the page."))
    lapply(seq_along(info$assays), function(i) {
      a <- info$assays[i]
      pick <- function(base) { s <- c(paste0(base, "_", a), base); s[s %in% info$sheets][1] %||% "" }
      div(class = "block", tags$h6(paste("Assay", a)),
          table_source_ui(paste0("eo_tax_", i), "Taxonomy table", info$sheets, pick("taxaFinal")),
          table_source_ui(paste0("eo_abund_", i), "Abundance table", info$sheets, pick("otuFinal")),
          textInput(paste0("eo_run_", i), "Analysis run name", keep_or(paste0("eo_run_", i), info$runs[1] %||% a)),
          checkboxInput(paste0("eo_skip_", i), "Ignore species-level names for this assay", FALSE))
    })
  })
  # The upstream readers take a table with the field names in its first rows; a workbook sheet is
  # copied to its own file first.
  sheet_to_file <- function(src, d, name) {
    if (is.null(src)) return(NULL)
    if (!nzchar(src$sheet)) return(src$path)
    x <- as.data.frame(readxl::read_excel(src$path, src$sheet, col_names = FALSE, col_types = "text", .name_repair = "minimal"))
    x[is.na(x)] <- ""
    out <- file.path(d, paste0(name, "_", src$sheet, ".tsv"))
    utils::write.table(x, out, sep = "\t", quote = FALSE, row.names = FALSE, col.names = FALSE, fileEncoding = "UTF-8")
    out
  }
  eo_analyses <- function(wb, need_abundance) {
    info <- wb_info()
    d <- file.path(sd, "edna2obis_tables"); dir.create(d, showWarnings = FALSE)
    out <- list()
    for (i in seq_along(info$assays)) {
      tax <- sheet_to_file(source_of(input[[paste0("eo_tax_", i)]], wb), d, paste0(info$assays[i], "_taxonomy"))
      ab <- sheet_to_file(source_of(input[[paste0("eo_abund_", i)]], wb), d, paste0(info$assays[i], "_abundance"))
      if (is.null(tax) || (need_abundance && is.null(ab))) next
      out[[length(out) + 1]] <- list(assay = info$assays[i], run = input[[paste0("eo_run_", i)]] %||% "",
                                     taxonomy = tax, abundance = ab, skip_species = isTRUE(input[[paste0("eo_skip_", i)]]))
    }
    out
  }
  observeEvent(input$run_eo_match, {
    wb <- need_wb(); req(wb)
    an <- eo_analyses(wb, FALSE)
    if (!length(an)) return(notify_error("Choose a taxonomy table for at least one assay."))
    res <- with_run("Matching names (this needs internet access)", run_edna2obis_match(sd, an, input$eo_api, input$eo_worms_all))
    rv$res$eo_match <- res
    if (res$ok) { rv$eo_mapping <- res$outputs$mapping; rv$eo_changes <- res$outputs$changes }
  })
  output$eo_mapping_ui <- renderUI({
    ch <- c(if (!is.null(rv$eo_mapping)) c("The table from step 1" = "__last__"),
            setNames(paste0("file:", file_names("\\.(tsv|tab|csv|xlsx)$")), paste("Your files:", file_names("\\.(tsv|tab|csv|xlsx)$"))))
    selectInput("eo_mapping", "Mapping table", c("Choose" = "", ch), selected = if (!is.null(rv$eo_mapping)) "__last__" else "")
  })
  observeEvent(input$run_eo_build, {
    wb <- need_wb(); req(wb)
    an <- eo_analyses(wb, TRUE)
    if (!length(an)) return(notify_error("Choose the taxonomy and abundance tables."))
    mapping <- NULL
    if (input$eo_taxa_source == "mapping") {
      mapping <- if (identical(input$eo_mapping, "__last__")) eo_mapping_for_build() else fpath(sub("^file:", "", input$eo_mapping %||% ""))
      if (is.null(mapping)) return(notify_error("Choose the mapping table, or match the taxa first."))
    }
    eml <- if (isTRUE(input$eo_eml)) list(select = "form", title = input$eo_title, abstract = input$eo_abstract,
                                          given_name = input$eo_given, surname = input$eo_surname,
                                          organisation = input$eo_org, email = input$eo_email, licence = input$eo_licence,
                                          keywords = "eDNA, metabarcoding")
           else list(select = "none")
    rv$res$eo_build <- with_run("Building the Darwin Core archive", run_edna2obis_build(
      sd, wb, an, mapping, input$eo_api, text_dates = input$eo_text_dates, location_fields = joined(input$eo_location),
      core_type = input$eo_core, emof = input$eo_emof, eml = eml))
  })
  output$eo_match_result <- renderUI({
    res <- rv$res$eo_match
    if (is.null(res)) return(help_text("After matching, the names the matching changed are listed here, each with why."))
    tagList(tags$h6("1. Match taxa"), result_ui(res), if (res$ok) uiOutput("eo_changes_ui"))
  })
  # The names the matching changed (R/taxa_review.R). Only these are listed, each with why; a person can
  # choose another candidate, or no match, but need not do anything.
  eo_map_table <- reactive({
    p <- rv$eo_mapping
    if (is.null(p) || !file.exists(p)) return(NULL)
    if (grepl("xlsx$", p)) { d <- as.data.frame(readxl::read_excel(p, col_types = "text")); d[is.na(d)] <- ""; d } else read_tsv(p)
  })
  eo_changes <- reactive(taxa_changes(eo_map_table(), read_tsv(rv$eo_changes)))
  eo_picks <- reactive({
    ch <- eo_changes()
    picks <- list()
    for (i in seq_along(ch$changes)) {
      v <- input[[paste0("eo_pick_", i)]]
      c <- ch$changes[[i]]
      if (!is.null(v) && v != as.character(c$selected) && !(v == "none" && c$kind == "not_found")) picks[[c$key]] <- v
    }
    picks
  })
  # The table build uses: step 1's, with the person's choices when there are any
  eo_mapping_for_build <- function() {
    picks <- eo_picks()
    if (!length(picks)) return(rv$eo_mapping)
    d <- file.path(sd, "edna2obis_tables"); dir.create(d, showWarnings = FALSE)
    write_mapping(apply_taxa_choices(eo_map_table(), picks), file.path(d, "taxa_mapping_with_your_choices.tsv"))
  }
  output$eo_changes_ui <- renderUI({
    ch <- eo_changes()
    if (is.null(ch)) return(NULL)
    n <- ch$n_names; changes <- ch$changes
    if (!length(changes))
      return(div(class = "rd-box rd-ready", icon("circle-check"),
                 sprintf("All %s were matched as your taxonomy tables give them, in %s.", plural(n, "name"), ch$api)))
    kinds <- vapply(changes, `[[`, "", "kind")
    group <- function(k) {
      idx <- which(kinds == k)
      if (!length(idx)) return(NULL)
      rows <- lapply(idx, function(i) {
        c <- changes[[i]]
        choices <- c(setNames(as.character(c$candidates), c$labels), "No match: incertae sedis" = "none")
        tags$tr(tags$td(tags$span(title = c$verbatim, c$lowest), if (nzchar(c$assay)) tags$div(class = "tx-assay", c$assay)),
                tags$td(tags$em(c$name), if (nzchar(c$rank)) paste0(" (", c$rank, ")")),
                tags$td(c$why),
                tags$td(if (length(c$candidates))
                  selectInput(paste0("eo_pick_", i), NULL, choices, selected = if (c$kind == "not_found") "none" else as.character(c$selected),
                              selectize = FALSE, width = "100%")))
      })
      tags$details(class = "tx-group", open = if (length(idx) <= 15) NA,
                   tags$summary(tags$b(changes[[idx[1]]]$label), sprintf(" (%d)", length(idx))),
                   help_text(TAXA_CHANGE_NOTES[[k]]),
                   tags$table(class = "tx-table", tags$thead(tags$tr(tags$th("Your name"), tags$th("Matched to"),
                                                                       tags$th("Why"), tags$th("Use"))),
                              tags$tbody(rows)))
    }
    tagList(
      div(class = "tx-intro",
          tags$p(sprintf("Of %s, %d %s matched as your taxonomy tables give them. The matching changed the %d below, each with why.",
                         plural(n, "name"), n - length(changes), if (n - length(changes) == 1) "was" else "were", length(changes)),
                 "Nothing needs doing unless a match looks wrong: then choose another candidate, or no match, and your",
                 "choices are used when you build the archive. Hover over a name to see its whole taxonomy string."),
          uiOutput("eo_picks_note")),
      lapply(unique(kinds), group),
      downloadLink("eo_mapping_download", tagList(icon("download"), "Download the mapping table, with your choices")))
  })
  output$eo_picks_note <- renderUI({
    k <- length(eo_picks())
    if (k) tags$p(class = "tx-picked", icon("pen"), sprintf("You have changed %s; the archive will use your choices.", plural(k, "match", "matches")))
  })
  output$eo_mapping_download <- downloadHandler(
    filename = function() "taxa_mapping_with_your_choices.tsv",
    content = function(file) file.copy(eo_mapping_for_build(), file, overwrite = TRUE))
  output$eo_build_result <- renderUI({
    res <- rv$res$eo_build
    if (is.null(res)) return(NULL)
    tagList(tags$h6("2. Darwin Core archive"), result_ui(res))
  })

  # FAIRe to Darwin Core: presence and absence records, with an optional taxon table from Your files.
  output$dw_taxa_ui <- renderUI({
    ch <- file_names("\\.(tsv|tab|csv|txt)$")
    demo_taxa <- if (nzchar(rv$demo)) DEMOS[[rv$demo]]$dwc$taxa %||% "" else ""
    tagList(selectInput("dw_taxa", term_label("Taxon table (optional)", "taxon_table"), c("None" = "", ch),
                        selected = keep_or("dw_taxa", if (demo_taxa %in% ch) demo_taxa else ""), selectize = FALSE))
  })
  observeEvent(input$run_dwc, {
    wb <- need_wb(); req(wb)
    cc <- trimws(input$dw_country_code %||% "")
    if (nzchar(cc) && !grepl("^[A-Za-z]{2}$", cc)) return(notify_error("Give a two-letter country code, such as AU.", "dw_country_code"))
    email <- trimws(input$dw_email %||% "")
    if (nzchar(email) && !grepl("^[^@[:space:]]+@[^@[:space:]]+$", email)) return(notify_error("Give an email address.", "dw_email"))
    orcid <- trimws(input$dw_orcid %||% "")
    if (nzchar(orcid) && !grepl("^(https://orcid.org/)?[0-9]{4}-[0-9]{4}-[0-9]{4}-[0-9]{3}[0-9X]$", orcid))
      return(notify_error("Give an ORCID such as 0000-0002-1825-0097, or leave it empty.", "dw_orcid"))
    rv$res$dwc <- with_run("Writing the Darwin Core archive", run_faire2dwc(
      sd, wb, assays = joined(input$dw_assays), absences = isTRUE(input$dw_absences), taxa = fpath(input$dw_taxa %||% ""),
      country_code = cc, target = input$dw_target, title = input$dw_title, abstract = input$dw_abstract,
      keywords = input$dw_keywords, licence = input$dw_licence, given_name = input$dw_given, surname = input$dw_surname,
      organisation = input$dw_org, email = email, orcid = orcid))
  })
  output$dwc_result <- renderUI({
    res <- rv$res$dwc
    if (is.null(res)) return(help_text("The archive and its report appear here. Upload the archive (dwca.zip) to an IPT,",
                                       "which checks it again."))
    report <- res$outputs$report
    tagList(result_ui(res),
            if (res$ok && !is.null(report)) div(class = "dwc-report", markdown(paste(readLines(report, warn = FALSE), collapse = "\n"))))
  })

  observeEvent(input$run_qiime, {
    wb <- need_wb(); req(wb)
    rv$res$qiime <- with_run("Writing the QIIME 2 files", run_qiime(
      sd, wb, input$qi_sample_col, input$qi_manifests == "yes", input$qi_folder, input$qi_suffix == "yes",
      input$qi_suffix_col, input$qi_suffix_dir, input$qi_suffix_n, input$qi_suffix_delim))
  })
  output$qiime_result <- renderUI({
    res <- rv$res$qiime
    if (is.null(res)) return(help_text("The metadata and manifest files appear here, one set for each target gene."))
    result_ui(res, extra = if (res$ok) help_text("Import with qiime tools import, using the manifest, and pass the",
                                                 "metadata file to QIIME 2's analysis steps."))
  })

  # ------------------------------------------------------------ the journey: progress and the next step
  # Facts about the session, read from the state the app already keeps; R/journey.R turns them into the
  # seven stages and the next step. FAIRe workbooks among Your files (Excel files with projectMetadata and
  # sampleMetadata sheets) are remembered by path and time, as reading the sheet names takes a moment.
  faire_wb_seen <- new.env()
  is_faire_workbook <- function(p) {
    if (!grepl("\\.xlsx$", p, ignore.case = TRUE) || !file.exists(p)) return(FALSE)
    key <- paste(p, file.mtime(p))
    if (is.null(faire_wb_seen[[key]]))
      faire_wb_seen[[key]] <- all(c("projectMetadata", "sampleMetadata") %in% tryCatch(xlsx_sheets(p), error = function(e) character()))
    faire_wb_seen[[key]]
  }
  CONVERSIONS <- c(ncbi_biosample = "NCBI (BioSample)", ncbi_sra = "NCBI (SRA)", ena_sample = "ENA (samples)",
                   ena_run = "ENA (runs)", mdt = "GBIF (MDT)", eo_build = "OBIS and GBIF (Darwin Core)",
                   dwc = "GBIF and OBIS (presence and absence)", qiime = "QIIME 2")
  journey_facts <- reactive({
    files <- names(rv$files)
    wbs <- files[vapply(unname(rv$files), is_faire_workbook, logical(1))]
    data_files <- setdiff(files, wbs)
    idf <- rv$identify
    mapped <- !is.null(rv$map)
    rows <- if (mapped) tryCatch(review()$rows, error = function(e) NULL)
    decisions <- if (!is.null(rows)) tryCatch(review_state(), error = function(e) NULL)
    targeted <- md_assay_type() == "targeted"
    fx <- rv$res$faireator
    template <- if (!is.null(fx) && isTRUE(fx$ok) && file.exists(fx$outputs$template %||% "")) file_href(fx$outputs$template) else ""
    ck <- rv$checked
    in_use <- rv$workbook %||% ""
    current <- !is.null(ck) && (
      (nzchar(in_use) && identical(ck$path, in_use) && (is.null(rv$written) || ck$time >= rv$written)) ||
        ck$path %in% unname(rv$files[wbs]))
    done <- names(CONVERSIONS)[vapply(names(CONVERSIONS), function(k) isTRUE(rv$res[[k]]$ok), logical(1))]
    list(n_files = length(files), n_unidentified = length(if (is.null(idf)) data_files else setdiff(data_files, idf$file)),
         identified = !is.null(idf), demo = nzchar(rv$demo), faire_workbooks = wbs, template_href = template,
         mapped = mapped, map_failed = !mapped && !is.null(rv$res$map) && !isTRUE(rv$res$map$ok),
         n_columns = if (is.null(rows)) 0 else nrow(rows), review = if (mapped) review_status() else "",
         review_saved = mapped && !identical(rv$crosswalk_from, "proposed, not yet reviewed"),
         n_open = if (is.null(decisions)) 0 else sum(rows$kind == "review" & !nzchar(decisions$decision)),
         n_pv = nrow(rv$pv), missing = pv_left(), project_id = e_project_id(), assay_type = md_assay_type(),
         n_dna = length(if (targeted) e_files("amp", rv$amp_n) else e_files("otu", rv$otu_n)),
         written = !is.null(rv$written) && identical(rv$workbook_from, "written by the FAIRe mapper"),
         stale = wb_stale(), workbook = in_use, checked = ck, check_current = current, converted = unname(CONVERSIONS[done]),
         table_replaced = rv$table_replaced %||% "",
         primers_run = isTRUE(rv$res$primers$ok), primers_found = !is.null(rv$primers) && nrow(rv$primers) > 0,
         primers_added = isTRUE(rv$pr_added), details_run = isTRUE(rv$res$details$ok),
         details_found = !is.null(rv$details) && nrow(rv$details) > 0, details_added = isTRUE(rv$md_added),
         missing_typed = any(vapply(pv_left(), function(t) nzchar(trimws(paste(input[[mt_id(t)]] %||% "", collapse = ""))),
                                    logical(1))))
  })
  # Kept only when it changes, so the card and the bar are redrawn only then (and keep keyboard focus)
  journey_now <- reactiveVal(journey_status(list(n_files = 0)))
  observe(journey_now(journey_status(journey_facts())))
  output$journey_bar <- renderUI(journey_bar_ui(journey_now()))
  output$next_step_side <- renderUI(next_step_ui(journey_now(), "side"))
  output$next_step_top <- renderUI(next_step_ui(journey_now(), "top"))
  output$next_float <- renderUI(next_float_ui(journey_now()))
  # The button to press next, ringed in the next-step colour until it is pressed (app.js)
  observe(session$sendCustomMessage("next_cue", journey_now()$next_step$do %||% ""))
  outputOptions(output, "next_step_top", suspendWhenHidden = FALSE)
  # Going to a stage, from the bar or the card: a recommendation, never a gate, so every stage can be opened
  go_step <- function(step) { nav_select("main", "FAIRe mapper: from your own tables"); nav_select("mapper_steps", step) }
  observeEvent(input$journey_go, {
    t <- input$journey_go
    switch(t,
           files = go_step("a. Your files"), map = go_step("b. Propose a mapping"), review = go_step("c. Review the mapping"),
           project = go_step("d. Methods and project values"), missing = go_step("d. Methods and project values"),
           build = go_step("e. Write the workbook"), check = nav_select("main", "2. Check"),
           check_issues = nav_select("main", "2. Check"),
           convert = nav_select("main", "3. Convert"), outputs = nav_select("main", "Outputs"),
           run_id = go_step("e. Write the workbook"), lib_table = go_step("e. Write the workbook"),
           start = nav_select("main", "Start"), faireator = nav_select("main", "FAIRe-ator: a blank template"))
    # focus moves to the page's heading, or to the missing terms, or to the first OTU table's run ID
    session$sendCustomMessage("after_go", switch(t, missing = "pv_missing", check_issues = "fairefier_issues", run_id = if (rv$otu_n) bid("otu", 1, "run") else "",
                                                 lib_table = if (rv$lib_n) bid("lib", 1, "file") else "", ""))
  })

  # ------------------------------------------------------------ outputs
  output$runs_list <- renderUI({
    if (!length(rv$runs)) return(help_text("Nothing yet."))
    rows <- rev(rv$runs)
    tags$table(class = "table table-sm runs",
               tags$thead(tags$tr(tags$th("Time"), tags$th("Tool"), tags$th("Result"), tags$th("Files"))),
               tags$tbody(lapply(rows, function(r) tags$tr(
                 tags$td(r$time), tags$td(r$label),
                 tags$td(if (r$ok) tags$span(class = "badge text-bg-success", "finished") else tags$span(class = "badge text-bg-danger", "stopped")),
                 tags$td(lapply(c(r$outputs, list(log = file.path(r$dir, "run_log.txt"))), function(p)
                   tags$span(class = "out-link", file_link(p))))))))
  })
  output$download_all <- downloadHandler(
    filename = function() paste0("FAIRe_tools_", format(Sys.time(), "%Y%m%d_%H%M"), ".zip"),
    content = function(file) {
      old <- setwd(sd); on.exit(setwd(old))
      parts <- intersect(c("runs", "files", "project_values.tsv"), list.files("."))
      zip::zip(file, parts, recurse = TRUE)
    })
  observeEvent(input$clear_session, {
    showModal(modalDialog(
      "This removes your files and everything the tools wrote in this session.",
      title = "Start again?", easyClose = TRUE,
      footer = tagList(modalButton("Cancel"), actionButton("confirm_clear", "Start again", class = "btn-danger"))))
  })
  observeEvent(input$confirm_clear, {
    removeModal()
    unlink(file.path(sd, c("runs", "files", "edna2obis_tables", "project_values.tsv")), recursive = TRUE)
    rv$files <- character(); rv$workbook <- NULL; rv$res <- list(); rv$runs <- list(); rv$identify <- NULL
    rv$map <- NULL; rv$map_args <- NULL; rv$table_replaced <- NULL; rv$profile <- NULL; rv$crosswalk <- NULL; rv$review_saved <- NULL
    rv$review_saved_d <- NULL; rv$changed <- NULL; rv$written <- NULL; rv$fixes <- list(); rv$build_done <- character()
    rv$taxa_removed <- NULL; rv$taxa_names <- ""
    rm(list = ls(fix_drafts), envir = fix_drafts)
    rv$model <- NULL; rv$model_used <- character(); rv$primers <- NULL; rv$pr_added <- FALSE; rv$md_added <- FALSE; rv$demo <- ""; rv$demo_examples <- FALSE; rv$eo_mapping <- NULL; rv$eo_changes <- NULL
    rv$pv <- data.frame(term = character(), value = character(), assay = character()); rv$pv_own <- character()
    rv$md_prov <- rv$md_prov[0, , drop = FALSE]
    rv$otu_n <- 1; rv$lib_n <- 1; rv$amp_n <- 0; rv$block_version <- rv$block_version + 1
  })
}

shinyApp(ui, server)
