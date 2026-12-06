# C-owned identity badge; shared/B badges remain integration's responsibility.
compare_badge <- function(k) {
  shape <- switch(id_shape(k),
    circle = tags$circle(cx = 18, cy = 18, r = 15),
    square = tags$rect(x = 3, y = 3, width = 30, height = 30),
    diamond = tags$polygon(points = "18,1 35,18 18,35 1,18"))
  tags$svg(class = "compare-badge", viewBox = "0 0 36 36", `aria-hidden` = "true",
           style = paste0("--school-colour:var(--id-", k, ");--number-colour:",
                          if (k == 1) "var(--card)" else "var(--id-outline)", ";"),
           shape, tags$text(x = 18, y = 18, dy = ".35em", `text-anchor` = "middle", k))
}

selected_item <- function(k, id, name, meta, description_id = NULL) {
  div(class = "selected-item", `data-id` = id, `data-num` = k, tabindex = "0",
      `aria-label` = paste("School", k, name, "— focus to highlight in all charts"),
      `aria-describedby` = description_id,
      compare_badge(k),
      div(div(class = "selected-name", name),
          div(class = "selected-meta", meta)))
}

compare_question <- function(badge, title) {
  div(class = "compare-question", span(class = "compare-q", badge), h2(title))
}

compare_definition_notes <- function(r) {
  tagList(
    p(r$definition),
    if (r$key %in% c("first_language_not_english", "new_to_canada_non_english"))
      p("This indicator is defined relative to English, including at French-language schools. It does not measure proficiency in the school’s teaching language or the number needing language support."),
    p("City median: unweighted median of reported eligible schools, all languages."),
    p("Local position uses type-7 quartiles; boundary ties are in the middle half. Small or largely tied distributions are described without quartiles. A higher position does not necessarily mean a better school."),
    tags$a(href = r$source, target = "_blank", rel = "noopener", "Ontario Ministry of Education · definition/source"),
    if (!is.null(r$references) && nrow(r$references)) lapply(seq_len(nrow(r$references)), function(i) {
      ref <- r$references[i, ]
      p(paste0("Ontario, ", ref$school_language, "-language schools: ", ref$value, "% · ", year_label(ref$assessment_period), ". ", ref$population, ". "),
        tags$a(href = ref$source_url, target = "_blank", rel = "noopener", paste("EQAO source · accessed", ref$access_date)))
    }) else if (r$group == "Results") p("No matching official Ontario reference is available for this assessment period and language."))
}

compare_reporting_notes <- function(r) {
  tagList(
    if (length(r$missing)) p("Missing values: ",
      paste(paste(names(r$missing), as.integer(r$missing), sep = ": "), collapse = "; "), "."),
    compare_definition_notes(r))
}

compare_row_notes <- function(r) {
  tagList(
    p(class = "profile-coverage", sprintf("%d of %d city schools report this measure · %d unavailable", r$n, r$total, r$total - r$n)),
    tags$details(tags$summary("Definition, reporting details and sources"), compare_reporting_notes(r)))
}

# Presentation only: preserve the original status in the model, tooltips and notes.
compare_cell_label <- function(s) {
  if (is.finite(s$value[1])) return(s$display[1])
  status <- s$status[1]
  if (!is.na(status) && grepl("SP:.*50", status)) return("Not published (<50 students)")
  reason <- if ("missing_reason" %in% names(s)) s$missing_reason[1] else NA_character_
  labels <- c(not_reported = "Not reported", privacy_withheld = "Not published",
    not_applicable = "Not applicable", absent_record = "No record for this year",
    unmatched = "No matching record", ambiguous = "Value unavailable",
    invalid = "Value unavailable")
  if (!is.na(reason) && reason %in% names(labels)) return(unname(labels[reason]))
  if (is.na(status) || !nzchar(status)) return("Unavailable")
  if (grepl("not applicable", status, ignore.case = TRUE)) return("Not applicable")
  if (grepl("not reported|not provided", status, ignore.case = TRUE)) return("Not reported")
  if (grepl("not in source", status, ignore.case = TRUE)) return("No record for this year")
  if (grepl("ambiguous|invalid", status, ignore.case = TRUE)) return("Value unavailable")
  status
}

# Keep the same rows and values in both modes; change presentation order only.
compare_display_rows <- function(rows) {
  c(Filter(function(r) r$key == "enrolment" || r$group == "Results", rows),
    Filter(function(r) r$key != "enrolment" && r$group != "Results", rows))
}

