# lab/R/tab_systems.R
# Tab 6, Systems & pathways. Q1: "Which school systems and programs are realistically
# open to us here?"
#   * Sunburst (or treemap): Ontario's four publicly funded systems -> board -> school for
#     one city, sized by enrolment. Schools whose enrolment is not published get a small
#     fixed wedge, drawn hollow and labelled, never a 0-size wedge that hides them.
#   * SHSM matrix: schools x Specialist High Skills Major sectors, a dot where offered.
#     It reads lab/data/shsm_program_list.csv only if that file exists (Ontario Data
#     Catalogue, OGL-Ontario); otherwise it shows a labelled "data pending" state and
#     never invents a sector.
# Tasks: see the composition of local options (part-to-whole), drill down by clicking
# (navigation), and look up which programs each school offers.

SHSM_PATH <- file.path("data", "shsm_program_list.csv")
# Neutral slate lightness steps (THEME$ramp), so these colours never compete with the
# orange / purple that mean decline / growth elsewhere. The shade only tells systems
# apart (the inner ring is labelled); it implies no order or rating.
SYS_COLOURS <- c("English public" = THEME$ramp[2], "English Catholic" = THEME$ramp[3],
                 "French public" = THEME$ramp[4], "French Catholic" = THEME$ramp[5],
                 "Provincial" = THEME$context)
FIXED_WEDGE_SHARE <- 0.004    # unpublished enrolment: 0.4% of the city's published total

# Blend a colour with white (t = 0 keeps it, t = 1 is white).
tint <- function(col, t) {
  m <- grDevices::col2rgb(col) / 255
  grDevices::rgb(m[1, ] + (1 - m[1, ]) * t, m[2, ] + (1 - m[2, ]) * t, m[3, ] + (1 - m[3, ]) * t)
}

# ids / parents / values for the hierarchy (branchvalues = "total").
systems_tree <- function(lab, city, year) {
  d <- lab$schools[lab$schools$year == year & lab$schools$municipality %in% city, ]
  if (!nrow(d)) return(NULL)
  pub_total <- sum(d$enrolment_value, na.rm = TRUE)
  fixed <- max(10, round(FIXED_WEDGE_SHARE * pub_total))
  d$unpub <- is.na(d$enrolment_value)
  d$size <- ifelse(d$unpub, fixed, d$enrolment_value)
  root <- city
  sch <- data.frame(id = paste(d$system, d$board_name, d$school_id, sep = "|"), parent = paste(d$system, d$board_name, sep = "|"),
                    label = d$school_name, value = d$size, level = "school", system = d$system, unpub = d$unpub,
                    hover = sprintf("<b>%s</b><br>%s · %s<br>%s%s", htmltools::htmlEscape(d$school_name), d$system,
                                    grades_text(d$grade_range), enrol_short(d$enrolment_value, d$enrolment_source_code),
                                    ifelse(d$unpub, "<br>Fixed-size wedge so the school stays visible; not its size", "")),
                    stringsAsFactors = FALSE)
  agg <- function(keys, parent_of, level, sys_of) {
    sp <- split(d, keys)
    data.frame(id = names(sp), parent = vapply(names(sp), parent_of, ""),
               label = vapply(names(sp), function(k) sub("^.*\\|", "", k), ""),
               value = vapply(sp, function(x) sum(x$size), numeric(1)), level = level,
               system = vapply(sp, function(x) x$system[1], ""), unpub = FALSE,
               hover = vapply(sp, function(x) sprintf("<b>%s</b><br>%d %s · %s students published%s",
                                                      htmltools::htmlEscape(if (level == "board") x$board_name[1] else x$system[1]),
                                                      nrow(x), plural(nrow(x), "school"), lab_fmt_int(sum(x$enrolment_value, na.rm = TRUE)),
                                                      if (any(x$unpub)) sprintf("; %d not published", sum(x$unpub)) else ""), ""),
               stringsAsFactors = FALSE)
  }
  brd <- agg(paste(d$system, d$board_name, sep = "|"), function(k) sub("\\|.*$", "", k), "board", NULL)
  sys <- agg(d$system, function(k) root, "system", NULL)
  sys$label <- sys$id
  top <- data.frame(id = root, parent = "", label = root, value = sum(d$size), level = "root", system = NA, unpub = FALSE,
                    hover = sprintf("<b>%s, %s</b><br>%d schools · %s students published", root, year_label(year), nrow(d), lab_fmt_int(pub_total)),
                    stringsAsFactors = FALSE)
  tr <- rbind(top, sys, brd, sch)
  tr$colour <- ifelse(tr$level == "root", THEME$card,
               ifelse(tr$unpub, THEME$card,
                      tint(SYS_COLOURS[ifelse(is.na(tr$system), "Provincial", tr$system)],
                           c(root = 0, system = 0, board = 0.35, school = 0.6)[tr$level])))
  tr$line <- ifelse(tr$unpub, THEME$muted, THEME$card)
  attr(tr, "fixed") <- fixed
  attr(tr, "n_unpub") <- sum(d$unpub)
  tr
}

