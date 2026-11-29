# Run from repo root:
# Rscript scripts/build_course_context.R /path/to/board.csv /path/to/courses.csv
# Course-provided Ontario Ministry of Education open data; inputs are not deployed.
source("R/data_processing.R")
args <- commandArgs(TRUE)
stopifnot(length(args) == 2L)
read_chars <- function(p) read_csv(p, col_types = cols(.default = col_character()),
                                  na = character(), progress = FALSE)
boards <- read_chars(args[1])
num_cols <- c(paste0("grade_", 9:12, "_enrolment"), "total_enrolment")
board <- boards |> transmute(board_number, board_name, year,
                             across(all_of(num_cols), ~ suppressWarnings(as.numeric(.x)))) |>
  rename(grade_9 = grade_9_enrolment, grade_10 = grade_10_enrolment,
         grade_11 = grade_11_enrolment, grade_12 = grade_12_enrolment,
         total = total_enrolment) |>
  mutate(grade_sum = grade_9 + grade_10 + grade_11 + grade_12,
         grade_9_12 = total,
         total_difference = total - grade_sum,
         total_note = ifelse(!is.na(total_difference) & total_difference != 0,
           "Published total differs from sum of published grade counts", ""),
         status = ifelse(is.na(total), "Board figures not in source data", "Reported"))
# Retain each raw count and status, even if future inputs include suppression codes.
for (n in num_cols) {
  key <- sub("_enrolment$", "", n)
  board[[paste0(key, "_raw")]] <- boards[[n]]
  board[[paste0(key, "_status")]] <- ifelse(is.na(board[[key]]),
    ifelse(boards[[n]] == "<10", "Fewer than 10 (not published)", "Not reported in source data"), "Reported")
}
stopifnot(!anyDuplicated(board[c("board_number", "year")]))
write_csv(board, "data/board_enrolment.csv", na = "")
courses <- read_chars(args[2]) |> filter(course_code %in% c("MPM1D", "MFM1P", "MTH1W")) |>
  rename(raw_value = enrolment) |>
  mutate(enrolment = suppressWarnings(as.numeric(raw_value)),
         status = case_when(raw_value == "<10" ~ "Fewer than 10 (not published)",
                            !is.na(enrolment) ~ "Reported", TRUE ~ "Not reported in source data"))
stopifnot(!anyDuplicated(courses[c("year", "course_code")]))
# Explicit absent combinations are unknown, not zero registrations.
courses <- courses |> complete(year, course_code,
  fill = list(status = "Course not in source data")) |> arrange(year, course_code)
write_csv(courses, "data/course_enrolment.csv", na = "")
cat("Board rows:", nrow(board), "Course rows:", nrow(courses), "\n")
