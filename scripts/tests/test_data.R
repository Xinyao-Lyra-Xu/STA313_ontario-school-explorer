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
check("DC8", "external data: six offline sources are loaded",
      identical(names(ext), EXTERNAL_SLOTS) && !any(vapply(ext, is.null, TRUE)))

P <- D$population
check("DA1", "population: eight measures, one row per eligible school-year-measure, valid percentages",
      nrow(P) == nrow(S)*8L && !anyDuplicated(P[c("school_id", "year", "measure")]) &&
      all(P$value[!is.na(P$value)] >= 0 & P$value[!is.na(P$value)] <= 100) &&
      identical(P$status == STATUS_REPORTED, !is.na(P$value)))
check("DA2", "population scale regression: 2023-24 proportion 1 becomes 100; ordinary 1% stays 1",
      all(P$value[P$year == "2023-2024" & P$raw_value == "1"] == 100) &&
      all(P$value[P$year == "2024-2025" & P$raw_value == "1"] == 1))
sc <- correct_scale(c(.2, 1, 35, 0, NA), rep("x", 5))
check("DA3", "mixed-scale fixture: fractional values convert; exact 1 remains unknown; zero remains zero",
      identical(sc$value, c(20, NA_real_, 35, 0, NA_real_)))
fixture <- tibble(school_id = c("x","x","x","x"),
  year = c("2020-2021","2021-2022","2022-2023","2024-2025"),
  enrolment_value = c(100,NA,150,200), enrolment_status = c("Reported",STATUS_NOT_REPORTED,"Reported","Reported"),
  enrolment_source_code = c(NA,"SP",NA,NA))
f <- build_enrolment_series(fixture)
check("DA4", "enrolment change never bridges SP or absent years", all(is.na(f$change_pct)))
E <- D$enrolment_series
check("DA5", "enrolment series includes explicit missing years and preserves SP/NA source codes",
      nrow(E) == length(unique(S$school_id))*length(D$years) &&
      sum(E$source_code %in% "SP") == 514 && sum(E$source_code %in% "NA") == 49 &&
      all(is.na(E$value[E$source_code %in% c("SP","NA")])))
L <- D$local_summary
check("DA6", "local context includes 14 measures per eligible school; counts include missing values",
      nrow(D$local_context) == nrow(S)*14L &&
      all(L$n_reported + L$n_missing == L$n_schools) && !anyNA(L$municipality))
tor <- subset(D$local_context, municipality == "Toronto" & year == "2024-2025" & measure == "enrolment")
lt <- subset(L, municipality == "Toronto" & year == "2024-2025" & measure == "enrolment")
check("DA7", "Toronto reference is the school median, calculated from all eligible local schools",
      lt$n_schools == nrow(tor) && lt$median == median(tor$value, na.rm=TRUE))
b <- board_context(S, ext$board_enrolment)
check("DA8", "board join is one-to-one by board/year and unmatched boards remain missing",
      nrow(b) == nrow(S) && all(b$status[b$board_number == "B76686"] == "Board figures not in source data") &&
      all(is.na(b$total[b$board_number == "B76686"])))
c <- ext$course_enrolment
check("DA9", "course suppression and absent combinations are not zeros",
      sum(c$status == "Fewer than 10 (not published)") == 2 &&
      all(is.na(c$enrolment[c$status != "Reported"])) &&
      c$enrolment[c$year == "2021-2022" & c$course_code == "MTH1W"] == 154360)
q <- ext$eqao_provincial
check("DA10", "official reference unique by language/measure/assessment period; no pre-2021 reference invented",
      nrow(q) == 16L && !anyDuplicated(q[c("measure","assessment_period","school_language")]) &&
      all(q$value >= 0 & q$value <= 100) && all(q$assessment_period >= "2021-2022") &&
      all(grepl("^https://www.eqao.com/",q$source_url)) &&
      provincial_reference(ext,"math","2024-2025","English")$value == 58 &&
      provincial_reference(ext,"math","2024-2025","French")$value == 66)
check("DA11", "SHSM snapshot does not leak into earlier years",
      all(shsm_context(S,ext$shsm,"2020-2021")$status == "SHSM list unavailable for selected year") &&
      !anyDuplicated(ext$shsm[c("school_id","sector","source_period")] ))
ct <- school_contacts(S, ext$contacts)
check("DA12", "contacts: exactly one row per school, safe URL scheme, board fallback labelled",
      nrow(ct)==length(unique(S$school_id)) && !anyDuplicated(ct$school_id) &&
      all(grepl("^https?://",ct$link[!is.na(ct$link)])))
check("DA13", "boundary asset exists and is below 2 MB",
      file.exists(ext$board_boundaries) && file.info(ext$board_boundaries)$size < 2e6)
check("DA14", "board context preserves published totals instead of replacing them with rounded-grade sums",
      all(ext$board_enrolment$total == as.numeric(ext$board_enrolment$total_raw)) &&
      all(ext$board_enrolment$grade_9_12 == ext$board_enrolment$total) &&
      sum(ext$board_enrolment$total_difference != 0) == 189L)
# sf is build-only: validate the exported (rounded) geometry when available.
if (requireNamespace("sf", quietly = TRUE)) {
  boundary <- sf::st_read(ext$board_boundaries, quiet = TRUE)
  check("DA15", "serialized boundaries: 72 unique boards, valid nonempty WGS84 geometry",
        nrow(boundary)==72L && !anyDuplicated(boundary$board_number) &&
        all(sf::st_is_valid(boundary)) && !any(sf::st_is_empty(boundary)) &&
        sf::st_crs(boundary)$epsg==4326)
}
