# lab/R/tab_probe.R
# Tab 2, Neighbourhood probe: click the map to drop a home pin; the panel summarises the
# actual schools within R km of it (never an estimate for the address).
# Tasks: filter by distance, characterize the nearby distribution against the city's
# (strip plots), compare trends (nearby vs city median), retrieve the closest options.

haversine_km <- function(lat1, lng1, lat2, lng2) {
  r <- pi / 180
  h <- sin((lat2 - lat1) * r / 2)^2 + cos(lat1 * r) * cos(lat2 * r) * sin((lng2 - lng1) * r / 2)^2
  2 * 6371 * asin(pmin(1, sqrt(h)))
}

# Core computation (also used by the smoke test): the schools of `city` in `year` within
# R km of the pin, and the strip / trend summaries.
probe_summary <- function(lab, city, year, lat, lng, R) {
  s <- lab$schools
  all <- s[s$year == year & s$municipality %in% city, ]
  all$dist <- ifelse(all$has_location, haversine_km(lat, lng, all$latitude, all$longitude), NA)
  near <- all[!is.na(all$dist) & all$dist <= R, ]
  near <- near[order(near$dist), ]
  m <- effective_measure("math", year)
  strip <- function(v_all, is_near) {
    ok <- !is.na(v_all)
    list(all = v_all[ok], is_near = is_near[ok], near = v_all[ok & is_near],
         city_median = if (any(ok)) stats::median(v_all[ok]) else NA,
         near_median = if (any(ok & is_near)) stats::median(v_all[ok & is_near]) else NA)
  }
  is_near <- all$school_id %in% near$school_id
  # Median enrolment over all record years for the same two school sets (the city's
  # schools and the nearby schools of the selected year), skipping unpublished years.
  yrs <- sort(lab$years)
  med_by_year <- function(ids) vapply(yrs, function(y) {
    v <- s$enrolment_value[s$year == y & s$school_id %in% ids]
    v <- v[!is.na(v)]
    if (length(v)) stats::median(v) else NA_real_
  }, numeric(1))
  list(all = all, near = near, R = R, measure = m,
       systems = vapply(LAB_SYSTEMS, function(sy) sum(near$system == sy), integer(1)),
       strip_enrol = strip(all$enrolment_value, is_near),
       strip_result = strip(all[[m]], is_near),
       years = yrs, city_line = med_by_year(all$school_id),
       near_line = if (nrow(near)) med_by_year(near$school_id) else rep(NA_real_, length(yrs)))
}

# Inline SVG strip: the rest of the city as grey ticks, nearby schools as dark dots,
# the city median dashed.
svg_strip <- function(st, fmt) {
  if (!length(st$all)) return(HTML('<p class="probe-none">No school in the city reports this measure.</p>'))
  lo <- min(st$all); hi <- max(st$all); if (hi == lo) hi <- lo + 1
  X <- function(v) 8 + (v - lo) / (hi - lo) * 284
  rest <- st$all[!st$is_near]
  ticks <- paste(sprintf('<line x1="%.1f" x2="%.1f" y1="9" y2="21" stroke="%s" stroke-width="1.2"/>',
                         X(rest), X(rest), LAB_CONTEXT), collapse = "")
  dots <- paste(sprintf('<circle cx="%.1f" cy="15" r="4" fill="%s" stroke="%s" stroke-width="1"/>',
                        X(st$near), X(st$near), LAB_INK, THEME$card), collapse = "")
  cm <- X(st$city_median)
  HTML(sprintf(paste0('<svg viewBox="0 0 300 30" width="100%%" role="img" aria-label="Strip plot" class="probe-strip">',
                      '<line x1="8" x2="292" y1="15" y2="15" stroke="%s"/>%s',
                      '<line x1="%.1f" x2="%.1f" y1="3" y2="27" stroke="%s" stroke-width="1.5" stroke-dasharray="2 2"/>%s</svg>',
                      '<div class="probe-ends"><span>%s</span><span>%s</span></div>'),
               THEME$card_border, ticks, cm, cm, THEME$reference, dots, fmt(lo), fmt(hi)))
}

