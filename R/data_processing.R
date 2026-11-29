# R/data_processing.R
# Load, clean, standardise and derive fields for the Ontario School Explorer.
# Every rule below is documented in docs/DATA_NOTES.md (section numbers in comments).
# Called once at app start-up via load_school_data().

library(readr)
library(dplyr, warn.conflicts = FALSE)
library(tidyr)

# ---- Constants (single place to change group decisions) ----------------------

DATA_PATH      <- file.path("data", "ont-school-demo-info.csv")
CROSSWALK_PATH <- file.path("data", "municipality_crosswalk.csv")

# D6 (pending group confirmation): special-purpose schools excluded by default.
EXCLUDED_SPECIAL_CONDITIONS <- c("Adult", "Online School", "Continuing Education")

# D2 (pending group confirmation): first record year of the destreamed Grade 9 math.
# Before this year math is reported as separate Academic / Applied results, which are
# never combined with the destreamed result.
MATH_DESTREAMED_START <- "2021-2022"

# First year of EQAO results that can be compared over time. The ministry's School
# Information Finder glossary (SRC_GLOSSARY in R/content.R) says EQAO changed its
# assessments substantially in 2021-22, so results from then on should not be compared
# with earlier years. Both 2f trends (math and OSSLT) start here; the by-year charts
# (2c/2d) still show any record year.
EQAO_COMPARABLE_START <- MATH_DESTREAMED_START

# D3: record years that carry one EQAO assessment block. The ministry's resource note
# for the 2019-20 file states its EQAO data is based on 2018-19, and the values are
# identical across these three record years (DATA_NOTES s.9).
CARRIED_BLOCK        <- c("2018-2019", "2019-2020", "2020-2021")
CARRIED_BLOCK_PERIOD <- "2018-2019"

DEFAULT_MUNICIPALITY <- "Toronto"   # D7

# Missing-value statuses (D4), plus the D1 status for unresolvable exact-1 cells.
STATUS_REPORTED     <- "Reported"
STATUS_NA_STRUCT    <- "Not applicable"
STATUS_NOT_REPORTED <- "Not reported in source data"
STATUS_AMBIGUOUS    <- "Ambiguous in source data"

# Assessment measures: internal key -> source column.
MEASURES <- c(
  math          = "percentage_of_grade_9_students_achieving_the_provincial_standard_in_mathematics",
  math_academic = "percentage_of_grade_9_students_achieving_the_provincial_standard_in_academic_mathematics",
  math_applied  = "percentage_of_grade_9_students_achieving_the_provincial_standard_in_applied_mathematics",
  osslt         = "percentage_of_students_that_passed_the_grade_10_osslt_on_their_first_attempt"
)

# "2024-2025" -> "2024–25" for display.
year_label <- function(y) paste0(substr(y, 1, 4), "–", substr(y, 8, 9))

# ---- Grade 9 filter (DATA_NOTES s.5) -----------------------------------------

offers_grade_9 <- function(grade_range) {
  to_num <- function(g) {
    g <- toupper(trimws(g))
    ifelse(g == "JK", -1, ifelse(g %in% c("K", "SK"), 0, suppressWarnings(as.numeric(g))))
  }
  lo <- to_num(sub("-.*$", "", grade_range))
  hi <- to_num(sub("^.*-", "", grade_range))
  !is.na(lo) & !is.na(hi) & lo <= 9 & hi >= 9
}

# ---- Percentage scale correction (D1, DATA_NOTES s.8) ------------------------
# Scale is decided per column x record year:
#   * column-year max <= 1           -> whole column-year is proportions: x100.
#   * column-year mixed (some non-integer values in (0,1), others > 1):
#       - non-integer values in (0,1) -> x100 (unambiguous);
#       - values exactly 1            -> AMBIGUOUS (1% or 100%): set to NA here and
#                                        resolved per row in load_school_data();
#       - values exactly 0            -> AMBIGUOUS but identical on both scales:
#                                        kept as 0, listed;
#       - values > 1                  -> unchanged.
#   * otherwise                       -> percent scale, unchanged.
# Returns the corrected values plus per-cell flags.
correct_scale <- function(v, year) {
  out <- v
  corrected <- ambiguous <- rep(FALSE, length(v))
  for (y in unique(year)) {
    i <- which(year == y & !is.na(v))
    if (!length(i)) next
    vy <- v[i]
    frac <- vy > 0 & vy < 1 & vy != round(vy)
    if (max(vy) <= 1) {
      out[i] <- round(vy * 100)
      corrected[i] <- vy != 0          # 0 stays 0; count only real changes
    } else if (any(frac)) {
      out[i[frac]] <- round(vy[frac] * 100)
      corrected[i[frac]] <- TRUE
      amb1 <- vy == 1
      out[i[amb1]] <- NA
      ambiguous[i[amb1 | vy == 0]] <- TRUE
    }
  }
  list(value = out, corrected = corrected, ambiguous = ambiguous)
}

