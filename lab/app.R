# lab/app.R
# Ontario School Explorer: concept lab.
# Earlier design concepts rebuilt as one Shiny app for the group to try and discuss. It
# uses the same data and data rules as the main app (R/data_processing.R) and the same
# design tokens (R/theme.R). It is not part of the deployed app (`lab` is in .rscignore).
#
# Run from the repository root:  shiny::runApp("lab")

library(shiny)
library(bslib)
library(plotly, warn.conflicts = FALSE)
library(leaflet)

# shiny::runApp("lab") makes lab/ the working directory; the shared files are one level up.
LAB_ROOT <- normalizePath("..", winslash = "/")
source(file.path(LAB_ROOT, "R", "data_processing.R"))
source(file.path(LAB_ROOT, "R", "theme.R"))
for (f in c("lab_data.R", "lab_palette.R", "landscape_engine.R", "landscape_plot.R", "tab_landscape.R",
            "tab_probe.R", "tab_timemachine.R", "tab_similar.R", "tab_story.R", "tab_systems.R"))
  source(file.path("R", f))

lab <- load_lab_data(LAB_ROOT)

ui <- page_navbar(
  title = span(class = "lab-brand", "Ontario School Explorer", span(class = "lab-badge", "Concept lab")),
  id = "lab_tabs", theme = app_theme(), fillable = FALSE,
  header = tags$head(tags$style(HTML(lab_css_vars())),
                     tags$link(rel = "stylesheet", href = "lab.css"),
                     tags$script(src = "lab.js")),
  nav_panel("Landscape", landscape_ui("land", lab)),
  nav_panel("Neighbourhood probe", probe_ui("probe", lab)),
  nav_panel("Time machine", timemachine_ui("tm", lab)),
  nav_panel("Similar schools", similar_ui("sim", lab)),
  nav_panel("Math in 2021–22", story_ui("story", lab)),
  nav_panel("Systems & pathways", systems_ui("sys", lab)),
  footer = div(class = "lab-footer",
               "Concept lab: earlier design concepts rebuilt for discussion, using the 2017–18 to 2024–25 course data (Ontario Ministry of Education, OGL-Ontario). Not a ranking or a rating of schools.")
)

server <- function(input, output, session) {
  landscape_server("land", lab)
  probe_server("probe", lab)
  timemachine_server("tm", lab)
  similar_server("sim", lab)
  story_server("story", lab)
  systems_server("sys", lab)
}

shinyApp(ui, server)
