# R/server.R
# Shared state and server logic.
#
# State model (CODER_BRIEF s.8):
#   state$inspected_id  - the school shown in the details panel (outer ring on the map,
#                         highlighted list row). Inspecting NEVER changes the selection.
#   state$selected_ids  - ordered vector of up to 3 school IDs in the comparison tray.
#                         A school's number is its position in this vector, so numbers
#                         follow selection order, survive re-sorting, and renumber when a
#                         school is removed.
# Filters live in inputs. Both views stay mounted (navset_hidden), so switching views never
# resets inputs or state.

MAX_SELECTED <- 3
COL_INK  <- "#23313A"
COL_TEAL <- "#0F8A7E"

make_server <- function(data) {
  schools <- data$schools
  assessments <- data$assessments
  years_asc <- sort(data$years)

  # Most recent name for any school ID (used for notifications and tray chips when a
  # school is not in the current record year).
  latest_name <- schools |>
    dplyr::arrange(dplyr::desc(year)) |>
    dplyr::distinct(school_id, .keep_all = TRUE)
  latest_name <- setNames(latest_name$school_name, latest_name$school_id)

  function(input, output, session) {

    state <- reactiveValues(
      inspected_id = NULL,
      selected_ids = character(0)
    )

    # ---- View switching ------------------------------------------------------
    go <- function(view) nav_select("views", view)
    observeEvent(input$back_to_map, go("explore"))
    observeEvent(input$back_to_map_invalid, go("explore"))
    observeEvent(input$go_compare, {
      if (length(state$selected_ids) >= 2) go("compare")
    })

    # Step indicator pill (A2), shown in both headers. Clicking a step navigates:
    #   Explore -> View 1, scrolled to the top (How to use + filters);
    #   Select  -> View 1, scrolled to the school list;
    #   Compare -> View 2 (with fewer than 2 schools it shows the validation message).
    # www/app.js scrolls once the view is visible.
    observeEvent(input$step_click, {
      step <- input$step_click$step
      if (identical(step, "compare")) return(go("compare"))
      go("explore")
      session$sendCustomMessage("scroll-to", list(
        id = if (identical(step, "select")) "explore-list" else "explore-top"))
    })
    # The highlighted step follows the view and the tray: Compare = View 2,
    # Select = 1+ schools in the tray, Explore = otherwise.
    current_step <- reactive({
      if (identical(input$views, "compare")) "compare"
      else if (length(state$selected_ids) >= 1) "select" else "explore"
    })
    observe(session$sendCustomMessage("set-step", list(step = current_step())))

    # "About the data" (A4): footer links in both views and the How-to strip.
    observeEvent(input$about_data, showModal(about_data_modal()))

    # ---- Filters -------------------------------------------------------------
    # Municipality choices depend on the record year; keep the current choice if it
    # still exists in the new year.
    observeEvent(input$f_year, {
      munis <- municipality_choices(schools, input$f_year)
      keep <- if (isTruthy(input$f_muni) && input$f_muni %in% munis) input$f_muni else
        if (DEFAULT_MUNICIPALITY %in% munis) DEFAULT_MUNICIPALITY else munis[1]
      updateSelectizeInput(session, "f_muni", choices = munis, selected = keep)
    }, ignoreInit = TRUE)

    reset_filters <- function() {
      updateSelectInput(session, "f_year", selected = data$years[1])
      updateSelectizeInput(session, "f_muni",
                           choices = municipality_choices(schools, data$years[1]),
                           selected = DEFAULT_MUNICIPALITY)
      updateSelectInput(session, "f_type", selected = "All")
      updateSelectInput(session, "f_lang", selected = "All")
    }
    observeEvent(input$reset_filters, reset_filters())
    observeEvent(input$reset_filters_empty, reset_filters())

    # One filtered reactive drives map, list, count and details together.
    filtered <- reactive({
      req(input$f_year, input$f_muni)
      d <- schools[schools$year == input$f_year & schools$municipality %in% input$f_muni, ]
      if (!identical(input$f_type, "All")) d <- d[d$school_type == input$f_type, ]
      if (!identical(input$f_lang, "All")) d <- d[d$school_language %in% input$f_lang, ]
      d
    })

    # All eligible schools in the selected municipality + record year, ignoring the
    # type/language filters. This set defines the comparison (tray, View 2, 2b context).
    muni_year <- reactive({
      req(input$f_year, input$f_muni)
      schools[schools$year == input$f_year & schools$municipality %in% input$f_muni, ]
    })

    name_of <- function(ids) {
      d <- muni_year()
      nm <- d$school_name[match(ids, d$school_id)]
      ifelse(is.na(nm), latest_name[ids], nm)
    }

    # Only a municipality or year change drops tray schools (the comparison is defined
    # by municipality + year). Type/language changes keep the tray intact, even when a
    # selected school is hidden from the current list and map. Debounced so multi-input
    # changes (e.g. Reset) settle first.
    muni_year_settled <- debounce(muni_year, 400)
    observeEvent(muni_year_settled(), {
      ids <- unique(muni_year_settled()$school_id)
      sel <- isolate(state$selected_ids)
      dropped <- sel[!sel %in% ids]
      if (length(dropped)) {
        state$selected_ids <- sel[sel %in% ids]
        showNotification(
          paste0("Removed from comparison (not in ", isolate(input$f_muni), ", ",
                 year_label(isolate(input$f_year)), "): ",
                 paste(latest_name[dropped], collapse = "; "), "."),
          type = "warning", duration = 8)
      }
    })
    # The inspected school clears if it leaves the filtered set (any filter).
    filtered_settled <- debounce(filtered, 400)
    observeEvent(filtered_settled(), {
      insp <- isolate(state$inspected_id)
      if (!is.null(insp) && !insp %in% filtered_settled()$school_id) state$inspected_id <- NULL
    })

    output$match_count <- renderText({
      n <- length(unique(filtered()$school_id))
      sprintf("%d %s match your filters", n, if (n == 1) "school" else "schools")
    })

    # ---- Inspect (details) -----------------------------------------------------
    # Map click scrolls the list row into view; row click does not need to.
    scroll_on_inspect <- FALSE
    inspect <- function(id, scroll) {
      if (is.null(id) || !id %in% filtered()$school_id) return(invisible())
      scroll_on_inspect <<- scroll
      state$inspected_id <- id
      # Same school clicked again: still scroll it into view.
      session$sendCustomMessage("inspect-row", list(id = id, scroll = scroll))
    }
    observeEvent(input$row_click, inspect(input$row_click, FALSE))
    observeEvent(input$map_marker_click, {
      inspect(sub("^(sel|nm)_", "", input$map_marker_click$id), TRUE)
    })
    observeEvent(state$inspected_id, {
      session$sendCustomMessage("inspect-row",
                                list(id = state$inspected_id, scroll = scroll_on_inspect))
    }, ignoreNULL = FALSE)

    # ---- Selection (comparison tray) -------------------------------------------
    observeEvent(input$compare_click, {
      id <- input$compare_click
      sel <- state$selected_ids
      if (id %in% sel) {
        state$selected_ids <- setdiff(sel, id)          # "✓ Added" clicked: remove
      } else if (length(sel) < MAX_SELECTED && id %in% filtered()$school_id) {
        state$selected_ids <- c(sel, id)                # append: number = position
      }
    })
    observeEvent(input$tray_remove, {
      state$selected_ids <- setdiff(state$selected_ids, input$tray_remove)  # renumbers
    })

    # ---- 1c List ---------------------------------------------------------------
    output$school_list <- renderUI({
      d <- filtered()
      sel <- state$selected_ids
      insp <- isolate(state$inspected_id)   # inspect toggles the row class in JS
      key <- div(class = "list-key", `data-key` = paste(input$f_year, input$f_muni,
                                                        input$f_type, input$f_lang, sep = "|"))
      if (!nrow(d)) {
        return(tagList(key, div(
          class = "empty-state",
          p(class = "empty-title", "No schools match these filters."),
          p("Try another school type or language, or reset the filters."),
          tags$button(type = "button", class = "btn btn-reset js-reset-filters", "Reset filters"))))
      }
      num <- match(d$school_id, sel)
      ord <- if (identical(input$sort_by, "enrolment")) {
        # Published numbers (all >= 50) first, then "fewer than 50" (SP), then no data (NA).
        grp <- match(enrolment_kind(d$enrolment_value, d$enrolment_source_code), c("number", "sp", "na"))
        order(grp, -d$enrolment_value, d$school_name)
      } else {
        # "Selected first": selected schools in selection order, then A-Z.
        order(is.na(num), num, d$school_name)
      }
      d <- d[ord, ]; num <- num[ord]
      # One shared scale across ALL matching schools (including rows reached by
      # scrolling); bars start at zero.
      max_e <- suppressWarnings(max(d$enrolment_value, na.rm = TRUE))
      full <- length(sel) >= MAX_SELECTED
      rows <- lapply(seq_len(nrow(d)), function(i) {
        pct <- if (is.finite(max_e) && !is.na(d$enrolment_value[i]))
          100 * d$enrolment_value[i] / max_e else NA
        school_row(d[i, ], pct,
                   badge = if (!is.na(num[i])) num[i],
                   inspected = identical(d$school_id[i], insp),
                   added = !is.na(num[i]), tray_full = full)
      })
      tagList(key, rows)
    })

    # ---- 1b Map ------------------------------------------------------------------
    output$map <- leaflet::renderLeaflet({
      leaflet::leaflet(options = leaflet::leafletOptions(zoomControl = TRUE, minZoom = 4)) |>
        # Light grey basemap so roads/parks stay pale. (CARTO Positron now returns an
        # "API key required" tile, so Esri's keyless Light Gray Canvas is used.)
        leaflet::addProviderTiles(leaflet::providers$Esri.WorldGrayCanvas) |>
        # Panes keep the layer order fixed: grey markers < numbered markers < ring.
        leaflet::addMapPane("base", zIndex = 410) |>
        leaflet::addMapPane("sel", zIndex = 420) |>
        leaflet::addMapPane("ring", zIndex = 430) |>
        leaflet::setView(-79.4, 43.7, zoom = 9)
    })
    # Proxy updates must wait until the map exists in the browser.
    map_ready <- reactiveVal(FALSE)
    observeEvent(input$map_zoom, map_ready(TRUE), once = TRUE)

    # Base layer: equal-size grey markers for every matching school with a location
    # (size never encodes enrolment). Refit whenever the filters change.
    # The fit itself runs in the browser (www/app.js "fit-map"): it re-measures the map
    # container first (Leaflet caches its size, which goes stale while the map view is
    # hidden and made fitBounds zoom to street level), caps the zoom at 14, uses setView
    # for a single school, and defers the fit if the map is currently hidden. An empty
    # result keeps the previous view; the next non-empty result refits as usual.
    observe({
      req(map_ready())
      d <- filtered()
      loc <- d[d$has_location & is.finite(d$latitude) & is.finite(d$longitude), ]
      p <- leaflet::leafletProxy("map") |> leaflet::clearGroup("base")
      if (!nrow(loc)) return()
      p |> leaflet::addCircleMarkers(
        data = loc, lng = ~longitude, lat = ~latitude, layerId = ~school_id, group = "base",
        radius = 7, stroke = TRUE, color = "#8E9A9F", weight = 1.5, opacity = 1,
        fillColor = "#C3CCCF", fillOpacity = 1, label = ~school_name,
        options = leaflet::pathOptions(pane = "base"))
      single <- nrow(loc) == 1 ||
        (diff(range(loc$latitude)) < 0.002 && diff(range(loc$longitude)) < 0.002)
      session$sendCustomMessage("fit-map", list(
        single = single,
        lat1 = min(loc$latitude), lng1 = min(loc$longitude),
        lat2 = max(loc$latitude), lng2 = max(loc$longitude)))
    })

    # Overlay layers: numbered markers for selected schools, teal outer ring for the
    # inspected school. Redrawn on selection/inspection changes only (no refit).
    observe({
      req(map_ready())
      d <- filtered()
      sel <- state$selected_ids
      insp <- state$inspected_id
      p <- leaflet::leafletProxy("map") |> leaflet::clearGroup("sel") |> leaflet::clearGroup("ring")

      s <- d[d$school_id %in% sel & d$has_location, ]
      if (nrow(s)) {
        s$num <- as.character(match(s$school_id, sel))
        p <- p |>
          leaflet::addCircleMarkers(
            data = s, lng = ~longitude, lat = ~latitude, layerId = ~paste0("sel_", school_id),
            group = "sel", radius = 11, color = COL_INK, weight = 2, opacity = 1,
            fillColor = "#FFFFFF", fillOpacity = 1, label = ~num,
            labelOptions = leaflet::labelOptions(noHide = TRUE, direction = "center",
                                                 textOnly = TRUE, className = "map-num"),
            options = leaflet::pathOptions(pane = "sel")) |>
          # Transparent hit area on top of the numbered marker: shows the school name on
          # hover (permanent name labels overlapped when selected schools are close
          # together) and forwards clicks as "nm_<id>" (inspect).
          leaflet::addCircleMarkers(
            data = s, lng = ~longitude, lat = ~latitude, layerId = ~paste0("nm_", school_id),
            group = "sel", radius = 11, stroke = FALSE, fillColor = "#FFFFFF",
            fillOpacity = 0, label = ~school_name,
            options = leaflet::pathOptions(pane = "sel"))
      }

      i <- d[d$school_id %in% insp & d$has_location, ]
      if (nrow(i)) {
        is_sel <- i$school_id %in% sel
        p <- p |> leaflet::addCircleMarkers(
          data = i, lng = ~longitude, lat = ~latitude, layerId = "ring", group = "ring",
          radius = if (is_sel) 16 else 12, color = COL_TEAL, weight = 3, opacity = 1, fill = FALSE,
          label = ~school_name,
          labelOptions = leaflet::labelOptions(noHide = TRUE, direction = "right",
                                               offset = c(if (is_sel) 18 else 14, 0), textOnly = TRUE,
                                               className = "map-name map-name-inspected"),
          options = leaflet::pathOptions(pane = "ring", interactive = FALSE))
      }
    })

    output$map_empty <- renderUI({
      if (!nrow(filtered())) div(class = "map-empty", div("No schools to show"))
    })
    output$map_note <- renderUI({
      n_missing <- sum(!filtered()$has_location)
      if (n_missing) p(class = "map-note",
                       sprintf("%d %s without a recorded location %s listed but not mapped.",
                               n_missing, if (n_missing == 1) "school" else "schools",
                               if (n_missing == 1) "is" else "are"))
    })

    # ---- 1d Details ------------------------------------------------------------
    output$details <- renderUI({
      id <- state$inspected_id
      d <- filtered()
      s <- d[d$school_id %in% id, ]
      if (!nrow(s)) {
        return(tagList(section_title("1d", "School details", level = "h3"),
                       p(class = "placeholder-text", "Click a school on the map or in the list")))
      }
      school_details(s[1, ])
    })

    # ---- 1e Tray ---------------------------------------------------------------
    output$tray <- renderUI({
      sel <- state$selected_ids
      n <- length(sel)
      names <- name_of(sel)
      slots <- lapply(seq_len(MAX_SELECTED), function(k) {
        if (k <= n) tray_chip(k, names[k], sel[k])
        else tray_empty_slot(if (k <= 2) "Add a school" else "Add one more")
      })
      tagList(
        div(class = "tray-title",
            h3(class = "section-title", `data-section` = "1e",
               sprintf("Comparison tray (%d/%d)", n, MAX_SELECTED)),
            p(class = "section-subtitle", "Choose 2–3 schools")),
        div(class = "tray-slots", slots),
        tags$button(type = "button", class = "btn-compare-go js-go-compare",
                    disabled = if (n < 2) NA,
                    if (n >= 2) sprintf("Compare %d schools", n) else "Compare schools"))
    })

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
        div(class = "selected-item", `data-id` = sel[k], tabindex = "0",
            `aria-label` = paste("Highlight", name_of(sel[k]), "in all charts"),
            number_badge(k),
            div(div(class = "selected-name", name_of(sel[k])),
                div(class = "selected-meta", paste(c(grades, size), collapse = " · "))))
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
}