compare_matrix_ui <- function(model) {
  render_rows <- function(rows) {
    tagList(lapply(rows, function(r) {
        div(class = "profile-row", `data-measure` = r$key,
          div(class = "profile-label", h4(r$label), p(paste(r$unit, "·", r$period))),
          div(class = "profile-distribution", plotlyOutput(paste0("profile_", r$key), height = "180px"),
            if (r$key != "osslt" && !is.null(r$references) && nrow(r$references)) p(class = "profile-reference-label",
              paste(paste0("Ontario · ", r$references$school_language, " · ", year_label(r$references$assessment_period), ": ", r$references$value, "% (", ifelse(r$references$school_language == "French", "dotted", "solid"), " line)"), collapse = " / "))),
          div(class = "profile-values", lapply(seq_len(nrow(r$selected)), function(i) {
            s <- r$selected[i, ]
            div(class = "profile-value compare-linked", tabindex = "0", `data-id` = s$school_id,
                `aria-label` = paste("School", s$num, s$school_name, r$label, s$display, s$position),
                compare_badge(s$num), div(strong(compare_cell_label(s)),
                  if (is.finite(s$value[1])) span(s$position)))
          })),
          div(class = "profile-foot",
            if (r$key == "osslt") p(class = "hint", "School and Ontario literacy figures use different student groups. No Ontario benchmark line is drawn; the city median compares reported school rates."),
            if (r$key == "enrolment" || r$group == "Results") compare_row_differences_ui(r),
            compare_row_notes(r)))
    }))
  }
  core <- Filter(function(r) r$key == "enrolment" || r$group == "Results", model$rows)
  extra <- Filter(function(r) r$key != "enrolment" && r$group != "Results", model$rows)
  tagList(
    div(class = "profile-core", render_rows(core)),
    tags$details(class = "profile-extra compare-disclosure",
      tags$summary(sprintf("Student context and enrolment change (%d indicators)", length(extra))),
      p(class = "hint", "Background information to help you ask about school supports. These percentages do not measure school quality. English-related indicators retain their English-based definitions at French-language schools; they are not language-proficiency scores."),
      render_rows(extra)))
}

# Shared content for Profile, Exact table and the open-house print sheet.
compare_row_differences_ui <- function(r, print = FALSE) {
  if (nrow(r$selected) < 2L) return(NULL)
  short <- r
  short$selected$school_name <- paste("School", r$selected$num)
  gaps <- compare_pair_differences(short)
  pairs <- utils::combn(seq_len(nrow(r$selected)), 2L)
  content <- tagList(
    tags$ul(class = "difference-pairs", lapply(seq_along(gaps), function(i) {
      tags$li(div(class = "difference-identities", lapply(pairs[, i], function(j) {
        s <- r$selected[j, ]
        span(class = if (print) "difference-identity" else "difference-identity compare-linked",
          tabindex = if (!print) "0" else NULL, `data-id` = s$school_id,
          `aria-label` = paste("School", s$num, s$school_name), title = s$school_name,
          compare_badge(s$num), span(s$school_name))
      })), p(gaps[i]))
    })),
    p(class = "difference-ask", strong("Ask the school: "),
      compare_difference_question(r$key, r$selected)))
  if (print) div(class = "print-difference", h3(r$label),
    p(class = "difference-period", r$period), content) else
    tags$details(class = "row-differences", tags$summary("Differences and questions"), content)
}

