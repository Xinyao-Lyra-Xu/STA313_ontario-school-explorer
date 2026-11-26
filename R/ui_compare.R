# R/ui_compare.R
# View 2: Compare schools (docs/figure2_compare.png).
# Stage 3: header, validation state and 2a selected schools. Charts arrive in Stage 4.

compare_view <- function() {
  div(
    class = "view view-compare",
    div(class = "app-header",
        div(h1(class = "app-title", "Compare schools"),
            p(class = "app-subtitle", textOutput("compare_subtitle", inline = TRUE))),
        actionButton("back_to_map", "‹ Back to map", class = "btn-primary-teal")),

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
              div(class = "section-mini", span(class = "section-id", "2a"), "Selected schools"),
              uiOutput("compare_selected")),
          div(class = "hint", "Hover a school to highlight it across all charts")),

      div(class = "compare-block",
          section_title("2b", "School size", textOutput("size_subtitle", inline = TRUE),
                        level = "h3"),
          chart_placeholder("School size dot plot (Stage 4)", "150px")),

      div(class = "compare-two",
          div(class = "compare-block",
              section_title("2c", "Grade 9 mathematics", "Meeting the provincial standard",
                            level = "h3"),
              chart_placeholder("Grade 9 mathematics dot plot (Stage 4)")),
          div(class = "compare-block",
              section_title("2d", "Grade 10 literacy", "OSSLT first-attempt pass rate",
                            level = "h3"),
              chart_placeholder("Grade 10 literacy dot plot (Stage 4)"))),

      div(class = "panel panel-trend",
          div(class = "trend-header",
              section_title("2f", "Change over time", level = "h3"),
              span(class = "hint", "By assessment year")),
          div(class = "compare-two",
              div(class = "trend-card",
                  h4(class = "trend-title", "Grade 9 mathematics"),
                  chart_placeholder("Trend from 2021–22 (Stage 4)", "170px"),
                  p(class = "trend-note",
                    "Earlier results came from separate Academic and Applied assessments and are not shown as a trend.")),
              div(class = "trend-card",
                  h4(class = "trend-title", "Grade 10 literacy"),
                  chart_placeholder("OSSLT trend (Stage 4)", "170px"))))),

    div(class = "app-footer",
        "Results are not an overall school rating. Missing years remain unconnected.")
  )
}
