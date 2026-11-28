# R/components_explore.R
# UI pieces for View 1 (Explore): filter boxes, identity marks, sparklines, list rows,
# the docked details card, hover cards, the comparison tray and the "city at a glance"
# summary. Shared helpers are in R/components_shared.R; colours come from R/theme.R.

# "Colour markers by" (B5). The group can switch the whole control off here.
COLOUR_BY_ENABLED <- TRUE
COLOUR_BY_CHOICES <- list(
  "None" = "none",
  "Level in the shown year" = c("Grade 9 math" = "math", "Grade 10 literacy (OSSLT)" = "osslt",
                                "Enrolment" = "enrolment", "% low-income households" = "low_income"),
  "Change over time" = c("Enrolment change since 2017–18" = "enrol_change",
                         "Grade 9 math change since 2021–22" = "math_change"))
COLOUR_LABELS <- c(
  math = "Grade 9 math (% meeting the provincial standard)",
  osslt = "Grade 10 literacy (% passing the OSSLT on the first attempt)",
  enrolment = "Total enrolment (students)",
  low_income = "School-aged children who live in low-income households (%)",
  enrol_change = "Enrolment change since 2017–18 (%)",
  math_change = "Grade 9 math change since 2021–22 (percentage points)")
# Change measures: grey within ±grey, full colour at ±full, clamped beyond.
CHANGE_SCALE <- list(enrol_change = list(grey = 5, full = 40, unit = "%"),
                     math_change  = list(grey = 2, full = 20, unit = " pp"))

# Filter dropdown wrapped in a bordered box with a small uppercase label (1a).
filter_box <- function(label, input) {
  div(class = "filter-box", div(class = "filter-label", label), input)
}

fmt_pct <- function(x) paste0(round(x), "%")
fmt_km  <- function(x) sprintf("%.1f km", x)

# Straight-line (great-circle) distance in km between one point and vectors of points.
haversine_km <- function(lat1, lng1, lat2, lng2) {
  r <- pi / 180
  h <- sin((lat2 - lat1) * r / 2)^2 + cos(lat1 * r) * cos(lat2 * r) * sin((lng2 - lng1) * r / 2)^2
  2 * 6371 * asin(pmin(1, sqrt(h)))
}

# ---- Identity marks (schools 1/2/3: colour + shape + number + outline) ---------------
# List and tray badge. Keeps the num-badge class; CSS draws the colour and shape.
id_badge <- function(n) {
  span(class = paste0("num-badge id-badge id-", n), `data-shape` = id_shape(n),
       span(class = "id-badge-num", n), .noWS = "inside")   # text is exactly the number
}

# Map marker for a selected school: an inline SVG data URI with the same colour, shape,
# number and outline as the badges (Leaflet circle markers cannot draw squares/diamonds).
id_marker_url <- function(n, size = 28) {
  c0 <- size / 2; o <- THEME$id_outline_width
  shape <- switch(id_shape(n),
    circle  = sprintf('<circle cx="%s" cy="%s" r="%s"', c0, c0, c0 - 2.5),
    square  = sprintf('<rect x="3" y="3" width="%s" height="%s" rx="2.5"', size - 6, size - 6),
    diamond = sprintf('<polygon points="%s,1.5 %s,%s %s,%s 1.5,%s"', c0, size - 1.5, c0, c0, size - 1.5, c0))
  svg <- sprintf(paste0(
    '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">',
    '%s fill="%s" stroke="%s" stroke-width="%s"/>',
    '<text x="%s" y="%s" text-anchor="middle" font-family="Inter,Arial,sans-serif" font-size="13" ',
    'font-weight="700" fill="%s">%d</text></svg>'),
    size, size, size, size, shape, id_colour(n), THEME$id_outline, o, c0, c0 + 4.5, id_ink(n), n)
  paste0("data:image/svg+xml;charset=utf-8,", utils::URLencode(svg, reserved = TRUE))
}

# Home pin: a dark disc with a white house outline.
home_icon_url <- function() {
  svg <- sprintf(paste0(
    '<svg xmlns="http://www.w3.org/2000/svg" width="30" height="30" viewBox="0 0 30 30">',
    '<circle cx="15" cy="15" r="13" fill="%s" stroke="%s" stroke-width="2"/>',
    '<path d="M8.5 15.2 15 9.5l6.5 5.7M10.5 13.8V21h9v-7.2" fill="none" stroke="%s" ',
    'stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round"/></svg>'),
    THEME$viewing, THEME$card, THEME$card)
  paste0("data:image/svg+xml;charset=utf-8,", utils::URLencode(svg, reserved = TRUE))
}