compare_table_ui <- function(model) {
  div(
    class = "compare-table-wrap",
    tags$table(
      class = "compare-table exact-profile-table",

      tags$caption(paste(
        "Exact profile values ·", model$city,
        "· record", year_label(model$year),
        "· percentages displayed to one decimal where needed.",
        "Position labels describe reporting city schools, not school-quality ranks."
      )),

      tags$thead(
        tags$tr(
          tags$th(scope = "col", "Measure / period"),

          lapply(seq_len(nrow(model$schools)), function(i) {
            s <- model$schools[i, ]

            tags$th(
              scope = "col",
              class = "exact-school-heading",
              style = paste0(
                "--table-school:var(--id-", s$num, ");"
              ),
              div(
                class = "exact-school-title",
                compare_badge(s$num),
                span(s$school_name)
              )
            )
          }),

          tags$th(scope = "col", "Local context / sources")
        )
      ),

      tags$tbody(
        lapply(compare_display_rows(model$rows), function(r) {
          tags$tr(
            `data-measure` = r$key,

            tags$th(
              scope = "row",
              div(class = "exact-measure-name", r$label),
              div(class = "exact-measure-meta", r$unit),
              div(class = "exact-measure-meta", r$period)
            ),

            lapply(seq_len(nrow(r$selected)), function(i) {
              s <- r$selected[i, ]

              unavailable <- !is.finite(s$value[1])

              tags$td(
                class = paste(
                  "compare-linked exact-school-cell",
                  if (unavailable) "exact-unavailable" else ""
                ),
                tabindex = "0",
                `data-id` = s$school_id,
                `aria-label` = paste(
                  s$school_name, r$label,
                  s$display, s$status, s$position
                ),
                style = paste0(
                  "--table-school:var(--id-", s$num, ");"
                ),
                strong(class = "exact-value", compare_cell_label(s)),
                if (!unavailable) div(class = "exact-position", s$position)
              )
            }),

            tags$td(
              class = "exact-context",
              div(class = "exact-context-label", "City school median · all languages"),
              strong(
                class = "exact-median",
                compare_value(
                  r$median, "No reported values", r$unit
                )
              ),
              p(
                class = "exact-coverage",
                sprintf(
                  "%d of %d schools with reported values",
                  r$n, r$total
                )
              ),
              if (r$key == "enrolment" || r$group == "Results") compare_row_differences_ui(r),
              tags$details(
                tags$summary("Reporting details and sources"),
                compare_reporting_notes(r)
              )
            )
          )
        })
      )
    )
  )
}

compare_trend_notes <- function(series, model) {
  d <- series$data; refs <- series$references
  tagList(p(class="chart-period",if(length(series$years)) paste("Through selected record year",year_label(model$year),"·",year_label(min(series$years)),"onward") else
    "No comparable assessments at or before this record year. Choose 2021–22 or later to see assessment trends."),
    p(class="chart-note",sprintf("%d of %d selected school-years shown; %d missing. Grey bands: no selected school has a value. Gaps are never joined.",sum(is.finite(d$value)),nrow(d),sum(!is.finite(d$value)))),
    lapply(model$schools$school_id,function(id) {
      r <- d[d$school_id==id, ]; v <- r$value[is.finite(r$value)]
      p(class="trend-coverage compare-linked",tabindex="0",`data-id`=id,
        paste0(model$schools$num[match(id,model$schools$school_id)]," · ",model$schools$school_name[match(id,model$schools$school_id)],": ",
          length(v)," of ",length(series$years)," years reported",
          if(length(v)>=2) paste0("; observed range ",paste(range(v),collapse="–"),if(series$measure=="enrolment") " students" else "%", ". This range does not predict future results.") else "; insufficient observations to describe change."))
    }),
    if(series$measure=="enrolment" && model$city=="Toronto" && "2020-2021" %in% series$years)
      p("Toronto's source file reports lower enrolment in 2020–21. The file does not establish a cause; do not infer one from this line."),
    if(series$measure!="enrolment") p("Both result panels use the same percentage scale (0–100%). Results before 2021–22 are not comparable."),
    if(series$measure=="osslt") p("School first-attempt literacy rate (OSSLT / French TPCL); Ontario reference uses first-time eligible students who wrote, a different denominator."),
    if(!is.null(refs) && nrow(refs)) div(class="profile-legend",lapply(unique(refs$school_language),function(lang)
      span(class=if(lang=="English")"province-key" else "median-key",paste("Ontario",lang,"·",if(lang=="English")"solid line" else "dashed line")))),
    if(!is.null(refs) && nrow(refs)) tags$details(tags$summary("Ontario lines: language, exact values and sources"),
      p("Solid grey: English-language schools. Dashed grey: French-language schools. Only matching selected languages are shown."),
      tags$ul(lapply(seq_len(nrow(refs)),function(i) tags$li(paste(refs$school_language[i],year_label(refs$assessment_period[i]),paste0(refs$value[i],"%"))," · ",
        tags$a(href=refs$source_url[i],target="_blank",rel="noopener",paste("EQAO",refs$assessment_name[i]))," · ",refs$population[i])))),
    tags$details(tags$summary("Exact trend values"),tags$table(class="compare-table",
      tags$thead(tags$tr(lapply(c("School","Record / assessment year","Value","Status"),function(x)tags$th(scope="col",x)))),
      tags$tbody(lapply(seq_len(nrow(d)),function(i)tags$tr(tags$th(scope="row",d$school_name[i]),tags$td(year_label(d$year[i])),
        tags$td(compare_value(d$value[i],d$status[i],if(series$measure=="enrolment")"students" else "%")),tags$td(d$status[i])))))),
    p(class="chart-note",tags$a(href="https://data.ontario.ca/dataset/school-information-and-student-demographics",target="_blank",rel="noopener","Source: Ontario Ministry of Education")))
}

