# R/server_explore.R
# View 1 (Explore) server logic: city at a glance, filters, map (identity markers, hover
# cards, home pin, colour-by), list, docked details and the comparison tray.
# Called from make_server() in R/server.R, which documents state, data and scope.

# Data prepared once per app (not per session): enrolment by school x record year for
# the sparklines, and the low-income measure for colour-by.
explore_static <- local({
  cache <- NULL
  function(data) {
    if (!is.null(cache)) return(cache)
    s <- data$schools
    years_asc <- sort(data$years)
    ids <- sort(unique(s$school_id))
    enrol <- matrix(NA_real_, length(ids), length(years_asc), dimnames = list(ids, years_asc))
    enrol[cbind(match(s$school_id, ids), match(s$year, years_asc))] <- s$enrolment_value
    cache <<- list(years_asc = years_asc, enrol = enrol, low_income = explore_low_income(s))
    cache
  }
})

# % of school-aged children who live in low-income households, per school x record year.
# TEMPORARY until Module A adds the student-population columns to data$schools (A1): it
# reads this one column from the same source file and applies the same D1 scale rule as
# the assessment columns (correct_scale(), per record year; 2023-24 is stored as
# proportions). Once data$schools has a `low_income` column, that column is used instead.
explore_low_income <- function(s) {
  if ("low_income" %in% names(s))
    return(data.frame(school_id = s$school_id, year = s$year, value = s$low_income))
  col <- "percentage_of_school_aged_children_who_live_in_low_income_households"
  raw <- readr::read_csv(DATA_PATH, col_types = readr::cols(.default = readr::col_character()),
                         na = character(0), progress = FALSE,
                         col_select = dplyr::all_of(c("year", "school_number", col)))
  raw <- raw[paste(raw$school_number, raw$year) %in% paste(s$school_id, s$year), ]
  v <- suppressWarnings(as.numeric(raw[[col]]))
  data.frame(school_id = raw$school_number, year = raw$year,
             value = correct_scale(v, raw$year)$value, stringsAsFactors = FALSE)
}

