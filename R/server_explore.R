# R/server_explore.R
# View 1 (Explore) server logic: filters, map, list, details and the comparison tray.
# Called from make_server() in R/server.R, which documents state, data and scope.

explore_server <- function(input, output, session, state, data, scope) {
  schools <- data$schools
  name_of <- scope$name_of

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
  # The fit itself runs in the browser (www/explore.js "fit-map"): it re-measures the map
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

  # Overlay layers: numbered markers for selected schools, dark outer ring for the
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
          group = "sel", radius = 11, color = THEME$ink, weight = 2, opacity = 1,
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
        radius = if (is_sel) 16 else 12, color = THEME$viewing, weight = 3, opacity = 1, fill = FALSE,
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
}
