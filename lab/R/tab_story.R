# lab/R/tab_story.R
# Tab 5, Math in 2021-22: a three-step guided story (author-driven, Back / Next) that
# explains why Grade 9 math trends start in 2021-22. Neutral greys only.
#   Step 1  Province-wide Grade 9 math course enrolment: two streamed courses become one.
#   Step 2  School-level results before and after, as box plots (p10 / p25 / median /
#           p75 / p90): Academic and Applied, then destreamed; 2019-21 shaded.
#   Step 3  The old boxes fade; the destreamed band and median line remain, behind an
#           "EQAO changed the assessment" divider.

STORY_SLOTS <- c("2017-2018", "2018-2019", "2019-2020", "2020-2021", "2021-2022", "2022-2023", "2023-2024", "2024-2025")
STORY_GREYS <- c(academic = THEME$ramp[4], applied = THEME$ramp[2], destreamed = THEME$ramp[5])

load_course_enrolment <- function(lab_dir = ".") {
  utils::read.csv(file.path(lab_dir, "data", "grade9_math_course_enrolment.csv"), stringsAsFactors = FALSE)
}

# School-level distribution per assessment period and course (no carried-forward years).
story_math_dist <- function(lab) {
  a <- lab$assessments
  q <- function(v) { v <- v[!is.na(v)]
    c(n = length(v), stats::setNames(stats::quantile(v, c(.1, .25, .5, .75, .9), names = FALSE), c("p10", "p25", "p50", "p75", "p90"))) }
  rows <- list()
  for (y in c("2017-2018", "2018-2019")) for (m in c("math_academic", "math_applied"))
    rows[[length(rows) + 1]] <- c(list(year = y, track = sub("math_", "", m)), as.list(q(a$value[a$measure == m & a$year == y & !a$carried_forward])))
  for (y in STORY_SLOTS[STORY_SLOTS >= MATH_DESTREAMED_START])
    rows[[length(rows) + 1]] <- c(list(year = y, track = "destreamed"), as.list(q(a$value[a$measure == "math" & a$year == y & !a$carried_forward])))
  do.call(rbind, lapply(rows, as.data.frame))
}

story_course_plot <- function(ce) {
  yrs <- sort(unique(ce$year)); lbl <- year_label(yrs)
  get <- function(code) { r <- ce[ce$course_code == code, ]; list(v = r$enrolment[match(yrs, r$year)], st = r$status[match(yrs, r$year)]) }
  tr <- list(MPM1D = list("Academic (MPM1D)", "academic"), MFM1P = list("Applied (MFM1P)", "applied"), MTH1W = list("Destreamed (MTH1W)", "destreamed"))
  p <- plotly::plot_ly()
  for (code in names(tr)) {
    g <- get(code)
    txt <- ifelse(g$st == "Published", paste(lab_fmt_int(g$v), "students"), "fewer than 10 (not published)")
    ok <- !is.na(g$v)                     # unpublished (<10) and not-offered years draw no bar
    p <- p |> plotly::add_trace(type = "bar", x = lbl[ok], y = g$v[ok], name = tr[[code]][[1]], marker = list(color = STORY_GREYS[[tr[[code]][[2]]]]),
                                text = paste0(tr[[code]][[1]], ": ", txt[ok]), hovertemplate = "%{x}<br>%{text}<extra></extra>", textposition = "none")
  }
  pre <- "2020-2021"; post <- "2021-2022"
  two <- sum(ce$enrolment[ce$year == pre & ce$course_code %in% c("MPM1D", "MFM1P")], na.rm = TRUE)
  one <- ce$enrolment[ce$year == post & ce$course_code == "MTH1W"]
  p |> plotly::layout(
    barmode = "stack", bargap = 0.35,
    xaxis = list(title = "", tickangle = 0, tickfont = list(size = 11), categoryorder = "array", categoryarray = lbl),
    yaxis = list(title = "Grade 9 math course enrolment, Ontario", rangemode = "tozero", gridcolor = THEME$card_border),
    showlegend = FALSE,
    shapes = list(list(type = "line", xref = "x", yref = "paper", x0 = 9.5, x1 = 9.5, y0 = 0, y1 = 1,
                       line = list(color = THEME$reference, dash = "dash", width = 1.2))),
    annotations = list(
      list(x = year_label(pre), y = two, xref = "x", yref = "y", text = sprintf("%s: %s students<br>in two courses", year_label(pre), lab_fmt_int(two)),
           showarrow = TRUE, arrowcolor = THEME$reference, ax = -90, ay = -40, font = list(size = 12, color = THEME$ink), align = "right"),
      list(x = year_label(post), y = one, xref = "x", yref = "y", text = sprintf("%s: %s<br>in one course", year_label(post), lab_fmt_int(one)),
           showarrow = TRUE, arrowcolor = THEME$reference, ax = 70, ay = -40, font = list(size = 12, color = THEME$ink), align = "left")),
    plot_bgcolor = THEME$card, paper_bgcolor = THEME$card, margin = list(l = 70, r = 20, t = 40, b = 40),
    font = list(family = "Inter, sans-serif", color = THEME$ink)) |>
    plotly::config(displaylogo = FALSE)
}

