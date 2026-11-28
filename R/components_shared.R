# R/components_shared.R
# UI pieces and formatting helpers used by both views: number formatting, the
# enrolment wording (D4), section headings, the numbered badge and grade labels.
# View-specific pieces are in R/components_explore.R and R/components_compare.R.

library(htmltools)

fmt_int <- function(x) formatC(x, format = "d", big.mark = ",")

# "A", "A and B", "A, B and C"
and_list <- function(x) if (length(x) < 2) x else paste(paste(head(x, -1), collapse = ", "), "and", tail(x, 1))

# ---- Enrolment display (D4) ---------------------------------------------------------
# The source gives a code instead of a number in two cases (ministry School Information
# Finder glossary, SRC_GLOSSARY in R/content.R):
#   "SP"  the ministry suppresses the total because the school has fewer than 50 students;
#   "NA"  not available: the school board did not provide the figure.
# The UI says "not published" for SP (never "suppressed") and "unavailable" for NA. Neither
# is ever shown as 0, given an estimate, or drawn at a made-up size.
ENROL_TEXT <- list(
  sp = c(long  = "Enrolment not published (fewer than 50 students)",
         short = "Under 50 students (not published)",
         cell  = "under 50",
         big   = "Fewer than 50"),
  na = c(long  = "Enrolment unavailable",
         short = "Enrolment unavailable",
         cell  = "unavailable",
         big   = "Enrolment unavailable"))

# "number", "sp" or "na" (any code other than SP counts as unavailable). Vectorised.
enrolment_kind <- function(value, code) {
  ifelse(!is.na(value), "number", ifelse(code %in% "SP", "sp", "na"))
}

# Display text for enrolment. long/short: "1,234 students" for a number; cell/big: "1,234"
# (the column or label already says "students"). Vectorised.
enrolment_text <- function(value, code, form = c("long", "short", "cell", "big")) {
  form <- match.arg(form)
  kind <- enrolment_kind(value, code)
  num <- if (form %in% c("cell", "big")) fmt_int(value) else paste(fmt_int(value), "students")
  ifelse(kind == "number", num, ifelse(kind == "sp", ENROL_TEXT$sp[[form]], ENROL_TEXT$na[[form]]))
}

# Section heading with optional subtitle. `id` is the report's figure code ("1b", "2c");
# it is kept as a data attribute for orientation in the code and tests, but not shown
# (the codes are report annotations, not part of the product). `tip` adds an info
# tooltip after the heading.
section_title <- function(id, title, subtitle = NULL, level = "h2", tip = NULL) {
  tagList(
    tag(level, list(class = "section-title", `data-section` = id, title, tip)),
    if (!is.null(subtitle)) p(class = "section-subtitle", subtitle)
  )
}


# Numbered circle badge (selection order). `filled` = teal fill (used for emphasis).
number_badge <- function(n, filled = FALSE) {
  span(class = paste("num-badge", if (filled) "num-badge-filled"), n)
}

# "9-12" -> "Grades 9–12"
grades_label <- function(g) paste("Grades", sub("-", "–", g))