# ---- Main loader ---------------------------------------------------------------

load_school_data <- function(path = DATA_PATH, crosswalk_path = CROSSWALK_PATH) {
  raw <- read_csv(path, col_types = cols(.default = col_character()),
                  na = character(0), progress = FALSE)
  crosswalk <- read_csv(crosswalk_path, col_types = cols(.default = col_character()),
                        progress = FALSE)

  g9_all <- raw |>
    filter(school_level == "Secondary", offers_grade_9(grade_range))

  # D6 exclusion log (per record year), then drop.
  exclusion_log <- g9_all |>
    filter(school_special_condition_code %in% EXCLUDED_SPECIAL_CONDITIONS) |>
    count(year, school_special_condition_code, name = "schools")
  g9 <- g9_all |>
    filter(!school_special_condition_code %in% EXCLUDED_SPECIAL_CONDITIONS)

  # ---- School attributes (one row per school x record year) ----
  schools <- g9 |>
    mutate(
      latitude  = suppressWarnings(as.numeric(latitude)),
      longitude = suppressWarnings(as.numeric(longitude)),
      has_location = !is.na(latitude) & !is.na(longitude),
      # Enrolment: numeric value + the source code when there is no number (D4). Per the
      # ministry glossary, "SP" = suppressed because the school has fewer than 50 students
      # and "NA" = not available (not provided by the board). The UI shows these as
      # "Enrolment not published (fewer than 50 students)" and "Enrolment unavailable"
      # (enrolment_text() in R/components_shared.R): "not published", never "suppressed", and
      # never 0 or an estimate.
      enrolment_value  = suppressWarnings(as.numeric(enrolment)),
      enrolment_status = ifelse(is.na(enrolment_value), STATUS_NOT_REPORTED, STATUS_REPORTED),
      enrolment_source_code = ifelse(is.na(enrolment_value), enrolment, NA_character_),
      municipality_original = na_if(municipality, "NA"),
      school_language = na_if(school_language, "NA"),
      street = na_if(street, "NA"), city = na_if(city, "NA"),
      postal_code = na_if(postal_code, "NA")
    ) |>
    left_join(crosswalk |> select(original, municipality_clean = clean),
              by = c("municipality_original" = "original")) |>
    mutate(
      # D5 row-level guard: the Hamilton relabel only applies inside the City of
      # Hamilton (west of 79.5 W). A row east of that keeps the real township name.
      municipality_clean = ifelse(
        municipality_original %in% "Hamilton, Township of" &
          (is.na(longitude) | longitude > -79.5),
        "Hamilton Township", municipality_clean),
      year_label = year_label(year)
    ) |>
    select(school_id = school_number, year, year_label, school_name, school_type,
           school_language, special_condition = school_special_condition_code,
           grade_range, board_number, board_name, street, city, postal_code,
           municipality = municipality_clean, municipality_original,
           enrolment_value, enrolment_status, enrolment_source_code,
           latitude, longitude, has_location)

  # ---- Assessments (long: school x record year x measure) ----
  raw_mat <- sapply(MEASURES, function(col) suppressWarnings(as.numeric(g9[[col]])))
  is_prop <- function(x) !is.na(x) & x > 0 & x < 1 & x != round(x)
  scale_log <- list()
  one_log <- list()
  assess <- lapply(names(MEASURES), function(m) {
    v <- raw_mat[, m]
    sc <- correct_scale(v, g9$year)
    amb_status <- rep(NA_character_, length(v))
    # D1 (Stage 3 rule): an ambiguous exact 1 becomes 100% only when the same school's
    # OTHER assessment columns in the same record year are in proportion format;
    # otherwise it stays NA with status "Ambiguous in source data".
    ones <- which(sc$ambiguous & v %in% 1)
    for (i in ones) {
      others <- raw_mat[i, setdiff(names(MEASURES), m)]
      prop_cols <- names(others)[is_prop(others)]
      if (length(prop_cols)) {
        sc$value[i] <- 100
        sc$corrected[i] <- TRUE
        rule <- sprintf("converted to 100%%: same-row %s in proportion format (%s)",
                        paste(prop_cols, collapse = ", "),
                        paste(others[prop_cols], collapse = ", "))
      } else {
        amb_status[i] <- STATUS_AMBIGUOUS
        rule <- "kept N/A: no other assessment column in this school-year is in proportion format"
      }
      one_log[[length(one_log) + 1]] <<- tibble(
        measure = m, year = g9$year[i], school_id = g9$school_number[i],
        school_name = g9$school_name[i], raw_value = v[i], value = sc$value[i], rule = rule)
    }
    scale_log[[m]] <<- tibble(year = g9$year, corrected = sc$corrected, ambiguous = sc$ambiguous)
    tibble(school_id = g9$school_number, year = g9$year, measure = m,
           value = sc$value, scale_corrected = sc$corrected, scale_ambiguous = sc$ambiguous,
           ambiguous_status = amb_status, raw_value = v)
  }) |> bind_rows()

  is_pre <- assess$year < MATH_DESTREAMED_START
  structural_na <- (assess$measure == "math" & is_pre) |
                   (assess$measure %in% c("math_academic", "math_applied") & !is_pre)
  assessments <- assess |>
    mutate(
      status = case_when(
        structural_na               ~ STATUS_NA_STRUCT,
        !is.na(value)               ~ STATUS_REPORTED,
        !is.na(ambiguous_status)    ~ ambiguous_status,
        TRUE                        ~ STATUS_NOT_REPORTED),
      # D3: assessment period shown to users (the block is labelled 2018-19).
      assessment_period = ifelse(year %in% CARRIED_BLOCK, CARRIED_BLOCK_PERIOD, year),
      assessment_label  = year_label(assessment_period),
      carried_forward   = year %in% setdiff(CARRIED_BLOCK, CARRIED_BLOCK_PERIOD)
    )

  # D3: carried record years (2019-20, 2020-21) show the block's source record
  # (2018-19) for the same school, so the block has one value everywhere. Falls back to
  # the row's own value if the school has no 2018-19 record.
  block_src <- assessments |>
    filter(year == CARRIED_BLOCK_PERIOD) |>
    select(school_id, measure, src_value = value, src_status = status)
  assessments <- assessments |>
    left_join(block_src, by = c("school_id", "measure")) |>
    mutate(
      use_src = carried_forward & !is.na(src_status),
      value   = ifelse(use_src, src_value, value),
      status  = ifelse(use_src, src_status, status)
    ) |>
    select(-src_value, -src_status, -use_src, -ambiguous_status)

  # Audit tables for DATA_NOTES.
  scale_summary <- bind_rows(scale_log, .id = "measure") |>
    group_by(measure, year) |>
    summarise(converted = sum(corrected), ambiguous = sum(ambiguous), .groups = "drop") |>
    filter(converted > 0 | ambiguous > 0)
  ambiguous_cells <- assessments |>
    filter(scale_ambiguous) |>
    left_join(schools |> select(school_id, year, school_name, board_name),
              by = c("school_id", "year")) |>
    select(measure, year, school_id, school_name, board_name, raw_value, value)
  relabel_log <- schools |>
    filter(municipality_original %in% "Hamilton, Township of") |>
    distinct(school_id, municipality, latitude, longitude, .keep_all = FALSE) |>
    group_by(school_id, municipality) |>
    summarise(lat = first(latitude), lon = first(longitude), .groups = "drop")

  context <- build_school_context(g9, schools, assessments)
  list(
    population = context$population,
    enrolment_series = context$enrolment_series,
    local_context = context$local_context,
    local_summary = context$local_summary,
    schools = schools,
    assessments = assessments,
    years = sort(unique(schools$year), decreasing = TRUE),
    audit = list(exclusions = exclusion_log, scale = scale_summary,
                 ambiguous = ambiguous_cells, ambiguous_ones = bind_rows(one_log),
                 hamilton_relabel = relabel_log)
  )
}

