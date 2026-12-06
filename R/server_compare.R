# R/server_compare.R
# View 2 (Compare) server logic: selected schools (2a), school size (2b), Grade 9 math
# and Grade 10 literacy (2c/2d) and the trends (2f). Chart builders are in R/charts.R.
# Called from make_server() in R/server.R, which documents state, data and scope.

# One display model supplies the matrix, exact table and print summary. Context is
# A's eligible municipality/year population, never the Explore filtered subset.
compare_specs <- function(year, definitions) {
  keys <- c("enrolment", "enrolment_change", "first_language_not_english",
            "new_to_canada_non_english", "special_education", "low_income",
            if (year < MATH_DESTREAMED_START) c("math_academic", "math_applied") else "math", "osslt")
  labels <- c(enrolment = "Total school enrolment", enrolment_change = "Change from previous year",
    math = "Grade 9 mathematics", math_academic = "Grade 9 math · Academic",
    math_applied = "Grade 9 math · Applied", osslt = "Literacy · OSSLT / TPCL")
  defs <- c(enrolment = "Students in all grades at the school, rounded to five. SP: fewer than 50, not published; NA: not provided by the board.",
    enrolment_change = "Percentage change in published enrolment from the immediately preceding record year. Rounded counts; not the same cohort, capacity or admissions demand. Missing endpoints are not bridged.",
    math = "Percentage of Grade 9 students meeting the provincial standard (Levels 3 and 4).",
    math_academic = "Percentage meeting the provincial standard in the former Academic course. Not comparable with Applied or destreamed mathematics.",
    math_applied = "Percentage meeting the provincial standard in the former Applied course. Not comparable with Academic or destreamed mathematics.",
    osslt = "School first-attempt pass rate; French-language schools report TPCL. Ontario reference: first-time eligible students who wrote. These denominators differ.")
  lapply(keys, function(key) {
    pop <- definitions[definitions$measure == key, , drop = FALSE]
    list(key = key, label = if (nrow(pop)) pop$label[1] else unname(labels[key]),
      group = if (key %in% c("enrolment", "enrolment_change")) "School" else if (nrow(pop)) "Students" else "Results",
      definition = if (nrow(pop)) paste(pop$definition[1], pop$caveat[1],
        "Privacy rounding applies; fewer than 10 represented individuals are suppressed. 0% and 100% may be rounded. Do not derive exact counts.") else unname(defs[key]),
      source = if (nrow(pop)) pop$source_url[1] else "https://data.ontario.ca/dataset/school-information-and-student-demographics",
      unit = if (key == "enrolment") "students" else if (key == "enrolment_change") "% change" else "%")
  })
}

compare_value <- function(value, status, unit) {
  ifelse(is.na(value), paste0("N/A — ", status),
    paste0(format(round(value, if (unit == "students") 0 else 1), trim = TRUE,
                  scientific = FALSE, big.mark = ","), if (unit == "students") " students" else "%"))
}

# Type-7 quartiles; values on either boundary belong to the middle half. Small
# or degenerate contexts get no quartile claim. This is a distribution, not rank.
compare_position <- function(value, context) {
  v <- context[is.finite(context)]
  if (is.na(value)) return("Not plotted")
  if (length(v) < 8 || length(unique(v)) < 4) return("Limited local distribution")
  q <- stats::quantile(v, c(.25, .75), type = 7, names = FALSE)
  if (q[1] == q[2]) return("Many schools share this range")
  if (value < q[1]) "Lower quarter" else if (value > q[2]) "Upper quarter" else "Middle half"
}

