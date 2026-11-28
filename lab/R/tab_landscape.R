# lab/R/tab_landscape.R
# Tab 1, Landscape: "Height = <scheme>", optionally "Colour = <a second scheme>".
# Tasks: characterize a distribution over space, find extremes (peaks / pits), compare
# two measures at once (bivariate), and watch change over time (year slider with play).

landscape_ui <- function(id, lab) {
  ns <- NS(id)
  munis <- municipality_choices(lab$schools, lab$years[1])
  yrs <- as.integer(substr(lab$years, 1, 4))
  # JS condition: does the height or colour scheme use option `key`?
  uses <- function(key) {
    ids <- names(SCHEMES)[vapply(SCHEMES, function(s) key %in% s$uses, logical(1))]
    arr <- paste0("['", paste(ids, collapse = "','"), "']")
    sprintf("%s.indexOf(input.height) >= 0 || %s.indexOf(input.colour) >= 0", arr, arr)
  }
  measure_cond <- paste("input.height == 'results' || input.colour == 'results' ||",
                        "((input.height == 'diversity' || input.colour == 'diversity') && input.diversity == 'spread')")
  pills <- function(inputId, label, choices, selected) {
    radioButtons(ns(inputId), label, choices = choices, selected = selected, inline = TRUE)
  }

  layout_sidebar(
    class = "lab-layout",
    sidebar = sidebar(
      width = 310, class = "lab-rail", open = "always",
      selectizeInput(ns("city"), "City", choices = munis, selected = DEFAULT_MUNICIPALITY),
      radioButtons(ns("system"), "School system",
                   choices = c("All" = "all", setNames(LAB_SYSTEMS, LAB_SYSTEMS)), selected = "all"),
      selectInput(ns("height"), "Height =", choices = SCHEME_CHOICES, selected = "count", selectize = FALSE),
      selectInput(ns("colour"), "Colour =", selectize = FALSE,
                  choices = c("Same as height" = "same", SCHEME_CHOICES), selected = "same"),
      conditionalPanel(uses("R"), ns = ns,
                       pills("R", "Within (radius R)", c("2 km" = 2, "5 km" = 5, "10 km" = 10), 5)),
      conditionalPanel(uses("h"), ns = ns,
                       pills("h", "Smoothing (bandwidth h)", c("2 km" = 2, "5 km" = 5, "10 km" = 10), 2)),
      conditionalPanel(measure_cond, ns = ns,
                       pills("measure", "Result", c("Grade 9 math" = "math", "OSSLT" = "osslt"), "math")),
      conditionalPanel(uses("students"), ns = ns,
                       pills("students", "Students", c("Total" = "total", "Average school size" = "average"), "total")),
      conditionalPanel(uses("demo"), ns = ns,
                       selectInput(ns("demo"), "Student measure", selectize = FALSE,
                                   choices = c("First language not English" = "lang_not_english",
                                               "New to Canada (non-English-speaking country)" = "new_to_canada",
                                               "Special education services" = "special_ed",
                                               "Low-income households (school-aged children)" = "low_income"))),
      conditionalPanel(uses("diversity"), ns = ns,
                       pills("diversity", "Diversity", c("Systems available" = "systems", "Spread of results" = "spread"), "systems")),
      div(class = "lab-year",
          sliderInput(ns("year"), "Data year", min = min(yrs), max = max(yrs), value = max(yrs), step = 1,
                      sep = "", ticks = FALSE,
                      animate = animationOptions(interval = 1800, loop = FALSE)),
          div(class = "lab-year-label", textOutput(ns("year_label"), inline = TRUE))),
      pills("view", "View", c("3D" = "3d", "Top view (2D)" = "2d"), "3d"),
      checkboxInput(ns("pins"), "Show the schools as pins", TRUE)
    ),
    div(class = "lab-main",
        div(class = "land-top",
            uiOutput(ns("head")),
            # Orientation inset: where the grid sits in the city (same tiles as the probe).
            div(class = "land-inset",
                leaflet::leafletOutput(ns("inset"), height = "190px"),
                div(class = "land-inset-key", "Dashed: grid · shaded: drawn area · ✚ = 0, 0 km · dot: spot under the pointer"))),
        div(class = "lab-plot-card",
            div(class = "lab-plot-hint", textOutput(ns("hint"), inline = TRUE)),
            plotly::plotlyOutput(ns("plot"), height = "600px")),
        uiOutput(ns("foot")))
  )
}

