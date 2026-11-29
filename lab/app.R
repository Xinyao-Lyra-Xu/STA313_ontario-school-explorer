# lab/app.R
# Ontario School Explorer: concept lab.
# Earlier design concepts rebuilt as one Shiny app for the group to try and discuss. It
# uses the same data and data rules as the main app (R/data_processing.R) and the same
# design tokens (R/theme.R). It is not part of the main app's deploy bundle (`lab` is in
# .rscignore); lab/scripts/deploy_lab.R deploys it as a separate app.
#
# Run from the repository root:  shiny::runApp("lab")

library(shiny)
library(bslib)
library(plotly, warn.conflicts = FALSE)
library(leaflet)

# Where the shared files (R/data_processing.R, R/theme.R, data/) live. In the repository,
# shiny::runApp("lab") makes lab/ the working directory and they are one level up. In the
# deploy bundle (lab/scripts/deploy_lab.R) they sit inside the app folder itself.
lab_root_dir <- function() {
  if (file.exists(file.path("..", "R", "data_processing.R"))) return(normalizePath("..", winslash = "/"))
  if (file.exists(file.path("R", "data_processing.R"))) return(normalizePath(".", winslash = "/"))
  stop("Shared files not found: run shiny::runApp('lab') from the repository root, or deploy with lab/scripts/deploy_lab.R")
}
LAB_ROOT <- lab_root_dir()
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