compare_profile <- function(data, city, year, ids, definitions) {
  schools <- data$schools
  eligible <- schools[schools$municipality %in% city & schools$year == year, ]
  sel <- eligible[match(ids, eligible$school_id), , drop = FALSE]
  sel <- sel[!is.na(sel$school_id), , drop = FALSE]
  sel$num <- match(sel$school_id, ids)
  rows <- lapply(compare_specs(year, definitions), function(spec) {
    ctx <- data$local_context[data$local_context$municipality %in% city &
      data$local_context$year == year & data$local_context$measure == spec$key, , drop = FALSE]
    if (spec$key == "enrolment") {
      code <- eligible$enrolment_source_code[match(ctx$school_id, eligible$school_id)]
      ctx$status[is.na(ctx$value) & !is.na(code) & code == "SP"] <- "SP: fewer than 50 students (not published)"
      ctx$status[is.na(ctx$value) & !is.na(code) & code == "NA"] <- "NA: not provided by the board"
    }
    selected <- ctx[match(sel$school_id, ctx$school_id), , drop = FALSE]
    selected$school_id <- sel$school_id; selected$school_name <- sel$school_name; selected$num <- sel$num
    selected$status[is.na(selected$status)] <- "School not in source data"
    selected$display <- compare_value(selected$value, selected$status, spec$unit)
    selected$position <- vapply(selected$value, compare_position, "", context = ctx$value)
    periods <- unique(stats::na.omit(ctx$assessment_period))
    refs <- if (spec$key %in% c("math", "osslt"))
      provincial_reference(data$external, spec$key, periods, unique(sel$school_language)) else NULL
    v <- ctx$value[is.finite(ctx$value)]
    spec$context <- ctx; spec$selected <- selected; spec$references <- refs
    spec$median <- if (length(v)) stats::median(v) else NA_real_
    spec$n <- length(v); spec$total <- nrow(ctx)
    spec$missing <- table(ctx$status[is.na(ctx$value)])
    spec$period <- if (length(periods)) paste("Assessment", paste(year_label(periods), collapse = ", ")) else paste("Record", year_label(year))
    if (length(periods) && any(periods != year)) spec$period <- paste0(spec$period, " · repeated in record ", year_label(year), "; no new assessment")
    spec
  })
  list(city = city, year = year, schools = sel, rows = rows)
}

# Compare within a measure only. Every pair keeps its identities, unit and period;
# missing endpoints are never replaced by zero or silently dropped.
compare_pair_differences <- function(r) {
  s <- r$selected
  if (nrow(s) < 2L) return(character())
  pairs <- utils::combn(seq_len(nrow(s)), 2L)
  apply(pairs, 2L, function(pair) {
    a <- s[pair[1], ]; b <- s[pair[2], ]
    names <- paste(a$school_name, "vs", b$school_name)
    if (!is.finite(a$value) || !is.finite(b$value))
      return(paste0(names, ": difference unavailable (one or both values are unavailable)."))
    if (identical(r$group, "Results")) {
      # English/French assessments are distinct instruments; do not summarise
      # their published percentages as a directly comparable achievement gap.
      languages <- c(a$school_language, b$school_language)
      periods <- c(a$assessment_period, b$assessment_period)
      if (length(languages) != 2L || anyNA(languages) ||
          any(!nzchar(languages)) || length(unique(languages)) != 1L)
        return(paste0(names, ": no direct gap — assessment languages differ or are unknown."))
      if (length(periods) != 2L || anyNA(periods) ||
          any(!nzchar(periods)) || length(unique(periods)) != 1L)
        return(paste0(names, ": no direct gap — assessment periods differ or are unknown."))
    }
    # Display precision matches compare_value(); avoid claiming a gap hidden by rounding.
    delta <- round(b$value, if (r$unit == "students") 0 else 1) -
      round(a$value, if (r$unit == "students") 0 else 1)
    if (abs(delta) < 1e-8) return(paste0(names, ": same published value at displayed precision."))
    unit <- if (r$unit == "students") "students" else "percentage points"
    paste0(b$school_name, ": ", format(round(abs(delta), 1), trim = TRUE,
      scientific = FALSE, big.mark = ","), " ", unit,
      if (delta > 0) " higher than " else " lower than ", a$school_name, ".")
  })
}