# ---- Enrolment sparkline (B3, B-spark) -------------------------------------------------
# v: enrolment by record year, oldest first; NA (SP, NA or no record) = a gap, never
# bridged. The y axis starts at 0 and ends at this school's own maximum, so the line
# shows growth or decline, not size relative to other schools. Returns an SVG string.
enrol_sparkline <- function(v, years, w = 120, h = 28, cls = "spark") {
  ok <- !is.na(v)
  if (!any(ok)) return("")
  n <- length(v); hi <- max(v[ok]); if (hi <= 0) hi <- 1
  x <- if (n == 1) rep(w / 2, n) else 2 + (seq_len(n) - 1) / (n - 1) * (w - 4)
  y <- h - 2 - (v / hi) * (h - 5)
  d <- character(0); pen <- FALSE
  for (i in seq_len(n)) {
    if (!ok[i]) { pen <- FALSE; next }
    d <- c(d, sprintf("%s%.1f %.1f", if (pen) "L" else "M", x[i], y[i])); pen <- TRUE
  }
  alone <- which(ok & c(TRUE, !ok[-n]) & c(!ok[-1], TRUE))     # points with no neighbour
  last <- max(which(ok))
  dots <- vapply(unique(c(alone, last)), function(i)
    sprintf('<circle class="spark-dot" cx="%.1f" cy="%.1f" r="2"/>', x[i], y[i]), "")
  gaps <- sum(!ok)
  aria <- sprintf("Enrolment %s to %s: %s to %s students%s", year_label(years[1]), year_label(years[n]),
                  fmt_int(min(v[ok])), fmt_int(max(v[ok])),
                  if (gaps) sprintf("; no published figure for %d %s", gaps, if (gaps == 1) "year" else "years") else "")
  sprintf(paste0('<svg class="%s" width="%d" height="%d" viewBox="0 0 %d %d" role="img" aria-label="%s">',
                 '<line class="spark-base" x1="1" x2="%d" y1="%.1f" y2="%.1f"/>',
                 '<path class="spark-line" d="%s"/>%s</svg>'),
          cls, w, h, w, h, aria, w - 1, h - 2, h - 2, paste(d, collapse = ""), paste(dots, collapse = ""))
}

# ---- Assessment lines for one school and record year (hover card, details card) -------
# Before 2021-22 math is two separate results (Academic, Applied), never merged (D2).
# Carried record years are labelled with the 2018-19 assessment they repeat (D3).
result_lines <- function(a_rows, year) {
  one <- function(m, label) {
    r <- a_rows[a_rows$measure == m, ]
    v <- if (nrow(r)) r$value[1] else NA
    st <- if (nrow(r)) r$status[1] else STATUS_NOT_REPORTED
    per <- if (nrow(r)) r$assessment_label[1] else year_label(year)
    list(label = label, value = if (!is.na(v)) fmt_pct(v) else paste("N/A —", st),
         missing = is.na(v),
         period = if (year %in% CARRIED_BLOCK) paste(per, "assessment") else per)
  }
  math <- if (year < MATH_DESTREAMED_START)
    list(one("math_academic", "Grade 9 math (Academic)"), one("math_applied", "Grade 9 math (Applied)"))
  else list(one("math", "Grade 9 math"))
  c(math, list(one("osslt", "Grade 10 literacy (OSSLT)")))
}

school_facts <- function(s) {
  f <- c(s$school_type, s$school_language, grades_label(s$grade_range))
  paste(f[!is.na(f)], collapse = " · ")
}

# ---- Hover card on map markers (B3): HTML string for a Leaflet tooltip ----------------
hover_card_html <- function(s, lines, spark, years, dist_km = NA, change = "") {
  esc <- htmltools::htmlEscape
  res <- vapply(lines, function(l) sprintf(
    '<div class="hc-res%s"><span class="hc-k">%s</span> <span class="hc-v">%s</span> <span class="hc-per">%s</span></div>',
    if (l$missing) " is-na" else "", esc(l$label), esc(l$value), esc(l$period)), "")
  paste0(
    '<div class="hc">',
    '<div class="hc-name">', esc(s$school_name), '</div>',
    '<div class="hc-meta">', esc(school_facts(s)), '</div>',
    '<div class="hc-size">', esc(enrolment_text(s$enrolment_value, s$enrolment_source_code, "long")), '</div>',
    paste(res, collapse = ""),
    if (nzchar(change)) paste0('<div class="hc-change">', esc(change), '</div>') else "",
    if (!is.na(dist_km)) paste0('<div class="hc-dist">', fmt_km(dist_km), ' from home (straight-line, not travel time)</div>') else "",
    if (nzchar(spark)) paste0('<div class="hc-spark">', spark, '<span>Enrolment, ', year_label(years[1]), ' to ',
                              year_label(years[length(years)]), '</span></div>') else "",
    '<div class="hc-hint">Click to view details</div>',
    '</div>')
}