# Filter choices for one record year (used by 1a).
municipality_choices <- function(schools, yr) {
  sort(unique(na.omit(schools$municipality[schools$year == yr])))
}

# ---- Module A: student population, size history and local context ------------
POPULATION_MEASURES <- c(
  first_language_not_english = "percentage_of_students_whose_first_language_is_not_english",
  first_language_not_french = "percentage_of_students_whose_first_language_is_not_french",
  new_to_canada_non_english = "percentage_of_students_who_are_new_to_canada_from_a_non_english_speaking_country",
  new_to_canada_non_french = "percentage_of_students_who_are_new_to_canada_from_a_non_french_speaking_country",
  special_education = "percentage_of_students_receiving_special_education_services",
  gifted = "percentage_of_students_identified_as_gifted",
  low_income = "percentage_of_school_aged_children_who_live_in_low_income_households",
  parents_no_qualification = "percentage_of_students_whose_parents_have_no_degree_diploma_or_certificate"
)

# Exposes original strings for audit. Mixed-scale exact 1 stays unknown: another
# demographic attribute is not evidence that this cell means 100% rather than 1%.
build_population <- function(raw) {
  bind_rows(lapply(names(POPULATION_MEASURES), function(m) {
    original <- raw[[POPULATION_MEASURES[[m]]]]
    number <- suppressWarnings(as.numeric(original))
    scaled <- correct_scale(number, raw$year)
    invalid <- !is.na(scaled$value) & (!is.finite(scaled$value) |
                                     scaled$value < 0 | scaled$value > 100)
    scaled$value[invalid] <- NA_real_
    tibble(school_id = raw$school_number, year = raw$year, measure = m,
           value = scaled$value,
           status = case_when(invalid ~ "Invalid in source data",
             scaled$ambiguous & is.na(scaled$value) ~ STATUS_AMBIGUOUS,
             !is.na(scaled$value) ~ STATUS_REPORTED, TRUE ~ STATUS_NOT_REPORTED),
           raw_value = original, source_code = ifelse(is.na(number), original, NA_character_),
           scale_corrected = scaled$corrected, scale_ambiguous = scaled$ambiguous)
  }))
}