compare_difference_question <- function(key, selected) {
  if (any(!is.finite(selected$value))) return(if (key == "enrolment")
    "What current enrolment, class-size and course-availability information can families review?" else
    "Which recent assessment results and participation information can families review, and what learning supports are available?")
  displayed <- round(selected$value, if (key == "enrolment") 0 else 1)
  if (length(displayed) > 1L && length(unique(displayed)) == 1L) return(if (key == "enrolment")
    "Published enrolments are equal at displayed precision. How do class sizes and course availability differ?" else
    "Published percentages are equal at displayed precision. What learning supports and participation context should families compare beyond these results?")
  switch(key,
    enrolment = "How does current enrolment affect class sizes, course availability and the Grade 8–9 transition?",
    osslt = "What literacy supports are available, and which students are included in these first-attempt results?",
    "What Grade 9 mathematics supports are available, and what participation and cohort context should families consider?")
}

compare_similar <- function(data, municipality, year, anchor) {
  d <- data$schools[data$schools$municipality %in% municipality & data$schools$year == year, ]
  unavailable <- function(reason) list(ok = FALSE, reason = reason, total = nrow(d), complete = 0, excluded = nrow(d))
  if (year < EQAO_COMPARABLE_START) return(unavailable("Similarity is available from 2021–22: earlier mathematics is not comparable. No later-year data are substituted."))
  baseline <- data$enrolment_series[data$enrolment_series$year == "2019-2020", ]
  b <- baseline$value[match(d$school_id, baseline$school_id)]
  x <- data.frame(log_enrolment = rep(NA_real_, nrow(d)), change_since_2019 = rep(NA_real_, nrow(d)))
  positive <- is.finite(d$enrolment_value) & d$enrolment_value > 0
  x$log_enrolment[positive] <- log(d$enrolment_value[positive])
  valid <- positive & is.finite(b) & b > 0
  x$change_since_2019[valid] <- 100 * (d$enrolment_value[valid] - b[valid]) / b[valid]
  for (key in c("first_language_not_english", "new_to_canada_non_english", "special_education", "low_income")) {
    p <- data$population[data$population$year == year & data$population$measure == key, ]
    x[[key]] <- p$value[match(d$school_id, p$school_id)]
  }
  for (key in c("math", "osslt")) {
    a <- data$assessments[data$assessments$year == year & data$assessments$measure == key & !data$assessments$carried_forward, ]
    x[[key]] <- a$value[match(d$school_id, a$school_id)]
  }
  complete <- rowSums(!is.finite(as.matrix(x))) == 0
  result <- list(ok = FALSE, total = nrow(d), complete = sum(complete), excluded = sum(!complete), features = x)
  ai <- if(length(anchor)==1) match(anchor, d$school_id) else NA_integer_
  if (is.na(ai) || !complete[ai]) {
    result$reason <- if (is.na(ai)) "Choose an anchor from the selected schools in this city and year." else
      paste("Anchor has unavailable inputs:", paste(names(x)[!is.finite(as.numeric(x[ai, ]))], collapse = ", "), ". Missing values are not filled.")
    return(result)
  }
  values <- as.matrix(x[complete, , drop = FALSE])
  sds <- apply(values, 2, stats::sd); sds[!is.finite(sds) | sds == 0] <- 1
  z <- scale(values, center = TRUE, scale = sds)
  pool <- d[complete, ]; i <- match(anchor, pool$school_id)
  distance <- sqrt(rowSums(sweep(z, 2, z[i, ], "-")^2))
  order_ids <- order(distance, pool$school_id, method = "radix")
  order_ids <- head(order_ids[order_ids != i], 5)
  result$ok <- TRUE; result$matches <- pool[order_ids, ]; result$matches$distance <- distance[order_ids]
  result
}

# Each time series ends at the selected record year. Explicit full grids retain
# absent school-years; assessment carry-forwards never become new observations.
compare_series <- function(data, model, measure) {
  years <- sort(data$years[data$years <= model$year & (measure == "enrolment" | data$years >= EQAO_COMPARABLE_START)])
  grid <- expand.grid(school_id = model$schools$school_id, year = years, stringsAsFactors = FALSE)
  src <- if (measure == "enrolment") data$enrolment_series else data$assessments[data$assessments$measure == measure, ]
  if (measure != "enrolment") src$value[src$carried_forward] <- NA_real_
  idx <- match(paste(grid$school_id, grid$year), paste(src$school_id, src$year))
  grid$value <- src$value[idx]; grid$status <- src$status[idx]
  grid$status[is.na(grid$status)] <- "School not in source data"
  grid$num <- model$schools$num[match(grid$school_id, model$schools$school_id)]
  grid$school_name <- model$schools$school_name[match(grid$school_id, model$schools$school_id)]
  grid$x <- match(grid$year, years)
  refs <- if (measure == "enrolment") NULL else provincial_reference(data$external, measure, years, unique(model$schools$school_language))
  list(data = grid, years = years, references = refs, measure = measure)
}