# ---- One row of the 1c school list ------------------------------------------------------
# `bar_pct`: enrolment as % of the largest school in the list (neutral bar; NA = no bar).
# `spark`: SVG string from enrol_sparkline(); `dist_km`: NA until a home pin is set.
school_row <- function(s, bar_pct, badge = NULL, inspected = FALSE, added = FALSE,
                       tray_full = FALSE, dist_km = NA, spark = "") {
  meta <- c(s$school_type, s$school_language)
  meta <- paste(c(meta[!is.na(meta)], if (!is.na(dist_km)) fmt_km(dist_km)), collapse = " · ")
  enrol <- if (is.na(s$enrolment_value)) {
    span(class = "enrol-value enrol-na",
         title = enrolment_text(s$enrolment_value, s$enrolment_source_code, "long"),
         enrolment_text(s$enrolment_value, s$enrolment_source_code, "cell"))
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
    div(class = "col-badge", if (!is.null(badge)) id_badge(badge)),
    div(class = "col-name",
        div(class = "school-name", s$school_name),
        div(class = "school-meta", meta)),
    div(class = "row-size",
        div(class = "col-value", enrol),
        div(class = "col-bar",
            if (!is.na(bar_pct)) div(class = "bar-fill", style = sprintf("width:%.1f%%", bar_pct))),
        if (nzchar(spark)) span(class = "row-spark", HTML(spark))),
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

# ---- 1d details card, docked on the map --------------------------------------------------
# Compact by default (about 280px wide, at most 40% of the map's height): name, facts,
# size with the sparkline on one row, one line per result, distance if a home is set, and
# the add/remove button. Board and address sit behind a native "More details" disclosure.
school_details <- function(s, lines, spark = "", years = NULL, dist_km = NA,
                           added = FALSE, tray_full = FALSE) {
  special <- if (!is.na(s$special_condition) && s$special_condition != "Not applicable")
    span(class = "detail-chip", s$special_condition)
  addr <- paste(na.omit(c(s$street, s$city, s$postal_code)), collapse = ", ")
  tagList(
    tags$button(type = "button", class = "details-close", `aria-label` = "Close school details", "×"),
    h3(class = "section-title", `data-section` = "1d",
       span(class = "visually-hidden", "School details: "), s$school_name),
    div(class = "detail-facts", span(school_facts(s)), special),
    div(class = "details-body",
        div(class = "details-enrol",
            switch(enrolment_kind(s$enrolment_value, s$enrolment_source_code),
              number = tagList(span(class = "detail-big", fmt_int(s$enrolment_value)),
                               span(class = "detail-big-label", "students",
                                    info_tip("enrolment", "total school enrolment"))),
              sp = tagList(span(class = "detail-big detail-big-sp", ENROL_TEXT$sp[["big"]]),
                           span(class = "detail-big-label", "students (enrolment not published)",
                                info_tip("enrolment", "total school enrolment"))),
              na = span(class = "detail-big detail-big-na", ENROL_TEXT$na[["big"]]))),
        if (nzchar(spark)) div(class = "details-spark", HTML(spark),
                               div(class = "detail-note", paste0(year_label(years[1]), " to ",
                                                                 year_label(years[length(years)]))))),
    div(class = "details-results", lapply(lines, function(l)
      p(class = paste("detail-res", if (l$missing) "is-na"),
        span(class = "detail-key", paste0(l$label, ": ")), l$value,
        span(class = "detail-per", paste0(" (", l$period, ")"))))),
    if (!is.na(dist_km)) p(class = "detail-dist", paste0(fmt_km(dist_km), " from home"),
                           span(class = "detail-per", " (straight-line)")),
    if (!s$has_location) p(class = "detail-note", "Location unavailable — this school has no map marker."),
    div(class = "details-foot",
        tags$details(class = "details-more",
                     tags$summary("More details"),
                     div(class = "details-side",
                         p(span(class = "detail-key", "Board: "), s$board_name),
                         p(span(class = "detail-key", "Address: "),
                           if (nzchar(addr)) addr else "Not reported in source data"))),
        tags$button(type = "button", class = paste("btn-dock-compare", if (added) "is-added"),
                    `data-id` = s$school_id, `aria-pressed` = if (added) "true" else "false",
                    `aria-label` = if (added) paste("Remove", s$school_name, "from comparison")
                                   else paste("Add", s$school_name, "to comparison"),
                    disabled = if (tray_full && !added) NA,
                    if (added) "✓ In comparison" else if (tray_full) "Tray is full" else "+ Add to comparison")))
}

# ---- Comparison tray (1e) ------------------------------------------------------------------
tray_chip <- function(n, name, id, size = NULL) {
  div(class = "tray-chip", title = name,
      id_badge(n),
      span(class = "tray-chip-text",
           span(class = "tray-chip-name", name),
           if (!is.null(size)) span(class = "tray-chip-size", size)),
      tags$button(type = "button", class = "tray-chip-remove", `data-id` = id,
                  `aria-label` = paste("Remove", name), "×"))
}

tray_empty_slot <- function(label = "Add one more") {
  div(class = "tray-chip tray-chip-empty", label)
}

# ---- City at a glance (B0) -------------------------------------------------------------------
# One sentence for the selected municipality and record year: how many schools, the
# enrolment range and the range of one result. Ranges only; it never names a school.
# From 2021-22 it uses Grade 9 math; before that math is split into Academic and Applied
# (D2), so it uses the OSSLT and says so. Carried years name the 2018-19 assessment (D3).
city_glance <- function(d, a, muni, year) {
  ylab <- year_label(year)
  n <- nrow(d)
  pre <- year < MATH_DESTREAMED_START
  measure <- if (pre) "osslt" else "math"
  r <- a[a$year == year & a$measure == measure & a$school_id %in% d$school_id, ]
  v <- round(r$value[!is.na(r$value)])
  k <- length(v)
  what <- if (pre) "Grade 10 literacy (OSSLT)" else "Grade 9 math"
  from <- if (year %in% CARRIED_BLOCK) paste0(" from the ", year_label(CARRIED_BLOCK_PERIOD), " assessment") else ""
  nums <- d$enrolment_value[!is.na(d$enrolment_value)]
  any_sp <- any(d$enrolment_source_code %in% "SP")

  s1 <- sprintf("%s has %d secondary %s offering Grade 9 in %s.", muni, n,
                if (n == 1) "school" else "schools", ylab)
  if (n == 1) {
    size <- switch(enrolment_kind(d$enrolment_value, d$enrolment_source_code),
                   number = paste("It has", fmt_int(nums), "students"),
                   sp = "Its enrolment is not published (fewer than 50 students)",
                   na = "Its enrolment is unavailable")
    res <- if (k) sprintf("its %s result%s is %d%%", what, from, v)
           else sprintf("it reports no %s result for %s", what, ylab)
    size_stat <- list(value = switch(enrolment_kind(d$enrolment_value, d$enrolment_source_code),
                                     number = fmt_int(nums), sp = "<50", na = "N/A"),
                      label = "students")
  } else {
    lo <- if (any_sp) "under 50" else if (length(nums)) fmt_int(min(nums)) else NA
    hi <- if (length(nums)) fmt_int(max(nums)) else NA
    size <- if (is.na(hi)) "Their enrolment totals are not published"
            else if (identical(lo, hi)) paste("Each has", hi, "students")
            else paste("They range from", lo, "to", hi, "students")
    res <- if (k == 0) sprintf("none of them reports a %s result for %s", what, ylab)
           else if (k == 1) sprintf("one of them reports a %s result%s (%d%%)", what, from, v)
           else if (min(v) == max(v)) sprintf("the %d schools with a %s result%s all report %d%%", k, what, from, v[1])
           else sprintf("their %s results%s range from %d%% to %d%%", what, from, min(v), max(v))
    size_stat <- list(value = if (is.na(hi)) "N/A" else if (identical(lo, hi)) hi
                              else paste0(if (any_sp) "<50" else lo, "–", hi),
                      label = "students per school")
  }
  s2 <- paste0(size, ", and ", res, ".")
  s3 <- if (pre) paste0("Before ", year_label(MATH_DESTREAMED_START), ", Grade 9 math was reported ",
                        "separately for Academic and Applied courses, so this summary uses the OSSLT.")
  list(sentence = paste(c(s1, s2, s3), collapse = " "),
       stats = list(list(value = as.character(n), label = if (n == 1) "school" else "schools"),
                    size_stat,
                    list(value = sprintf("%d of %d", k, n),
                         label = if (pre) "report an OSSLT result" else "report a Grade 9 math result")))
}
