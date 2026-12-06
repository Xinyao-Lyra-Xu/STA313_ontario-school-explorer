# R/content.R
# User-facing explanatory text: the "How to use" strip, the info tooltips and the
# "About the data" modal. Kept in one place so the wording stays consistent.
#
# Definitions are taken from the Ministry of Education's School Information Finder
# glossary (the live page has moved; an archived copy is cited below) and EQAO's
# "Explanation of terms". Data handling follows docs/DATA_NOTES.md (decisions D1-D7).

SRC_GLOSSARY <- "https://web.archive.org/web/20250120224658/https://www.app.edu.gov.on.ca/eng/sift/glossary.asp"
SRC_EQAO     <- "https://www.eqao.com/explanation-of-terms/"
SRC_DATASET  <- "https://data.ontario.ca/dataset/school-information-and-student-demographics"
SRC_LICENCE  <- "https://www.ontario.ca/page/open-government-licence-ontario"

# ---- Info tooltips (A3) ------------------------------------------------------------
TIP <- list(
  math = paste(
    "The percentage of the school's Grade 9 students who met or exceeded the provincial",
    "standard on the EQAO mathematics assessment. The provincial standard is equivalent",
    "to a “B” (EQAO Level 3)."),
  osslt = paste(
    "The percentage of students who passed the Ontario Secondary School Literacy Test",
    "(OSSLT) on their first attempt, in Grade 10. It describes students later in high",
    "school, not how an incoming Grade 9 student will do."),
  enrolment = paste(
    "All students enrolled at the school, in every grade (not only Grade 9). The",
    "ministry rounds enrolment totals to the nearest 5 to protect student privacy, and",
    "does not publish the total for schools with fewer than 50 students."),
  year = paste(
    "The school year of the ministry record. Assessment results can come from an earlier",
    "assessment: the 2019–20 and 2020–21 records repeat the 2018–19 EQAO results,",
    "because testing paused during COVID-19.")
)

# Small "i" button with a plain-language tooltip (hover, focus or tap).
info_tip <- function(key, label) {
  bslib::tooltip(
    tags$button(type = "button", class = "info-tip", `aria-label` = paste0("What is ", label, "?"),
                `data-tip` = key, "i"),
    TIP[[key]], placement = "top")
}

# ---- "How to use" strip (A1) -------------------------------------------------------
how_to_strip <- function() {
  step <- function(n, title, text) {
    div(class = "howto-step",
        div(class = "howto-num", paste("Step", n)),
        div(class = "howto-title", title),
        div(class = "howto-text", text))
  }
  div(class = "howto", role = "region", `aria-label` = "How to use this tool",
      div(class = "howto-intro",
          p(class = "howto-lead", "How to use"),
          p("For families of students starting Grade 9: find the secondary schools in a",
            "city and compare a few side by side. School profiles provide context; the separate Fraser report panel shows a published third-party academic rating. Confirm school boundaries, program entry and admission eligibility with the board."),
          tags$a(href = "#", class = "js-about-data howto-about", "About the data")),
      step(1, "Choose a city",
           "Narrow the results by school type, language or data year if you like."),
      step(2, "Click a school on the map or list",
           "Its details open on the map. Viewing a school does not add it to the comparison."),
      step(3, "Add 2–3 schools with “+ Compare”",
           "Then press Compare to see school size, Grade 9 math and Grade 10 literacy side by side."))
}

# ---- Step indicator pill (A2) ------------------------------------------------------
# Instructional sequence, not navigation: selection happens within Explore.
step_nav <- function() {
  div(class = "workflow-guide", `aria-label` = "How comparison works",
      span("Find schools"), span(`aria-hidden` = "true", " → "),
      span("Select 2–3"), span(`aria-hidden` = "true", " → "), span("Compare"))
}

selection_hint <- function(n) {
  if (n == 0) "Choose 2–3 schools from the map or list."
  else if (n == 1) "Add one more school to compare."
  else if (n == 2) "Compare these schools, or add one more."
  else "Remove a school to choose another."
}

