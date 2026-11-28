# lab/R/tab_similar.R
# Tab 4, Similar schools: pick a school; find the five schools in the same city whose
# profiles are closest in standardised space. A PCA scatter shows the whole city.
# Tasks: find similar items (neighbours), see clusters and outliers in a multi-measure
# profile, then locate the neighbours on a map.

SIM_YEAR <- "2024-2025"
SIM_CHANGE_FROM <- "2019-2020"
SIM_GROUPS <- list(
  size     = list(label = "Size and growth", feats = c(log_enrol = "enrolment (log)", change = "change since 2019–20")),
  students = list(label = "Students", feats = c(lang_not_english = "first language not English", new_to_canada = "new to Canada",
                                                special_ed = "special education", low_income = "low-income households")),
  results  = list(label = "Results", feats = c(math = "Grade 9 math", osslt = "OSSLT")))

# Profile table for one city: one row per school in SIM_YEAR, every candidate measure.
similar_profiles <- function(lab, city) {
  s <- lab$schools
  d <- s[s$year == SIM_YEAR & s$municipality %in% city, ]
  e0 <- s$enrolment_value[s$year == SIM_CHANGE_FROM][match(d$school_id, s$school_id[s$year == SIM_CHANGE_FROM])]
  d$log_enrol <- ifelse(!is.na(d$enrolment_value) & d$enrolment_value > 0, log(d$enrolment_value), NA)
  d$change <- ifelse(!is.na(e0) & e0 > 0 & !is.na(d$enrolment_value), 100 * (d$enrolment_value - e0) / e0, NA)
  d
}

# Standardise the chosen measures over the schools that have all of them, then PCA.
similar_model <- function(lab, city, groups) {
  d <- similar_profiles(lab, city)
  feats <- unlist(unname(lapply(SIM_GROUPS[groups], `[[`, "feats")))
  keys <- names(feats)
  ok <- stats::complete.cases(d[, keys, drop = FALSE])
  comp <- d[ok, ]
  if (nrow(comp) < 3) return(list(ok = FALSE, d = d, comp = comp, feats = feats, excluded = sum(!ok)))
  X <- as.matrix(comp[, keys, drop = FALSE])
  sds <- apply(X, 2, stats::sd); sds[!is.finite(sds) | sds == 0] <- 1
  Z <- scale(X, center = TRUE, scale = sds)
  pc <- stats::prcomp(Z, center = FALSE, scale. = FALSE)
  k2 <- min(2, ncol(pc$x))
  xy <- pc$x[, seq_len(k2), drop = FALSE]
  if (k2 == 1) xy <- cbind(xy, 0)
  list(ok = TRUE, d = d, comp = comp, feats = feats, Z = Z, xy = xy,
       kept = sum(pc$sdev[seq_len(k2)]^2) / sum(pc$sdev^2), excluded = sum(!ok))
}

# The k nearest schools to `id` in the full standardised space (not the 2-D view).
similar_neighbours <- function(m, id, k = 5) {
  i <- match(id, m$comp$school_id)
  if (is.na(i)) return(NULL)
  dz <- sqrt(rowSums((m$Z - matrix(m$Z[i, ], nrow(m$Z), ncol(m$Z), byrow = TRUE))^2))
  o <- order(dz); o <- o[o != i][seq_len(min(k, length(o) - 1))]
  data.frame(idx = o, school_id = m$comp$school_id[o], gap = dz[o], stringsAsFactors = FALSE)
}

similar_ui <- function(id, lab) {
  ns <- NS(id)
  munis <- municipality_choices(lab$schools, SIM_YEAR)
  layout_sidebar(
    class = "lab-layout",
    sidebar = sidebar(
      width = 310, class = "lab-rail", open = "always",
      selectizeInput(ns("city"), "City", choices = munis, selected = DEFAULT_MUNICIPALITY),
      checkboxGroupInput(ns("groups"), "Profile measures",
                         choices = setNames(names(SIM_GROUPS), vapply(SIM_GROUPS, `[[`, "", "label")),
                         selected = names(SIM_GROUPS)),
      selectizeInput(ns("school"), "School", choices = NULL, options = list(placeholder = "Search a school")),
      uiOutput(ns("feat_text"))
    ),
    div(class = "lab-main",
        div(class = "lab-head",
            div(class = "lab-eyebrow", "Similar schools · concept for discussion"),
            uiOutput(ns("title")),
            p(class = "lab-caption", "Close together = similar profile; the axes have no meaning; similar is not better or worse."),
            uiOutput(ns("model_text"))),
        div(class = "sim-grid",
            div(class = "lab-plot-card", plotly::plotlyOutput(ns("scatter"), height = "520px")),
            div(class = "lab-plot-card", leaflet::leafletOutput(ns("map"), height = "520px"))),
        div(class = "lab-card sim-table", uiOutput(ns("table"))))
  )
}

