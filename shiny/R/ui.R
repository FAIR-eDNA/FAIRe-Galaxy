# The pages of the app. Each tool's form follows its Galaxy wrapper, with the same choices.

SAMPLE_TYPES <- c("Water" = "Water", "Soil" = "Soil", "Sediment" = "Sediment", "Air" = "Air",
                  "Host-associated" = "HostAssociated", "Microbial mat or biofilm" = "MicrobialMatBiofilm",
                  "Symbiont-associated" = "SymbiontAssociated")
REQ_LEVELS <- c("Highly recommended" = "HR", "Recommended" = "R", "Optional" = "O")
ORGANISMS <- c("marine metagenome", "seawater metagenome", "freshwater metagenome", "aquatic metagenome",
               "estuary metagenome", "marine sediment metagenome", "freshwater sediment metagenome",
               "soil metagenome", "metagenome")
ENA_INSTRUMENTS <- c("Illumina MiSeq", "Illumina iSeq 100", "Illumina MiniSeq", "NextSeq 500", "NextSeq 550",
                     "NextSeq 1000", "NextSeq 2000", "Illumina NovaSeq 6000", "Illumina NovaSeq X",
                     "Illumina HiSeq 2500", "Illumina HiSeq 4000")
SRA_INSTRUMENTS <- c("Taken from the workbook" = "from_workbook", "Illumina MiSeq", "Illumina MiniSeq",
                     "Illumina iSeq 100", "NextSeq 500", "NextSeq 550", "NextSeq 1000", "NextSeq 2000",
                     "Illumina NovaSeq 6000", "Illumina NovaSeq X", "Illumina NovaSeq X Plus",
                     "Illumina HiSeq 2500", "Illumina HiSeq 4000", "MinION", "GridION", "PromethION",
                     "Sequel II", "Sequel IIe", "Revio", "Ion Torrent S5", "Element AVITI", "DNBSEQ-G400")

stat_tile <- function(value, label, kind = "") div(class = paste("stat", kind), div(class = "stat-value", value),
                                                  div(class = "stat-label", label))
help_text <- function(...) tags$p(class = "help-text", ...)

# The panel beside a step for its tool's result, shown once the tool has run (output.<flag> is set by
# the server). Before that it would be an empty box that draws the eye from the step itself.
result_panel <- function(flag, ...) conditionalPanel(sprintf("output.%s", flag), class = "result-panel", card(...))
# Text and tags run together with no space between them (htmltools puts a line break, read as a space,
# between children), for a link or emphasis followed by punctuation.
inline <- function(...) HTML(paste(vapply(list(...), function(x) as.character(x), ""), collapse = ""))
step_intro <- function(...) div(class = "step-intro", ...)
# A card header that leads with the task, with the tool or FAIRe name after it, smaller
task_header <- function(task, term = NULL) tagList(tags$span(task), if (!is.null(term)) tags$span(class = "card-term", term))
# The fuller explanation of a step, folded under the one or two sentences that say what to do. A
# details element opens with the keyboard (Enter or Space on its summary) as well as the mouse.
more_about <- function(..., title = "More about this step") tags$details(class = "more-about", tags$summary(title), div(...))
run_button <- function(id, label) actionButton(id, label, class = "btn-primary run-btn", icon = icon("play"))

