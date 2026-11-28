# lab/R/lab_data.R
# Data for the concept lab. Everything comes from the same course file the app uses,
# loaded with the app's own load_school_data() (R/data_processing.R), so the D1-D7 rules
# apply unchanged. The lab adds three things:
#   * `system`: school type x language, the four publicly funded systems (plus Provincial);
#   * four student-population columns read from the raw file, with the same D1 scale fix
#     (correct_scale(), per record year; 2023-24 is stored as proportions);
#   * the Grade 9 math and OSSLT values as columns, for quick lookups.
# Missing values stay NA. Nothing is imputed or estimated.

LAB_SYSTEMS <- c("English public", "English Catholic", "French public", "French Catholic")

# Student-population columns (source column names) and plain labels.
DEMO_COLS <- c(
  lang_not_english = "percentage_of_students_whose_first_language_is_not_english",
  new_to_canada    = "percentage_of_students_who_are_new_to_canada_from_a_non_english_speaking_country",
  special_ed       = "percentage_of_students_receiving_special_education_services",
  low_income       = "percentage_of_school_aged_children_who_live_in_low_income_households")
DEMO_LABELS <- c(
  lang_not_english = "students whose first language is not English",
  new_to_canada    = "students new to Canada from a non-English-speaking country",
  special_ed       = "students receiving special education services",
  low_income       = "school-aged children who live in low-income households")

# The repository root: the lab runs from the root (Rscript lab/test_lab.R) or from lab/
# (shiny::runApp("lab") sets the working directory to lab/).
lab_root <- function() {
  for (r in c(".", "..")) {
    if (file.exists(file.path(r, "data", "ont-school-demo-info.csv")) &&
        file.exists(file.path(r, "R", "data_processing.R")))
      return(normalizePath(r, winslash = "/"))
  }
  stop("Run the lab from the repository root or from the lab/ folder.")
}

system_of <- function(type, language) {
  ifelse(type %in% c("Public", "Catholic") & language %in% c("English", "French"),
         paste(language, ifelse(type == "Catholic", "Catholic", "public")), "Provincial")
}

load_lab_data <- function(root = lab_root()) {
  d <- load_school_data(file.path(root, DATA_PATH), file.path(root, CROSSWALK_PATH))
  s <- d$schools
  s$system <- system_of(s$school_type, s$school_language)

  # Student-population columns: only the G9 secondary rows the app keeps, so the D1
  # per-year scale decision is made on the same rows as explore_low_income() does.
  raw <- readr::read_csv(file.path(root, DATA_PATH),
                         col_types = readr::cols(.default = readr::col_character()),
                         na = character(0), progress = FALSE,
                         col_select = dplyr::all_of(c("year", "school_number", unname(DEMO_COLS))))
  raw <- raw[paste(raw$school_number, raw$year) %in% paste(s$school_id, s$year), ]
  m <- match(paste(s$school_id, s$year), paste(raw$school_number, raw$year))
  for (k in names(DEMO_COLS)) {
    v <- suppressWarnings(as.numeric(raw[[DEMO_COLS[[k]]]]))
    s[[k]] <- correct_scale(v, raw$year)$value[m]
  }

  # Results as columns (value only; the status is in d$assessments).
  a <- d$assessments
  for (ms in c("math", "osslt")) {
    r <- a[a$measure == ms, ]
    s[[ms]] <- r$value[match(paste(s$school_id, s$year), paste(r$school_id, r$year))]
  }
  list(schools = s, assessments = a, years = d$years)
}