# Inline SVG of two median lines over the record years (gaps never bridged), y from 0.
svg_lines <- function(years, city, near) {
  v <- c(city, near); v <- v[!is.na(v)]
  if (!length(v)) return(HTML(""))
  top <- max(v) * 1.15; n <- length(years)
  X <- function(i) 34 + (i - 1) / (n - 1) * 258; Y <- function(x) 74 - x / top * 64
  path <- function(y) {
    d <- character(0); pen <- FALSE
    for (i in seq_len(n)) { if (is.na(y[i])) { pen <- FALSE; next }
      d <- c(d, sprintf("%s%.1f %.1f", if (pen) "L" else "M", X(i), Y(y[i]))); pen <- TRUE }
    paste(d, collapse = "")
  }
  ticks <- pretty(c(0, top), 3); ticks <- ticks[ticks <= top]
  grid <- paste(sprintf('<line x1="34" x2="292" y1="%.1f" y2="%.1f" stroke="%s"/><text x="30" y="%.1f" text-anchor="end" font-size="9" fill="%s">%s</text>',
                        Y(ticks), Y(ticks), THEME$card_border, Y(ticks) + 3, THEME$muted, lab_fmt_int(ticks)), collapse = "")
  HTML(sprintf(paste0('<svg viewBox="0 0 300 80" width="100%%" role="img" aria-label="Median enrolment over time" class="probe-lines">%s',
                      '<path d="%s" fill="none" stroke="%s" stroke-width="1.5" stroke-dasharray="4 3"/>',
                      '<path d="%s" fill="none" stroke="%s" stroke-width="2.2"/></svg>',
                      '<div class="probe-ends probe-ends-x"><span>%s</span><span>%s</span></div>'),
               grid, path(city), THEME$reference, path(near), LAB_INK, year_label(years[1]), year_label(years[n])))
}

probe_ui <- function(id, lab) {
  ns <- NS(id)
  munis <- municipality_choices(lab$schools, lab$years[1])
  layout_sidebar(
    class = "lab-layout",
    sidebar = sidebar(
      width = 310, class = "lab-rail", open = "always",
      selectizeInput(ns("city"), "City", choices = munis, selected = DEFAULT_MUNICIPALITY),
      selectInput(ns("year"), "Data year", choices = setNames(lab$years, year_label(lab$years)),
                  selected = lab$years[1], selectize = FALSE),
      radioButtons(ns("R"), "Within", choices = c("2 km" = 2, "5 km" = 5, "10 km" = 10), selected = 5, inline = TRUE),
      p(class = "lab-help", "Click the map to set a home pin. Nothing is stored and no address is looked up."),
      div(class = "lab-btns",
          actionButton(ns("pin_centre"), "Pin at map centre", class = "btn-sm"),
          actionButton(ns("pin_clear"), "Clear pin", class = "btn-sm"))
    ),
    div(class = "lab-main",
        div(class = "lab-head",
            div(class = "lab-eyebrow", "Neighbourhood probe · concept for discussion"),
            h2(class = "lab-title", "What are the schools near a spot like, compared with the whole city?"),
            p(class = "lab-def", "Drop a pin; the panel summarises the real schools within the chosen radius, in a straight line.")),
        div(class = "probe-grid",
            div(class = "lab-plot-card", leaflet::leafletOutput(ns("map"), height = "620px")),
            div(class = "lab-card probe-panel", uiOutput(ns("panel")))))
  )
}