# Short explanations of the words the app uses, shown when the pointer rests on (or keyboard focus
# reaches) the small question mark beside a label.
GLOSSARY <- c(
  sample_table = paste("Your table of sample details: one row per sample, with columns such as the sample name, date,",
                       "place, depth and volume. The mapper proposes a FAIRe term for each of its columns."),
  data_dictionary = paste("A data dictionary or schema: a file that says what each column of your sample table holds, such as 'Days frozen: number",
                          "of days the water was frozen before filtering'. It can be a table (column name, description,",
                          "units) or a ReadMe with one line per column. It helps the mapper with unclear column names.",
                          "Leave it as None if you don't have one."),
  header_row = "The row of your table that holds the column names. Use it when a title or notes sit above them.",
  earlier_review = paste("The review sheet you saved from an earlier round of mapping this table, for example before you",
                         "added columns or samples. Your decisions are carried over: every rejection and change, and",
                         "every acceptance where the mapper still proposes the same term. You then review only the new",
                         "columns, and any whose proposed term has changed."),
  assay_type = paste("Metabarcoding: sequencing a marker gene (12S, 16S, 18S, COI ...) to see which taxa are present.",
                     "Targeted: a qPCR or ddPCR test for one species."),
  sample_types = "What was sampled (water, sediment, soil ...). It decides which FAIRe terms apply.",
  other_terms = paste("MIxS (Genomic Standards Consortium) and Darwin Core (TDWG) are the standards FAIRe builds on.",
                      "When FAIRe has no term for a column, the FAIRe guidelines ask for one of theirs before a name of",
                      "your own."),
  input_term = "One column heading of your sample table.",
  mappers_call = paste("Accept: the mapper is sure of the match. Review: a person should decide. No match: no FAIRe term",
                       "fits, so the column is kept under its own name (a user-defined field) unless you choose one."),
  decision = paste("Accept uses the proposed term. Change uses the replacement you pick. Reject keeps the column",
                   "under your own heading. Leave out drops the column from the workbook."),
  methods = paste("The methods section of your paper, report or protocol, as text or a PDF. Find primers looks in it",
                  "for primer names, citations and sequences. A PDF of scanned pages has no text to read."),
  primer_table = paste("The published primers that the names, citations and sequences in your methods are checked against,",
                       "so that primer names are written as in the literature and typos in sequences are caught. The one",
                       "built into this tool holds about 550 pairs: most from Takahashi et al. (2023, Science of the",
                       "Total Environment), plus Wilderlab's assays, the 18S V4 pairs and broad bacteria and archaea 16S",
                       "pairs. Your own table needs primer names and sequences."),
  method_details = paste("FAIRe mapper: find method details reads the methods by rules: it knows the instruments,",
                         "kits, software and reference databases in its vocabulary and the usual ways methods state a",
                         "value (40 cycles of, in 25 µL reactions, maximum expected errors = 2). It can miss values",
                         "written in other ways, and cannot tell which assay a value belongs to unless the sentence",
                         "names it, so check each value against its sentence."),
  own_primer_table = paste("Your own table of primers, for primers not in the reference table: a TSV made by FAIRe mapper:",
                           "build primer table in Galaxy, or one with the same columns (pcr_primer_name_forward,",
                           "pcr_primer_forward, pcr_primer_name_reverse, pcr_primer_reverse and so on)."),
  primer_assay = paste("The name of the assay this primer pair was used for, such as Fish16S or Euk18S. It starts as",
                       "the reference table's name for the pair; change it to the name you want to keep. e. Write",
                       "the workbook uses the same names for the OTU tables and libraries. For a pair used in several",
                       "assays, give their names separated by commas."),
  project_values = paste("FAIRe terms with one value for the whole project, or for each assay: the primers, target gene,",
                         "extraction kit, sequencing platform, reference database and so on. They go in projectMetadata."),
  assay = paste("A name for one PCR assay, such as Fish16S or Euk18S. It links the project values, OTU tables and",
                "libraries of that assay."),
  otu_table = paste("Read counts: one row per sequence (OTU or ASV) or taxon, one column per sample, or the other way",
                    "round. Taxonomy can be in the same table."),
  taxonomy_table = "A table of each sequence's taxonomy (kingdom to species, or a lineage), when it is separate from the read counts.",
  sequences = paste("A FASTA file of the sequence of each OTU or ASV, with a header line starting with > before each",
                    "sequence. Choose your FASTA file here if your OTU table gives the OTU or ASV names (ASV_1, ASV_2",
                    "and so on) but not their sequences. The names in the FASTA file must match those",
                    "in the OTU table. The list shows every file named as FASTA (such as .fa or .fasta). If your FASTA",
                    "file has another ending (such as .txt) and is not listed, go back to a. Prepare your files and set its Kind",
                    "to sequences (FASTA)."),
  stage = paste("Final: the reads you report, after your curation. Raw: the reads as they came from the pipeline,",
                "before curation. FAIRe keeps each in its own pair of sheets."),
  run_id = paste("seq_run_id is mandatory for metabarcoding data. Give a short identifier for the sequencing run, using",
                 "only letters, numbers, underscores or hyphens (no spaces), so that software can read it. Each OTU",
                 "table should hold the reads of one assay from one sequencing run, because read counts can only be",
                 "compared (for example as relative read abundance) within the same run. When one assay was",
                 "sequenced in several runs, give each table its run: each is kept as its own sheet,",
                 "otuFinal_assay_run."),
  library_table = paste("A table of sequencing libraries: library names, sequence file names and checksums, such as ENA's",
                        "or NCBI's run report, or your sequencing facility's run sheet."),
  amp_table = paste("For targeted assays (qPCR, ddPCR): one row per reaction, with the sample, the assay and the Cq (or the",
                    "copies, for ddPCR), and the technical replicate and plate if you have them. The rows go to ampData,",
                    "and each sample's detected_notDetected is worked out from them: 1 when at least one reaction",
                    "amplified, 0 when none did."),
  taxon_table = paste("A table with one row per name as the workbook gives it (a column called name), and any of",
                      "scientificName, scientificNameID (a WoRMS LSID, which OBIS needs), taxonRank and kingdom to genus."),
  absences = paste("For a targeted assay, a sample where the target was not detected is a record of absence. GBIF's",
                   "guide asks for these, as a negative result of a test for one species is informative."),
  crosswalk = paste("The record of which column of your table goes to which FAIRe term. The review sheet is the version",
                    "to fill in; the SSSOM table is the same record in a standard format for term mappings."),
  review_sheet = paste("An Excel workbook with one row per column of your sample table, with the proposed term and the",
                       "mapper's call. You choose Accept, Reject, Change or Leave out for each row."),
  utc_offset = paste("How far local time is ahead of (+) or behind (-) UTC where the samples were taken, such as +10:00",
                     "for Australian Eastern Standard Time. Used to give times of collection in local time."),
  curated_column = paste("A column of the OTU table giving each ASV's taxon name after your own checking and curation,",
                         "for example a corrected species name or a label such as Diaphus Sp1, where it differs from the",
                         "name the classifier assigned. The app does not curate: it uses your names. Every ASV goes in",
                         "the raw tables; the final tables hold the ASVs with a curated name, with the reads of each",
                         "name summed under its most abundant ASV."),
  lineage = "The column of the lineage to use when the table has more than one (from SILVA and PR2, say).",
  layout = "How the read counts are laid out: samples as columns, samples as rows, or one row per sample and OTU.",
  sample_type_other = "This option will include all the sample-type-specific fields in the output.",
  user_fields_project = paste("Names of fields you would like in projectMetadata that are not in the FAIRe checklist.",
                              "They are added at the end of projectMetadata. You can add several fields by separating",
                              "their names with commas, for example funder, permit_number."),
  user_fields_sample = paste("Names of fields you would like in sampleMetadata that are not in the FAIRe checklist.",
                             "They are added at the end of sampleMetadata. You can add several fields by separating",
                             "their names with commas, for example plot_id, burn_age."),
  user_fields_run = paste("Names of fields you would like in experimentRunMetadata that are not in the FAIRe checklist.",
                          "They are added at the end of experimentRunMetadata. You can add several fields by separating",
                          "their names with commas, for example flowcell_lot, operator. Only metabarcoding templates",
                          "have an experimentRunMetadata."),
  date_order = paste("Dates such as 06/09/2017 can be read as 6 September or June 9. Tell the app which way round",
                     "your table writes them. Dates with the year first (2017-09-06 or 2017/09/06), and columns with a",
                     "day above 12, can only be read one way and are read without asking."),
  more_for_table = paste("Most OTU tables need nothing here, because the app works these settings out from the table",
                         "itself. Use them when it could not, for example when the taxonomy or the sequences are kept in a",
                         "separate file, when the table is an Excel workbook with several sheets, or when the app",
                         "misread how the read counts are laid out."),
  file_kind = paste("What the file seems to be, from its layout, column names and values. If it is wrong, choose the",
                    "right kind: the app then offers the file in the right places."),
  req_levels = paste("FAIRe gives each term a requirement level: Mandatory (M), Highly recommended (HR), Recommended (R)",
                     "or Optional (O). Mandatory terms are always written; tick the other levels to include their empty",
                     "columns too, ready to fill in."),
  biosample = paste("NCBI's record of one biological sample. Each sample gets a BioSample accession (SAMN...), which",
                    "its sequencing runs in the SRA then refer to."),
  webin_centre = paste("The centre name registered with your ENA Webin submission account, such as CSIRO. ENA checks",
                       "it against the account, so give it exactly as registered."),
  ipt = paste("The Integrated Publishing Toolkit: the software GBIF and OBIS nodes run to publish datasets. You upload",
              "the Darwin Core archive to an IPT, which publishes it."),
  emof = paste("Extended Measurement Or Fact: a Darwin Core extension that holds measurements and facts about each",
               "occurrence or event, such as the sequencing details of each run."),
  location_id = paste("The fields of sampleMetadata whose values, joined, name a sampling location, so that samples",
                      "from the same place share a locationID."),
  manifest = paste("A table that tells QIIME 2 where each sample's fastq files are, so it can import the reads."),
  checklist_version = paste("The version of the FAIRe checklist the workbook follows. FAIRe-fier reads it from checkls_ver",
                            "in projectMetadata unless you choose one.")
)

# Each kind of file identify reports, and where it goes in this app.
KIND_PLACE <- c(
  "sample table" = "b. Map sample information: Sample table",
  "OTU or ASV table" = "e. DNA results and the workbook: OTU or ASV table",
  "taxonomy table" = paste("e. DNA results and the workbook: Taxonomy table (under More settings for this table); or, with a name column,",
                           "the Convert page, GBIF and OBIS (presence and absence): Taxon table"),
  "library table" = "e. DNA results and the workbook: Library table",
  "qPCR results" = "e. DNA results and the workbook: qPCR or ddPCR results",
  "crosswalk" = "c. Review the matches: Review in Excel instead, or Use a crosswalk you edited yourself",
  "data dictionary" = "b. Map sample information: Data dictionary",
  "project values" = "d. Methods and project information: Or load a table of values",
  "primer table" = "d. Methods and project information, 1. Find the primers: My own primer table",
  "sequences (FASTA)" = "e. DNA results and the workbook: Sequences of this table (under More settings for this table)",
  "text" = "d. Methods and project information: Your methods (text or PDF)",
  "not recognised" = "Check the file: its column names may be below a title (set the header row) or on another sheet.")

# A label with a question mark beside it that explains the term on hover or focus.
# `extra` adds a sentence to the glossary's note, such as a demonstration's note on its own value
term_label <- function(label, key, extra = NULL) {
  tags$span(label, " ", bslib::tooltip(
    tags$span(class = "term-help", tabindex = "0", role = "button", `aria-label` = paste("What is", label), icon("circle-question")),
    paste(c(GLOSSARY[[key]], extra), collapse = " "), placement = "right"))
}

# The sample types to tick, ending with Other (all the sample-type-specific fields), as in FAIRe-ator.
sample_type_input <- function(id, label, selected = "Water") {
  checkboxGroupInput(id, label, inline = TRUE, selected = selected,
                     choiceNames = c(as.list(names(SAMPLE_TYPES)), list(term_label("Other", "sample_type_other"))),
                     choiceValues = c(unname(SAMPLE_TYPES), "other"))
}

