# R/ui_explore.R
# View 1: Explore / Select / Compare (docs/figure1_explore.png).

explore_view <- function(data) {
  years <- data$years
  latest <- years[1]
  munis <- municipality_choices(data$schools, latest)
  types <- sort(unique(data$schools$school_type))
  langs <- sort(unique(na.omit(data$schools$school_language)))

  div(
    class = "view view-explore",

    # Header ------------------------------------------------------------------
    div(id = "explore-top", class = "app-header",
        div(h1(class = "app-title", "Ontario School Explorer"),
            p(class = "app-subtitle", "Explore and compare secondary schools in Ontario")),
        step_nav()),

    # How to use (A1): who it is for, three steps, link to About the data -----
    how_to_strip(),

    # 1a Filters --------------------------------------------------------------
    section_title("1a", "Filters", level = "h2"),
    div(class = "filter-row",
        filter_box("Municipality",
                   selectizeInput("f_muni", NULL, choices = munis,
                                  selected = if (DEFAULT_MUNICIPALITY %in% munis) DEFAULT_MUNICIPALITY else munis[1],
                                  options = list(placeholder = "Search municipality"))),
        filter_box("School type",
                   selectInput("f_type", NULL, choices = c("All", types), selected = "All",
                               selectize = FALSE)),
        filter_box("Language",
                   selectInput("f_lang", NULL, choices = c("All", langs), selected = "All",
                               selectize = FALSE)),
        filter_box(tagList("Data year", info_tip("year", "the data year")),
                   selectInput("f_year", NULL, choices = setNames(years, year_label(years)),
                               selected = latest, selectize = FALSE)),
        actionButton("reset_filters", "Reset filters", class = "btn-reset")),
    div(class = "match-row",
        div(class = "match-count", textOutput("match_count", inline = TRUE)),
        div(class = "hint", "Selection stays visible across the map and school list")),

    # 1b Map + 1c List --------------------------------------------------------
    div(class = "main-grid",
        div(class = "panel panel-map",
            section_title("1b", "School locations", "Click a school to update its details",
                          level = "h3"),
            p(class = "legend-line",
              span("Numbered: added to comparison"), span("Outer ring: viewing details")),
            div(class = "map-wrap",
                leaflet::leafletOutput("map", height = "430px"),
                uiOutput("map_empty")),
            uiOutput("map_note")),
        div(id = "explore-list", class = "panel panel-list",
            div(class = "list-header",
                section_title("1c", "Matching schools", level = "h3"),
                div(class = "sort-control",
                    span(class = "sort-label", "Sort:"),
                    selectInput("sort_by", NULL,
                                choices = c("Selected first" = "selected",
                                            "Enrolment (high → low)" = "enrolment"),
                                selected = "selected", selectize = FALSE, width = "auto"))),
            div(class = "list-columns",
                span(class = "col-badge"),
                span(class = "col-name", "School"),
                span(class = "col-bar-head", "Total school enrolment (students)",
                     info_tip("enrolment", "total school enrolment")),
                span(class = "col-action")),
            div(id = "school_list_scroll", class = "school-list", uiOutput("school_list")),
            div(id = "list_footer", class = "list-footer", `aria-live` = "polite"))),

    # 1d Details ---------------------------------------------------------------
    div(class = "panel panel-details", uiOutput("details")),

    # 1e Tray --------------------------------------------------------------------
    div(class = "tray", uiOutput("tray")),

    div(class = "app-footer",
        span("Viewing details does not add a school to comparison. ",
             "Confirm admission requirements with the board."),
        tags$a(href = "#", class = "js-about-data", "About the data"))
  )
}
