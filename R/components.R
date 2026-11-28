# R/components.R
# Reusable UI pieces shared by both views.

library(htmltools)

fmt_int <- function(x) formatC(x, format = "d", big.mark = ",")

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

# Filter dropdown wrapped in a bordered box with a small uppercase label (1a).
filter_box <- function(label, input) {
  div(class = "filter-box", div(class = "filter-label", label), input)
}

# Numbered circle badge (selection order). `filled` = teal fill (used for emphasis).
number_badge <- function(n, filled = FALSE) {
  span(class = paste("num-badge", if (filled) "num-badge-filled"), n)
}

# One row of the 1c school list. `bar_pct` is enrolment as % of the shared maximum
# across all matching schools (NA when enrolment is unavailable).
school_row <- function(s, bar_pct, badge = NULL, inspected = FALSE, added = FALSE,
                       tray_full = FALSE) {
  meta <- paste(c(s$school_type, s$school_language)[!is.na(c(s$school_type, s$school_language))],
                collapse = " · ")
  enrol <- if (is.na(s$enrolment_value)) {
    span(class = "enrol-value enrol-na", "unavailable")
  } else {
    span(class = "enrol-value", fmt_int(s$enrolment_value))
  }
  # "✓ Added" is a toggle: on hover/focus it reads "Remove" (CSS swaps the two spans).
  btn_label <- if (added) tagList(span(class = "lbl-on", "✓ Added"),
                                  span(class = "lbl-hover", "Remove")) else "+ Compare"
  btn_title <- if (added) "Remove from comparison" else if (tray_full)
    "The comparison tray is full (3 schools)" else "Add to comparison"
  div(
    class = paste("school-row", if (inspected) "is-inspected", if (added) "is-added"),
    `data-id` = s$school_id, tabindex = "0",
    `aria-label` = paste("View details for", s$school_name),
    div(class = "col-badge", if (!is.null(badge)) number_badge(badge)),
    div(class = "col-name",
        div(class = "school-name", s$school_name),
        div(class = "school-meta", meta)),
    div(class = "col-bar",
        if (!is.na(bar_pct)) div(class = "bar-fill", style = sprintf("width:%.1f%%", bar_pct))),
    div(class = "col-value", enrol),
    div(class = "col-action",
        tags$button(type = "button", class = paste("btn-compare", if (added) "is-added"),
                    `data-id` = s$school_id, title = btn_title,
                    `aria-label` = if (added) paste("Remove", s$school_name, "from comparison")
                                   else paste("Add", s$school_name, "to comparison"),
                    `aria-pressed` = if (added) "true" else "false",
                    disabled = if (tray_full && !added) NA,
                    btn_label))
  )
}

# "9-12" -> "Grades 9–12"
grades_label <- function(g) paste("Grades", sub("-", "–", g))

# 1d details panel for one school-year row.
school_details <- function(s) {
  facts <- c(grades_label(s$grade_range), s$school_type, s$school_language)
  facts <- facts[!is.na(facts)]
  special <- if (!is.na(s$special_condition) && s$special_condition != "Not applicable")
    span(class = "detail-chip", s$special_condition)
  addr <- paste(na.omit(c(s$street, s$city, s$postal_code)), collapse = ", ")
  div(class = "details-grid",
      div(class = "details-main",
          h3(class = "section-title", `data-section` = "1d",
             paste0("School details: ", s$school_name)),
          div(class = "detail-facts", lapply(facts, span), special),
          if (!s$has_location) p(class = "detail-note", "Location unavailable — this school has no map marker.")),
      div(class = "details-enrol",
          if (is.na(s$enrolment_value)) {
            div(class = "detail-big detail-big-na", "Enrolment unavailable")
          } else {
            tagList(div(class = "detail-big", fmt_int(s$enrolment_value)),
                    div(class = "detail-big-label", "Total enrolment",
                        info_tip("enrolment", "total school enrolment")))
          }),
      div(class = "details-side",
          p(span(class = "detail-key", "Board: "), s$board_name),
          p(span(class = "detail-key", "Address: "), if (nzchar(addr)) addr else "Not reported in source data")))
}

# Chip in the comparison tray (1e).
tray_chip <- function(n, name, id) {
  div(class = "tray-chip", title = name,
      span(class = "tray-chip-num", n),
      span(class = "tray-chip-name", name),
      tags$button(type = "button", class = "tray-chip-remove", `data-id` = id,
                  `aria-label` = paste("Remove", name), "×"))
}

tray_empty_slot <- function(label = "Add one more") {
  div(class = "tray-chip tray-chip-empty", label)
}

# Light panel used for chart placeholders in View 2 (Stage 2 only).
chart_placeholder <- function(text, height = "120px") {
  div(class = "chart-placeholder", style = paste0("min-height:", height), text)
}