compare_similar_ui <- function(result, selected, model, definitions) {
  tagList(p(sprintf("%d of %d city schools have all eight inputs; %d excluded for missing inputs or nonpositive enrolment/baseline.",result$complete,result$total,result$excluded)),
    p(class = "hint", "Smaller profile distances mean more similar profiles in this city and year. Distances are not kilometres and should not be compared across cities or years."),
    p(strong("Similar is not better or worse.")," Similarity uses school size, enrolment change, student background and assessment results, not admission eligibility or school quality."),
    p(class = "hint", "Only schools with all eight inputs, including a published 2019–20 enrolment baseline, are included. English- and French-language schools may appear together."),
    tags$details(tags$summary("How these schools are found · eight inputs and limitations"),
      p("Same city and selected record year. Inputs: log(total enrolment), percentage change from 2019–20, first language other than English, new to Canada from a non-English-speaking country, special education, low-income context, Grade 9 mathematics and literacy (OSSLT / TPCL)."),
      p("The change compares two endpoints, not continuous annual growth. Missing baseline or endpoint is not filled; this differs from the profile's immediately preceding-year change. All eight values are required."),
      p("Each input is centred and divided by its sample standard deviation among complete city profiles. Zero-variation inputs contribute zero. Euclidean distance weights all inputs equally; it has no physical unit and is not geographic distance. Ties are resolved by school ID. The closest five other schools are shown, including those already selected."),
      p("English-related indicators still mean first language/country background at French schools; they do not measure language proficiency. Mixed-language assessment measures and rounded background estimates limit interpretation."),
      lapply(c("first_language_not_english","new_to_canada_non_english","special_education","low_income"),function(k) {
        x <- definitions[definitions$measure==k, ]; p(strong(x$label),": ",x$definition," ",x$caveat," ",tags$a(href=x$source_url,target="_blank",rel="noopener","Definition source"))
      })),
    if(!result$ok) p(class="trend-empty",result$reason) else if(!nrow(result$matches)) p("No other school has a complete profile in this city and year.") else
      div(class="similar-list",lapply(seq_len(nrow(result$matches)),function(i) {
        s <- result$matches[i, ]; already <- s$school_id %in% selected
        div(class="similar-item",div(strong(s$school_name),p(sprintf("Profile distance %.3f · %s",s$distance,s$school_language))),
          if(already) span("Already compared") else tags$button(type="button",class="btn btn-primary-teal js-similar-add",`data-id`=s$school_id,
            if(length(selected)<3) "+ Compare" else "Replace school 3"))
      })))
}

compare_questions_ui <- function(model, data, compact = FALSE) {
  div(class="question-grid",lapply(seq_len(nrow(model$schools)),function(i) {
    s <- model$schools[i, ]
    div(class="question-school",h3(compare_badge(i),s$school_name),
      tags$ul(lapply(compare_school_questions(model,data,s$school_id,compact),tags$li)))
  }))
}

compare_print_ui <- function(model, data) {
  tagList(h1("Our school comparison · open-house notes"),p(paste(model$city,"· record",year_label(model$year),"· School profiles and open-house questions")),
    if(model$year %in% c("2019-2020","2020-2021")) p("All assessment rows below: 2018–19 results repeated in this record; no new assessment. Academic and Applied are separate groups."),
    tags$table(class="print-profile",tags$thead(tags$tr(tags$th(scope="col","Measure"),lapply(seq_len(nrow(model$schools)),function(i)
      tags$th(scope="col",compare_badge(i),model$schools$school_name[i])))),
      tags$tbody(lapply(model$rows,function(r)tags$tr(tags$th(scope="row",r$label, tags$br(), tags$small(paste(r$unit, r$period, sep = " · "))),
        lapply(r$selected$display,function(v)tags$td(v)))))),
    h2("Differences and questions"),
    p(class = "print-caveats", "Differences use rounded published values. Assessment gaps require matching languages and periods. Percentage differences are in percentage points; they do not establish school quality or predict an individual result."),
    lapply(Filter(function(r) r$key == "enrolment" || r$group == "Results", model$rows),
      compare_row_differences_ui, print = TRUE),
    div(style = paste0("--print-school-count:", nrow(model$schools), ";"),
      compare_questions_ui(model,data,compact=TRUE)),
    p(class="print-caveats","Missing is not zero. Enrolment is rounded, all grades; SP means fewer than 50, not published. Change uses the immediately preceding year only. Population percentages are rounded; fewer than 10 represented individuals are suppressed; 0/100 may be rounded. Low-income context estimates pupils’ home-postcode areas, not individual family income or the school neighbourhood. Current 2024–25 metadata cite 2021 Census; archived definitions cite 2016."),
    p(class="print-caveats","School literacy is first-attempt OSSLT / French TPCL; provincial first-time-eligible-writer reference has a different denominator. Assessment trends start in 2021–22; historical Academic/Applied results stay separate. 2019–20 and 2020–21 records repeat 2018–19 assessments. Confirm admission and program availability directly."),
    p(class="print-caveats","Sources: Ontario Ministry of Education, School Information and Student Demographics (data.ontario.ca); ministry glossary; SHSM list where listed. Source snapshot accessed 28 November 2026. Full definitions and source links are available in the comparison’s exact table."))
}