story_box_plot <- function(md, step) {
  lbl <- year_label(STORY_SLOTS)
  off <- c(academic = -0.22, applied = 0.22, destreamed = 0)
  xpos <- function(r) match(r$year, STORY_SLOTS) - 1 + off[[r$track]]
  # Boxes are drawn as layout shapes from the precomputed percentiles (box: p25-p75,
  # median line, whiskers p10-p90), so nothing is re-estimated from raw points.
  p <- plotly::plot_ly()
  shapes <- list(list(type = "rect", xref = "x", yref = "paper", x0 = 1.5, x1 = 3.5, y0 = 0, y1 = 1,
                      fillcolor = THEME$panel, line = list(width = 0), layer = "below"))
  hw <- 0.16
  for (tk in c("academic", "applied", "destreamed")) {
    r <- md[md$track == tk, ]
    old <- tk != "destreamed"
    op <- if (step == 3) (if (old) 0.22 else 0) else 1
    if (op == 0) next
    x <- vapply(seq_len(nrow(r)), function(k) xpos(r[k, ]), numeric(1))
    for (k in seq_len(nrow(r))) {
      ln <- function(x0, x1, y0, y1, w = 1, col = THEME$ink) list(type = "line", xref = "x", yref = "y", x0 = x0, x1 = x1, y0 = y0, y1 = y1,
                                                                  opacity = op, line = list(color = col, width = w))
      shapes <- c(shapes, list(
        ln(x[k], x[k], r$p10[k], r$p25[k]), ln(x[k], x[k], r$p75[k], r$p90[k]),
        ln(x[k] - hw / 2, x[k] + hw / 2, r$p10[k], r$p10[k]), ln(x[k] - hw / 2, x[k] + hw / 2, r$p90[k], r$p90[k]),
        list(type = "rect", xref = "x", yref = "y", x0 = x[k] - hw, x1 = x[k] + hw, y0 = r$p25[k], y1 = r$p75[k],
             fillcolor = STORY_GREYS[[tk]], opacity = op, line = list(color = THEME$ink, width = 1)),
        ln(x[k] - hw, x[k] + hw, r$p50[k], r$p50[k], 2.5, if (tk == "destreamed") THEME$card else THEME$ink)))
    }
    nm <- c(academic = "Academic", applied = "Applied", destreamed = "Destreamed")[[tk]]
    # Invisible hover targets on the medians (the legend is an HTML key above the chart).
    p <- p |> plotly::add_trace(type = "scatter", mode = "markers", x = x, y = r$p50, name = nm, opacity = op,
                                showlegend = FALSE,
                                marker = list(size = 22, symbol = "square", color = "rgba(0,0,0,0)"),
                                text = sprintf("%s, %s: median school %s%% (%d schools; middle half %s–%s%%; 10th–90th percentile %s–%s%%)",
                                               year_label(r$year), nm, round(r$p50), r$n, round(r$p25), round(r$p75), round(r$p10), round(r$p90)),
                                hovertemplate = "%{text}<extra></extra>")
  }
  d <- md[md$track == "destreamed", ]; xd <- match(d$year, STORY_SLOTS) - 1
  ann <- list(list(x = 2.5, y = 0.97, xref = "x", yref = "paper", text = "No new assessment<br>(2019–20, 2020–21 repeat 2018–19)",
                   showarrow = FALSE, font = list(size = 11, color = THEME$muted)))
  if (step == 3) {
    p <- p |>
      plotly::add_trace(type = "scatter", mode = "lines", x = c(xd, rev(xd)), y = c(d$p75, rev(d$p25)), fill = "toself",
                        fillcolor = "rgba(29,42,48,0.16)", line = list(width = 0), hoverinfo = "skip", showlegend = FALSE) |>
      plotly::add_trace(type = "scatter", mode = "lines+markers+text", x = xd, y = d$p50, line = list(color = LAB_INK, width = 2.5),
                        marker = list(color = LAB_INK, size = 7), text = paste0(round(d$p50), "%"), textposition = "top center",
                        textfont = list(size = 12, color = THEME$ink), hoverinfo = "skip", name = "Destreamed: median school", showlegend = FALSE)
    shapes <- c(shapes, list(list(type = "line", xref = "x", yref = "paper", x0 = 3.5, x1 = 3.5, y0 = 0, y1 = 1,
                                  line = list(color = THEME$ink, width = 1.5))))
    ann <- c(ann, list(list(x = 3.55, y = 0.06, xref = "x", yref = "paper", xanchor = "left",
                            text = "EQAO changed the assessment", showarrow = FALSE, font = list(size = 12, color = THEME$ink))))
  }
  p |> plotly::layout(
    xaxis = list(title = "", tickvals = 0:7, ticktext = lbl, range = c(-0.6, 7.6), zeroline = FALSE),
    yaxis = list(title = "School-level % meeting the provincial standard", range = c(0, 100), ticksuffix = "%", gridcolor = THEME$card_border),
    shapes = shapes, annotations = ann, boxmode = "overlay",
    showlegend = FALSE,
    plot_bgcolor = THEME$card, paper_bgcolor = THEME$card, margin = list(l = 70, r = 20, t = 40, b = 40),
    font = list(family = "Inter, sans-serif", color = THEME$ink)) |>
    plotly::config(displaylogo = FALSE)
}