compare_story_distribution <- function(data) {
  rows <- list()
  for (year in sort(data$years)) {
    if (year %in% c("2019-2020","2020-2021")) next
    for (measure in if(year < EQAO_COMPARABLE_START) c("math_academic","math_applied") else "math") {
      a <- data$assessments[data$assessments$year==year & data$assessments$measure==measure & !data$assessments$carried_forward, ]
      v <- a$value[is.finite(a$value)]
      q <- if(length(v)) stats::quantile(v,c(.1,.25,.5,.75,.9),names=FALSE,type=7) else rep(NA_real_,5)
      rows[[length(rows)+1]] <- data.frame(year=year,measure=measure,n=length(v),total=nrow(a),
        p10=q[1],q1=q[2],median=q[3],q3=q[4],p90=q[5])
    }
  }
  do.call(rbind,rows)
}

# Questions are triggered by observable facts/uncertainty, never a quality
# threshold. General practical questions are labelled when data are limited.
compare_school_questions <- function(model, data, id, compact = FALSE) {
  row <- function(key) {
    r <- Filter(function(x)x$key==key,model$rows)
    if(!length(r)) return(NULL)
    r[[1]]$selected[r[[1]]$selected$school_id==id, ]
  }
  size <- row("enrolment"); change <- row("enrolment_change")
  questions <- c(if(!is.null(change) && is.finite(change$value))
    paste0("Published enrolment changed ",round(change$value,1),"% from the preceding year. How are class sizes and course offerings planned?") else
    "An adjacent-year enrolment change is unavailable. What current enrolment and class-size information can you share?")
  results <- Filter(function(r)r$group=="Results",model$rows)
  missing <- any(vapply(results,function(r)any(is.na(r$selected$value[r$selected$school_id==id])),TRUE))
  questions <- c(questions,if(missing) "Some assessment results are not reported. Which recent results and participation information can families review?" else
    "Published assessment results describe a particular cohort. What learning supports and participation context help explain them?")
  spec <- row("special_education")
  questions <- c(questions,if(!is.null(spec) && is.finite(spec$value))
    paste0("The source reports ",spec$value,"% receiving special education services (gifted excluded). How do families discuss available supports and transitions?") else
    "General practical question: whom should families contact about learning supports and the Grade 8–9 transition?")
  shsm <- shsm_context(data$schools,data$external$shsm,model$year)
  sectors <- unique(stats::na.omit(shsm$sector[shsm$school_id==id]))
  if(compact) return(c(
    if(!is.null(change) && is.finite(change$value)) paste0("Enrolment change: ",round(change$value,1),"%. How are classes and courses planned?") else "Enrolment change unavailable. What current class-size information can you share?",
    if(missing) "Some results are missing. What recent results and participation information can we review?" else "What learning supports and participation context help explain the reported results?",
    if(!is.null(spec) && is.finite(spec$value)) paste0(spec$value,"% receive special education services. How do families discuss supports and transition?") else "General: whom should we contact about learning supports and transition?",
    if(length(sectors)) paste0("SHSM lists ",length(sectors)," sector(s), including ",sectors[1]," (full list online). What entry requirements and spaces should we confirm?") else "General: which programs and admission requirements should we confirm?"))
  c(questions,if(length(sectors)) paste0("The ",year_label(model$year)," SHSM list includes ",paste(sectors,collapse=", "),". What entry requirements, timing and spaces should families confirm?") else
    "General practical question: which programs and admission requirements should we confirm directly with the school or board?")
}