workbook_picker <- function(id) tagList(uiOutput(paste0(id, "_ui")), uiOutput(paste0(id, "_stale")))

# The five kinds of information a FAIRe dataset needs, each with the forms it can come in.
need_item <- function(icon_name, title, what, forms) {
  div(class = "need", tags$span(class = "need-icon", icon(icon_name)),
      tags$div(tags$b(paste0(title, ":")), what, tags$span(class = "need-forms", forms)))
}
needs_block <- function() {
  div(class = "needs",
      tags$p("Five kinds of information, in whatever form you already have them. The tools read your files as",
             "they are and put each value into FAIRe's format."),
      div(class = "needs-list",
          need_item("vials", "Sample details", "where and when each sample was collected, and which are controls.",
                    "Your own spreadsheet, in any layout."),
          need_item("file-lines", "Methods", "how the samples were processed, including the primers.",
                    "A paper's methods, a report or a ReadMe, as text or PDF."),
          need_item("table-cells", "OTU or ASV tables and taxonomy",
                    "the reads of each OTU or ASV in each sample, and the taxon assigned to each.",
                    "As your pipeline wrote them."),
          need_item("list-check", "Library and run details",
                    "which library and sequencing run each sample's reads came from.",
                    "A sample sheet from your sequencing facility, or an ENA or SRA run report."),
          need_item("circle-info", "About the project", "a project ID, the people involved and a contact email.",
                    "Typed into the app, or a small table.")),
      help_text("The demonstration data has an example of each."))
}

start_page <- function() {
  nav_panel(
    "Start", icon = icon("house"),
    layout_columns(
      col_widths = c(7, 5),
      card(
        card_header("The FAIRe tools"),
        uiOutput("update_notice"),
        div(class = "start-hero",
            tags$img(src = "logo_large.png", alt = "", class = "start-logo"),
            tags$p("This app brings together the tools for making environmental DNA (eDNA) data FAIR: Findable,",
                   "Accessible, Interoperable and Reusable. It runs the same scripts as the FAIRe tools in the",
                   "Galaxy Australia eDNA Lab, on your own computer, so you can try them on your data before",
                   "you submit anything.")),
        tags$h5("Where to start"),
        tags$ul(
          class = "start-ways",
          tags$li(HTML("<b>If you have a sample table in your own format</b>, build the workbook from your own tables",
                       "with the <b>FAIRe mapper</b>: your sample table, methods and OTU or qPCR results."),
                  tags$br(), actionLink("start_mapper", "Start the FAIRe mapper", icon = icon("arrow-right"))),
          tags$li(HTML("<b>If you already have a FAIRe workbook</b>, add it to Your files and check it."),
                  tags$br(), actionLink("start_check", "Go to the Check page", icon = icon("arrow-right"))),
          tags$li(HTML("<b>If you have no metadata yet</b>, or are planning a study, make a blank template with",
                       "<b>FAIRe-ator</b> to fill in."),
                  tags$br(), actionLink("start_faireator", "Make a blank template", icon = icon("arrow-right")))),
        help_text("The bar across the top shows the seven steps from your files to a checked workbook and its",
                  "conversions, and where you are. The Next step box, on the left, says what to do next. You can",
                  "open any step at any time."),
        more_about(title = "What you'll need", needs_block(),
                   tags$p("You make a metadata workbook in the FAIRe format, check it, and then convert it for the place",
                          "where your data are going: a sequence archive (NCBI or ENA), a biodiversity database (GBIF or",
                          "OBIS), or an analysis in QIIME 2.")),
        help_text(HTML(paste(
          "The files you add stay on this computer. Each tool run gets its own folder, listed under <em>Outputs</em>.",
          "Everything is deleted when you close the app, or reload or close this page, so download what you want to",
          "keep from <em>Outputs</em> first. While you have files or results, the browser asks before leaving the page.")))
      ),
      card(
        card_header("Try it with the demonstration data"),
        tags$p("Three published eDNA datasets, from the fullest to the least a dataset needs. They are for trying",
               "the tools, not for ecological analysis."),
        radioButtons("demo_choice", NULL, width = "100%", choiceValues = names(DEMOS),
                     choiceNames = unname(lapply(DEMOS, function(d) tags$span(tags$b(d$title), tags$br(),
                                                                                tags$small(class = "text-muted", d$blurb))))),
        actionButton("load_demo", "Load the demonstration data", icon = icon("flask"), class = "btn-success"),
        help_text("Loading a demonstration adds its files to Your files and fills in the forms for them, so",
                  "you can follow each step through to a FAIRe metadata workbook. You still press",
                  "each tool's button yourself, in order, and you do the review of the mapping."),
        uiOutput("demo_status"),
        tags$hr(),
        tags$h6("Set-up check"),
        uiOutput("setup_table"),
        help_text("If something is missing, close the app, run setup.R and start it again.")
      )
    )
  )
}

faireator_panel <- function() {
  nav_panel(
    "Make a blank template (FAIRe-ator)", value = "FAIRe-ator: a blank template",
    layout_columns(
      col_widths = c(5, 7),
      card(
        card_header(task_header("Make a blank FAIRe template", "FAIRe-ator")),
        step_intro("FAIRe-ator makes an Excel template for your study, with the fields that suit your assay",
                   "type and sample types. You fill it in outside the app, then add it to your files and check",
                   "it with FAIRe-fier."),
        textInput("fa_project_id", "Project ID", placeholder = "for example SEA-MES_eDNA"),
        help_text("A short identifier with no spaces. It is used in file names."),
        radioButtons("fa_assay_type", "Assay type",
                     c("Metabarcoding" = "metabarcoding", "Targeted (qPCR or ddPCR detection of particular taxa)" = "targeted")),
        textInput("fa_assay_name", "Assay name(s)", placeholder = "for example MiFish, 16SFish"),
        help_text("Short names with no spaces, separated by commas. Each assay gets its own column in projectMetadata."),
        sample_type_input("fa_sample_type", "Sample type(s)"),
        checkboxGroupInput("fa_req_lev", "Fields to include as well as the mandatory ones", REQ_LEVELS,
                           selected = REQ_LEVELS, inline = TRUE),
        textInput("fa_project_fields", term_label("User-defined projectMetadata fields (optional)", "user_fields_project"),
                  placeholder = "for example funder"),
        textInput("fa_sample_fields", term_label("User-defined sampleMetadata fields (optional)", "user_fields_sample"),
                  placeholder = "for example plot_id, burn_age"),
        conditionalPanel("input.fa_assay_type == 'metabarcoding'",
          textInput("fa_run_fields", term_label("User-defined experimentRunMetadata fields (optional)", "user_fields_run"),
                    placeholder = "for example flowcell_lot, operator")),
        run_button("run_faireator", "Make the template")
      ),
      result_panel("has_faireator", card_header("Result"), uiOutput("faireator_result"))
    )
  )
}