story_ui <- function(id, lab) {
  ns <- NS(id)
  div(class = "lab-layout story-wrap",
      div(class = "lab-head",
          div(class = "lab-eyebrow", "Math in 2021–22 · a three-step story"),
          uiOutput(ns("head"))),
      div(class = "story-nav",
          actionButton(ns("back"), "‹ Back", class = "btn-sm"),
          uiOutput(ns("dots"), inline = TRUE),
          actionButton(ns("next"), "Next ›", class = "btn-sm")),
      div(class = "lab-plot-card", uiOutput(ns("key")), plotly::plotlyOutput(ns("plot"), height = "470px")),
      uiOutput(ns("foot")))
}

story_server <- function(id, lab, lab_dir = ".") {
  moduleServer(id, function(input, output, session) {
    ce <- load_course_enrolment(lab_dir)
    md <- story_math_dist(lab)
    step <- reactiveVal(1)
    observeEvent(input$back, step(max(1, step() - 1)))
    observeEvent(input[["next"]], step(min(3, step() + 1)))
    observeEvent(input$goto, step(as.integer(input$goto)))

    output$dots <- renderUI(tagList(lapply(1:3, function(i)
      tags$button(type = "button", class = paste("story-dot", if (i == step()) "is-on"),
                  `aria-label` = paste("Step", i), `aria-current` = if (i == step()) "step",
                  onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'})", session$ns("goto"), i), i)),
      span(class = "story-step", sprintf("Step %d of 3", step()))))

    output$head <- renderUI({
      pre <- ce[ce$year == "2020-2021", ]; post <- ce[ce$year == "2021-2022" & ce$course_code == "MTH1W", ]
      a <- pre$enrolment[pre$course_code == "MPM1D"]; ap <- pre$enrolment[pre$course_code == "MFM1P"]
      acad <- md[md$track == "academic" & md$year == "2017-2018", ]; appl <- md[md$track == "applied" & md$year == "2017-2018", ]
      d <- md[md$track == "destreamed", ]; d0 <- d[1, ]; d1 <- d[nrow(d), ]
      switch(step(),
        tagList(h2(class = "lab-title", "In one year, two Grade 9 math courses became one"),
                p(class = "lab-def", sprintf("Until 2020–21, Grade 9 students took either Academic math (MPM1D) or Applied math (MFM1P). In 2021–22 Ontario replaced both with one destreamed course, MTH1W. Province-wide course enrolment shows the switch in a single year: %s Academic and %s Applied students in 2020–21, then %s in MTH1W.",
                                             lab_fmt_int(a), lab_fmt_int(ap), lab_fmt_int(post$enrolment)))),
        tagList(h2(class = "lab-title", "Before and after, school results measure different things"),
                p(class = "lab-def", sprintf("Each box is the middle half of Ontario's schools (whiskers: 10th to 90th percentile). Before the change a school reported two results, for different groups of students: Academic (median school %d%% in 2017–18) and Applied (median %d%%). From %s every student takes the same course and test: the median school was at %d%%. None of these can be lined up as one trend.",
                                             round(acad$p50), round(appl$p50), year_label(d0$year), round(d0$p50)))),
        tagList(h2(class = "lab-title", "So Grade 9 math trends start in 2021–22"),
                p(class = "lab-def", sprintf("The course, the students and the test all changed, and the ministry's School Information Finder glossary says results from 2021–22 on should not be compared with earlier years. So trends start in %s: across Ontario the median school went from %d%% to %d%% by %s. Earlier results stay visible one year at a time, labelled by course, and are never joined to the new line.",
                                             year_label(d0$year), round(d0$p50), round(d1$p50), year_label(d1$year)))))
    })

    output$key <- renderUI({
      sw <- function(cls, txt) span(class = "story-key-item", span(class = paste("story-swatch", cls)), txt)
      if (step() == 1) div(class = "story-key", sw("sw-academic", "Academic (MPM1D)"), sw("sw-applied", "Applied (MFM1P)"), sw("sw-destreamed", "Destreamed (MTH1W)"))
      else div(class = "story-key", if (step() == 2) tagList(sw("sw-academic", "Academic"), sw("sw-applied", "Applied")),
               if (step() == 3) span(class = "story-key-item story-key-faded", "Faded: Academic and Applied, before the change"),
               sw("sw-destreamed", if (step() == 3) "Destreamed: middle half (band) and median school (line)" else "Destreamed"),
               span(class = "story-key-item", "Box: middle half of schools · whiskers: 10th to 90th percentile"))
    })

    output$plot <- plotly::renderPlotly({
      p <- if (step() == 1) story_course_plot(ce) else story_box_plot(md, step())
      no_shiny_events(p)
    })

    output$foot <- renderUI({
      d <- md[md$track == "destreamed", ]
      p(class = "lab-caption", if (step() == 1)
        "Source: Ontario Ministry of Education, secondary school course enrolment, 2011–12 to 2024–25 (course-provided open data, OGL-Ontario), Grade 9 math courses only (lab/data/grade9_math_course_enrolment.csv). After the change a few students remain in the old courses; counts under 10 are not published and are left out, never drawn as 0."
        else sprintf("School-level %% of Grade 9 students meeting the provincial standard, all Grade 9 secondary schools in the ministry file (D6 exclusions apply). 2019–20 and 2020–21 repeat the 2018–19 assessment and are not drawn again. Schools per box: Academic and Applied %s; destreamed %s. Not a school rating.",
                     paste(unique(md$n[md$track != "destreamed"]), collapse = " / "), paste(d$n, collapse = " / ")))
    })
  })
}