probe_server <- function(id, lab) {
  moduleServer(id, function(input, output, session) {
    home <- reactiveVal(NULL)
    observeEvent(input$map_click, home(list(lat = input$map_click$lat, lng = input$map_click$lng)))
    observeEvent(input$pin_centre, { c0 <- input$map_center; if (!is.null(c0)) home(list(lat = c0$lat, lng = c0$lng)) })
    observeEvent(input$pin_clear, home(NULL))
    observeEvent(input$city, home(NULL), ignoreInit = TRUE)

    city_schools <- reactive({
      s <- lab$schools
      s[s$year == input$year & s$municipality %in% input$city & s$has_location, ]
    })
    summ <- reactive({ h <- home(); req(h); probe_summary(lab, input$city, input$year, h$lat, h$lng, as.numeric(input$R)) })

    output$map <- leaflet::renderLeaflet({
      leaflet::leaflet(options = leaflet::leafletOptions(minZoom = 5, zoomSnap = 0.25)) |>
        leaflet::addProviderTiles(leaflet::providers$Esri.WorldGrayCanvas) |>
        leaflet::setView(-79.4, 43.7, zoom = 10)
    })
    ready <- reactiveVal(FALSE)
    observeEvent(input$map_zoom, ready(TRUE), once = TRUE)

    # Schools: grey, dark when within R of the pin. Refit only when the city changes.
    last_city <- NULL
    observe({
      req(ready())
      d <- city_schools(); h <- home(); R <- as.numeric(input$R)
      near <- if (!is.null(h)) haversine_km(h$lat, h$lng, d$latitude, d$longitude) <= R else rep(FALSE, nrow(d))
      dist_txt <- if (!is.null(h)) sprintf("<br>%s from the pin (straight-line)", lab_fmt_km(haversine_km(h$lat, h$lng, d$latitude, d$longitude))) else ""
      lbl <- lapply(sprintf("<b>%s</b><br>%s · %s%s", htmltools::htmlEscape(d$school_name), d$system,
                            enrol_short(d$enrolment_value, d$enrolment_source_code), dist_txt), HTML)
      p <- leaflet::leafletProxy("map") |> leaflet::clearGroup("schools")
      if (nrow(d)) p |> leaflet::addCircleMarkers(data = d, lng = ~longitude, lat = ~latitude, group = "schools",
                                                  radius = ifelse(near, 6, 5), stroke = TRUE, weight = 1.2,
                                                  color = ifelse(near, THEME$card, THEME$muted), opacity = 1,
                                                  fillColor = ifelse(near, LAB_INK, LAB_CONTEXT), fillOpacity = 1,
                                                  label = lbl, options = leaflet::pathOptions(bubblingMouseEvents = FALSE))
      if (!identical(last_city, input$city) && nrow(d)) {
        last_city <<- input$city
        leaflet::leafletProxy("map") |> leaflet::fitBounds(min(d$longitude), min(d$latitude), max(d$longitude), max(d$latitude),
                                                           options = list(padding = c(24, 24)))
      }
    })
    # Home pin and the dashed ring for the chosen radius.
    observe({
      req(ready())
      h <- home(); R <- as.numeric(input$R)
      p <- leaflet::leafletProxy("map") |> leaflet::clearGroup("home")
      if (is.null(h)) return()
      p |>
        leaflet::addCircles(lng = h$lng, lat = h$lat, radius = R * 1000, group = "home", color = LAB_INK,
                            weight = 1.6, dashArray = "5 5", fill = FALSE,
                            options = leaflet::pathOptions(interactive = FALSE)) |>
        leaflet::addCircleMarkers(lng = h$lng, lat = h$lat, group = "home", radius = 8, color = THEME$card,
                                  weight = 2.5, fillColor = LAB_INK, fillOpacity = 1, label = "Your home pin (not stored)")
    })

    output$panel <- renderUI({
      h <- home()
      if (is.null(h)) return(div(class = "probe-empty",
        div(class = "lab-stat", "Click the map"),
        p("Drop a home pin anywhere in the city to see the schools within the chosen radius, how they compare with the rest of the city, and the three closest.")))
      sm <- summ(); n <- nrow(sm$near); yr <- input$year; city <- input$city
      fmt_strip_text <- function(st, f) if (length(st$near))
        sprintf("Nearby median %s (%d %s) · %s median %s", f(st$near_median), length(st$near), plural(length(st$near), "school"), city, f(st$city_median))
        else "No nearby school reports this measure."
      res_label <- paste0(measure_short(sm$measure), if (sm$measure == "osslt" && yr < MATH_DESTREAMED_START) " (Grade 9 math was split before 2021–22)", ", ", period_label(yr))
      nl <- sm$near_line; i0 <- which(!is.na(nl))
      tagList(
        div(class = "probe-title", sprintf("%d %s within %g km of your home pin", n, plural(n, "school"), sm$R)),
        p(class = "lab-caption", "A summary of the actual schools near your pin, not an estimate for your address. Admission depends on board boundaries."),
        div(class = "probe-cols",
            div(div(class = "probe-h", "By school system"),
                lapply(names(sm$systems), function(k) div(class = paste("probe-sys", if (!sm$systems[[k]]) "is-zero"),
                                                         span(k), tags$b(sm$systems[[k]])))),
            div(div(class = "probe-h", paste0("Total enrolment, ", year_label(yr))),
                svg_strip(sm$strip_enrol, lab_fmt_int), div(class = "probe-text", fmt_strip_text(sm$strip_enrol, lab_fmt_int)),
                div(class = "probe-h", res_label),
                svg_strip(sm$strip_result, lab_fmt_pct), div(class = "probe-text", fmt_strip_text(sm$strip_result, lab_fmt_pct)),
                div(class = "probe-key", "Dark dots: schools near the pin · grey ticks: the rest of the city · dashed: city median"))),
        div(class = "probe-h", "Median enrolment over time (same schools followed back)"),
        svg_lines(sm$years, sm$city_line, sm$near_line),
        div(class = "probe-key", sprintf("Solid: schools near the pin · dashed: all of %s · years without a published figure are skipped, never joined", city)),
        lapply(enrol_notes(lab, city), function(x) div(class = "probe-key tm-dip", x)),
        if (length(i0) >= 2) div(class = "probe-text", sprintf("Nearby median: %s students (%s) → %s (%s)",
                                                         lab_fmt_int(nl[i0[1]]), year_label(sm$years[i0[1]]),
                                                         lab_fmt_int(nl[max(i0)]), year_label(sm$years[max(i0)]))),
        div(class = "probe-h probe-closest", "Closest schools"),
        if (!n) p(class = "probe-none", "No secondary school within this radius. Try a larger one.")
        else lapply(seq_len(min(3, n)), function(i) div(class = "probe-near",
          span(class = "probe-near-name", sm$near$school_name[i]),
          span(class = "probe-near-meta", paste(sm$near$system[i], "·", enrol_short(sm$near$enrolment_value[i], sm$near$enrolment_source_code[i]))),
          span(class = "probe-near-dist", lab_fmt_km(sm$near$dist[i])))))
    })
  })
}
