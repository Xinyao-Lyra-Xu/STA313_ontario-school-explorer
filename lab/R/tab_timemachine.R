# lab/R/tab_timemachine.R
# Tab 3, Time machine: one circle per school, area proportional to that year's enrolment,
# coloured by % change since 2017-18 or since the previous year. Play through the years.
# Tasks: see change over time and space at once, find the largest changes in size, and
# set them against the city's total.

TM_GREY <- 5     # within +/-5%: grey
TM_FULL <- 40    # full colour at +/-40%
TM_MIN_SIZE <- 100   # "Biggest changes" lists: at least 100 students in both years

# Every school that appears in the city in any record year, with its enrolment by year.
# E: numeric (NA when not a number); code: "num", "SP", "NA" (no figure) or "absent".
tm_data <- function(lab, city) {
  s <- lab$schools[lab$schools$municipality %in% city, ]
  yrs <- sort(lab$years)
  last <- s[order(s$year, decreasing = TRUE), ]
  last <- last[!duplicated(last$school_id), ]           # most recent name and location
  ids <- last$school_id
  E <- matrix(NA_real_, length(ids), length(yrs), dimnames = list(ids, yrs))
  code <- matrix("absent", length(ids), length(yrs), dimnames = list(ids, yrs))
  ij <- cbind(match(s$school_id, ids), match(s$year, yrs))
  E[ij] <- s$enrolment_value
  code[ij] <- ifelse(!is.na(s$enrolment_value), "num", ifelse(s$enrolment_source_code %in% "SP", "SP", "NA"))
  list(city = city, years = yrs, schools = last, E = E, code = code)
}

# % change for year index yi against the base ("first" = 2017-18, "prev" = previous year).
# NA when either figure is missing: never imputed, never a different base year.
tm_change <- function(td, yi, base) {
  b <- if (identical(base, "prev")) yi - 1 else 1
  if (b < 1 || b == yi) return(list(pct = rep(NA_real_, nrow(td$E)), b = b))
  e0 <- td$E[, b]; e1 <- td$E[, yi]
  list(pct = ifelse(!is.na(e0) & !is.na(e1) & e0 > 0, 100 * (e1 - e0) / e0, NA), b = b)
}

tm_changes <- function(td, yi, base) {
  ch <- tm_change(td, yi, base)
  if (ch$b < 1 || ch$b == yi) return(NULL)
  e0 <- td$E[, ch$b]; e1 <- td$E[, yi]
  ok <- !is.na(ch$pct) & e0 >= TM_MIN_SIZE & e1 >= TM_MIN_SIZE
  d <- data.frame(name = td$schools$school_name[ok], pct = ch$pct[ok], e0 = e0[ok], e1 = e1[ok])
  list(b = ch$b, grow = utils::head(d[d$pct > 0, ][order(-d$pct[d$pct > 0]), ], 5),
       shrink = utils::head(d[d$pct < 0, ][order(d$pct[d$pct < 0]), ], 5))
}

tm_totals <- function(td) colSums(td$E, na.rm = TRUE)

# Years whose total moves more than 10% against both neighbouring years while the number
# of schools with a published figure changes by less than 5%: flagged as a data note.
# The source gives no reason, so the note states the fact and nothing more.
tm_total_dips <- function(td) {
  tot <- tm_totals(td); n <- colSums(td$code == "num"); k <- length(tot); out <- character(0)
  for (i in seq_len(k)[-c(1, k)]) {
    a <- (tot[i] - tot[i - 1]) / tot[i - 1]; b <- (tot[i] - tot[i + 1]) / tot[i + 1]
    if (abs(a) > 0.10 && abs(b) > 0.10 && sign(a) == sign(b) && abs(n[i] - n[i - 1]) / n[i - 1] < 0.05)
      out <- c(out, sprintf("Data note: the %s total is %d%% %s the year before, with almost the same number of schools reporting. The source does not explain it; read that year with care.",
                            year_label(td$years[i]), abs(round(100 * a)), if (a < 0) "below" else "above"))
  }
  out
}

fmt_change <- function(p) paste0(ifelse(p > 0, "+", ""), round(p), "%")

