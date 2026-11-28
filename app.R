# app.R — Ontario School Explorer
# Run from the repo root with shiny::runApp()

library(shiny)
library(bslib)
library(leaflet)
library(plotly)

for (f in c("R/data_processing.R", "R/components.R", "R/content.R", "R/charts.R",
            "R/ui_explore.R", "R/ui_compare.R", "R/server.R")) source(f, local = TRUE)

school_data <- load_school_data()

theme <- bs_theme(
  version = 5,
  bg = "#FFFFFF", fg = "#23313A",
  primary = "#0F8A7E",
  base_font = font_collection(font_google("Inter", local = FALSE),
                              "system-ui", "-apple-system", "Segoe UI", "Roboto", "sans-serif"),
  "border-radius" = "8px"
)

ui <- page_fluid(
  theme = theme,
  title = "Ontario School Explorer",
  tags$head(
    # ?v=<file time> makes browsers fetch the new CSS/JS after a redeploy.
    tags$link(rel = "stylesheet",
              href = paste0("styles.css?v=", as.integer(file.mtime("www/styles.css")))),
    tags$script(src = paste0("app.js?v=", as.integer(file.mtime("www/app.js"))))
  ),
  div(class = "app-shell",
      navset_hidden(
        id = "views",
        nav_panel_hidden("explore", explore_view(school_data)),
        nav_panel_hidden("compare", compare_view())
      ))
)

shinyApp(ui, make_server(school_data))
