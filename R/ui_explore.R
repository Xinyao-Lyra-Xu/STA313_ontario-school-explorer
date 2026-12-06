# R/ui_explore.R
# View 1: Explore / Select / Compare.
# Layout (fits 1366 x 768): header with the "city at a glance" sentence and stats, a light
# collapsible How-to line, then a left rail (filters, colour-by, comparison tray) beside
# the map (about 60%) and the list (about 40%). The details card is docked on the map.
# Below 900px everything stacks and a Map/List toggle picks the panel.

explore_view <- function(data) {
  years <- data$years
  latest <- years[1]
  munis <- explore_city_choices(data$schools, latest)
  types <- c("Public", "Catholic")
  langs <- sort(unique(na.omit(data$schools$school_language)))

  div(
    class = "view view-explore",

    # Header and "city at a glance" (B0) --------------------------------------
    div(id = "explore-top", class = "app-header",
        div(h1(class = "app-title", "Ontario School Explorer")),
        step_nav()),
    div(class = "hero", uiOutput("hero")),

    # How to use (A1), light and collapsible: the summary line already gives the steps.
    tags$details(class = "howto-wrap",
                 tags$summary(class = "howto-summary",
                              span(class = "howto-summary-lead", "How to use"),
                              span("Choose a city, find a school on the map or by name, then add 2–3 schools with “+ Compare”. Not a ranking.")),
                 how_to_strip()),

    div(class = "explore-grid",

        # Left rail: filters, colour-by, comparison tray (B1) ---------------------
        tags$aside(
          class = "explore-rail", `aria-label` = "Filters, map colours and comparison tray",
          div(class = "panel rail-card",
              section_title("1a", "Filters", level = "h2"),
              div(class = "rail-filters",
                  filter_box("City",
                             selectInput("f_muni", NULL, choices = munis,
                                            selected = if (DEFAULT_MUNICIPALITY %in% munis) DEFAULT_MUNICIPALITY else munis[1],
                                            selectize = FALSE)),
                  div(class = "rail-pair",
                      filter_box("School type",
                                 selectInput("f_type", NULL, choices = c("All", types), selected = "All",
                                             selectize = FALSE)),
                      filter_box("Language",
                                 selectInput("f_lang", NULL, choices = c("All", langs), selected = "All",
                                             selectize = FALSE))),
                  uiOutput("language_scope"),
                  div(class = "rail-pair",
                      filter_box(tagList("Data year", info_tip("year", "the data year")),
                                 selectInput("f_year", NULL, choices = setNames(years, year_label(years)),
                                             selected = latest, selectize = FALSE)),
                      actionButton("reset_filters", "Reset filters", class = "btn-reset"))),
              if (COLOUR_BY_ENABLED)
                div(class = "rail-colour",
                    filter_box("Colour markers by",
                               selectInput("colour_by", NULL, choices = COLOUR_BY_CHOICES,
                                           selected = "none", selectize = FALSE)))),
          div(class = "panel rail-card tray", uiOutput("tray")),
          div(class = "panel rail-card",
              tags$details(class = "rail-context-options",
                tags$summary("Career-focused programs (SHSM)"),
                p(class="probe-note","Industry-focused programs for Grades 11–12, such as health, business and technology. Confirm entry requirements with the school."),
                selectizeInput("f_sector", "Choose career areas", multiple = TRUE,
                  choices = sort(unique(data$external$shsm$sector)), options = list(placeholder = "All career areas")),
                p(class = "probe-note", textOutput("sector_note"))),
              tags$details(class = "rail-context-options",
                tags$summary("School board areas — historical"),
                checkboxInput("show_boundaries", "Show historical board areas", FALSE),
                selectInput("boundary_system", "School system", choices = EXPLORE_SYSTEMS, selected = "English Public", selectize = FALSE),
                p(class = "probe-note", textOutput("boundary_note"))))),

        # Map/List toggle (below 900px only) -----------------------------------------
        div(class = "explore-main",
            div(class = "view-toggle", role = "group", `aria-label` = "Show the map or the list",
                tags$button(type = "button", class = "toggle-btn is-on", `data-show` = "map",
                            `aria-pressed` = "true", "Map"),
                tags$button(type = "button", class = "toggle-btn", `data-show` = "list",
                            `aria-pressed` = "false", "List")),

            div(class = "main-grid",
                # 1b Map, with the details card docked on it ----------------------------
                div(class = "panel panel-map",
                    div(class = "panel-head",
                        h3(class = "section-title", span(class = "question-badge", "Q1"), "Which schools are realistic options?"),
                        div(class = "home-controls",
                            actionButton("home_centre", "Home at map centre", class = "btn-small",
                                         title = "Set your home pin at the centre of the map (keyboard alternative to clicking the map)"),
                            actionButton("home_clear", "Clear home", class = "btn-small", disabled = TRUE))),
                    tags$details(class="home-search-toggle",
                      tags$summary("Search address or postal code"),
                      div(class="home-search",role="search",`aria-label`="Find your home location",
                      textInput("home_address","Street address or postal code",placeholder="Start typing a street name — or postal code"),
                      tags$button(type="button",id="home_find",class="btn-small","Find location"),
                      p(class="probe-note","As you type, searches are sent to Natural Resources Canada. Suggestions use the selected city; add another city if needed. Postal codes locate the first-three-character area. Always check and refine the pin on the map."),
                      div(id="home_search_status",`aria-live`="polite"),div(id="home_search_results"),
                      tags$a(href="https://natural-resources.canada.ca/maps-tools-publications/satellite-elevation-air-photos/geolocation-service",target="_blank",rel="noopener","Location source: Natural Resources Canada"))),
                    p(class = "legend-line",
                      span(class = "lg-item", span(class = "lg-id", `aria-hidden` = "true"), "In comparison (numbered)"),
                      span(class = "lg-item", span(class = "lg-ring", `aria-hidden` = "true"), "Viewing details"),
                      span(class = "lg-item lg-hint", uiOutput("home_hint", inline = TRUE))),
                    div(class = "map-time", hidden = NA, role = "group", `aria-label` = "Map timeline",
                        actionButton("map_play", "▶ Play years", class = "btn-small btn-play", `aria-pressed` = "false"),
                        uiOutput("map_badge", class = "map-badge", `aria-live` = "polite"),
                        div(class="map-timeline-track",
                          tags$label(`for`="map_timeline","Map year"),
                          tags$input(id="map_timeline",type="range",min=0,max=1,step=1,value=1,disabled=NA),
                          div(id="map_timeline_ticks",class="map-timeline-ticks"))),
                    div(class = "map-wrap",
                        leaflet::leafletOutput("map", height = "100%"),
                        uiOutput("map_empty"),
                        uiOutput("details", class = "panel-details details-dock",
                                 role = "region", tabindex = "-1", `aria-label` = "School details")),
                    uiOutput("colour_legend", class = "legend-dock"),
                    uiOutput("map_note")),

                # 1c List ------------------------------------------------------------------
                div(id = "explore-list", class = "panel panel-list",
                    div(class = "panel-head",
                        div(section_title("1c", "Choose schools to compare", level = "h3"),
                            div(class = "match-count", textOutput("match_count", inline = TRUE))),
                        div(class = "sort-control",
                            tags$label(class = "sort-label", `for` = "sort_by", "Sort:"),
                            selectInput("sort_by", NULL,
                                        choices = c("Selected first" = "selected",
                                                    "Enrolment (high → low)" = "enrolment"),
                                        selected = "selected", selectize = FALSE, width = "auto"))),
                    p(class = "hint", "Click a school name for details. Use + Compare to select 2–3 schools."),
                    div(class="list-type-control", tags$label(`for`="list_type", "School type in this list"),
                      tags$select(id="list_type",class="form-select",lapply(c("All",types),function(t)tags$option(value=t,t)))),
                    textInput("school_query", "Find a school by name", placeholder = "e.g. Agincourt or York Mills"),
                    div(class = "list-columns",
                        span(class = "col-name", "School"),
                        span(class = "col-bar-head", "Enrolment and trend since 2017–18",
                             info_tip("enrolment", "total school enrolment"))),
                    uiOutput("list_note"),
                    div(id = "school_list_scroll", class = "school-list", uiOutput("school_list")),
                    div(id = "list_footer", class = "list-footer", `aria-live` = "polite"))),
            div(class = "panel probe-panel",
              h3(class = "section-title", span(class = "question-badge", "Q1"), "Around your home"),
              radioButtons("probe_radius", "Straight-line radius", choices = c("2 km" = 2, "5 km" = 5, "10 km" = 10), selected = 5, inline = TRUE),
              uiOutput("probe_panel")))),

    uiOutput("mobile_compare", class = "mobile-compare-bar"),

    div(class = "app-footer",
        span("Viewing details does not add a school to comparison. ",
             "Confirm admission requirements with the board."),
        tags$a(href = "#", class = "js-about-data", "About the data"))
  )
}