svg_total <- function(td, yi) {
  tot <- tm_totals(td); n <- length(tot)
  lo <- min(tot) * 0.96; hi <- max(tot) * 1.02
  X <- function(i) 10 + (i - 1) / (n - 1) * 300; Y <- function(v) 84 - (v - lo) / (hi - lo) * 74
  d <- paste(sprintf("%s%.1f %.1f", c("M", rep("L", n - 1)), X(seq_len(n)), Y(tot)), collapse = "")
  HTML(sprintf(paste0('<svg viewBox="0 0 320 92" width="100%%" role="img" aria-label="Total published enrolment by year" class="tm-total">',
                      '<path d="%s" fill="none" stroke="%s" stroke-width="2"/>',
                      '<line x1="%.1f" x2="%.1f" y1="6" y2="88" stroke="%s" stroke-dasharray="2 2"/>',
                      '<circle cx="%.1f" cy="%.1f" r="4.5" fill="%s" stroke="%s" stroke-width="1.5"/></svg>',
                      '<div class="probe-ends"><span>%s</span><span>%s</span></div>'),
               d, LAB_INK, X(yi), X(yi), THEME$reference, X(yi), Y(tot[yi]), LAB_INK, THEME$card,
               year_label(td$years[1]), year_label(td$years[n])))
}

svg_size_legend <- function(emax, rmax) {
  vals <- c(500, 1000, 2000); vals <- vals[vals <= emax * 1.1]
  if (!length(vals)) vals <- signif(emax, 1)
  items <- vapply(vals, function(v) {
    r <- rmax * sqrt(v / emax)
    sprintf('<span class="tm-size"><svg width="%d" height="%d" viewBox="%.1f %.1f %.1f %.1f"><circle r="%.1f" fill="none" stroke="%s" stroke-width="1.2"/></svg>%s</span>',
            ceiling(2 * r + 2), ceiling(2 * r + 2), -r - 1, -r - 1, 2 * r + 2, 2 * r + 2, r, THEME$muted, lab_fmt_int(v))
  }, "")
  HTML(paste0('<div class="tm-sizes">', paste(items, collapse = ""), '</div>'))
}

timemachine_ui <- function(id, lab) {
  ns <- NS(id)
  munis <- municipality_choices(lab$schools, lab$years[1])
  yrs <- as.integer(substr(lab$years, 1, 4))
  layout_sidebar(
    class = "lab-layout",
    sidebar = sidebar(
      width = 310, class = "lab-rail", open = "always",
      selectizeInput(ns("city"), "City", choices = munis, selected = DEFAULT_MUNICIPALITY),
      div(class = "lab-year",
          sliderInput(ns("year"), "Year", min = min(yrs), max = max(yrs), value = max(yrs), step = 1, sep = "",
                      ticks = FALSE, animate = animationOptions(interval = 1300, loop = FALSE,
                                                                playButton = "▶ Play", pauseButton = "❚❚ Pause")),
          div(class = "lab-year-label", textOutput(ns("year_label"), inline = TRUE))),
      radioButtons(ns("base"), "Colour = % change since", inline = TRUE,
                   choices = c("2017–18" = "first", "the previous year" = "prev"), selected = "first"),
      div(class = "tm-legend",
          div(class = "tm-ramp", `aria-hidden` = "true"),
          div(class = "tm-ramp-ends", span("−40%+"), span("±5%"), span("+40%+")),
          div(class = "tm-key", span(class = "tm-key-hollow"), "Enrolment not published (SP/NA): hollow, dashed"),
          div(class = "tm-key", span(class = "tm-key-white"), "No figure to compare with: white"),
          uiOutput(ns("sizes")),
          p(class = "lab-help", "Circle area = students that year. Schools without a record that year are not drawn."))
    ),
    div(class = "lab-main",
        div(class = "lab-head",
            div(class = "lab-eyebrow", "Time machine · concept for discussion"),
            uiOutput(ns("title")),
            p(class = "lab-def", "Each circle is a school; its area is that year's enrolment and its colour is the % change against the chosen base year.")),
        div(class = "probe-grid",
            div(class = "lab-plot-card", leaflet::leafletOutput(ns("map"), height = "620px")),
            div(class = "lab-card tm-panel", uiOutput(ns("panel")))))
  )
}

