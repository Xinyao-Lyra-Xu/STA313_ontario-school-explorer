# R/server.R
# Shared state, view switching and wiring. The logic for each view lives in its module:
#   R/server_explore.R  View 1 (filters, map, list, details, tray)
#   R/server_compare.R  View 2 (selected schools, charts, trends)
#
# State model (CODER_BRIEF s.8):
#   state$inspected_id  - the school shown in the details panel (outer ring on the map,
#                         highlighted list row). Inspecting NEVER changes the selection.
#   state$selected_ids  - ordered vector of up to 3 school IDs in the comparison tray.
#                         A school's number is its position in this vector, so numbers
#                         follow selection order, survive re-sorting, and renumber when a
#                         school is removed.
# Filters live in inputs. Both views stay mounted (navset_hidden), so switching views never
# resets inputs or state.
#
# Module functions are called as f(input, output, session, state, data, scope):
#   state  the reactiveValues above, shared by both views;
#   data   load_school_data(), plus data$external from load_external_data();
#   scope  the comparison scope (municipality x record year), shared by both views:
#            scope$muni_year()   all eligible schools in the selected municipality and
#                                year, ignoring the type/language filters;
#            scope$name_of(ids)  display names (current year, else the latest name);
#            scope$latest_name   named vector: most recent name for every school ID.

MAX_SELECTED <- 3

make_server <- function(data) {
  schools <- data$schools

  # Most recent name for any school ID (used for notifications and tray chips when a
  # school is not in the current record year).
  latest_name <- schools |>
    dplyr::arrange(dplyr::desc(year)) |>
    dplyr::distinct(school_id, .keep_all = TRUE)
  latest_name <- setNames(latest_name$school_name, latest_name$school_id)

  function(input, output, session) {

    state <- reactiveValues(
      inspected_id = NULL,
      selected_ids = character(0)
    )

    # ---- View switching ------------------------------------------------------
    go <- function(view) nav_select("views", view)
    observeEvent(input$back_to_map, go("explore"))
    observeEvent(input$back_to_map_invalid, go("explore"))
    observeEvent(input$go_compare, {
      if (length(state$selected_ids) >= 2) go("compare")
    })

    # Step indicator pill (A2), shown in both headers. Clicking a step navigates:
    #   Explore -> View 1, scrolled to the top (How to use + filters);
    #   Select  -> View 1, scrolled to the school list;
    #   Compare -> View 2 (with fewer than 2 schools it shows the validation message).
    # www/shared.js scrolls once the view is visible.
    observeEvent(input$step_click, {
      step <- input$step_click$step
      if (identical(step, "compare")) return(go("compare"))
      go("explore")
      session$sendCustomMessage("scroll-to", list(
        id = if (identical(step, "select")) "explore-list" else "explore-top"))
    })
    # The highlighted step follows the view and the tray: Compare = View 2,
    # Select = 1+ schools in the tray, Explore = otherwise.
    current_step <- reactive({
      if (identical(input$views, "compare")) "compare"
      else if (length(state$selected_ids) >= 1) "select" else "explore"
    })
    observe(session$sendCustomMessage("set-step", list(step = current_step())))

    # "About the data" (A4): footer links in both views and the How-to strip.
    observeEvent(input$about_data, showModal(about_data_modal()))

    # ---- Comparison scope (shared) ---------------------------------------------
    # All eligible schools in the selected municipality + record year, ignoring the
    # type/language filters. This set defines the comparison (tray, View 2, 2b context).
    muni_year <- reactive({
      req(input$f_year, input$f_muni)
      schools[schools$year == input$f_year & schools$municipality %in% input$f_muni, ]
    })

    name_of <- function(ids) {
      d <- muni_year()
      nm <- d$school_name[match(ids, d$school_id)]
      ifelse(is.na(nm), latest_name[ids], nm)
    }

    # Only a municipality or year change drops tray schools (the comparison is defined
    # by municipality + year). Type/language changes keep the tray intact, even when a
    # selected school is hidden from the current list and map. Debounced so multi-input
    # changes (e.g. Reset) settle first.
    muni_year_settled <- debounce(muni_year, 400)
    observeEvent(muni_year_settled(), {
      ids <- unique(muni_year_settled()$school_id)
      sel <- isolate(state$selected_ids)
      dropped <- sel[!sel %in% ids]
      if (length(dropped)) {
        state$selected_ids <- sel[sel %in% ids]
        showNotification(
          paste0("Removed from comparison (not in ", isolate(input$f_muni), ", ",
                 year_label(isolate(input$f_year)), "): ",
                 paste(latest_name[dropped], collapse = "; "), "."),
          type = "warning", duration = 8)
      }
    })

    scope <- list(muni_year = muni_year, name_of = name_of, latest_name = latest_name)

    # ---- Modules ---------------------------------------------------------------
    explore_server(input, output, session, state, data, scope)
    compare_server(input, output, session, state, data, scope)
  }
}