# Fraser is a separately dated published report, never a derived EQAO ranking.
load_fraser_rankings <- function(path = "data/fraser_rankings.csv") {
  if (!file.exists(path)) return(NULL)
  r <- readr::read_csv(path, col_types = readr::cols(.default = readr::col_character()), na = "", progress = FALSE)
  r$rating <- as.numeric(r$rating)
  r$ontario_rank <- as.integer(r$ontario_rank)
  stopifnot(nrow(r) == 747L, !anyDuplicated(r$report_id),
    all(is.finite(r$rating) & r$rating >= 0 & r$rating <= 10),
    identical(as.numeric(r$ontario_rank), as.numeric(rank(-r$rating, ties.method = "min"))),
    !anyDuplicated(stats::na.omit(r$school_id)), all(r$results_year == "2023-2024"))
  r
}

compare_fraser <- function(data, model, rankings, scope = "province") {
  sel <- model$schools
  sel$rating <- sel$ontario_rank <- sel$scope_rank <- rep(NA_real_, nrow(sel))
  sel$status <- rep("No verified report match", nrow(sel))
  sel$rank_label <- rep("Not ranked", nrow(sel))
  eligible <- data$schools[data$schools$year == "2023-2024" &
    data$schools$municipality %in% model$city, , drop = FALSE]
  if (is.null(rankings)) {
    sel$status <- rep("Report data unavailable", nrow(sel))
    return(list(selected = sel, context = data.frame(), n = 0L, eligible_n = nrow(eligible),
      matched_n = 0L, report_n = 0L, scope = scope, city = model$city))
  }
  city_rows <- rankings[rankings$school_id %in% eligible$school_id, , drop = FALSE]
  pool <- if (scope == "city") city_rows else rankings
  pool$scope_rank <- if (scope == "city") rank(-pool$rating, ties.method = "min") else pool$ontario_rank
  pool$focus_id <- ifelse(is.na(pool$school_id), paste0("fraser:", pool$report_id), pool$school_id)
  idx <- match(sel$school_id, pool$school_id)
  sel$rating <- pool$rating[idx]
  sel$ontario_rank <- pool$ontario_rank[idx]
  sel$scope_rank <- pool$scope_rank[idx]
  sel$status[!is.na(idx)] <- "Matched to report"
  if (scope == "city") {
    outside <- sel$school_id %in% rankings$school_id & !sel$school_id %in% eligible$school_id
    sel$status[outside] <- "Outside this municipality in the report results year"
  }
  sel$rank_label <- ifelse(is.finite(sel$scope_rank),
    paste0("Rank ", sel$scope_rank, " of ", nrow(pool)), "Not ranked")
  if (nrow(pool)) {
    tied <- duplicated(pool$rating) | duplicated(pool$rating, fromLast = TRUE)
    sel$rank_label[!is.na(idx) & tied[idx] %in% TRUE] <- sub("Rank", "Tied rank", sel$rank_label[!is.na(idx) & tied[idx] %in% TRUE])
  }
  list(selected = sel, context = pool, n = nrow(pool), eligible_n = nrow(eligible),
    matched_n = nrow(city_rows), report_n = nrow(rankings), scope = scope, city = model$city)
}

