# R/ui_compare.R
# View 2: Compare schools.
# Chart builders: R/charts.R; data shaping: R/server_compare.R.

compare_view <- function() {
  div(
    class = "view view-compare",
    div(class = "app-header",
        div(h1(class = "app-title", "Compare schools"),
            p(class = "app-subtitle", textOutput("compare_subtitle", inline = TRUE))),
        div(class = "header-actions",
            actionButton("back_to_map", "← Edit school selection", class = "btn-primary-teal"))),

    # Validation: fewer than 2 schools selected.
    conditionalPanel(
      "!output.compare_ok",
      div(class = "panel compare-invalid",
          p(class = "empty-title", "Choose at least 2 schools to compare."),
          p("Your selection needs updating. Choose 2–3 schools, then compare their profiles."),
          actionButton("back_to_map_invalid", "← Edit school selection", class = "btn-reset"))),

    conditionalPanel(
      "output.compare_ok",
      div(class = "compare-top",
          div(class = "compare-selected",
              div(class = "section-mini", `data-section` = "2a", "Selected schools"),
              uiOutput("compare_selected")),
          tags$button(type = "button",
                      class = "btn btn-primary-teal js-compare-print",
                      "Print open-house sheet"),
          div(class = "hint",
              "Colours, shapes and numbers identify schools. Hover or Tab to a school name to follow it across charts.")),
      p(class = "compare-takeaway",
        textOutput("compare_takeaway", inline = TRUE)),

      div(class = "panel profile-panel",
          compare_question("Q2 · Q3", "What is each school like in its city?"),
          p("Compare size, student context and results. All eligible city schools are included, regardless of map filters. Each row uses its own unit and scale."),
          div(class = "profile-legend",
              span("● Other city schools"),
              span(class = "median-key",
                   "Unweighted city school median · all languages"),
              span(class = "province-key",
                   "Ontario reference · matching language and assessment")),
          radioButtons(
            "profile_mode",
            "View profile as",
            c("Profile" = "profile", "Exact table" = "table"),
            inline = TRUE
          ),
          tags$details(
            class = "context-inspector",
            tags$summary("Inspect another city school without changing your selection"),
            uiOutput("context_picker"),
            uiOutput("context_detail")
          ),
          conditionalPanel(
            "input.profile_mode === 'profile'",
            uiOutput("profile_rows")
          ),
          conditionalPanel(
            "input.profile_mode === 'table'",
            uiOutput("profile_table")
          ),
          actionLink("math_story", "Why are pre-2021 mathematics results shown separately?")),

      div(class = "panel compare-next",
          compare_question("Next step", "Which schools have a similar profile?"),
          selectInput(
            "similar_anchor",
            "Start with one of your selected schools",
            choices = character()
          ),
          uiOutput("similar_results")),

      div(class = "panel fraser-panel",
          compare_question("Q3", "How do these schools compare in the Fraser report?"),
          radioButtons("fraser_scope", "Comparison group",
            choices = c("Ontario report" = "province", "Matched schools in this municipality" = "city"),
            selected = "province", inline = TRUE),
          uiOutput("fraser_context"),
          plotlyOutput("fraser_plot", height = "420px"),
          uiOutput("fraser_table"),
          p(class = "hint", "Colour, shape and number identify your selected schools. Higher ratings appear to the right; rank 1 is the highest published position. Tied ratings share a rank."),
          tags$details(tags$summary("Source, coverage and what the rating measures"),
            p("The Fraser Institute's academic rating combines test-based indicators. It does not measure every aspect of a school or determine admission eligibility. This is a third-party rating, not a Ministry of Education ranking."),
            p("Ontario mode retains the full published ranking, including independent schools outside this project's map. Municipality mode calculates competition ranks (1, 1, 3) among verified report matches to eligible project schools located there in 2023–24. Unmatched schools are not assigned a rating or rank."),
            p("A missing match can mean a different school name, a school outside the report, or an unresolved identity; it is not a zero rating. School names and cities were matched conservatively to ministry school IDs; ambiguous matches were left unresolved."),
            tags$a(href = "https://www.compareschoolrankings.org/pdf/ontario-secondary-school-rankings-2025.pdf", target = "_blank", rel = "noopener", "Fraser Institute · 2025 report and methodology (2023–24 results)"))),

      div(class = "panel compare-next",
          compare_question("Next step", "What could you ask at an open house?"),
          p("Questions follow published information and gaps. Ask the school to clarify; these are not recommendations."),
          uiOutput("questions"))),

    div(class = "compare-print-only", uiOutput("print_summary")),

    div(class = "app-footer",
        span("Use school profiles and third-party ratings alongside program and admission information."),
        tags$a(href = "#", class = "js-about-data", "About the data"))
  )
}