mapper_panel <- function() {
  nav_panel(
    "Build from your own tables (FAIRe mapper)", value = "FAIRe mapper: from your own tables",
    navset_pill_list(
      id = "mapper_steps", widths = c(2, 10), well = FALSE,
      nav_panel(
        "a. Prepare your files", value = "a. Your files",
        card(
          card_header(task_header("Prepare your files", "identify what each file is")),
          step_intro("Add every file you have for the dataset to ", tags$em("Your files"), ", on the left, then",
                     " identify them. Check the kind found for each file, and choose the right one where it is wrong."),
          more_about(
            title = "What each kind of file is",
            help_text("The app looks at each file and says what it seems to be and which step it goes to. Here is",
                      "what each kind holds:"),
          tags$ul(
            class = "help-text kind-help",
            tags$li(tags$b("Sample table:"), " the spreadsheet you keep for your samples, with one row per sample",
                    " or filter and columns such as site, date, coordinates, depth, volume filtered and which",
                    " samples are controls."),
            tags$li(tags$b("OTU or ASV table:"), " the number of reads of each OTU, ASV or taxon in each sample. A",
                    " table of reads summed per taxon is usually a final (curated) table."),
            tags$li(tags$b("Taxonomy table:"), " the taxon assigned to each OTU or ASV, in rank columns (Kingdom,",
                    " Phylum and so on) or as a lineage, with no read counts."),
            tags$li(tags$b("Library table:"), " one row per sequencing library or run, such as a run report from",
                    " ENA or the SRA, or a sheet naming each sample's sequence files."),
            tags$li(tags$b("Sequences (FASTA):"), " the OTU or ASV sequences, each after a line starting with >."),
            tags$li(tags$b("Methods or ReadMe:"), " text or a PDF describing how the samples were collected and",
                    " processed. A PDF of scanned pages has no text the tools can read.")),
          help_text("Reads per OTU, ASV or taxon, and taxon assignments, go in separately as OTU and taxonomy",
                    "tables, even if you keep them in the same spreadsheet.")),
          run_button("run_identify", "Identify my files"),
          uiOutput("identify_result")
        )
      ),
      nav_panel(
        "b. Map sample information", value = "b. Propose a mapping",
        layout_columns(
          col_widths = c(4, 8),
          card(
            card_header(task_header("Map your sample information", "FAIRe mapper: propose mapping")),
            step_intro("Choose your sample table and say what kind of study it is. The mapper proposes a FAIRe",
                       "term for each column, for you to review in c."),
            more_about(HTML(paste(
              "You map the sample table only, once. Your other files need no mapping: the methods go in at",
              "<em>d. Methods and project information</em>, and the OTU, taxonomy and library tables at",
              "<em>e. DNA results and the workbook</em>. The assay type and sample types decide which FAIRe",
              "terms apply to your samples."))),
            uiOutput("map_table_ui"),
            uiOutput("map_sheet_ui"),
            radioButtons("map_assay_type", term_label("Assay type", "assay_type"), c("Metabarcoding" = "metabarcoding",
                                                           "Targeted" = "targeted"), inline = TRUE),
            sample_type_input("map_sample_types", term_label("Sample types", "sample_types")),
            # Settings that are usually right as they are, folded away with a line saying how they are set
            accordion(
              id = "map_more", open = FALSE, class = "map-more",
              accordion_panel(
                "Table-reading settings and previous mappings", value = "settings", icon = icon("sliders"),
                tags$h6(class = "group-head", "Reading the table"),
                numericInput("map_header_row", term_label("Row holding the column headers", "header_row"), 1, min = 1, max = 50),
                help_text("Change this when the sheet has a title or notes above the headers. Comment lines",
                          "starting with # (as in NCBI and ENA submission sheets) are skipped without it."),
                tags$h6(class = "group-head", "Dates and times in your table"),
                help_text("Used when the workbook is built, in e."),
                selectInput("ap_date_order", term_label("How your table writes dates such as 06/09/2017", "date_order"),
                            c("Not sure: stop and ask me" = "stop", "Day first: 6 September 2017 (as in Australia)" = "dmy",
                              "Month first: June 9, 2017 (as in the USA)" = "mdy")),
                textInput("ap_utc_offset", term_label("UTC offset of the times of collection (optional)", "utc_offset"), placeholder = "for example +10:00"),
                help_text("When the table gives the time of collection in its own column, the time is joined to its",
                          "date in eventDate, in local time. Give the offset of local time from UTC, such as +10:00",
                          "for Australian Eastern Standard Time; times the column name says are UTC are converted to",
                          "local time with it."),
                tags$h6(class = "group-head", "Help for the mapper"),
                uiOutput("map_dictionary_ui"),
                checkboxInput("map_other_terms", term_label("Suggest MIxS or Darwin Core terms for columns with no FAIRe term", "other_terms"), TRUE),
                help_text("The FAIRe guidelines ask for a MIxS or Darwin Core term, where one exists, before a name of",
                          "your own. These suggestions are always for review."),
                tags$h6(class = "group-head", "Mapping this table again?"),
                uiOutput("map_earlier_ui"))),
            uiOutput("map_settings_summary"),
            run_button("run_map", "Propose a mapping for the information in your sample table")
          ),
          result_panel("has_map", card_header("Proposed mapping"), uiOutput("map_result"))
        )
      ),
      nav_panel(
        "c. Review the matches", value = "c. Review the mapping",
        card(
          card_header(task_header("Review the matches", "the review sheet")),
          step_intro("Check the uncertain matches below. For each one, accept the proposed FAIRe term, choose a",
                     "better term, or keep the original column name. Then save the review."),
          more_about(
            title = "How reviewing works",
            tags$p("Each row is one column of your sample table: your column and some of its values, the FAIRe term",
                   "the mapper proposes with its score (0 to 1), the mapper's call, and the evidence for it (the",
                   "mapper's reasoning). Your decision is the last part:"),
            tags$ul(
              tags$li(tags$b("Accept"), " uses the proposed term. The mapper's own accepted matches have Accept already."),
              tags$li(tags$b("Change"), " uses a better term: pick it as the replacement, where the best candidates for",
                      " the column come first. Choosing a replacement sets the decision to Change."),
              tags$li(tags$b("Reject"), " keeps the column under its own name, as a user-defined field."),
              tags$li(tags$b("Leave out"), " drops the column from the workbook: use it for a column you don't want to",
                      " share, as a FAIRe term or under its own name."),
              tags$li(tags$b("No decision"), " follows the mapper's call: its accepted matches are used, and a column",
                      " for review or with no match is kept under its own name, as for Reject.")),
            tags$p("A MIxS or Darwin Core term is used by accepting it, or by choosing it as the replacement.",
                   "The uncertain rows come first. The",
                   "high-confidence matches the mapper accepted, and any decisions carried over from an earlier",
                   "review, follow in folds of their own: open them to see what the mapper did, and change any",
                   "that is wrong. Save the review at the top or the bottom; the workbook is built from the saved",
                   "review.")),
          uiOutput("review_toolbar"),
          uiOutput("review_saved"),
          uiOutput("review_table")
        ),
        accordion(
          open = FALSE,
          accordion_panel(
            "Ask a language model about the columns for review (optional)", icon = icon("robot"),
            help_text("A model can suggest a term for each column for review. It only chooses from the candidates",
                      "the mapper offers, and its answers are only suggestions: you still choose and save. Every",
                      "step of the mapper works without one."),
            help_text("The column headers, a few example values from each column for review and the candidate terms",
                      "are sent to the service you choose. Use ", tags$em("Preview"), " to see exactly what would be sent."),
            layout_columns(
              col_widths = c(3, 3, 6),
              selectInput("model_api", "Service", c("Anthropic (Claude)" = "anthropic",
                                                    "OpenAI-compatible service" = "openai")),
              textInput("model_name", "Model (optional)", placeholder = "the tool's default"),
              textInput("model_url", "Address of the service (optional)", placeholder = "the provider's public address")),
            passwordInput("model_key", "API key", placeholder = "kept in memory for this run only"),
            help_text("The key goes to the tool through its environment, as in Galaxy, and is never written to a file.",
                      "If you started the app with ANTHROPIC_API_KEY or OPENAI_API_KEY set, leave this empty."),
            div(class = "btn-row",
                actionButton("run_model_preview", "Preview what would be sent", icon = icon("eye")),
                actionButton("run_model", "Ask the model", icon = icon("paper-plane"), class = "btn-primary")),
            uiOutput("model_result")
          ),
          accordion_panel(
            "Use a crosswalk you edited yourself (SSSOM)", icon = icon("file-pen"),
            help_text("If you work with the crosswalk (an SSSOM table) instead of the review sheet, you can edit it in",
                      "a spreadsheet and add it to your files. Set predicate_id to skos:exactMatch to confirm a row,",
                      "change object_label and object_id (FAIRe:term) to change its term, and delete a row to leave a",
                      "column unmatched."),
            uiOutput("own_crosswalk_ui"),
            actionButton("use_own_crosswalk", "Use this crosswalk", icon = icon("check"))
          )
        )
      ),
      nav_panel(
        "d. Methods and project information", value = "d. Methods and project values",
        layout_columns(
          col_widths = c(6, 6),
          card(
            card_header(task_header("Your methods", "find primers and find method details")),
            step_intro("Open each step below in turn: find the primers first, then the other method details. What",
                       "you keep goes into the project information, on the right."),
            more_about(
              "Most values for the whole project come from your methods (text or PDF). The primers come first",
              "because the assay name you give each pair is used in step 2. Step 2 finds the other method details,",
              "such as the filters, extraction kit, PCR conditions, sequencing kit, software and reference",
              "databases. Both steps propose values for you to check. Last, in step 3, check the values and give",
              "what is still missing."),
            conditionalPanel("input.pr_mode == 'text' || [].concat(input.methods_steps || []).indexOf('details') >= 0",
                             uiOutput("pr_texts_ui")),
            uiOutput("pr_texts_open"),
            accordion(
              id = "methods_steps", multiple = FALSE, open = FALSE, class = "method-steps",
              accordion_panel(
                "1. Find the primers", value = "primers",
                radioButtons("pr_mode", "Look for primers in", c("My methods" = "text", "Names or citations I type" = "names"),
                             inline = TRUE),
                conditionalPanel("input.pr_mode == 'names'",
                                 textAreaInput("pr_names", "Names or citations, one per line", rows = 4,
                                               placeholder = "MiFish-U\nLeray et al. 2013"),
                                 textInput("pr_gene", "Only primers for this gene (optional)", placeholder = "for example 12S")),
                radioButtons("pr_source", term_label("Reference table of primers to check against", "primer_table"),
                             c("The reference table built into this tool" = "bundled",
                               "The reference table and my own" = "both",
                               "My own table only" = "own")),
                help_text("Checking against a reference table keeps primer names the same as in the literature and",
                          "catches typos in sequences. The one built into this tool holds about 550 published primer",
                          "pairs, most from Takahashi et al. (2023) and Wilderlab's assays. Add your own table if your",
                          "primers are not in it."),
                conditionalPanel("input.pr_source != 'bundled'", uiOutput("pr_own_ui")),
                run_button("run_primers", "Find primers"),
                uiOutput("primers_result"),
                tags$p(class = "next-step", inline("When you have added the primer pair for each assay, go on to ",
                                                   actionLink("goto_details", "2. Find the other method details"), "."))
              ),
              accordion_panel(
                "2. Find the other method details", value = "details",
                help_text("Reads your methods for the filtration, extraction, PCR, sequencing and bioinformatics, and",
                          "proposes a FAIRe value for each term it recognises, with a snippet of text from the source so",
                          "that you can check it."),
                uiOutput("md_assay_type_ui"),
                run_button("run_details", "Find method details"),
                uiOutput("details_result"),
                tags$p(class = "next-step", "When you have added the values that fit, go on to step 3, on the right.")
              )
            )
          ),
          card(
            class = "step-card",
            card_header(task_header(term_label("3. Check the project information and add what is missing", "project_values"),
                                    "projectMetadata")),
            step_intro("Check the values you kept in steps 1 and 2, then give the mandatory terms still missing."),
            more_about(
              "Some FAIRe fields hold one value for the whole project or for each assay: the primers, the",
              "extraction kit, the sequencing platform, the reference database and so on. The values here are",
              "written to projectMetadata. Add a value by hand, further down, gives any other term. Leave the",
              "assay empty for a value that applies to every assay."),
            uiOutput("pv_missing"),
            DTOutput("pv_table", fill = FALSE),
            div(class = "btn-row",
                actionButton("pv_delete", "Delete the selected rows", icon = icon("trash")),
                downloadButton("pv_download", "Download as a table")),
            uiOutput("pv_applies"),
            accordion(
              id = "pv_more", open = FALSE, class = "pv-more",
              accordion_panel(
                "Add a value by hand", icon = icon("plus"),
            radioButtons("pv_section", "Offer the FAIRe terms for",
                         c("PCR and primers" = "PCR", "Library preparation and sequencing" = "Library preparation sequencing",
                           "Bioinformatics" = "Bioinformatics", "The project" = "Project", "Data management" = "Data management",
                           "Targeted assays (qPCR, ddPCR)" = "Targeted assay detection", "All" = "all"),
                         inline = TRUE),
            selectizeInput("pv_term", "FAIRe term", choices = NULL, width = "100%",
                           options = list(placeholder = "type to search")),
            layout_columns(
              col_widths = c(8, 4),
              textInput("pv_value", "Value", width = "100%"), uiOutput("pv_list"),
              textInput("pv_assay", "Assay (optional)", width = "100%", placeholder = "every assay, or names separated by commas")),
            actionButton("pv_add", "Add", icon = icon("plus"))),
              accordion_panel(
                "Rename an assay", icon = icon("pen"),
            help_text("Renames the assay in every row here. e. DNA results and the workbook uses the new name."),
            layout_columns(
              col_widths = c(5, 5, 2),
              selectInput("pv_rename_from", "Assay", choices = NULL, width = "100%"),
              textInput("pv_rename_to", "New name", width = "100%", placeholder = "for example LerayCOI"),
              div(class = "pt-4", actionButton("pv_rename", "Rename")))),
            accordion_panel(
                "Load a table of values", icon = icon("file-import"),
            help_text("A table with the columns term, value and (optionally) assay, or a review sheet from find",
                      "method details that you filled in with Excel, from your files. Its values are added to these."),
            uiOutput("pv_file_ui"),
            actionButton("pv_load", "Load these values", icon = icon("file-import")))),
            tags$p(class = "next-step", inline("When you have added what you can, go on to ",
                                               actionLink("goto_write", "e. DNA results and the workbook"), "."))
          )
        )
      ),
      nav_panel(
        "e. DNA results and the workbook", value = "e. Write the workbook",
        card(
          class = "step-card",
          card_header("1. Check what goes into the workbook"),
          step_intro("Your FAIRe workbook joins what you have given so far to your DNA results. Check each box",
                     "below, then add your DNA results in step 2 and build the workbook."),
          uiOutput("e_flow")),
        layout_columns(
          col_widths = c(5, 7),
          div(
            # Metabarcoding: OTU tables and experimentRunMetadata. Targeted: qPCR or ddPCR results. As chosen in b.
            conditionalPanel("input.map_assay_type != 'targeted'",
            card(
              class = "step-card",
              # "Check" when tables are already chosen (by a demonstration, say), "Add" when none is
              card_header(uiOutput("otu_head", inline = TRUE)),
              uiOutput("otu_intro"),
              more_about(
                "An OTU or ASV table holds your DNA results: each sequence found (an OTU or ASV), its number of",
                "reads in each sample and, usually, its taxonomy. The workbook writes the reads to otuFinal and the",
                "taxonomy to taxaFinal (or otuRaw and taxaRaw). Give one block for each table, from the files added",
                "in a. Prepare your files. Final reads are those you report, after filtering and curation. If the",
                "taxonomy is in a separate file, choose it under More settings for this table."),
              div(class = "e-check", icon("magnifying-glass"), tags$b(" Check: "),
                  "the reads are linked to your samples by name, so the sample names in each table must be those in",
                  "your sample table. After writing, the mapper's notes on the right warn of any that are not."),
              uiOutput("otu_blocks"),
              div(class = "btn-row",
                  actionButton("otu_add", "Add an OTU table", icon = icon("plus"), class = "btn-sm"),
                  actionButton("otu_remove", "Remove the last", icon = icon("minus"), class = "btn-sm"))
            ),
            card(
              class = "step-card",
              card_header(task_header(term_label("3. Sequencing libraries and runs (optional)", "library_table"),
                                      "experimentRunMetadata")),
              help_text("A run report or library sheet lists each sequencing library and its files. The NCBI and ENA",
                        "conversions need it; leave this step out if you have none."),
              more_about(
                "experimentRunMetadata describes each sequencing library: its name, its sequence files and their",
                "checksums. The conversions for NCBI and ENA build their run tables from it. Give a file that lists",
                "your libraries, such as the run report you can download from ENA or NCBI for your project, or your",
                "sequencing facility's run sheet. Each row should be one library in the FAIRe sense: one amplicon of",
                "one sample, with its own index sequences (MIDs)."),
              uiOutput("lib_blocks"),
              div(class = "btn-row",
                  actionButton("lib_add", "Add a run report or library table", icon = icon("plus"), class = "btn-sm"),
                  actionButton("lib_remove", "Remove the last", icon = icon("minus"), class = "btn-sm"))
            )),
            conditionalPanel("input.map_assay_type == 'targeted'",
            card(
              class = "step-card",
              card_header(uiOutput("amp_head", inline = TRUE)),
              uiOutput("amp_intro"),
              help_text("One row per reaction: the sample, the assay and the Cq, or the copies for ddPCR. The",
                        "reactions go to ampData, and each sample's detected_notDetected is worked out from them",
                        "where your sample table gives none. Give the assay names as they are in this table."),
              uiOutput("amp_blocks"),
              div(class = "btn-row",
                  actionButton("amp_add", "Add a results table", icon = icon("plus"), class = "btn-sm"),
                  actionButton("amp_remove", "Remove the last", icon = icon("minus"), class = "btn-sm"))
            )),
            card(
              class = "step-card",
              card_header(conditionalPanel("input.map_assay_type == 'targeted'", "3. Build the workbook"),
                          conditionalPanel("input.map_assay_type != 'targeted'", "4. Build the workbook")),
              help_text("Builds your FAIRe workbook from all of the above. It appears on the right, with the",
                        "mapper's notes on what it wrote: read them, then check the workbook on the Check page."),
              accordion(
                open = FALSE,
                accordion_panel(
                  "What to write (optional settings)", icon = icon("sliders"),
                  checkboxGroupInput("ap_req_lev", term_label("Fields to include as well as the mandatory ones", "req_levels"),
                                     REQ_LEVELS, selected = REQ_LEVELS, inline = TRUE),
                  checkboxInput("ap_include_review", "Also write the matches still for review (rows with no decision)", FALSE),
                  help_text("For a first draft only. Matches for Mandatory and commonly confused terms are still left out",
                            "until you decide them, and the workbook's README and log say it is a draft."),
                  checkboxInput("ap_drop_unmapped", "Leave out columns not matched to a FAIRe term", FALSE))),
              run_button("run_apply", "Build the FAIRe workbook"))
          ),
          result_panel("has_apply", card_header("The workbook"), uiOutput("apply_result"), wb_preview_ui("apply_preview"))
        )
      )
    )
  )
}

