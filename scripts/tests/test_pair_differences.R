# Pure helper regression checks; run from the repository root:
# Rscript scripts/tests/test_pair_differences.R
source('R/server_compare.R')
row <- function(values, unit = '%') list(unit = unit, selected = data.frame(
  school_name = c('School A', 'School B', 'School C')[seq_along(values)], value = values))
stopifnot(
  identical(compare_pair_differences(row(c(60, 70))),
    'School B: 10 percentage points higher than School A.'),
  identical(compare_pair_differences(row(c(70, 60))),
    'School B: 10 percentage points lower than School A.'),
  identical(compare_pair_differences(row(c(500, 650), 'students')),
    'School B: 150 students higher than School A.'),
  grepl('same published value', compare_pair_differences(row(c(60.01, 60.04)))),
  grepl('unavailable', compare_pair_differences(row(c(NA_real_, 70)))),
  grepl('unavailable', compare_pair_differences(row(c(Inf, 70)))),
  grepl('10 percentage points', compare_pair_differences(row(c(0, 10)))),
  length(compare_pair_differences(row(c(60, 70, NA_real_)))) == 3L,
  sum(grepl('unavailable', compare_pair_differences(row(c(60, 70, NA_real_))))) == 2L,
  length(compare_pair_differences(row(60))) == 0L
)
cat('Pair differences: passed\n')

assessment <- function(languages = c('English', 'English'), periods = c('2024-2025', '2024-2025')) {
  r <- row(c(60, 70)); r$group <- 'Results'
  r$selected$school_language <- languages
  r$selected$assessment_period <- periods
  r
}
stopifnot(
  grepl('10 percentage points', compare_pair_differences(assessment())),
  grepl('no direct gap', compare_pair_differences(assessment(c('English', 'French')))),
  grepl('no direct gap', compare_pair_differences(assessment(c('English', NA_character_)))),
  grepl('no direct gap', compare_pair_differences(assessment(periods = c('2023-2024', '2024-2025')))),
  grepl('no direct gap', compare_pair_differences(assessment(periods = c('2024-2025', NA_character_)))),
  grepl('recent assessment', compare_difference_question('math', row(c(NA_real_, 70))$selected)),
  grepl('current enrolment', compare_difference_question('enrolment', row(c(NA_real_, 70), 'students')$selected))
)
cat('Assessment comparability and missing-data questions: passed\n')
stopifnot(
  grepl('equal at displayed precision', compare_difference_question('math', row(c(60.01, 60.04))$selected)),
  grepl('class sizes', compare_difference_question('enrolment', row(c(500, 500), 'students')$selected))
)
cat('Equal-value question checks: passed\n')
