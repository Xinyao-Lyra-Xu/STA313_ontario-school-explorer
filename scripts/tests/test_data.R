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

cat("\n== Additive missing-reason metadata ==\n")
allowed_reasons <- c('reported','not_reported','privacy_withheld','not_applicable',
                     'unmatched','ambiguous','invalid','absent_record')
for (key in c('assessments','population','enrolment_series','local_context')) {
  x <- D[[key]]
  check('MR1',paste(key,'has complete reason codes and notes only for unavailable values'),
    all(x$missing_reason %in% allowed_reasons) &&
    all(is.na(x$missing_note[x$missing_reason=='reported'])) &&
    !anyNA(x$missing_note[x$missing_reason!='reported']) &&
    all(nzchar(x$missing_note[x$missing_reason!='reported'])))
}
check('MR2','real enrolment SP and NA retain distinct evidence-based explanations',
  all(S$enrolment_missing_reason[S$enrolment_source_code %in% 'SP']=='privacy_withheld') &&
  all(S$enrolment_missing_reason[S$enrolment_source_code %in% 'NA']=='not_reported') &&
  all(grepl('board did not provide',S$enrolment_missing_note[S$enrolment_source_code %in% 'NA'])))
check('MR2','raw population NA is not assumed to be privacy suppression',
  all(P$missing_reason[P$raw_value %in% 'NA']=='not_reported') &&
  all(P$missing_reason[is.finite(P$value) & P$value==0]=='reported'))
em <- enrolment_missing_metadata(c(0,NA,NA,NA,NA,-1,Inf),
  c(STATUS_REPORTED,rep(STATUS_NOT_REPORTED,4),STATUS_REPORTED,STATUS_REPORTED),
  c('0','SP','NA','<10','broken','-1','Inf'))
check('MR3','enrolment fixture: real zero, SP, NA, <10 and malformed/range-invalid inputs',
  identical(em$missing_reason,c('reported','privacy_withheld','not_reported','privacy_withheld','invalid','invalid','invalid')))
pr <- tibble(school_number=as.character(1:9),year=rep('fixture',9))
for(col in POPULATION_MEASURES) pr[[col]] <- c('NA','<10','0','broken','125','1','.2','35','SP')
pf <- build_population(pr); pf <- pf[pf$measure=='first_language_not_english', ]
check('MR3','population fixture preserves raw strings, ambiguous one, real zero and unknown SP',
  identical(pf$raw_value,pr[[POPULATION_MEASURES[[1]]]]) &&
  identical(pf$missing_reason,c('not_reported','privacy_withheld','reported','invalid','invalid','ambiguous','reported','reported','not_reported')) &&
  pf$value[3]==0 && pf$value[7]==20 && is.na(pf$value[6]))
check('MR3','structural and ambiguous statuses override numeric parsing; empty metadata stays empty',
  identical(missing_metadata(c(NA,NA,0),c(STATUS_NA_STRUCT,STATUS_AMBIGUOUS,STATUS_REPORTED))$missing_reason,
    c('not_applicable','ambiguous','reported')) && nrow(missing_metadata(numeric(),character()))==0)
ef <- tibble(school_id=c('A','A','A','B','B','C'),year=c('2020-2021','2021-2022','2023-2024','2020-2021','2021-2022','2022-2023'),
  enrolment_value=c(100,NA,200,0,10,50),enrolment_status=c(STATUS_REPORTED,STATUS_NOT_REPORTED,rep(STATUS_REPORTED,4)),
  enrolment_source_code=c(NA,'SP',NA,NA,NA,NA))
es <- build_enrolment_series(ef)
check('MR4','completed absent records differ from privacy withholding and nonpositive baselines',
  es$missing_reason[es$school_id=='A' & es$year=='2022-2023']=='absent_record' &&
  es$change_missing_reason[es$school_id=='A' & es$year=='2021-2022']=='privacy_withheld' &&
  es$change_missing_reason[es$school_id=='A' & es$year=='2023-2024']=='absent_record' &&
  es$change_missing_reason[es$school_id=='B' & es$year=='2021-2022']=='not_applicable')
for (measure in c('enrolment','special_education','math')) {
  lc <- D$local_context[D$local_context$measure==measure, ]
  src <- switch(measure,enrolment=E,special_education=P[P$measure==measure, ],math=A[A$measure==measure, ])
  idx <- match(paste(lc$school_id,lc$year),paste(src$school_id,src$year))
  check('MR5',paste(measure,'reason and note propagate by school/year without reinterpretation'),
    identical(lc$missing_reason,src$missing_reason[idx]) && identical(lc$missing_note,src$missing_note[idx]))
}
raw_fixture <- read_csv(DATA_PATH,col_types=cols(.default=col_character()),na=character(0),progress=FALSE)
raw_fixture <- raw_fixture[raw_fixture$school_number=='890227' & raw_fixture$year %in% c('2018-2019','2019-2020','2020-2021','2024-2025'), ]
raw_fixture[[MEASURES[['math_academic']]]] <- rep('NA',nrow(raw_fixture))
raw_fixture[[MEASURES[['math_academic']]]][raw_fixture$year=='2018-2019'] <- '<10'
raw_fixture[[MEASURES[['math_academic']]]][raw_fixture$year=='2019-2020'] <- '90'
raw_fixture[[MEASURES[['math_academic']]]][raw_fixture$year=='2020-2021'] <- 'broken'
fixture_path <- tempfile(fileext='.csv');write_csv(raw_fixture,fixture_path,na='')
carried <- load_school_data(fixture_path)$assessments;unlink(fixture_path)
ca <- carried[carried$measure=='math_academic' & carried$year=='2019-2020', ]
cb <- carried[carried$measure=='math_academic' & carried$year=='2020-2021', ]
check('MR6','carried causes use the effective base raw input while original record raw is retained',
  ca$source_raw_value=='90' && ca$raw_value==90 && ca$effective_source_raw_value=='<10' &&
  ca$missing_reason=='privacy_withheld' && cb$source_raw_value=='broken' &&
  cb$missing_reason=='privacy_withheld' && ca$assessment_period=='2018-2019')
bk <- tibble(school_id=c('matched-missing','unknown-board','missing-year'),year=c('2024-2025','2024-2025','2023-2024'),board_number=c('B1','UNKNOWN','B1'))
br <- tibble(board_number='B1',year='2024-2025',total=NA_real_,status=STATUS_NOT_REPORTED)
bj <- board_context(bk,br)
check('MR7','actual board join distinguishes matched missing total, unmatched ID, absent year and absent file',
  identical(bj$missing_reason,c('not_reported','unmatched','absent_record')) &&
  all(board_context(bk,NULL)$missing_reason=='source_unavailable') && all(is.na(bj$total)))
check('MR7','provincial no-match remains zero rows and missing source remains NULL',
  nrow(provincial_reference(ext,'math','1900-1901','English'))==0 &&
  is.null(provincial_reference(list(eqao_provincial=NULL),'math','2024-2025','English')))
fr_raw <- read_csv('data/fraser_rankings.csv',col_types=cols(.default=col_character()),na='',progress=FALSE)
check('MR8','Fraser unverified school IDs are identity matches, not missing published ratings',
  nrow(fr_raw)==747 && sum(is.na(fr_raw$school_id))==157 &&
  all(is.finite(as.numeric(fr_raw$rating))))