check_page <- function() {
  nav_panel(
    "Check", value = "2. Check", icon = icon("clipboard-check"),
    layout_columns(
      col_widths = c(4, 8),
      card(
        card_header(task_header("Check the workbook", "FAIRe-fier")),
        step_intro("FAIRe-fier checks that every mandatory field has a value and that values are in the right format."),
        more_about(
          "It lists missing mandatory fields and values in the wrong format, and suggests corrections. If it finds",
          "problems it returns a workbook with a list of the errors and warnings and a copy of each problem sheet,",
          "with those cells highlighted: red for errors and yellow for warnings. Correct them, in the app (then build",
          "the workbook again) or in the workbook itself (then add it to your files), and check it again until it",
          "passes. A pass means the format and the required fields are right, not that the values are: those rest",
          "on your review of the mapping and the method details."),
        workbook_picker("ck_wb"),
        selectInput("ck_version", term_label("FAIRe checklist version", "checklist_version"),
                    c("Read it from the workbook" = "auto", "v1.0.2", "v1.0")),
        run_button("run_fairefier", "Check the workbook")
      ),
      result_panel("has_fairefier", card_header("Result"), uiOutput("fairefier_result"))
    ),
    layout_columns(
      col_widths = c(4, 8),
      card(
        card_header(task_header("Look over the data", "Sense check")),
        step_intro("The sense check draws the workbook's data in a few pictures and lists what looks wrong."),
        more_about(
          "FAIRe-fier checks the format; the sense check asks whether the data look right. It maps the samples,",
          "counts them by date, shows the reads per sample, the controls with reads, what was detected and, for",
          "qPCR, the Cq values, and flags samples plotted on land, dates in the future, reads in negative controls",
          "and Cq values above the cycles run. It is drawn each time a workbook is checked; the button draws it again.",
          "It checks the workbook chosen above. The page opens in any browser,",
          "and printing it gives the PDF; the PDF is also written when WeasyPrint is installed."),
        run_button("run_sense_check", "Draw it again")
      ),
      result_panel("has_sense_check", card_header("Sense check"), uiOutput("sense_check_result"))
    )
  )
}