similar_server <- function(id, lab) {
  moduleServer(id, function(input, output, session) {
    groups <- reactive({ g <- input$groups; if (!length(g)) names(SIM_GROUPS) else g })
    observeEvent(input$groups, {
      if (!length(input$groups)) updateCheckboxGroupInput(session, "groups", selected = "size")
    }, ignoreNULL = FALSE, ignoreInit = TRUE)
    model <- reactive(similar_model(lab, input$city, groups()))
    # School choices: schools with every chosen measure; keep the pick if still valid.
    observe({
      m <- model(); req(m$ok)
      ch <- m$comp[order(m$comp$school_name), ]
      cur <- isolate(input$school)
      def <- if (!is.null(cur) && cur %in% ch$school_id) cur else {
        a <- ch$school_id[ch$school_name == "Agincourt Collegiate Institute"]
        if (length(a)) a[1] else ch$school_id[1]
      }
      updateSelectizeInput(session, "school", choices = setNames(ch$school_id, ch$school_name), selected = def, server = FALSE)
    })
    # Clicks arrive on plotly's raw Shiny input for this source (registered on the plot
    # below), read directly so nothing is evaluated before the scatter exists.
    clicked <- reactive({ v <- session$rootScope()$input[[paste0("plotly_click-", session$ns("sim"))]]; if (is.null(v)) NULL else jsonlite::fromJSON(v) })
    observeEvent(clicked(), {
      cd <- clicked()$customdata
      if (length(cd) && !is.na(cd[[1]])) updateSelectizeInput(session, "school", selected = cd[[1]])
    })
    me <- reactive({ m <- model(); req(m$ok, input$school %in% m$comp$school_id); input$school })
    nb <- reactive(similar_neighbours(model(), me()))

    output$feat_text <- renderUI(p(class = "lab-help", paste0("Measures used (", year_label(SIM_YEAR), "): ",
                                                               paste(model()$feats, collapse = ", "), ".")))
    output$title <- renderUI({
      m <- model()
      if (!m$ok) return(h2(class = "lab-title", "Too few schools have every chosen measure"))
      nm <- m$comp$school_name[match(input$school, m$comp$school_id)]
      h2(class = "lab-title", sprintf("Which %s schools have a profile like %s?", input$city, if (is.na(nm)) "this school" else nm))
    })
    output$model_text <- renderUI({
      m <- model(); req(m$ok)
      p(class = "lab-def", sprintf("%d of %d %s schools have every chosen measure and appear here; %d %s a missing value and %s left out. The 2-D view keeps %d%% of the variation between profiles; the five neighbours below are found in the full space of all chosen measures.",
                                   nrow(m$comp), nrow(m$d), input$city, m$excluded, if (m$excluded == 1) "has" else "have",
                                   if (m$excluded == 1) "is" else "are", round(100 * m$kept)))
    })

    output$scatter <- plotly::renderPlotly({
      m <- model(); req(m$ok); i <- match(me(), m$comp$school_id); n <- nb()
      xy <- m$xy; others <- setdiff(seq_len(nrow(xy)), c(i, n$idx))
      seg_x <- as.vector(rbind(xy[i, 1], xy[n$idx, 1], NA)); seg_y <- as.vector(rbind(xy[i, 2], xy[n$idx, 2], NA))
      p <- plotly::plot_ly(source = session$ns("sim")) |>
        plotly::add_trace(type = "scatter", mode = "lines", x = seg_x, y = seg_y, line = list(color = THEME$ramp[3], width = 1),
                          hoverinfo = "skip", showlegend = FALSE) |>
        plotly::add_trace(type = "scatter", mode = "markers", x = xy[others, 1], y = xy[others, 2],
                          customdata = m$comp$school_id[others], text = m$comp$school_name[others],
                          hovertemplate = "%{text}<br>Click to compare with this school<extra></extra>",
                          marker = list(size = 8, color = LAB_CONTEXT, line = list(color = THEME$card, width = 0.8)), showlegend = FALSE) |>
        plotly::add_trace(type = "scatter", mode = "markers+text", x = xy[n$idx, 1], y = xy[n$idx, 2],
                          customdata = n$school_id, text = as.character(seq_len(nrow(n))), textfont = list(color = THEME$card, size = 10),
                          hovertext = m$comp$school_name[n$idx], hovertemplate = "%{hovertext}<extra></extra>",
                          marker = list(size = 17, color = THEME$ramp[4], line = list(color = THEME$card, width = 1)), showlegend = FALSE) |>
        plotly::add_trace(type = "scatter", mode = "markers+text", x = xy[i, 1], y = xy[i, 2], text = m$comp$school_name[i],
                          textposition = if (xy[i, 1] > stats::median(xy[, 1])) "middle left" else "middle right",
                          textfont = list(color = THEME$ink, size = 13), hovertemplate = "%{text}<extra></extra>",
                          marker = list(size = 18, color = LAB_INK, symbol = "circle-dot", line = list(color = THEME$card, width = 2)), showlegend = FALSE) |>
        plotly::layout(xaxis = list(title = "", showticklabels = FALSE, zeroline = FALSE, showgrid = FALSE),
                       yaxis = list(title = "", showticklabels = FALSE, zeroline = FALSE, showgrid = FALSE, scaleanchor = "x"),
                       plot_bgcolor = THEME$page, paper_bgcolor = THEME$card, margin = list(l = 10, r = 10, t = 10, b = 10),
                       font = list(family = "Inter, sans-serif"), transition = list(duration = 0)) |>
        plotly::config(displaylogo = FALSE, modeBarButtonsToRemove = c("lasso2d", "select2d"))
      p$x$shinyEvents <- list("plotly_click", "plotly_afterplot")
      p
    })

    output$map <- leaflet::renderLeaflet({
      leaflet::leaflet(options = leaflet::leafletOptions(minZoom = 5, zoomSnap = 0.25)) |>
        leaflet::addProviderTiles(leaflet::providers$Esri.WorldGrayCanvas) |>
        leaflet::setView(-79.4, 43.7, zoom = 10)
    })
    ready <- reactiveVal(FALSE)
    observeEvent(input$map_zoom, ready(TRUE), once = TRUE)
    last_city <- NULL
    observe({
      req(ready()); m <- model(); req(m$ok)
      all <- m$d[m$d$has_location, ]; i <- match(me(), m$comp$school_id); n <- nb()
      sel <- m$comp[c(i, n$idx), ]; sel$num <- c("◎", as.character(seq_len(nrow(n))))
      sel <- sel[sel$has_location, ]
      p <- leaflet::leafletProxy("map") |> leaflet::clearGroup("all") |> leaflet::clearGroup("sel")
      p <- p |> leaflet::addCircleMarkers(data = all, lng = ~longitude, lat = ~latitude, group = "all", radius = 4,
                                          stroke = FALSE, fillColor = LAB_CONTEXT, fillOpacity = 1, label = ~school_name)
      if (nrow(sel))
        p |> leaflet::addCircleMarkers(data = sel, lng = ~longitude, lat = ~latitude, group = "sel",
                                       radius = ifelse(sel$num == "◎", 10, 9), color = THEME$card, weight = 2, opacity = 1,
                                       fillColor = ifelse(sel$num == "◎", LAB_INK, THEME$ramp[4]), fillOpacity = 1,
                                       label = sel$num, popup = htmltools::htmlEscape(sel$school_name),
                                       labelOptions = leaflet::labelOptions(noHide = TRUE, direction = "right", textOnly = TRUE,
                                                                            className = "sim-map-label"))
      if (!identical(last_city, input$city) && nrow(all)) {
        last_city <<- input$city
        leaflet::leafletProxy("map") |> leaflet::fitBounds(min(all$longitude), min(all$latitude), max(all$longitude), max(all$latitude),
                                                           options = list(padding = c(24, 24)))
      }
    })

    output$table <- renderUI({
      m <- model(); req(m$ok); i <- match(me(), m$comp$school_id); n <- nb()
      rows <- m$comp[c(i, n$idx), ]
      # Full bar = the median profile gap between the chosen school and every other school.
      gaps <- c(0, n$gap)
      gmax <- stats::median(sqrt(rowSums((m$Z - matrix(m$Z[i, ], nrow(m$Z), ncol(m$Z), byrow = TRUE))^2))[-i])
      dist <- if (rows$has_location[1]) haversine_km(rows$latitude[1], rows$longitude[1], rows$latitude, rows$longitude) else rep(NA, nrow(rows))
      pctv <- function(x) ifelse(is.na(x), "N/A", lab_fmt_pct(x))
      cell <- function(cls, ...) div(class = paste("sim-c", cls), ...)
      head <- div(class = "sim-row sim-head", cell("n", ""), cell("name", "School"), cell("gap", "Profile gap"),
                  cell("v", "Distance"), cell("v", "Students"), cell("v", "Change since 2019–20"),
                  cell("v", "First language not English"), cell("v", "Grade 9 math"), cell("v", "OSSLT"))
      body <- lapply(seq_len(nrow(rows)), function(k) div(class = paste("sim-row", if (k == 1) "is-me"),
        cell("n", if (k == 1) "◎" else k - 1),
        cell("name", rows$school_name[k]),
        cell("gap", if (k == 1) span(class = "sim-gap-me", "chosen school") else
          div(class = "sim-gap", div(class = "sim-gap-fill", style = sprintf("width:%.0f%%", min(100, max(4, 100 * gaps[k] / gmax)))))),
        cell("v", if (k == 1) "—" else if (is.na(dist[k])) "N/A" else lab_fmt_km(dist[k])),
        cell("v", if (is.na(rows$enrolment_value[k])) "N/A" else lab_fmt_int(rows$enrolment_value[k])),
        cell("v", ifelse(is.na(rows$change[k]), "N/A", fmt_change(rows$change[k]))),
        cell("v", pctv(rows$lang_not_english[k])), cell("v", pctv(rows$math[k])), cell("v", pctv(rows$osslt[k]))))
      tagList(div(class = "probe-h", sprintf("The five schools most like %s", rows$school_name[1])),
              div(class = "probe-key", sprintf("Profile gap: distance in the standardised space of every chosen measure. A full bar is the gap to a typical %s school (the median). A shorter bar means a more similar profile, not a better school.", input$city)),
              head, body)
    })
  })
}
