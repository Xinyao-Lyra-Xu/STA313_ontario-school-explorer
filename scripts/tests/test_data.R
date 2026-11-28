# scripts/tests/test_data.R
# Data contract checks (no browser): the columns, types and status values that the views
# may rely on (docs/DATA_NOTES.md section 14), plus the documented counts. Sourced by
# scripts/run_tests.R, which provides check(), D = load_school_data() and S = D$schools.
# IDs match docs/TESTING.md.

cat("\n== DC data contract ==\n")
A <- D$assessments

school_cols <- c(
  school_id = "character", year = "character", year_label = "character",
  school_name = "character", school_type = "character", school_language = "character",
  special_condition = "character", grade_range = "character", board_number = "character",
  board_name = "character", street = "character", city = "character",
  postal_code = "character", municipality = "character", municipality_original = "character",
  enrolment_value = "numeric", enrolment_status = "character",
  enrolment_source_code = "character", latitude = "numeric", longitude = "numeric",
  has_location = "logical")
assess_cols <- c(
  school_id = "character", year = "character", measure = "character", value = "numeric",
  status = "character", scale_corrected = "logical", scale_ambiguous = "logical",
  raw_value = "numeric", assessment_period = "character", assessment_label = "character",
  carried_forward = "logical")
missing_or_wrong <- function(df, cols) {
  names(cols)[!vapply(names(cols), function(n) n %in% names(df) && is(df[[n]], cols[[n]]), TRUE)]
}
bad_s <- missing_or_wrong(S, school_cols)
bad_a <- missing_or_wrong(A, assess_cols)
check("DC1", "schools: all 21 contract columns present with the documented types",
      length(bad_s) == 0, if (length(bad_s)) paste("(", paste(bad_s, collapse = ", "), ")") else "")
check("DC2", "assessments: all 11 contract columns present with the documented types",
      length(bad_a) == 0, if (length(bad_a)) paste("(", paste(bad_a, collapse = ", "), ")") else "")

in_set <- function(x, allowed) all(x %in% allowed)
check("DC3", "categorical values only from the documented sets (type, language, measure, statuses, enrolment codes)",
      in_set(S$school_type, c("Public", "Catholic", "Provincial")) &&
        in_set(S$school_language, c("English", "French")) &&
        in_set(S$enrolment_status, c(STATUS_REPORTED, STATUS_NOT_REPORTED)) &&
        in_set(S$enrolment_source_code, c(NA, "SP", "NA")) &&
        in_set(A$measure, names(MEASURES)) &&
        in_set(A$status, c(STATUS_REPORTED, STATUS_NA_STRUCT, STATUS_NOT_REPORTED, STATUS_AMBIGUOUS)))

check("DC4", "value and status agree: 'Reported' exactly when a value is present (enrolment and results)",
      identical(S$enrolment_status == STATUS_REPORTED, !is.na(S$enrolment_value)) &&
        identical(A$status == STATUS_REPORTED, !is.na(A$value)) &&
        identical(is.na(S$enrolment_source_code), !is.na(S$enrolment_value)))

ev <- S$enrolment_value[!is.na(S$enrolment_value)]
av <- A$value[!is.na(A$value)]
check("DC5", "ranges: results 0-100%; published enrolment at least 50 and a multiple of 5",
      all(av >= 0 & av <= 100) && all(ev >= 50) && all(ev %% 5 == 0),
      sprintf("(results %s-%s, enrolment %s-%s)", min(av), max(av), min(ev), max(ev)))

per_year <- table(S$year)
check("DC6", "counts match DATA_NOTES: 925 schools, 868-886 per year, 514 SP and 49 NA enrolment rows",
      length(unique(S$school_id)) == 925 && min(per_year) == 868 && max(per_year) == 886 &&
        sum(S$enrolment_source_code %in% "SP") == 514 && sum(S$enrolment_source_code %in% "NA") == 49,
      sprintf("(%d schools, %d-%d per year)", length(unique(S$school_id)), min(per_year), max(per_year)))

check("DC7", "D6: no adult, online or continuing-education school is included",
      !any(S$special_condition %in% EXCLUDED_SPECIAL_CONDITIONS))

ext <- load_external_data()
check("DC8", "external data: the six documented slots exist and are empty until their sources land",
      identical(names(ext), EXTERNAL_SLOTS) && all(vapply(ext, is.null, TRUE)),
      paste0("(", paste(names(ext), collapse = ", "), ")"))