compare_story_ui <- function(step, data) {
  ce <- data$external$course_enrolment
  md <- compare_story_distribution(data)
  if(step==3) md <- md[md$measure=="math", ]
  titles <- c("Course registrations show the shift", "The result distributions describe different groups", "Keep older and newer assessments separate")
  text <- c(
    "Province-wide registrations shifted from Academic (MPM1D) and Applied (MFM1P) toward destreamed MTH1W. Older courses did not immediately disappear: in 2021–22 they still had 360 and 520 registrations. These are course registrations, not necessarily distinct students or the selected schools’ enrolment.",
    "Each box describes reported school percentages across Ontario, all languages. Academic and Applied assessed different groups; destreamed mathematics uses a different course and assessment. Boxes are the middle half, whiskers the 10th–90th percentiles; the line is an unweighted school median, not an official provincial student percentage. Do not join the old and new groups.",
    "The ministry advises against comparing assessments from 2021–22 onward with earlier years. Earlier mathematics results remain available as separate Academic and Applied measures for their record year. A missing value is not zero.")
  tagList(p(class="compare-q",paste("Step",step,"of 3")),h3(titles[step]),p(text[step]),
    if(step>1) p("2019–20 and 2020–21: no new assessment; their files repeat 2018–19, so neither is drawn as a new observation."),
    div(class="story-chart",plotlyOutput("story_plot",height="390px")),
    if(step==1) tagList(p("Labels are rounded (k = 1,000). Hover/tap or open the table for exact counts. Small labels are hidden; narrow screens can scroll sideways."),
      p("Neutral shades: Academic · Applied · Destreamed. Fewer-than-10 counts are omitted, never plotted at zero; stacked heights only sum published registrations."),
      if(is.null(ce)) p("Course-registration source is unavailable.") else tagList(
        p(sprintf("%d of %d course-year counts published; %d unavailable or suppressed.",sum(is.finite(ce$enrolment)),nrow(ce),sum(!is.finite(ce$enrolment)))),
        tags$details(tags$summary("Exact registrations and missing statuses"),tags$table(class="compare-table",
          tags$thead(tags$tr(lapply(c("Year","Course","Registrations / status"),function(x)tags$th(scope="col",x)))),
          tags$tbody(lapply(seq_len(nrow(ce)),function(i)tags$tr(tags$th(scope="row",year_label(ce$year[i])),tags$td(ce$course_code[i]),
            tags$td(if(is.finite(ce$enrolment[i]))format(ce$enrolment[i],big.mark=",") else ce$status[i]))))))),
      tags$a(href="https://data.ontario.ca/dataset/secondary-school-course-enrolment",target="_blank",rel="noopener","Source: Ontario Ministry of Education · secondary course enrolment · OGL-Ontario")) else
      tagList(tags$details(tags$summary("Exact distributions, denominators and missing counts"),tags$table(class="compare-table",
        tags$thead(tags$tr(lapply(c("Assessment / course","N of M shown (missing)","10th / 25th / median / 75th / 90th (%)"),function(x)tags$th(scope="col",x)))),
        tags$tbody(lapply(seq_len(nrow(md)),function(i)tags$tr(tags$th(scope="row",year_label(md$year[i])," · ",sub("math_","",md$measure[i])),
          tags$td(sprintf("%d of %d (%d)",md$n[i],md$total[i],md$total[i]-md$n[i])),tags$td(paste(round(as.numeric(md[i,c("p10","q1","median","q3","p90")]),1),collapse=" / "))))))),
        tags$a(href="https://data.ontario.ca/dataset/school-information-and-student-demographics",target="_blank",rel="noopener","Source: ministry school records and glossary · OGL-Ontario")),
    p("Source snapshot accessed 28 November 2026. Return to Compare to explore your selected schools."))
}