compare_server <- function(input, output, session, state, data, scope) {
  definitions <- readr::read_csv('data/population_definitions.csv', show_col_types = FALSE)
  profile <- reactive({
    req(input$f_muni, input$f_year)
    compare_profile(data, input$f_muni, input$f_year, state$selected_ids, definitions)
  })
  output$compare_ok <- reactive(length(state$selected_ids) >= 2)
  outputOptions(output, 'compare_ok', suspendWhenHidden = FALSE)
  output$compare_subtitle <- renderText(paste(input$f_muni, '· record', year_label(input$f_year)))
  output$compare_selected <- renderUI({
    m <- profile()
    div(class='selected-list', lapply(seq_len(nrow(m$schools)), function(i) {
      s <- m$schools[i, ]
      selected_item(i, s$school_id, s$school_name, enrolment_text(s$enrolment_value, s$enrolment_source_code, 'short'),
        description_id = paste0('fraser-values-', s$school_id))
    }))
  })
  output$compare_takeaway <- renderText({
    m <- profile(); r <- m$rows[[1]]; v <- r$selected$value; v <- v[is.finite(v)]
    # A range across available selected schools never implies quality; missing
    # schools are counted, and comparisons always use the selected record year.
    if (length(v) < 2) return('Published enrolment is available for fewer than two selected schools. Read the missing-data notes before comparing.')
    paste0(length(v), ' of ', nrow(m$schools), ' selected schools report enrolment: ',
      format(min(v), big.mark=','), '–', format(max(v), big.mark=','),
      ' students. City school median: ', format(r$median, big.mark=','), '.')
  })
  output$profile_rows <- renderUI(compare_matrix_ui(profile()))
  output$profile_table <- renderUI(compare_table_ui(profile()))
  for (key in c('enrolment','enrolment_change',names(POPULATION_MEASURES),'math','math_academic','math_applied','osslt')) local({
    k <- key
    output[[paste0('profile_',k)]] <- renderPlotly({
      r <- Filter(function(x) x$key==k, profile()$rows); req(length(r)==1); profile_strip(r[[1]])
    })
  })
  output$context_picker <- renderUI({
    d <- scope$muni_year(); d <- d[order(d$school_name), ]
    selectInput('context_school','Inspect any city school (preview only)',
      choices=c('Choose a school'='', setNames(d$school_id,d$school_name)), selectize=FALSE)
  })
  output$context_detail <- renderUI({
    req(input$context_school)
    m <- profile()
    div(class='context-detail', strong(scope$name_of(input$context_school)),
      tags$table(class = 'compare-table',
        tags$thead(tags$tr(tags$th(scope = 'col', 'Measure / period'), tags$th(scope = 'col', 'Value'))),
        tags$tbody(lapply(m$rows,function(r) {
        s <- r$context[r$context$school_id==input$context_school, ]
        if(nrow(s)) tags$tr(tags$th(scope = 'row', r$label, tags$br(), tags$small(r$period)),
          tags$td(compare_value(s$value, s$status, r$unit)))
      }))))
  })
  rankings <- load_fraser_rankings()
  fraser <- reactive({
    req(input$fraser_scope)
    compare_fraser(data, profile(), rankings, input$fraser_scope)
  })
  output$fraser_plot <- renderPlotly(fraser_comparison_plot(fraser()))
  output$fraser_context <- renderUI({
    m <- fraser()
    tagList(
      p(class = "fraser-period", "2023–24 results · published in the 2025 Fraser report"),
      p(class = "hint", "This is a separate report snapshot; changing the Explore record year does not change its results year."),
      p(class = "profile-coverage", if (m$scope == "province")
        paste0(m$report_n, " schools in the published Ontario ranking, including public, Catholic and independent schools. Original report ranks are retained.") else
        paste0(m$matched_n, " of ", m$eligible_n, " eligible project schools in ", paste(m$city, collapse = ", "),
          " (2023–24) have verified report matches. Local ranks use this matched subset only.")),
      if (m$report_n == 0L) p("Report data unavailable. School profiles above are still available.")
    )
  })
  output$fraser_accessible <- renderUI({
    m <- fraser(); s <- m$selected
    descriptions <- vapply(seq_len(nrow(s)), function(i) {
        r <- s[i, ]
        paste("2023–24 results.",
          if (is.finite(r$rating)) sprintf("Fraser rating %.1f out of 10.", r$rating) else "Fraser rating unavailable.",
          if (is.finite(r$ontario_rank)) paste("Ontario report rank", r$ontario_rank, "of", m$report_n, ".") else "No Ontario report rank.",
          if (m$scope == "city") paste("Matched local schools:", r$rank_label, ".") else "",
          paste0("Status: ", r$status, "."))
      }, character(1))
    tags$ul(class = "fraser-sr-only", `aria-label` = "Exact Fraser report values",
      lapply(seq_len(nrow(s)), function(i) tags$li(id = paste0('fraser-values-', s$school_id[i]),
        paste("School", s$num[i], s$school_name[i], descriptions[i]))))
  })
  observe({
    m <- profile(); current <- isolate(input$similar_anchor)
    if(length(current)!=1 || !current %in% m$schools$school_id) current <- head(m$schools$school_id,1)
    updateSelectInput(session,'similar_anchor',choices=setNames(m$schools$school_id,m$schools$school_name),selected=current)
  })
  similarity <- reactive(compare_similar(data,input$f_muni,input$f_year,input$similar_anchor))
  output$similar_results <- renderUI(compare_similar_ui(similarity(),state$selected_ids,profile(),definitions))
  replacement_undo <- reactiveVal(NULL)
  undo_notice_id <- "school-replacement-undo"

  # Invalidate Undo when another selection or comparison scope replaces its context.
  observe({
    saved <- replacement_undo()
    if (is.null(saved)) return()
    if (!identical(state$selected_ids, saved$after) ||
        !identical(input$f_muni, saved$city) ||
        !identical(input$f_year, saved$year)) {
      replacement_undo(NULL)
      removeNotification(undo_notice_id)
    }
  })

  observeEvent(input$undo_school_replacement, {
    saved <- replacement_undo()
    if (is.null(saved)) return()
    valid <- identical(state$selected_ids, saved$after) &&
      identical(input$f_muni, saved$city) &&
      identical(input$f_year, saved$year) &&
      all(saved$before %in% scope$muni_year()$school_id)
    replacement_undo(NULL)
    removeNotification(undo_notice_id)
    if (!valid) return()
    state$selected_ids <- saved$before
    # Restore the anchor after the selection observer refreshes its choices.
    session$onFlushed(function() {
      if (identical(isolate(state$selected_ids), saved$before) &&
          identical(isolate(input$f_muni), saved$city) &&
          identical(isolate(input$f_year), saved$year)) {
        updateSelectInput(session, "similar_anchor", selected = saved$anchor)
      }
    }, once = TRUE)
    showNotification("Previous school comparison restored.", type = "message")
  }, ignoreInit = TRUE)

  observeEvent(input$similar_add, {
    id <- as.character(input$similar_add)
    m <- similarity()
    # Server validates current computed candidates and eligible city/year IDs.
    if(!m$ok || length(id)!=1 || !id %in% m$matches$school_id || !id %in% scope$muni_year()$school_id) return()
    selected <- state$selected_ids
    if(id %in% selected) return(showNotification('This school is already in the comparison.',type='message'))
    if(length(selected)<3) {
      state$selected_ids <- c(selected,id)
      showNotification(paste('Added',scope$name_of(id)),type='message')
    } else {
      old <- selected[3]
      before <- selected
      anchor <- input$similar_anchor
      anchor_replaced <- identical(old, anchor)
      selected[3] <- id
      state$selected_ids <- selected
      replacement_undo(list(
        before = before, after = selected, anchor = anchor,
        city = input$f_muni, year = input$f_year
      ))
      showNotification(
        paste('Replaced school 3:', scope$name_of(old), 'with', scope$name_of(id),
          if (anchor_replaced) 'The anchor was replaced; choose an anchor for the next search.' else ''),
        action = actionButton("undo_school_replacement", "Undo"),
        id = undo_notice_id, type = "message", duration = NULL
      )
    }
  })
  output$questions <- renderUI(compare_questions_ui(profile(),data))
  output$print_summary <- renderUI(compare_print_ui(profile(),data))
  outputOptions(output, 'print_summary', suspendWhenHidden = FALSE)
  story_step <- reactiveVal(1L)
  observeEvent(input$math_story, {
    story_step(1L)
    showModal(modalDialog(title='What changed in mathematics in 2021–22?',size='l',easyClose=TRUE,
      div(id='compare-story',uiOutput('story_content')),
      footer=tagList(actionButton('story_back','Previous'),actionButton('story_next','Next'),modalButton('Return to Compare'))))
  })
  observeEvent(input$story_back,story_step(max(1L,story_step()-1L)))
  observeEvent(input$story_next,story_step(min(3L,story_step()+1L)))
  output$story_content <- renderUI(compare_story_ui(story_step(),data))
  output$story_plot <- renderPlotly(compare_story_plot(story_step(),data))
}