comparison_button <- function(n, extra_class = "", description_id = NULL) {
  tags$button(type = "button", class = paste("btn-compare-go js-go-compare", extra_class),
              disabled = if (n < 2) NA, `aria-describedby` = description_id,
              if (n >= 2) sprintf("Compare %d schools", n) else "Compare schools")
}

# ---- "About the data" modal (A4) ---------------------------------------------------
about_data_modal <- function() {
  ext <- function(href, text) tags$a(href = href, target = "_blank", rel = "noopener", text,
                                     .noWS = "outside")
  sec <- function(title, ...) div(class = "about-sec", h3(class = "about-h", title), ...)
  modalDialog(
    title = "About the data", size = "l", easyClose = TRUE, footer = modalButton("Close"),
    class = "about-modal",
    sec("Source",
        p("Ontario Ministry of Education, ", ext(SRC_DATASET, "School information and student demographics"),
          " (Ontario Data Catalogue), record years 2017–18 to 2024–25. Licence: ",
          ext(SRC_LICENCE, "Open Government Licence – Ontario"), ".")),
    sec("Which schools are included",
        p("Secondary schools that offer Grade 9: 925 schools across all years, 868–886 in each",
          "record year. Adult, online and continuing-education schools are left out, because",
          "Grade 9 families can't usually choose them. Alternative schools and the provincial",
          "schools for Deaf and Blind students are kept.")),
    sec("Enrolment",
        p("Total enrolment counts students in every grade, not only Grade 9. The ministry rounds it",
          "to the nearest 5 to protect student privacy. Some schools have no published total, for one",
          "of two reasons given in the ministry's glossary:"),
        tags$ul(
          tags$li(tags$b("Not published: "), "the school has fewer than 50 students, and the ministry",
                  "does not publish totals for schools that small."),
          tags$li(tags$b("Unavailable: "), "the school board did not provide the figure.")),
        p("Neither is shown as 0 or given an estimated size, and neither is placed on the",
          "school-size chart. The chart's note says how many schools are left out, and why.")),
    sec("Assessment results",
        tags$ul(
          tags$li(tags$b("Grade 9 mathematics: "), "the percentage of students who met or exceeded the",
                  "provincial standard on the EQAO assessment. The standard is equivalent to a “B”",
                  "(EQAO Level 3)."),
          tags$li(tags$b("Grade 10 literacy: "), "the percentage of students who passed the OSSLT on",
                  "their first attempt, in Grade 10."),
          tags$li(tags$b("Missing results "), "show “N/A” with the reason the data supports:",
                  "“Not applicable” or “Not reported in source data” (three cells are",
                  "“Ambiguous in source data”). A missing value is never shown as 0."),
          tags$li(tags$b("EQAO assessments changed in 2021–22. "), "Before then, Academic and Applied",
                  "math were assessed separately; from 2021–22 there is one destreamed course, and the",
                  "two are never combined. The ministry advises against comparing results from 2021–22",
                  "on with earlier years, so both trends (math and literacy) start in 2021–22. Earlier",
                  "results are still shown when you choose an earlier data year."),
          tags$li(tags$b("No new assessment in 2019–20 and 2020–21. "), "EQAO testing paused during",
                  "COVID-19, so those files repeat the 2018–19 results. For those data years, the",
                  "math and literacy charts label the results as the 2018–19 assessment."),
          tags$li("Some source values are stored as proportions (0.44) instead of percentages (44);",
                  "they are converted to percentages."))),
    sec("Not a school rating",
        p("Each result describes one assessment. It is not an overall rating of a school, it does not",
          "measure teaching quality, and it does not predict one student's results. Confirm admission",
          "requirements and attendance boundaries with the school board.")),
    p(class = "about-cite", "Definitions: Ministry of Education, ",
      ext(SRC_GLOSSARY, "School Information Finder glossary"), " (archived copy, January 2025), and EQAO, ",
      ext(SRC_EQAO, "Explanation of terms"), ".")
  )
}