landscape_server <- function(id, lab) {
  moduleServer(id, function(input, output, session) {
    year <- reactive(sprintf("%d-%d", input$year, input$year + 1))
    output$year_label <- renderText(paste0(year_label(year()), if (year() %in% CARRIED_BLOCK)
      " · results repeat the 2018–19 assessment" else ""))
    fr <- reactive(city_frame(lab, input$city, year()))
    opts <- reactive(list(system = input$system, R = as.numeric(input$R), h = as.numeric(input$h),
                          measure = input$measure, students = input$students, demo = input$demo,
                          diversity = input$diversity))
    timed <- function(id) {
      t0 <- proc.time()[["elapsed"]]
      r <- run_scheme(id, fr(), opts())
      r$ms <- round(1000 * (proc.time()[["elapsed"]] - t0))
      r
    }
    hres <- reactive({ req(input$city, fr()$ok); timed(input$height) })
    cres <- reactive({
      req(fr()$ok)
      if (identical(input$colour, "same") || identical(input$colour, input$height)) NULL else timed(input$colour)
    })

    output$hint <- renderText(if (identical(input$view, "2d"))
      "Top view: shade = colour scheme, lines = height contours · hover any spot or school"
      else "Drag to rotate, scroll to zoom · hover the surface or a pin")

    output$head <- renderUI({
      if (!isTRUE(fr()$ok)) return(div(class = "lab-head", h2(class = "lab-title", "No mapped schools"),
                                       p(sprintf("%s has no secondary school with a recorded location in %s.", input$city, year_label(year())))))
      h <- hres(); c0 <- cres()
      div(class = "lab-head",
          div(class = "lab-eyebrow", "Landscape · concept for discussion"),
          h2(class = "lab-title", h$title),
          p(class = "lab-def", h$definition),
          if (!is.null(c0)) p(class = "lab-def", sub("^Height =", "Colour =", c0$definition)))
    })

    output$plot <- plotly::renderPlotly({
      req(fr()$ok)
      p <- lab_landscape_plot(fr(), hres(), cres(), view = input$view, pins = isTRUE(input$pins), system = input$system)
      p$x$source <- session$ns("land")
      p$x$shinyEvents <- list("plotly_afterplot", "plotly_hover")   # hover drives the inset dot
      p
    })

    # ---- Orientation inset (linked to the plot) ----------------------------------------
    # km grid coordinates back to lat/lng (the inverse of the frame's projection).
    to_ll <- function(f, X, Y) list(lat = f$centre[["lat"]] + Y / KM_PER_DEG, lng = f$centre[["lng"]] + X / f$kx)
    output$inset <- leaflet::renderLeaflet({
      leaflet::leaflet(options = leaflet::leafletOptions(zoomControl = FALSE, attributionControl = FALSE,
                                                         dragging = FALSE, scrollWheelZoom = FALSE, zoomSnap = 0.25)) |>
        leaflet::addProviderTiles(leaflet::providers$Esri.WorldGrayCanvas) |>
        leaflet::setView(-79.4, 43.7, zoom = 9)
    })
    inset_ready <- reactiveVal(FALSE)
    observeEvent(input$inset_zoom, inset_ready(TRUE), once = TRUE)
    observe({
      req(inset_ready()); f <- fr(); req(f$ok)
      a <- to_ll(f, min(f$xs), min(f$ys)); b <- to_ll(f, max(f$xs), max(f$ys))
      leaflet::leafletProxy("inset") |> leaflet::clearShapes() |> leaflet::clearMarkers() |>
        leaflet::addCircles(lng = f$loc$longitude, lat = f$loc$latitude, radius = MASK_KM * 1000, stroke = FALSE,
                            fillColor = THEME$ramp[3], fillOpacity = 0.18, options = leaflet::pathOptions(interactive = FALSE)) |>
        leaflet::addRectangles(lng1 = a$lng, lat1 = a$lat, lng2 = b$lng, lat2 = b$lat, color = LAB_INK, weight = 1.2,
                               dashArray = "4 3", fill = FALSE, options = leaflet::pathOptions(interactive = FALSE)) |>
        leaflet::addLabelOnlyMarkers(lng = f$centre[["lng"]], lat = f$centre[["lat"]], label = "✚",
                                     labelOptions = leaflet::labelOptions(noHide = TRUE, textOnly = TRUE, direction = "center",
                                                                          className = "land-inset-centre")) |>
        leaflet::fitBounds(a$lng, a$lat, b$lng, b$lat)
    })
    hover <- reactive({
      v <- session$rootScope()$input[[paste0("plotly_hover-", session$ns("land"))]]   # plotly sets a top-level input
      if (is.null(v)) return(NULL)
      pt <- tryCatch(jsonlite::fromJSON(v), error = function(e) NULL)
      if (is.null(pt) || !length(pt$x)) NULL else list(x = as.numeric(pt$x[1]), y = as.numeric(pt$y[1]))
    })
    observe({
      req(inset_ready()); h <- hover(); f <- isolate(fr())
      p <- leaflet::leafletProxy("inset") |> leaflet::removeMarker("hover")
      if (is.null(h) || !isTRUE(f$ok) || anyNA(unlist(h))) return()
      ll <- to_ll(f, h$x, h$y)
      p |> leaflet::addCircleMarkers(lng = ll$lng, lat = ll$lat, layerId = "hover", radius = 5, color = THEME$card,
                                     weight = 2, fillColor = LAB_INK, fillOpacity = 1)
    })

    output$foot <- renderUI({
      req(fr()$ok)
      h <- hres(); c0 <- cres(); f <- fr()
      caps <- unique(unlist(strsplit(paste(h$caption, if (!is.null(c0)) c0$caption), "(?<=\\.)\\s+", perl = TRUE)))
      div(class = "lab-foot",
          p(class = "lab-caption", paste(caps, collapse = " ")),
          if (!is.null(c0)) p(class = "lab-caption", "A cell is drawn only where both the height and the colour are defined."),
          # Zoomed height axis (3D only; the top view has no height axis).
          if (identical(input$view, "3d") && !is.null(zn <- z_axis_note(h, c0))) p(class = "lab-caption lab-zoom-note", zn),
          p(class = "lab-meta", sprintf("%d schools mapped in %s, %s (%d without a location) · grid cells %.1f km · computed in %d ms%s",
                                        nrow(f$loc), f$city, year_label(f$year), f$n_noloc, f$cell, h$ms,
                                        if (!is.null(c0)) sprintf(" + %d ms", c0$ms) else "")))
    })
  })
}
