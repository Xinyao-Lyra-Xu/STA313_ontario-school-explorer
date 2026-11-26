# R/components.R
# Reusable UI pieces shared by both views.

library(htmltools)

fmt_int <- function(x) formatC(x, format = "d", big.mark = ",")

# Section heading such as "1b  School locations" with optional subtitle.
section_title <- function(id, title, subtitle = NULL, level = "h2") {
  tagList(
    tag(level, list(class = "section-title", span(class = "section-id", id), title)),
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
  btn_label <- if (added) "✓ Added" else "+ Compare"
  div(
    class = paste("school-row", if (inspected) "is-inspected", if (added) "is-added"),
    `data-id` = s$school_id,
    div(class = "col-badge", if (!is.null(badge)) number_badge(badge)),
    div(class = "col-name",
        div(class = "school-name", s$school_name),
        div(class = "school-meta", meta)),
    div(class = "col-bar",
        if (!is.na(bar_pct)) div(class = "bar-fill", style = sprintf("width:%.1f%%", bar_pct))),
    div(class = "col-value", enrol),
    div(class = "col-action",
        tags$button(type = "button", class = paste("btn-compare", if (added) "is-added"),
                    `data-id` = s$school_id,
                    disabled = if (tray_full && !added) NA,
                    btn_label))
  )
}

# Chip in the comparison tray (1e).
tray_chip <- function(n, name, id) {
  div(class = "tray-chip",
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