systems_plot <- function(tr, type = "sunburst") {
  plotly::plot_ly(type = type, ids = tr$id, parents = tr$parent, labels = tr$label, values = tr$value,
                  branchvalues = "total", text = tr$hover, hovertemplate = "%{text}<extra></extra>",
                  texttemplate = ifelse(tr$level == "school", "", "%{label}"),   # school names: hover only
                  maxdepth = 4,
                  insidetextorientation = if (identical(type, "sunburst")) "radial",   # sunburst only
                  marker = list(colors = tr$colour, line = list(color = tr$line, width = ifelse(tr$unpub, 1.5, 1))),
                  textfont = list(family = "Inter, sans-serif")) |>
    plotly::layout(margin = list(l = 0, r = 0, t = 0, b = 0), paper_bgcolor = THEME$card,
                   font = list(family = "Inter, sans-serif", color = THEME$ink), transition = list(duration = 0)) |>
    plotly::config(displaylogo = FALSE)
}

# SHSM program list, if present: one row per school x sector, joined on the school number.
load_shsm <- function(lab_dir = ".") {
  f <- file.path(lab_dir, SHSM_PATH)
  if (!file.exists(f)) return(NULL)
  s <- utils::read.csv(f, colClasses = "character", check.names = FALSE, fileEncoding = "UTF-8")
  s$school_id <- formatC(as.integer(s$MIDENT), width = 6, flag = "0")
  s
}

systems_ui <- function(id, lab) {
  ns <- NS(id)
  munis <- municipality_choices(lab$schools, lab$years[1])
  layout_sidebar(
    class = "lab-layout",
    sidebar = sidebar(
      width = 310, class = "lab-rail", open = "always",
      selectizeInput(ns("city"), "City", choices = munis, selected = DEFAULT_MUNICIPALITY),
      selectInput(ns("year"), "Data year", choices = setNames(lab$years, year_label(lab$years)),
                  selected = lab$years[1], selectize = FALSE),
      radioButtons(ns("type"), "View", choices = c("Sunburst" = "sunburst", "Treemap" = "treemap"), selected = "sunburst", inline = TRUE),
      div(class = "sys-legend", lapply(names(SYS_COLOURS), function(k)
        div(class = "tm-key", span(class = "sys-swatch", style = sprintf("background:%s", SYS_COLOURS[[k]])), k)),
        div(class = "tm-key", span(class = "sys-swatch sys-swatch-hollow"), "Enrolment not published: fixed-size, hollow")),
      p(class = "lab-help", "Shades only tell the systems apart (the inner ring names them); they are not an order or a rating. School names are in the hover. Click a system or board to zoom in; click the centre to go back.")
    ),
    div(class = "lab-main",
        div(class = "lab-head",
            div(class = "lab-eyebrow", "Systems & pathways · concept for discussion"),
            uiOutput(ns("title")),
            p(class = "lab-def", "Ontario has four publicly funded school systems: English public, English Catholic, French public and French Catholic. Each is run by its own boards, which set their own admission rules.")),
        div(class = "sim-grid sys-grid",
            div(class = "lab-plot-card", plotly::plotlyOutput(ns("tree"), height = "560px"), uiOutput(ns("tree_note"))),
            div(class = "lab-card", uiOutput(ns("shsm")))))
  )
}

