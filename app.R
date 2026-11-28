# app.R — Ontario School Explorer
# Run from the repo root with shiny::runApp()

library(shiny)
library(bslib)
library(leaflet)
library(plotly)

# Explicit source order: tokens, data, shared UI helpers, view components, text, charts,
# view UIs, then the server modules before the shared server that wires them together.
for (f in c("R/theme.R",
            "R/data_processing.R", "R/data_external.R",
            "R/components_shared.R", "R/components_explore.R", "R/components_compare.R",
            "R/content.R", "R/charts.R",
            "R/ui_explore.R", "R/ui_compare.R",
            "R/server_explore.R", "R/server_compare.R", "R/server.R")) source(f, local = TRUE)

school_data <- load_school_data()
school_data$external <- load_external_data()   # empty slots until the extra sources land

# ?v=<file time> makes browsers fetch the new CSS/JS after a redeploy.
asset <- function(file) paste0(file, "?v=", as.integer(file.mtime(file.path("www", file))))

ui <- page_fluid(
  theme = app_theme(),
  title = "Ontario School Explorer",
  tags$head(
    tags$link(rel = "stylesheet", href = asset("base.css")),
    tags$link(rel = "stylesheet", href = asset("explore.css")),
    tags$link(rel = "stylesheet", href = asset("compare.css")),
    tags$script(src = asset("shared.js")),
    tags$script(src = asset("explore.js")),
    tags$script(src = asset("compare.js"))
  ),
  div(class = "app-shell",
      navset_hidden(
        id = "views",
        nav_panel_hidden("explore", explore_view(school_data)),
        nav_panel_hidden("compare", compare_view())
      ))
)

shinyApp(ui, make_server(school_data))