convert_page <- function() {
  nav_panel(
    "Convert", value = "3. Convert", icon = icon("right-left"),
    card(
      class = "convert-top",
      layout_columns(
        col_widths = c(5, 7),
        workbook_picker("cv_wb"),
        div(class = "convert-guide",
            help_text("Converting is optional. Open the tab for where the data is going, fill in that tab only and",
                      "press its button; the others can be left alone. Each writes files that you then upload yourself."),
            help_text("The table below says whether the workbook has what each one needs. Each tab says what to add",
                      "when it does not."))),
      uiOutput("cv_readiness_table"),
      uiOutput("cv_mandatory_warning")
    ),
    navset_card_tab(
      id = "cv_tabs",
      nav_panel(
        "NCBI",
        layout_columns(
          col_widths = c(6, 6),
          div(
            tags$h5("FAIRe2NCBI: BioSample"),
            help_text("Writes the", term_label("BioSample", "biosample"), "table for the NCBI Submission Portal. You need",
                      "an NCBI account to upload it."),
            selectInput("nb_organism", "Organism for samples with none in the workbook", c(ORGANISMS, "Other" = "other")),
            conditionalPanel("input.nb_organism == 'other'", textInput("nb_organism_other", "Organism name")),
            textInput("nb_bioproject", "BioProject accession (optional)", placeholder = "PRJNA..."),
            selectInput("nb_mandatory_fill", "Empty mandatory fields",
                        c("Stop and list them" = "stop", "Fill with 'not collected'" = "not collected",
                          "Fill with 'not provided'" = "not provided", "Fill with 'not applicable'" = "not applicable",
                          "Fill with 'missing'" = "missing", "Fill with 'missing: control sample'" = "missing: control sample")),
            help_text("A fill value goes into every empty mandatory cell, for every sample, and tells NCBI why there is",
                      "no value: 'not collected' (it was not measured), 'not provided' (it exists but is not given),",
                      "'not applicable' (the field does not apply), 'missing: control sample' (a control) or 'missing'",
                      "(no reason given). Stop and list them to fill them in yourself instead."),
            selectInput("nb_associated", "Samples to include",
                        c("All samples" = "all", "Only samples not yet submitted" = "blank_only")),
            selectizeInput("nb_duplicates", "Field that tells apart samples with identical attributes (optional)", choices = NULL, multiple = FALSE, options = list(create = TRUE, placeholder = "choose from the workbook, or type")),
            help_text("NCBI refuses samples whose attributes are all the same. Name a field, such as a replicate",
                      "label, that differs between them."),
            accordion(open = FALSE, accordion_panel(
              "More options",
              checkboxInput("nb_convert_dates", "Convert eventDate values for NCBI", TRUE),
              checkboxInput("nb_mixs_units", "Add MIxS preferred units", TRUE),
              selectInput("nb_title", "sample_title", c("geo_loc_name, organism and sample_name" = "default",
                                                        "Join other BioSample columns" = "custom", "Leave empty" = "none")),
              conditionalPanel("input.nb_title == 'custom'", textInput("nb_title_columns", "BioSample columns to join")),
              selectInput("nb_extra", "Other sampleMetadata fields", c("Add all" = "all", "Add all except some" = "except",
                                                                       "Add none" = "none")),
              conditionalPanel("input.nb_extra == 'except'", selectizeInput("nb_exclude", "Fields to leave out", choices = NULL, multiple = TRUE, options = list(create = TRUE, placeholder = "choose from the workbook, or type"))))),
            uiOutput("rd_ncbi_biosample"),
            run_button("run_ncbi_biosample", "Write the BioSample table"),
            uiOutput("ncbi_biosample_result")
          ),
          div(
            tags$h5("FAIRe2NCBI: SRA"),
            help_text("Writes the SRA table. It needs experimentRunMetadata filled in, with samp_name, assay_name,",
                      "lib_id and the fastq file names. In the Submission Portal, upload the fastq files after the table."),
            selectInput("ns_runs_by", "Runs to include", c("All" = "all", "By assay" = "assay",
                                                           "By sequencing run" = "seq_run", "By library" = "lib_id")),
            conditionalPanel("input.ns_runs_by != 'all'", selectizeInput("ns_runs_values", "Which ones", choices = NULL, multiple = TRUE, options = list(create = TRUE, placeholder = "choose from the workbook, or type"))),
            selectInput("ns_associated", "Runs already submitted", c("Include them" = "all", "Only runs not yet submitted" = "blank_only")),
            selectInput("ns_instrument", "Sequencing instrument", SRA_INSTRUMENTS),
            radioButtons("ns_link", "Link runs to their BioSamples by",
                         c("Sample name (submitted together)" = "sample_name", "BioSample accessions" = "accessions"), inline = TRUE),
            conditionalPanel("input.ns_link == 'accessions'", uiOutput("ns_accessions_ui")),
            uiOutput("rd_ncbi_sra"),
            run_button("run_ncbi_sra", "Write the SRA table"),
            uiOutput("ncbi_sra_result")
          )
        )
      ),
      nav_panel(
        "ENA",
        layout_columns(
          col_widths = c(6, 6),
          div(
            tags$h5("FAIRe2ENA: samples"),
            help_text("Writes the sample XML for ENA. You submit it to ENA's Webin service yourself, and ENA returns",
                      "a receipt with the sample accessions."),
            textInput("es_center", term_label("Centre name, as registered with your Webin account", "webin_centre"), placeholder = "for example CSIRO"),
            selectInput("es_taxon", "Sample taxon", c("marine metagenome (408172)" = "408172",
                                                      "freshwater metagenome (449393)" = "449393",
                                                      "aquatic metagenome (1169740)" = "1169740", "Other" = "other")),
            conditionalPanel("input.es_taxon == 'other'", textInput("es_taxon_id", "NCBI taxon ID")),
            checkboxInput("es_convert_dates", "Convert eventDate values to a form ENA accepts", TRUE),
            uiOutput("rd_ena_sample"),
            run_button("run_ena_sample", "Write the sample XML"),
            uiOutput("ena_sample_result")
          ),
          div(
            tags$h5("FAIRe2ENA: experiments and runs"),
            help_text("Writes the experiment and run XML. It needs the receipt from the samples step, the study",
                      "accession and the MD5 checksum of each fastq file. Upload the fastq files to your Webin",
                      "upload area first."),
            uiOutput("er_receipt_ui"),
            textInput("er_study", "ENA study accession", placeholder = "PRJEB..."),
            textInput("er_center", term_label("Centre name", "webin_centre")),
            selectInput("er_instrument", "Sequencing instrument", c("Taken from the workbook" = "from_workbook", ENA_INSTRUMENTS),
                        selected = "from_workbook"),
            radioButtons("er_assay", "Assays to include", c("All" = "all", "One" = "one"), inline = TRUE),
            conditionalPanel("input.er_assay == 'one'",
                             selectizeInput("er_assay_name", term_label("Assay", "assay"), choices = NULL, multiple = FALSE, options = list(create = TRUE, placeholder = "choose from the workbook, or type")),
                             checkboxInput("er_assay_suffix", "Add the assay name to experiment and run aliases", TRUE)),
            selectizeInput("er_seq_runs", "Sequencing runs to include (optional: all when empty)", choices = NULL, multiple = TRUE, options = list(create = TRUE, placeholder = "choose from the workbook, or type")),
            textInput("er_ftp", "FTP sub-folder of the read files (optional)"),
            uiOutput("rd_ena_run"),
            run_button("run_ena_run", "Write the experiment and run XML"),
            uiOutput("ena_run_result")
          )
        )
      ),
      nav_panel(
        "GBIF (MDT)",
        layout_columns(
          col_widths = 12,
          div(
            class = "convert-one",
            tags$h5("FAIRe2MDT"),
            help_text("Writes a workbook for GBIF's Metabarcoding Data Toolkit (MDT), which turns it into Darwin",
                      "Core for GBIF. Run it once for each assay and sequencing run."),
            uiOutput("mdt_assay_ui"),
            uiOutput("mdt_tables_ui"),
            selectInput("mdt_controls", "Control samples", c("Leave them out, as GBIF asks" = "omit", "Keep them" = "keep")),
            uiOutput("rd_mdt"),
            run_button("run_mdt", "Write the MDT workbook"),
            uiOutput("mdt_result")
          )
        )
      ),
      nav_panel(
        "OBIS and GBIF (Darwin Core)",
        layout_columns(
          col_widths = 12,
          div(
            class = "convert-one",
            tags$h5("edna2obis"),
            help_text("Writes a Darwin Core archive for an", term_label("IPT", "ipt"), "(Integrated Publishing Toolkit), which suits OBIS and",
                      "GBIF. First it matches the names in your taxonomy tables to WoRMS or GBIF, which needs",
                      "internet access. You can check the matches, then build the archive."),
            uiOutput("eo_tables_ui"),
            selectInput("eo_api", "Look up names in", c("WoRMS (World Register of Marine Species), for OBIS" = "WoRMS",
                                                        "GBIF Backbone Taxonomy, for GBIF" = "GBIF")),
            checkboxInput("eo_worms_all", "Include non-marine taxa (WoRMS)", FALSE),
            run_button("run_eo_match", "1. Match taxa"),
            uiOutput("eo_match_result"),
            tags$hr(),
            radioButtons("eo_taxa_source", "Taxonomy for the Darwin Core tables",
                         c("The mapping table from step 1" = "mapping", "Look the names up again" = "api"), inline = TRUE),
            conditionalPanel("input.eo_taxa_source == 'mapping'", uiOutput("eo_mapping_ui")),
            selectInput("eo_text_dates", "Text dates such as 7/6/19", c("Stop and ask me" = "stop", "Day first" = "dmy",
                                                                        "Month first" = "mdy")),
            accordion(open = FALSE, accordion_panel(
              "Archive settings", icon = icon("sliders"),
              selectInput("eo_core", "Archive layout", c("Occurrence core" = "occurrence", "Event core" = "event")),
              selectInput("eo_emof", term_label("Extended Measurement Or Fact (eMoF) extension", "emof"),
                          c("The standard eMoF fields" = "default", "Leave the eMoF out" = "none")),
              help_text("The eMoF joins runs by lib_id, so leave it out if a lib_id is used by more than one run."),
              selectizeInput("eo_location", term_label("sampleMetadata fields that make up locationID", "location_id"),
                             choices = c("line_id", "station_id"), selected = c("line_id", "station_id"), multiple = TRUE,
                             options = list(create = TRUE, placeholder = "choose from the workbook, or type")),
              checkboxInput("eo_eml", "Write the dataset metadata (eml.xml) now", FALSE),
              conditionalPanel("input.eo_eml",
                               textInput("eo_title", "Dataset title (optional: project_name is used otherwise)"),
                               textAreaInput("eo_abstract", "Abstract", rows = 3),
                               layout_columns(textInput("eo_given", "Given name"), textInput("eo_surname", "Surname")),
                               layout_columns(textInput("eo_org", "Organisation"), textInput("eo_email", "Email")),
                               selectInput("eo_licence", "Licence", c("CC0", "CC-BY", "CC-BY-NC"), selected = "CC-BY")))),
            uiOutput("rd_eo_build"),
            run_button("run_eo_build", "2. Build the Darwin Core archive"),
            uiOutput("eo_build_result")
          )
        )
      ),
      nav_panel(
        "GBIF and OBIS (presence and absence)",
        layout_columns(
          col_widths = 12,
          div(
            class = "convert-one",
            tags$h5("FAIRe to Darwin Core"),
            help_text("Writes a Darwin Core archive of presence and absence records for an", term_label("IPT", "ipt"),
                      "(Integrated Publishing Toolkit), to publish to GBIF or OBIS. It is for qPCR and ddPCR results",
                      "(detected_notDetected, with ampData if you have it), and for metabarcoding data published as",
                      "presence, one record per sample and sequence. For read counts, use FAIRe2MDT or edna2obis.",
                      "Controls are always left out."),
            layout_columns(
              col_widths = c(6, 6),
              selectizeInput("dw_assays", "Assays to publish (empty for all)", choices = NULL, multiple = TRUE,
                             options = list(create = TRUE, placeholder = "all the workbook's assays")),
              uiOutput("dw_taxa_ui")),
            layout_columns(
              col_widths = c(4, 4, 4),
              selectInput("dw_target", "Publishing to", c("GBIF" = "gbif", "OBIS (its checks include GBIF's)" = "obis")),
              textInput("dw_country_code", "Country code (optional)", placeholder = "for example AU"),
              checkboxInput("dw_absences", term_label("Write absences (targeted assays)", "absences"), TRUE)),
            help_text("The country code is worked out from geo_loc_name for most countries; give it if the report says",
                      "it could not be."),
            accordion(open = FALSE, accordion_panel(
              "Dataset details (EML)", icon = icon("sliders"),
              textInput("dw_title", "Dataset title (optional: project_name is used otherwise)", width = "100%"),
              textAreaInput("dw_abstract", "Abstract", rows = 4, width = "100%"),
              textInput("dw_keywords", "Keywords, separated by commas (optional)", width = "100%"),
              layout_columns(textInput("dw_given", "Given name"), textInput("dw_surname", "Surname")),
              layout_columns(textInput("dw_org", "Organisation"), textInput("dw_email", "Email")),
              layout_columns(textInput("dw_orcid", "ORCID (optional)"),
                             selectInput("dw_licence", "Licence", c("As license in projectMetadata" = "workbook",
                                                                    "CC0 1.0" = "CC0-1.0", "CC BY 4.0" = "CC-BY-4.0",
                                                                    "CC BY-NC 4.0" = "CC-BY-NC-4.0"))),
              help_text("With no name or organisation, the creator and contact come from project_contact and",
                        "institution in projectMetadata. You can also change these in the IPT."))),
            uiOutput("rd_dwc"),
            run_button("run_dwc", "Write the Darwin Core archive"),
            uiOutput("dwc_result")
          )
        )
      ),
      nav_panel(
        "QIIME 2",
        layout_columns(
          col_widths = 12,
          div(
            class = "convert-one",
            tags$h5("FAIRe2QIIME"),
            help_text("Writes QIIME 2 sample metadata and, if you want them, manifest files for importing the reads.",
                      "It needs target_gene for each assay in projectMetadata."),
            selectInput("qi_sample_col", "Column to use as the QIIME 2 sample ID", c("lib_id", "samp_name")),
            radioButtons("qi_manifests", term_label("Write manifest files?", "manifest"), c("Yes" = "yes", "No, metadata only" = "no"), inline = TRUE),
            conditionalPanel("input.qi_manifests == 'yes'",
                             textInput("qi_folder", "Folder that holds the sequencing run folders", "/path/to/sequences"),
                             help_text("On the computer where QIIME 2 runs. The manifests give each fastq file's full path.")),
            radioButtons("qi_suffix", "Make repeated sample IDs unique?", c("No" = "no", "Yes" = "yes"), inline = TRUE),
            conditionalPanel("input.qi_suffix == 'yes'",
                             selectizeInput("qi_suffix_col", "Column to take the suffix from", choices = "seq_run_id",
                                            selected = "seq_run_id", options = list(create = TRUE)),
                             selectInput("qi_suffix_dir", "Take characters from the", c("start (left)" = "left", "end (right)" = "right")),
                             numericInput("qi_suffix_n", "Number of characters", 20, min = 1),
                             textInput("qi_suffix_delim", "Text to put before the suffix", "_")),
            uiOutput("rd_qiime"),
            run_button("run_qiime", "Write the QIIME 2 files"),
            uiOutput("qiime_result")
          )
        )
      )
    )
  )
}

