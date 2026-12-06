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
