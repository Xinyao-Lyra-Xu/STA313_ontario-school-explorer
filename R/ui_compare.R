# R/ui_compare.R
# View 2: Compare schools (docs/figure2_compare.png).
# Header, validation state, 2a selected schools, 2b-2d dot plots and 2f trends.
# Chart builders live in R/charts.R; data shaping in R/server_compare.R.

compare_view <- function() {
  div(
    class = "view view-compare",
    div(class = "app-header",
        div(h1(class = "app-title", "Compare schools"),
            p(class = "app-subtitle", textOutput("compare_subtitle", inline = TRUE))),
        div(class = "header-actions",
            step_nav(),
            actionButton("back_to_map", "‹ Back to map", class = "btn-primary-teal"))),

    # Validation: fewer than 2 schools selected (e.g. direct navigation).
    conditionalPanel(
      "!output.compare_ok",
      div(class = "panel compare-invalid",
          p(class = "empty-title", "Choose at least 2 schools to compare."),
          p("Add 2–3 schools to the comparison tray on the map view, then select “Compare”."),
          actionButton("back_to_map_invalid", "‹ Back to map", class = "btn-reset"))),

    conditionalPanel(
      "output.compare_ok",
      div(class = "compare-top",
          div(class = "compare-selected",
              div(class = "section-mini", `data-section` = "2a", "Selected schools"),
              uiOutput("compare_selected")),
          div(class = "hint", "Colours, shapes and numbers identify schools. Hover or Tab to a school name to follow it across charts.")),

      div(class = "compare-block",
          section_title("2b", "School size", textOutput("size_subtitle", inline = TRUE),
                        level = "h3", tip = info_tip("enrolment", "total school enrolment")),
          plotlyOutput("size_plot", height = "240px"),
          uiOutput("size_note")),

      div(class = "compare-two",
          div(class = "compare-block",
              section_title("2c", "Grade 9 mathematics",
                            tagList("Meeting the provincial standard",
                                    info_tip("math", "meeting the provincial standard")),
                            level = "h3"),
              uiOutput("math_period"),
              uiOutput("math_plot_ui"),
              uiOutput("math_gap")),
          div(class = "compare-block",
              section_title("2d", "Grade 10 literacy",
                            tagList("OSSLT first-attempt pass rate",
                                    info_tip("osslt", "the OSSLT first-attempt pass rate")),
                            level = "h3"),
              uiOutput("osslt_period"),
              uiOutput("osslt_plot_ui"),
              uiOutput("osslt_gap"))),

      div(class = "panel panel-trend",
          div(class = "trend-header",
              section_title("2f", "Change over time", level = "h3"),
              span(class = "hint", paste0("By assessment year · ", year_label(EQAO_COMPARABLE_START),
                                          " onward"))),
          div(class = "compare-two",
              div(class = "trend-card",
                  h4(class = "trend-title", "Grade 9 mathematics"),
                  uiOutput("trend_math_ui"),
                  p(class = "trend-note", textOutput("trend_math_note", inline = TRUE))),
              div(class = "trend-card",
                  h4(class = "trend-title", "Grade 10 literacy"),
                  uiOutput("trend_osslt_ui"),
                  p(class = "trend-note", textOutput("trend_osslt_note", inline = TRUE)))))),

    div(class = "app-footer",
        span("Results are not an overall school rating. Missing years remain unconnected."),
        tags$a(href = "#", class = "js-about-data", "About the data"))
  )
}
