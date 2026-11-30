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
            actionButton("back_to_map", "← Edit school selection", class = "btn-primary-teal"))),

    # Validation: fewer than 2 schools selected (e.g. direct navigation).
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
          tags$button(type="button",class="btn btn-primary-teal js-compare-print","Print open-house sheet"),
          div(class = "hint", "Colours, shapes and numbers identify schools. Hover or Tab to a school name to follow it across charts.")),
      p(class="compare-takeaway",textOutput("compare_takeaway",inline=TRUE)),

      div(class = "panel profile-panel",
          compare_question("Q2 · Q3", "What is each school like in its city?"),
          p("Compare size, student context and results. All eligible city schools are included, regardless of map filters. Each row uses its own unit and scale."),
          div(class = "profile-legend", span("● Other city schools"),
              span(class = "median-key", "Unweighted city school median · all languages"),
              span(class = "province-key", "Ontario reference · matching language and assessment")),
          radioButtons("profile_mode", "View profile as", c("Profile" = "profile", "Exact table" = "table"), inline = TRUE),
          tags$details(class="context-inspector",tags$summary("Inspect another city school without changing your selection"),
            uiOutput("context_picker"),uiOutput("context_detail")),
          conditionalPanel("input.profile_mode === 'profile'", uiOutput("profile_rows")),
          conditionalPanel("input.profile_mode === 'table'", uiOutput("profile_table"))),

      div(class="panel compare-next",
          compare_question("Next step","Which schools have a similar profile?"),
          selectInput("similar_anchor","Start with one of your selected schools",choices=character()),
          uiOutput("similar_results")),
      div(class = "panel panel-trend",
          compare_question("Q3", "Are results steady over time?"),
          p("Follow the same schools through the selected record year. Enrolment describes all grades; assessment trends start in 2021–22."),
          div(class="profile-legend",span("School identities follow the header"),span("Ontario English: solid grey"),span("Ontario French: dashed grey"),span("Grey bands: no selected-school data")),
          actionLink("math_story", "Why do math trends start in 2021–22?"),
          div(class="compare-trends",
            lapply(c("enrolment","math","osslt"),function(k) div(class="trend-card",
              h3(switch(k,enrolment="How has school size changed?",math="How has Grade 9 mathematics changed?",osslt="How has literacy changed?")),
              plotlyOutput(paste0("trend_",k),height="280px"),uiOutput(paste0("trend_",k,"_legend")),
              uiOutput(paste0("trend_",k,"_note")))))),
      div(class="panel compare-next",compare_question("Next step","What could you ask at an open house?"),
          p("Questions follow published information and gaps. Ask the school to clarify; these are not recommendations."),uiOutput("questions"))),

    div(class="compare-print-only",uiOutput("print_summary")),

    div(class = "app-footer",
        span("Results are not an overall school rating. Missing years remain unconnected."),
        tags$a(href = "#", class = "js-about-data", "About the data"))
  )
}
