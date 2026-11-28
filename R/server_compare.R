# R/server_compare.R
# View 2 (Compare) server logic: selected schools (2a), school size (2b), Grade 9 math
# and Grade 10 literacy (2c/2d) and the trends (2f). Chart builders are in R/charts.R.
# Called from make_server() in R/server.R, which documents state, data and scope.

compare_server <- function(input, output, session, state, data, scope) {
  schools <- data$schools
  assessments <- data$assessments
  years_asc <- sort(data$years)
  muni_year <- scope$muni_year
  name_of <- scope$name_of

  # ---- View 2 ------------------------------------------------------------------
  output$compare_ok <- reactive(length(state$selected_ids) >= 2)
  outputOptions(output, "compare_ok", suspendWhenHidden = FALSE)

  output$compare_subtitle <- renderText({
    paste(input$f_muni, "·", year_label(input$f_year))
  })
  output$size_subtitle <- renderText({
    paste("Selected schools among other secondary schools in", input$f_muni)
  })
  output$compare_selected <- renderUI({
    sel <- state$selected_ids
    d <- muni_year()     # tray schools hidden by type/language filters still appear
    div(class = "selected-list", lapply(seq_along(sel), function(k) {
      s <- d[d$school_id == sel[k], ]
      size <- if (nrow(s)) enrolment_text(s$enrolment_value[1], s$enrolment_source_code[1], "short")
      grades <- if (nrow(s)) grades_label(s$grade_range[1]) else NULL
      selected_item(k, sel[k], name_of(sel[k]), paste(c(grades, size), collapse = " · "))
    }))
  })

  # ---- View 2 charts -----------------------------------------------------------
  # Selected schools in the current record year, in selection order; num = position.
  compare_sel <- reactive({
    sel <- state$selected_ids
    req(length(sel) >= 2)
    d <- schools[schools$year == input$f_year & schools$school_id %in% sel, ]
    d <- d[order(match(d$school_id, sel)), ]
    d$num <- as.character(match(d$school_id, sel))
    d
  })
  # 2b context: ALL Grade 9 secondary schools in the same municipality and record
  # year, independent of the type/language filters and of the shortlist.
  size_context <- muni_year

  output$size_plot <- renderPlotly({
    s <- compare_sel()
    ctx <- size_context()
    others <- ctx[!ctx$school_id %in% s$school_id & !is.na(ctx$enrolment_value), ]
    size_plot(others, s[!is.na(s$enrolment_value), ])
  })
  # Schools with no published enrolment are left off 2b (never drawn at a made-up size).
  # The note counts them by reason (D4): "SP" = fewer than 50 students, "NA" = no data.
  output$size_note <- renderUI({
    s <- compare_sel()
    ctx <- size_context()
    has <- function(n) if (n == 1) "has" else "have"
    sp_txt <- "fewer than 50 students (enrolment not published)"
    na_txt <- "no enrolment data"
    k <- enrolment_kind(ctx$enrolment_value, ctx$enrolment_source_code)
    n_sp <- sum(k == "sp"); n_na <- sum(k == "na")
    lead <- function(n) sprintf("%d %s in %s %s", n, if (n == 1) "school" else "schools",
                                input$f_muni, has(n))
    not_shown <- function(n) if (n == 1) "it is not shown on this chart." else "they are not shown on this chart."
    context <- if (n_sp && n_na) {
      sprintf("%s %s and %d %s %s; neither group is shown on this chart.",
              lead(n_sp), sp_txt, n_na, has(n_na), na_txt)
    } else if (n_sp) {
      sprintf("%s %s; %s", lead(n_sp), sp_txt, not_shown(n_sp))
    } else if (n_na) {
      sprintf("%s %s; %s", lead(n_na), na_txt, not_shown(n_na))
    }
    sk <- enrolment_kind(s$enrolment_value, s$enrolment_source_code)
    parts <- c(
      if (any(sk == "sp")) paste(and_list(s$school_name[sk == "sp"]), has(sum(sk == "sp")), sp_txt),
      if (any(sk == "na")) paste(and_list(s$school_name[sk == "na"]), has(sum(sk == "na")), na_txt))
    selected <- if (length(parts)) paste0("Of the selected schools, ", paste(parts, collapse = " and "), ".")
    msgs <- c(context, selected)
    if (length(msgs)) p(class = "chart-note", paste(msgs, collapse = " "))
  })

  # 2c/2d rows: one per school (or per school x programme before 2021-22, D2).
  assess_rows <- function(measures, labels) {
    s <- compare_sel()
    a <- assessments[assessments$year == input$f_year & assessments$school_id %in% s$school_id &
                       assessments$measure %in% measures, ]
    multi <- length(measures) > 1
    rows <- do.call(rbind, lapply(seq_len(nrow(s)), function(i) {
      do.call(rbind, lapply(seq_along(measures), function(m) {
        hit <- a[a$school_id == s$school_id[i] & a$measure == measures[m], ]
        data.frame(
          school_id = s$school_id[i], num = s$num[i], school_name = s$school_name[i],
          label_suffix = if (multi) labels[m] else "",
          # Full name (B1): drawn above the row's track in R/charts.R, so it is never cut.
          label = paste0(s$num[i], " · ", s$school_name[i],
                         if (multi) paste0(" — ", labels[m]) else ""),
          value = if (nrow(hit)) hit$value[1] else NA_real_,
          status = if (nrow(hit)) hit$status[1] else STATUS_NOT_REPORTED,
          stringsAsFactors = FALSE)
      }))
    }))
    rows
  }
  math_rows <- reactive({
    if (input$f_year < MATH_DESTREAMED_START)
      assess_rows(c("math_academic", "math_applied"), c("Academic", "Applied"))
    else assess_rows("math", "")
  })
  osslt_rows <- reactive(assess_rows("osslt", ""))

  # Which assessment the selected record year shows (D3).
  period_caption <- function() {
    yr <- input$f_year
    txt <- if (yr %in% CARRIED_BLOCK) {
      paste0("Results from the ", year_label(CARRIED_BLOCK_PERIOD), " assessment",
             if (yr != CARRIED_BLOCK_PERIOD) paste0(" (repeated in the ", year_label(yr),
                                                    " file; no new assessment that year)") else "")
    } else paste0("Results reported for ", year_label(yr))
    p(class = "chart-period", txt)
  }
  output$math_period <- renderUI({
    tagList(period_caption(),
            if (input$f_year < MATH_DESTREAMED_START)
              p(class = "chart-period", "Before 2021–22, Academic and Applied math were assessed separately. They are shown separately and never combined."))
  })
  output$osslt_period <- renderUI(period_caption())

  # Neutral difference sentence (no ranking words); none for schools without a value.
  # Ties (B2): every school that shares the highest or the lowest value is named, in
  # selection order.
  gap_sentence <- function(rows) {
    out <- list()
    for (g in unique(rows$label_suffix)) {
      r <- rows[rows$label_suffix == g & !is.na(rows$value), ]
      if (nrow(r) < 2) next
      nm <- function(i) paste0(r$num[i], " ", r$school_name[i])
      hi_v <- max(r$value); lo_v <- min(r$value); d <- hi_v - lo_v
      hi <- and_list(nm(which(r$value == hi_v))); lo <- and_list(nm(which(r$value == lo_v)))
      pts <- function(x) paste(x, if (x == 1) "percentage point" else "percentage points")
      txt <- if (d == 0) {
        paste0(if (nrow(r) == 2) "Both schools: " else "All three schools: ", hi_v, "%.")
      } else if (nrow(r) == 2) {
        paste0(hi, " is ", pts(d), " higher than ", lo, ".")
      } else {
        paste0("Results range from ", lo_v, "% (", lo, ") to ", hi_v, "% (",
               hi, "), a difference of ", pts(d), ".")
      }
      out[[length(out) + 1]] <- p(class = "chart-gap", paste0(if (nzchar(g)) paste0(g, ": ") else "", txt))
    }
    if (any(is.na(rows$value)))
      out[[length(out) + 1]] <- p(class = "chart-note", "Schools without a result are not included in the comparison.")
    tagList(out)
  }
  # Each row = a name line above a track with the numbered marker (B1). Names that wrap
  # to two lines get extra room.
  dot_height <- function(rows) paste0(sum(dot_row_px(rows$label)) + 36, "px")
  output$math_plot_ui  <- renderUI(plotlyOutput("math_plot", height = dot_height(math_rows())))
  output$osslt_plot_ui <- renderUI(plotlyOutput("osslt_plot", height = dot_height(osslt_rows())))
  output$math_plot  <- renderPlotly(dot_plot(math_rows(), "math"))
  output$osslt_plot <- renderPlotly(dot_plot(osslt_rows(), "osslt"))
  output$math_gap  <- renderUI(gap_sentence(math_rows()))
  output$osslt_gap <- renderUI(gap_sentence(osslt_rows()))

  # 2f trends. x = assessment periods in order, from EQAO_COMPARABLE_START (2021-22)
  # for both math and OSSLT: the ministry glossary says results from 2021-22 on are not
  # comparable with earlier years. Years where no selected school has a value are
  # shaded "No data", and NA rows break the lines (gaps are never bridged). The carried
  # 2019-20/2020-21 handling ("No new assessment") only applies if the trend start is
  # ever moved before 2021-22; the by-year charts (2c/2d) handle D3 on their own.
  trend_data <- function(measure, years) {
    s <- compare_sel()
    a <- assessments[assessments$measure == measure & assessments$school_id %in% s$school_id &
                       assessments$year %in% years, ]
    a$value[a$carried_forward] <- NA
    grid <- expand.grid(school_id = s$school_id, year = years, stringsAsFactors = FALSE)
    tr <- merge(grid, a[, c("school_id", "year", "value")], all.x = TRUE)
    tr$x <- match(tr$year, years)
    tr$num <- s$num[match(tr$school_id, s$school_id)]
    tr$school_name <- s$school_name[match(tr$school_id, s$school_id)]
    tr
  }
  trend_bands <- function(tr, years) {
    lab <- vapply(seq_along(years), function(i) {
      if (years[i] %in% setdiff(CARRIED_BLOCK, CARRIED_BLOCK_PERIOD)) "No new assessment"
      else if (all(is.na(tr$value[tr$x == i]))) "No data" else NA_character_
    }, "")
    runs <- rle(ifelse(is.na(lab), "", lab)); ends <- cumsum(runs$lengths)
    starts <- ends - runs$lengths + 1
    keep <- runs$values != ""
    data.frame(x0 = starts[keep], x1 = ends[keep], label = runs$values[keep])
  }
  trend_years <- years_asc[years_asc >= EQAO_COMPARABLE_START]
  trend_math  <- reactive(trend_data("math", trend_years))
  trend_osslt <- reactive(trend_data("osslt", trend_years))
  # Shared y range: 50-100% by default; both panels widen together if any value < 50.
  trend_range <- reactive({
    v <- c(trend_math()$value, trend_osslt()$value)
    lo <- suppressWarnings(min(v, na.rm = TRUE))
    c(if (is.finite(lo) && lo < 50) floor(lo / 10) * 10 else 50, 100)
  })
  enough_periods <- function(tr) length(unique(tr$x[!is.na(tr$value)])) > 1
  trend_ui <- function(tr, id, what) {
    if (enough_periods(tr)) plotlyOutput(id, height = "250px")
    else div(class = "trend-empty",
             paste0("The trend is not shown: the selected schools have ", what,
                    " results for fewer than two comparable assessment periods."))
  }
  output$trend_math_ui  <- renderUI(trend_ui(trend_math(), "trend_math", "Grade 9 math"))
  output$trend_osslt_ui <- renderUI(trend_ui(trend_osslt(), "trend_osslt", "OSSLT"))
  output$trend_math <- renderPlotly({
    tr <- trend_math()
    trend_plot(tr, year_label(trend_years), trend_bands(tr, trend_years), trend_range(), "trend_math")
  })
  output$trend_osslt <- renderPlotly({
    tr <- trend_osslt()
    trend_plot(tr, year_label(trend_years), trend_bands(tr, trend_years), trend_range(), "trend_osslt")
  })
  # Name any selected school with no value at all in the trend (it has no line).
  no_trend <- function(tr) {
    ids <- unique(tr$school_id)
    miss <- ids[vapply(ids, function(i) all(is.na(tr$value[tr$school_id == i])), TRUE)]
    if (!length(miss)) return("")
    miss <- miss[order(as.integer(tr$num[match(miss, tr$school_id)]))]   # selection order
    lab <- paste0(tr$num[match(miss, tr$school_id)], " ", tr$school_name[match(miss, tr$school_id)])
    paste0(" No results from ", year_label(EQAO_COMPARABLE_START), " on for: ",
           paste(lab, collapse = "; "), ".")
  }
  trend_start_note <- paste0(
    "Starts at ", year_label(EQAO_COMPARABLE_START), ": EQAO changed its assessments that year, ",
    "and the ministry advises against comparing results with earlier years. ")
  output$trend_math_note <- renderText(paste0(
    trend_start_note,
    "Earlier years had separate Academic and Applied results; to see them, choose an earlier ",
    "data year on the map view and read the math chart above.",
    no_trend(trend_math())))
  output$trend_osslt_note <- renderText(paste0(
    trend_start_note,
    "To see earlier results, choose an earlier data year on the map view and read the ",
    "literacy chart above.",
    no_trend(trend_osslt())))
}