timemachine_server <- function(id, lab) {
  moduleServer(id, function(input, output, session) {
    td <- reactive(tm_data(lab, input$city))
    yi <- reactive(match(sprintf("%d-%d", input$year, input$year + 1), td()$years))
    rmax <- 18
    emax <- reactive(max(c(1, td()$E), na.rm = TRUE))
    output$year_label <- renderText(year_label(td()$years[yi()]))
    output$sizes <- renderUI(svg_size_legend(emax(), rmax * 0.75))
    output$title <- renderUI(h2(class = "lab-title", sprintf("%s: which schools grew and which shrank, %s to %s?",
                                                             input$city, year_label(td()$years[1]), year_label(td()$years[length(td()$years)]))))

    output$map <- leaflet::renderLeaflet({
      leaflet::leaflet(options = leaflet::leafletOptions(minZoom = 5, zoomSnap = 0.25)) |>
        leaflet::addProviderTiles(leaflet::providers$Esri.WorldGrayCanvas) |>
        leaflet::setView(-79.4, 43.7, zoom = 10)
    })
    ready <- reactiveVal(FALSE)
    observeEvent(input$map_zoom, ready(TRUE), once = TRUE)
    last_city <- NULL
    observe({
      req(ready(), yi())
      d <- td(); i <- yi(); ch <- tm_change(d, i, input$base)
      sc <- d$schools
      code <- unname(d$code[, i]); e <- unname(d$E[, i]); ch$pct <- unname(ch$pct)
      show <- code != "absent" & sc$has_location
      p <- leaflet::leafletProxy("map") |> leaflet::clearGroup("tm")
      base_lab <- if (ch$b >= 1 && ch$b != i) year_label(d$years[ch$b]) else NA
      txt <- sprintf("<b>%s</b><br>%s: %s<br>%s", htmltools::htmlEscape(sc$school_name), year_label(d$years[i]),
                     ifelse(code == "num", paste(lab_fmt_int(e), "students"),
                            ifelse(code == "SP", "fewer than 50 students (not published)", "no enrolment figure")),
                     ifelse(!is.na(ch$pct), paste(fmt_change(ch$pct), "since", base_lab),
                            if (is.na(base_lab)) "Pick a later year to see change" else paste("No figure to compare with in", base_lab)))
      num <- show & code == "num"; hol <- show & code != "num"
      if (any(hol))
        p <- p |> leaflet::addCircleMarkers(lng = sc$longitude[hol], lat = sc$latitude[hol], group = "tm", radius = 4,
                                            color = THEME$muted, weight = 1, dashArray = "2 2", fillColor = THEME$card,
                                            fillOpacity = 1, label = lapply(txt[hol], HTML))
      if (any(num)) {
        o <- order(-e[num])                                  # big circles first, small on top
        idx <- which(num)[o]
        fill <- div_colour(ch$pct[idx], TM_GREY, TM_FULL); fill[is.na(fill)] <- THEME$card
        p <- p |> leaflet::addCircleMarkers(lng = sc$longitude[idx], lat = sc$latitude[idx], group = "tm",
                                            radius = pmax(2.5, rmax * sqrt(e[idx] / emax())),
                                            color = ifelse(is.na(ch$pct[idx]), THEME$muted, THEME$card), weight = 1,
                                            fillColor = fill, fillOpacity = 0.92, label = lapply(txt[idx], HTML))
      }
      if (!identical(last_city, input$city) && any(sc$has_location)) {
        last_city <<- input$city
        loc <- sc[sc$has_location, ]
        leaflet::leafletProxy("map") |> leaflet::fitBounds(min(loc$longitude), min(loc$latitude), max(loc$longitude), max(loc$latitude),
                                                           options = list(padding = c(24, 24)))
      }
    })

    output$panel <- renderUI({
      req(yi())
      d <- td(); i <- yi(); tot <- tm_totals(d); chg <- tm_changes(d, i, input$base)
      rows <- function(df) if (is.null(df) || !nrow(df)) p(class = "probe-none", "None.") else
        lapply(seq_len(nrow(df)), function(k) div(class = "tm-row", span(class = "tm-name", df$name[k]),
                                                  span(class = "tm-val", sprintf("%s (%s → %s)", fmt_change(df$pct[k]), lab_fmt_int(df$e0[k]), lab_fmt_int(df$e1[k])))))
      tagList(
        div(class = "probe-h", sprintf("Total published enrolment, all %s schools", input$city)),
        div(class = "probe-key", "The axis does not start at 0. Schools with an unpublished figure that year are not in the total."),
        svg_total(d, i),
        div(class = "probe-text", sprintf("%s: %s students at the %d schools with a published figure (%s since %s)",
                                          year_label(d$years[i]), lab_fmt_int(tot[i]), sum(d$code[, i] == "num"),
                                          fmt_change(100 * (tot[i] - tot[1]) / tot[1]), year_label(d$years[1]))),
        lapply(tm_total_dips(d), function(x) div(class = "probe-key tm-dip", x)),
        div(class = "probe-h probe-closest", if (is.null(chg)) "Pick a later year to see changes"
            else sprintf("Biggest changes in size, %s to %s", year_label(d$years[chg$b]), year_label(d$years[i]))),
        if (!is.null(chg)) tagList(
          div(class = "probe-key", sprintf("Schools with at least %d students in both years. A change in size, not a judgement.", TM_MIN_SIZE)),
          div(class = "tm-sub", "Growing"), rows(chg$grow),
          div(class = "tm-sub", "Shrinking"), rows(chg$shrink)))
    })
  })
}
