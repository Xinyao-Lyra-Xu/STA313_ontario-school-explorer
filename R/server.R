# R/server.R
# Shared state and server logic.
# Stage 2 scope: filters -> count / list / map with real data, view switching.
# Selection, inspection, tray and leafletProxy updates arrive in Stage 3.

make_server <- function(data) {
  schools <- data$schools

  function(input, output, session) {

    # Shared state (CODER_BRIEF s.8). Filled in Stage 3.
    state <- reactiveValues(
      inspected_id = NULL,          # school currently in the details panel
      selected_ids = character(0)   # ordered, max 3
    )

    # ---- View switching (inputs and state survive because views are hidden, not
    # re-rendered) ----
    go <- function(view) nav_select("views", view)
    observeEvent(input$nav_explore, go("explore"))
    observeEvent(input$nav_select,  go("explore"))
    observeEvent(input$nav_compare, go("compare"))
    observeEvent(input$back_to_map, go("explore"))

    # ---- Filters ----
    # Municipality choices depend on the record year; keep the current choice if it
    # still exists in the new year.
    observeEvent(input$f_year, {
      munis <- municipality_choices(schools, input$f_year)
      keep <- if (isTruthy(input$f_muni) && input$f_muni %in% munis) input$f_muni else
        if (DEFAULT_MUNICIPALITY %in% munis) DEFAULT_MUNICIPALITY else munis[1]
      updateSelectizeInput(session, "f_muni", choices = munis, selected = keep)
    }, ignoreInit = TRUE)

    observeEvent(input$reset_filters, {
      updateSelectInput(session, "f_year", selected = data$years[1])
      munis <- municipality_choices(schools, data$years[1])
      updateSelectizeInput(session, "f_muni", choices = munis, selected = DEFAULT_MUNICIPALITY)
      updateSelectInput(session, "f_type", selected = "All")
      updateSelectInput(session, "f_lang", selected = "All")
    })

    # One filtered reactive drives map, list and count together.
    filtered <- reactive({
      req(input$f_year, input$f_muni)
      d <- schools[schools$year == input$f_year & schools$municipality %in% input$f_muni, ]
      if (!identical(input$f_type, "All")) d <- d[d$school_type == input$f_type, ]
      if (!identical(input$f_lang, "All")) d <- d[d$school_language %in% input$f_lang, ]
      d
    })

    output$match_count <- renderText({
      n <- length(unique(filtered()$school_id))
      sprintf("%d %s match your filters", n, if (n == 1) "school" else "schools")
    })

    # ---- 1c List ----
    output$school_list <- renderUI({
      d <- filtered()
      if (!nrow(d)) {
        return(div(class = "empty-state",
                   p(class = "empty-title", "No schools match these filters."),
                   p("Try another school type or language, or reset the filters."),
                   actionButton("reset_filters_empty", "Reset filters", class = "btn-reset")))
      }
      # Sorting never changes selection numbers (Stage 3). With nothing selected,
      # "Selected first" falls back to alphabetical order.
      ord <- if (identical(input$sort_by, "enrolment")) {
        order(-ifelse(is.na(d$enrolment_value), -Inf, d$enrolment_value), d$school_name)
      } else {
        order(d$school_name)
      }
      d <- d[ord, ]
      # One shared scale across ALL matching schools (including rows reached by
      # scrolling); bars start at zero.
      max_e <- suppressWarnings(max(d$enrolment_value, na.rm = TRUE))
      rows <- lapply(seq_len(nrow(d)), function(i) {
        pct <- if (is.finite(max_e) && !is.na(d$enrolment_value[i])) 100 * d$enrolment_value[i] / max_e else NA
        school_row(d[i, ], pct)
      })
      tagList(rows, tags$script(HTML("window.updateListFooter && window.updateListFooter();")))
    })
    observeEvent(input$reset_filters_empty, {
      updateSelectInput(session, "f_type", selected = "All")
      updateSelectInput(session, "f_lang", selected = "All")
    })

    # ---- 1b Map ----
    output$map <- leaflet::renderLeaflet({
      d <- filtered()
      loc <- d[d$has_location, ]
      m <- leaflet::leaflet(options = leaflet::leafletOptions(zoomControl = TRUE)) |>
        # Light grey basemap so roads/parks stay pale. (CARTO Positron now returns an
        # "API key required" tile, so Esri's keyless Light Gray Canvas is used.)
        leaflet::addProviderTiles(leaflet::providers$Esri.WorldGrayCanvas)
      if (nrow(loc)) {
        # Equal-size grey markers: size never encodes enrolment.
        m <- m |>
          leaflet::addCircleMarkers(
            data = loc, lng = ~longitude, lat = ~latitude, layerId = ~school_id,
            radius = 7, stroke = TRUE, color = "#8E9A9F", weight = 1.5,
            fillColor = "#C3CCCF", fillOpacity = 1, label = ~school_name) |>
          leaflet::fitBounds(min(loc$longitude), min(loc$latitude),
                             max(loc$longitude), max(loc$latitude))
      } else {
        m <- m |> leaflet::setView(-79.4, 43.7, zoom = 6)
      }
      m
    })
    output$map_note <- renderUI({
      n_missing <- sum(!filtered()$has_location)
      if (n_missing) p(class = "map-note",
                       sprintf("%d %s without a recorded location %s listed but not mapped.",
                               n_missing, if (n_missing == 1) "school" else "schools",
                               if (n_missing == 1) "is" else "are"))
    })

    # ---- 1d Details (placeholder until Stage 3) ----
    output$details <- renderUI({
      tagList(section_title("1d", "School details", level = "h3"),
              p(class = "placeholder-text", "Click a school on the map or in the list"))
    })

    # ---- 1e Tray (empty until Stage 3) ----
    output$tray <- renderUI({
      n <- length(state$selected_ids)
      tagList(
        div(class = "tray-title",
            h3(class = "section-title", span(class = "section-id", "1e"),
               sprintf("Comparison tray (%d/3)", n)),
            p(class = "section-subtitle", "Choose 2–3 schools")),
        div(class = "tray-slots", tray_empty_slot("Add a school"),
            tray_empty_slot("Add a school"), tray_empty_slot("Add one more")),
        tags$button(type = "button", class = "btn-compare-go", disabled = NA,
                    if (n >= 2) sprintf("Compare %d schools", n) else "Compare schools"))
    })

    # ---- View 2 (layout only) ----
    output$compare_subtitle <- renderText({
      paste(input$f_muni, "·", year_label(input$f_year))
    })
    output$size_subtitle <- renderText({
      paste("Selected schools among other secondary schools in", input$f_muni)
    })
    output$compare_selected <- renderUI({
      p(class = "placeholder-text",
        "Choose 2–3 schools in the comparison tray to compare them here.")
    })
  }
}