explore_server <- function(input, output, session, state, data, scope) {
  schools <- data$schools
  assessments <- data$assessments
  name_of <- scope$name_of
  st <- explore_static(data)
  years_asc <- st$years_asc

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

  # Results for the selected record year, and the record years a sparkline covers.
  year_assess <- reactive(assessments[assessments$year == input$f_year, ])
  spark_years <- reactive(years_asc[years_asc <= input$f_year])
  spark <- function(id, w, h, cls) {
    yrs <- spark_years()
    enrol_sparkline(st$enrol[id, yrs], yrs, w, h, cls)
  }

  # ---- City at a glance (B0) ---------------------------------------------------
  # Task: orient a first-time visitor (how many schools, how big, how results vary).
  output$hero <- renderUI({
    g <- city_glance(scope$muni_year(), year_assess(), input$f_muni, input$f_year)
    tagList(
      div(class = "hero-text",
          div(class = "hero-eyebrow", "City at a glance"),
          p(class = "hero-sentence", g$sentence)),
      div(class = "hero-stats",
          lapply(g$stats, function(s) div(class = "stat-card",
                                           div(class = "stat-value", s$value),
                                           div(class = "stat-label", s$label)))))
  })

  # ---- Home pin (B2) -------------------------------------------------------------
  # Task: find schools near home. Clicking the map background places or moves the pin;
  # nothing is stored and no address is looked up. Distances are straight-line.
  home <- reactiveVal(NULL)
  observeEvent(input$map_click, home(list(lat = input$map_click$lat, lng = input$map_click$lng)))
  # Keyboard alternative to clicking the map: the current map centre.
  observeEvent(input$home_centre, {
    c0 <- input$map_center
    if (!is.null(c0)) home(list(lat = c0$lat, lng = c0$lng))
  })
  observeEvent(input$home_clear, home(NULL))
  # Another municipality is another search area, so the pin is cleared.
  observeEvent(input$f_muni, home(NULL), ignoreInit = TRUE)

  # Setting a home adds "Distance (near → far)" and switches to it once; clearing it
  # removes the option (and goes back to "Selected first" if distance was in use).
  had_home <- FALSE
  observeEvent(home(), {
    has <- !is.null(home())
    if (has == had_home) return()
    had_home <<- has
    updateActionButton(session, "home_clear", disabled = !has)
    ch <- c("Selected first" = "selected", "Enrolment (high → low)" = "enrolment")
    if (has) ch <- c(ch, "Distance (near → far)" = "distance")
    cur <- isolate(input$sort_by)
    updateSelectInput(session, "sort_by", choices = ch,
                      selected = if (has) "distance" else if (identical(cur, "distance")) "selected" else cur)
  }, ignoreNULL = FALSE, ignoreInit = TRUE)

  # Straight-line distance (km) from home for every school in the filtered set.
  dist_km <- reactive({
    h <- home(); d <- filtered()
    km <- if (is.null(h)) rep(NA_real_, nrow(d))
          else ifelse(d$has_location, haversine_km(h$lat, h$lng, d$latitude, d$longitude), NA_real_)
    setNames(km, d$school_id)
  })
  # The home hint lives in the legend line above the map, so no card can cover it.
  output$home_hint <- renderUI({
    if (is.null(home())) "Click the map to set your home"
    else "Home set · click the map to move it · straight-line distances"
  })
  output$list_note <- renderUI({
    if (!is.null(home()))
      p(class = "list-note", "Distances: straight-line from your home pin, not travel time.")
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
  # Task: put the map back in full view once the details are read.
  observeEvent(input$details_close, state$inspected_id <- NULL)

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
    dk <- dist_km()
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
    } else if (identical(input$sort_by, "distance") && any(!is.na(dk))) {
      # Near to far; schools without a location go last.
      order(is.na(dk), dk, d$school_name)
    } else {
      # "Selected first": selected schools in selection order, then A-Z.
      order(is.na(num), num, d$school_name)
    }
    d <- d[ord, ]; num <- num[ord]; dk <- dk[d$school_id]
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
                 added = !is.na(num[i]), tray_full = full,
                 dist_km = dk[[i]], spark = spark(d$school_id[i], 64, 18, "spark spark-row"))
    })
    tagList(key, rows)
  })

  # ---- Colour markers by (B5) ------------------------------------------------------
  # Task: see how one measure varies across the city (change mapping). One sequential
  # slate ramp; missing values are hollow, dashed markers; marker size never changes.
  colour_data <- reactive({
    opt <- if (COLOUR_BY_ENABLED) input$colour_by else "none"
    if (is.null(opt) || identical(opt, "none")) return(NULL)
    d <- filtered(); yr <- input$f_year
    if (opt == "math" && yr < MATH_DESTREAMED_START) {
      return(list(opt = opt, unavailable = paste0(
        "Before ", year_label(MATH_DESTREAMED_START), ", Grade 9 math was reported separately for ",
        "Academic and Applied courses, so it can't colour the map for ", year_label(yr),
        ". Choose the OSSLT or a later data year.")))
    }
    v <- switch(opt,
      math = , osslt = {
        a <- assessments[assessments$year == yr & assessments$measure == opt, ]
        a$value[match(d$school_id, a$school_id)]
      },
      enrolment = d$enrolment_value,
      low_income = {
        li <- st$low_income[st$low_income$year == yr, ]
        li$value[match(d$school_id, li$school_id)]
      })
    list(opt = opt, value = setNames(v, d$school_id),
         label = c(math = "Grade 9 math (% meeting the provincial standard)",
                   osslt = "Grade 10 literacy (% passing the OSSLT on the first attempt)",
                   enrolment = "Total enrolment (students)",
                   low_income = "School-aged children who live in low-income households (%)")[[opt]],
         period = if (opt %in% c("math", "osslt") && yr %in% CARRIED_BLOCK)
           paste0(year_label(CARRIED_BLOCK_PERIOD), " assessment") else year_label(yr),
         n_sp = if (opt == "enrolment") sum(d$enrolment_source_code[d$has_location] %in% "SP") else 0)
  })
  colour_fn <- function(vals) {
    rng <- range(vals)
    if (diff(rng) == 0) return(function(x) rep(THEME$ramp[3], length(x)))
    leaflet::colorNumeric(THEME$ramp, domain = rng)
  }
  output$colour_legend <- renderUI({
    cd <- colour_data()
    if (is.null(cd)) return(NULL)
    if (!is.null(cd$unavailable)) return(div(class = "colour-legend is-unavailable", p(cd$unavailable)))
    d <- filtered()
    v <- cd$value[d$school_id[d$has_location]]
    ok <- v[!is.na(v)]; n_na <- sum(is.na(v))
    fmt <- if (cd$opt == "enrolment") fmt_int else fmt_pct
    div(class = "colour-legend", role = "group", `aria-label` = paste("Map colours:", cd$label),
        div(class = "legend-title", cd$label, span(class = "legend-period", paste0(" · ", cd$period))),
        if (length(ok)) tagList(div(class = "legend-ramp", `aria-hidden` = "true"),
                                div(class = "legend-ends", span(fmt(min(ok))), span(fmt(max(ok)))))
        else p(class = "legend-none", "No school on the map has a value for this measure."),
        div(class = "legend-na", span(class = "legend-hollow", `aria-hidden` = "true"),
            sprintf("N/A: %d %s", n_na, if (n_na == 1) "school" else "schools"),
            if (cd$n_sp) span(class = "legend-na-note",
                              sprintf(" (including %d with fewer than 50 students, not published)", cd$n_sp))),
        p(class = "legend-caption", "Not a rating: it shows how one measure varies across the city."))
  })
  # The legend sits on the map and is hidden while empty, so it renders even when hidden.
  outputOptions(output, "colour_legend", suspendWhenHidden = FALSE)

  # ---- Hover cards (B3) ------------------------------------------------------------
  # Task: details on demand without leaving the map. Hover only previews; click inspects.
  hover_cards <- reactive({
    d <- filtered(); a <- year_assess(); dk <- dist_km(); yrs <- spark_years(); yr <- input$f_year
    vapply(seq_len(nrow(d)), function(i) {
      id <- d$school_id[i]
      hover_card_html(d[i, ], result_lines(a[a$school_id == id, ], yr),
                      spark(id, 200, 34, "spark spark-hc"), yrs, dk[[id]])
    }, "")
  })
  hover_label <- function(cards) lapply(cards, HTML)
  hover_opts <- function(dy) leaflet::labelOptions(className = "hover-card", direction = "auto",
                                                   opacity = 1, offset = c(0, dy))

  # ---- 1b Map ------------------------------------------------------------------
  output$map <- leaflet::renderLeaflet({
    leaflet::leaflet(options = leaflet::leafletOptions(zoomControl = TRUE, minZoom = 4)) |>
      # Light grey basemap so roads/parks stay pale. (CARTO Positron now returns an
      # "API key required" tile, so Esri's keyless Light Gray Canvas is used.) CSS
      # lightens the tiles further so the school markers lead.
      leaflet::addProviderTiles(leaflet::providers$Esri.WorldGrayCanvas) |>
      # Panes keep the layer order fixed: home rings < grey markers < school marks <
      # viewing ring < home pin.
      leaflet::addMapPane("homerings", zIndex = 405) |>
      leaflet::addMapPane("base", zIndex = 410) |>
      leaflet::addMapPane("sel", zIndex = 420) |>
      leaflet::addMapPane("ring", zIndex = 430) |>
      leaflet::addMapPane("homepin", zIndex = 440) |>
      leaflet::setView(-79.4, 43.7, zoom = 9)
  })
  # Proxy updates must wait until the map exists in the browser.
  map_ready <- reactiveVal(FALSE)
  observeEvent(input$map_zoom, map_ready(TRUE), once = TRUE)

  # Base layer: equal-size markers for every matching school with a location (size never
  # encodes enrolment), in context grey or the colour-by ramp. The map refits only when
  # the filters change, not when colours, hover cards or the home pin change.
  # The fit itself runs in the browser (www/explore.js "fit-map"): it re-measures the map
  # container first (Leaflet caches its size, which goes stale while the map view is
  # hidden and made fitBounds zoom to street level), caps the zoom at 14, uses setView
  # for a single school, and defers the fit if the map is currently hidden. An empty
  # result keeps the previous view; the next non-empty result refits as usual.
  last_fit <- NULL
  observe({
    req(map_ready())
    d <- filtered()
    cards <- hover_cards()
    cd <- colour_data()
    key <- paste(input$f_year, input$f_muni, input$f_type, input$f_lang, sep = "|")
    keep <- d$has_location & is.finite(d$latitude) & is.finite(d$longitude)
    loc <- d[keep, ]; cards <- cards[keep]
    p <- leaflet::leafletProxy("map") |> leaflet::clearGroup("base")
    if (!nrow(loc)) return()
    n <- nrow(loc)
    fill <- rep(THEME$context, n); fop <- rep(1, n); stroke <- rep(THEME$faint, n); dash <- rep("", n)
    if (!is.null(cd) && is.null(cd$unavailable)) {
      v <- cd$value[loc$school_id]; ok <- !is.na(v)
      if (any(ok)) fill[ok] <- colour_fn(v[ok])(v[ok])
      fop[!ok] <- 0; stroke[!ok] <- THEME$muted; dash[!ok] <- "3 3"
    }
    p |> leaflet::addCircleMarkers(
      data = loc, lng = ~longitude, lat = ~latitude, layerId = ~school_id, group = "base",
      radius = 7, stroke = TRUE, color = stroke, weight = 1.5, opacity = 1,
      fillColor = fill, fillOpacity = fop, dashArray = dash,
      label = hover_label(cards), labelOptions = hover_opts(-6),
      options = leaflet::pathOptions(pane = "base", bubblingMouseEvents = FALSE))
    if (!identical(key, last_fit)) {
      last_fit <<- key
      single <- n == 1 ||
        (diff(range(loc$latitude)) < 0.002 && diff(range(loc$longitude)) < 0.002)
      session$sendCustomMessage("fit-map", list(
        single = single,
        lat1 = min(loc$latitude), lng1 = min(loc$longitude),
        lat2 = max(loc$latitude), lng2 = max(loc$longitude)))
    }
  })

  # Overlay layers: identity marks for selected schools (colour + shape + number, B-ID)
  # and the dark ring for the inspected school. Redrawn on selection/inspection changes
  # only (no refit).
  observe({
    req(map_ready())
    d <- filtered()
    sel <- state$selected_ids
    insp <- state$inspected_id
    cards <- hover_cards()
    p <- leaflet::leafletProxy("map") |> leaflet::clearGroup("sel") |> leaflet::clearGroup("ring")

    i_sel <- which(d$school_id %in% sel & d$has_location)
    if (length(i_sel)) {
      s <- d[i_sel, ]
      num <- match(s$school_id, sel)
      icons <- leaflet::icons(
        iconUrl = vapply(num, id_marker_url, ""), iconWidth = 28, iconHeight = 28,
        iconAnchorX = 14, iconAnchorY = 14,
        className = paste0("sel-icon sel-num-", num, " sel-shape-", id_shape(num)))
      p <- p |> leaflet::addMarkers(
        data = s, lng = ~longitude, lat = ~latitude, layerId = ~paste0("sel_", school_id),
        group = "sel", icon = icons, label = hover_label(cards[i_sel]), labelOptions = hover_opts(-12),
        options = leaflet::markerOptions(pane = "sel", keyboard = TRUE))
    }

    i <- d[d$school_id %in% insp & d$has_location, ]
    if (nrow(i)) {
      is_sel <- i$school_id %in% sel
      p <- p |> leaflet::addCircleMarkers(
        data = i, lng = ~longitude, lat = ~latitude, layerId = "ring", group = "ring",
        radius = if (is_sel) 19 else 12, color = THEME$viewing, weight = 3, opacity = 1, fill = FALSE,
        label = ~school_name,
        labelOptions = leaflet::labelOptions(noHide = TRUE, direction = "right",
                                             offset = c(if (is_sel) 20 else 14, 0), textOnly = TRUE,
                                             className = "map-name map-name-inspected"),
        options = leaflet::pathOptions(pane = "ring", interactive = FALSE))
    }
  })

  # Home pin with 2, 5 and 10 km rings (B2). Non-interactive rings let clicks through,
  # so clicking again moves the pin.
  observe({
    req(map_ready())
    h <- home()
    p <- leaflet::leafletProxy("map") |> leaflet::clearGroup("home")
    if (is.null(h)) return()
    km <- c(2, 5, 10)
    p |>
      leaflet::addCircles(
        lng = rep(h$lng, 3), lat = rep(h$lat, 3), radius = km * 1000, group = "home",
        color = THEME$reference, weight = 1.2, opacity = 0.9, fill = FALSE, dashArray = "4 4",
        options = leaflet::pathOptions(pane = "homerings", interactive = FALSE)) |>
      leaflet::addLabelOnlyMarkers(
        lng = rep(h$lng, 3), lat = h$lat + km / 111.32, label = paste(km, "km"), group = "home",
        labelOptions = leaflet::labelOptions(noHide = TRUE, direction = "center", textOnly = TRUE,
                                             className = "ring-label"),
        options = leaflet::markerOptions(pane = "homerings", interactive = FALSE)) |>
      leaflet::addMarkers(
        lng = h$lng, lat = h$lat, layerId = "home", group = "home",
        icon = leaflet::makeIcon(home_icon_url(), iconWidth = 30, iconHeight = 30,
                                 iconAnchorX = 15, iconAnchorY = 15),
        options = leaflet::markerOptions(pane = "homepin", title = "Your home pin (not stored)"))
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

  # ---- 1d Details (docked on the map) -------------------------------------------
  output$details <- renderUI({
    id <- state$inspected_id
    d <- filtered()
    s <- d[d$school_id %in% id, ]
    if (!nrow(s)) return(NULL)
    s <- s[1, ]
    sel <- state$selected_ids
    school_details(s, result_lines(year_assess()[year_assess()$school_id == s$school_id, ], input$f_year),
                   spark = spark(s$school_id, 96, 26, "spark spark-detail"), years = spark_years(),
                   dist_km = dist_km()[[s$school_id]],
                   added = s$school_id %in% sel, tray_full = length(sel) >= MAX_SELECTED)
  })
  # The dock is hidden while empty, so it must render even when hidden.
  outputOptions(output, "details", suspendWhenHidden = FALSE)

  # ---- 1e Tray ---------------------------------------------------------------
  output$tray <- renderUI({
    sel <- state$selected_ids
    n <- length(sel)
    names <- name_of(sel)
    d <- scope$muni_year()
    slots <- lapply(seq_len(MAX_SELECTED), function(k) {
      if (k > n) return(tray_empty_slot(if (k <= 2) "Add a school" else "Add one more"))
      tray_chip(k, names[k], sel[k])
    })
    tagList(
      div(class = "tray-title",
          h3(class = "section-title", `data-section` = "1e",
             sprintf("Comparison tray (%d/%d)", n, MAX_SELECTED)),
          if (n < 2) p(class = "section-subtitle", "Add 2–3 schools with “+ Compare”")),
      div(class = "tray-slots", slots),
      tags$button(type = "button", class = "btn-compare-go js-go-compare",
                  disabled = if (n < 2) NA,
                  if (n >= 2) sprintf("Compare %d schools", n) else "Compare schools"))
  })
}