systems_server <- function(id, lab, lab_dir = ".") {
  moduleServer(id, function(input, output, session) {
    shsm <- load_shsm(lab_dir)
    tr <- reactive(systems_tree(lab, input$city, input$year))
    output$title <- renderUI(h2(class = "lab-title", sprintf("Which school systems run the secondary schools in %s?", input$city)))
    output$tree <- plotly::renderPlotly({ req(tr()); no_shiny_events(systems_plot(tr(), input$type)) })
    output$tree_note <- renderUI({
      t <- tr(); req(t)
      p(class = "lab-caption", sprintf("Area = total enrolment, %s. %d %s with enrolment not published (fewer than 50 students, or not provided) %s drawn as a fixed, hollow wedge equal to %s students so %s stay%s visible; that size is not real. Having a system nearby is not the same as being eligible: check each board's admission rules.",
                                       year_label(input$year), attr(t, "n_unpub"), plural(attr(t, "n_unpub"), "school"),
                                       if (attr(t, "n_unpub") == 1) "is" else "are", lab_fmt_int(attr(t, "fixed")),
                                       if (attr(t, "n_unpub") == 1) "it" else "they", if (attr(t, "n_unpub") == 1) "s" else ""),
        if (input$year %in% names(notes <- enrol_notes(lab, input$city))) tagList(tags$br(), notes[[input$year]]))
    })
    output$shsm <- renderUI({
      d <- lab$schools[lab$schools$year == input$year & lab$schools$municipality %in% input$city, ]
      d <- d[order(d$school_name), ]
      head <- tagList(div(class = "probe-h", "Specialist High Skills Major (SHSM) programs by school"),
                      div(class = "probe-key", "SHSM lets students focus on a sector (for example health and wellness, or construction) while earning their diploma."))
      if (is.null(shsm)) return(tagList(head,
        div(class = "lab-pending", tags$b("SHSM data pending (Module A)."),
            sprintf(" The matrix will list the %d %s schools (rows, A–Z) against the SHSM sectors (columns), with a dot where a school offers a sector. Source: Ontario Data Catalogue, 'Specialist High Skills Major (SHSM) Program List', 2025–26 (OGL-Ontario), joined on the school number. No sector is shown until that file is added.",
                    nrow(d), input$city))))
      s <- shsm[shsm$school_id %in% d$school_id, ]
      if (!nrow(s)) return(tagList(head, div(class = "lab-pending", sprintf("No %s school in this year matches the SHSM list.", input$city))))
      sectors <- sort(unique(s$Sector))
      rows <- d[d$school_id %in% s$school_id, ]
      cell <- function(id, sec) {
        r <- s[s$school_id == id & s$Sector == sec, ]
        if (!nrow(r)) return(span(class = "shsm-empty"))
        yrs <- suppressWarnings(as.integer(r$program_years[1]))
        span(class = "shsm-dot", role = "img",
             title = sprintf("%s · offered in %s%s", sec, r$Language[1],
                             if (!is.na(yrs)) sprintf(" · running %d %s in 2025–26", yrs, plural(yrs, "year")) else ""),
             `aria-label` = sec)
      }
      tagList(head,
        div(class = "probe-key", sprintf("%d of %d %s schools offer at least one SHSM sector. Source: Ontario Data Catalogue, SHSM Program List 2025–26 (OGL-Ontario), joined on the school number; the programs are the 2025–26 list, not checked against the %s data year. Hover a dot for the program's language and age.",
                                         nrow(rows), nrow(d), input$city, year_label(input$year))),
        div(class = "shsm-wrap", tags$table(class = "shsm-table",
          tags$thead(tags$tr(tags$th(""), lapply(sectors, function(sec) tags$th(title = sec, div(class = "shsm-col", sec))))),
          tags$tbody(lapply(seq_len(nrow(rows)), function(k) tags$tr(tags$td(class = "shsm-name", title = rows$school_name[k], rows$school_name[k]),
                                                                       lapply(sectors, function(sec) tags$td(cell(rows$school_id[k], sec)))))))))
    })
  })
}