# Changes only use the immediately preceding academic year, not the previous
# available number. Missing/suppressed years must interrupt a trend.
build_enrolment_series <- function(schools) {
  schools |>
    select(school_id, year, value = enrolment_value, status = enrolment_status,
           source_code = enrolment_source_code) |>
    complete(school_id, year, fill = list(status = "School not in source data")) |>
    arrange(school_id, year) |>
    group_by(school_id) |>
    mutate(previous_year = lag(year), previous_value = lag(value),
           adjacent = !is.na(previous_year) &
             as.integer(substr(year, 1, 4)) - as.integer(substr(previous_year, 1, 4)) == 1L,
           change_status = case_when(
             !adjacent ~ "Previous year not in source data",
             is.na(value) | is.na(previous_value) ~ "Change unavailable: missing enrolment",
             previous_value <= 0 ~ "Change unavailable: nonpositive baseline",
             TRUE ~ STATUS_REPORTED),
           change_value = ifelse(change_status == STATUS_REPORTED, value - previous_value, NA_real_),
           change_pct = ifelse(change_status == STATUS_REPORTED,
                               100 * (value - previous_value) / previous_value, NA_real_)) |>
    ungroup() |>
    select(-adjacent)
}

build_school_context <- function(raw, schools, assessments) {
  stopifnot(!anyDuplicated(schools[c("school_id", "year")]))
  population <- build_population(raw)
  enrolment_series <- build_enrolment_series(schools)
  eligible_enrolment <- enrolment_series |> semi_join(schools, by = c("school_id", "year"))
  context <- bind_rows(
    population |> select(school_id, year, measure, value, status) |>
      mutate(assessment_period = NA_character_, unit = "percent"),
    assessments |> select(school_id, year, measure, value, status, assessment_period) |>
      mutate(unit = "percent"),
    eligible_enrolment |> transmute(school_id, year, measure = "enrolment", value, status,
                                 assessment_period = NA_character_, unit = "students"),
    eligible_enrolment |> transmute(school_id, year, measure = "enrolment_change",
                                 value = change_pct, status = change_status,
                                 assessment_period = NA_character_, unit = "percent change")
  ) |>
    left_join(schools |> select(school_id, year, municipality, school_language, school_name),
              by = c("school_id", "year"))
  # These are unweighted school medians, never student/provincial percentages.
  # Unknown municipalities remain in context but are not one invented locality.
  summary <- context |> filter(!is.na(municipality)) |>
    group_by(year, municipality, measure) |>
    summarise(n_schools = n(), n_reported = sum(!is.na(value)),
              n_missing = sum(is.na(value)),
              median = if (all(is.na(value))) NA_real_ else median(value, na.rm = TRUE),
              .groups = "drop")
  list(population = population, enrolment_series = enrolment_series,
       local_context = context, local_summary = summary)
}