outputs_page <- function() {
  nav_panel(
    "Outputs", icon = icon("folder-open"),
    card(
      card_header("Everything the tools wrote in this session"),
      help_text("Each run has its own folder with its inputs, outputs and a log of the exact command, so any file",
                "can be traced to the run that wrote it. The folder is deleted when you close the app, or reload or",
                "close this page, so download what you want to keep."),
      div(class = "btn-row",
          downloadButton("download_all", "Download everything (zip)"),
          actionButton("clear_session", "Start again", icon = icon("rotate-left"), class = "btn-outline-danger")),
      uiOutput("runs_list")
    )
  )
}

# A small module that shows a sheet of a workbook.
wb_preview_ui <- function(id) {
  ns <- NS(id)
  div(class = "wb-preview", uiOutput(ns("sheet_ui")), DTOutput(ns("table")))
}

wb_preview_server <- function(id, path, faire = TRUE) {
  moduleServer(id, function(input, output, session) {
    output$sheet_ui <- renderUI({
      p <- path()
      req(p, file.exists(p))
      sh <- xlsx_sheets(p)
      sh <- sh[!sh %in% c("Drop-down values", "README")]
      selectInput(session$ns("sheet"), "Look at a sheet", sh, selected = intersect(c("sampleMetadata", "Samples", sh), sh)[1])
    })
    output$table <- renderDT({
      p <- path(); req(p, input$sheet, input$sheet %in% xlsx_sheets(p))
      d <- if (faire) read_faire_sheet(p, input$sheet)
           else tryCatch(as.data.frame(readxl::read_excel(p, input$sheet, col_types = "text")), error = function(e) NULL)
      req(d)
      datatable(d, rownames = FALSE, options = list(scrollX = TRUE, pageLength = 10, dom = "tip"), class = "compact")
    })
  })
}
