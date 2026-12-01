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
          )),

      div(class = "panel compare-next",
          compare_question("Next step", "Which schools have a similar profile?"),
          selectInput(
            "similar_anchor",
            "Start with one of your selected schools",
            choices = character()
          ),
          uiOutput("similar_results")),

      div(class = "panel panel-trend",
          compare_question("Q3", "Where do these schools stand?"),
          p("See school size and assessment results within the selected municipality or across Ontario, using the selected record year."),

          radioButtons(
            "rank_scope",
            "Compare within",
            choices = c(
              "Selected municipality" = "city",
              "Ontario" = "province"
            ),
            selected = "city",
            inline = TRUE
          ),

          selectInput(
            "rank_language",
            "Assessment comparison group",
            choices = c(
              "English-language schools" = "English",
              "French-language schools" = "French"
            ),
            selected = "English"
          ),

          p(class = "hint",
            "The language setting applies to mathematics and literacy. School size includes all languages. School numbers identify your selection order, not rank."),

          div(
            class = "compare-trends",

            div(
              class = "trend-card",
              h3("How large are these schools?"),
              plotlyOutput("placement_size", height = "280px"),
              uiOutput("placement_size_legend"),
              uiOutput("placement_size_note")
            ),

            div(
              class = "trend-card",
              h3("Where do they stand in mathematics?"),
              plotlyOutput("placement_math", height = "280px"),
              uiOutput("placement_math_legend"),
              uiOutput("placement_math_note")
            ),

            div(
              class = "trend-card",
              h3("Where do they stand in literacy?"),
              plotlyOutput("placement_osslt", height = "280px"),
              uiOutput("placement_osslt_legend"),
              uiOutput("placement_osslt_note")
            )
          ),

          tags$details(
            tags$summary("How are ranks calculated?"),
            p("Assessment ranks are calculated separately for each indicator, within the selected area, language group and assessment period. Only eligible schools with reported results are ranked."),
            p("Higher reported percentages receive lower rank numbers. Ties share a rank: for example, 1, 1, 3. Missing results are excluded from the ranking and remain labelled N/A."),
            p("The school count can differ between mathematics and literacy because results are not available for every school. These are calculated indicator ranks, not an official or overall school ranking.")
          )),

      div(class = "panel compare-next",
          compare_question("Next step", "What could you ask at an open house?"),
          p("Questions follow published information and gaps. Ask the school to clarify; these are not recommendations."),
          uiOutput("questions"))),

    div(class = "compare-print-only", uiOutput("print_summary")),

    div(class = "app-footer",
        span("School size and assessment results are not an overall school rating."),
        tags$a(href = "#", class = "js-about-data", "About the data"))
  )
}
