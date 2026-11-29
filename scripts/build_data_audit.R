# Rebuild Module A coverage and join diagnostics from committed assets.
source("R/data_processing.R"); source("R/data_external.R")
D <- load_school_data(); E <- load_external_data(); S <- D$schools
dir.create("data/audit", showWarnings = FALSE)
write_csv(D$population |> group_by(year, measure) |>
  summarise(n_schools=n(), n_reported=sum(status == "Reported"), n_missing=sum(is.na(value)),
            converted=sum(scale_corrected), ambiguous=sum(scale_ambiguous), .groups="drop"),
  "data/audit/population_coverage.csv")
keys <- S |> distinct(year, board_number, board_name)
matched <- keys |> left_join(E$board_enrolment |> select(board_number,year,status),by=c("board_number","year"))
write_csv(matched |> group_by(year) |> summarise(n_boards=n(), n_matched=sum(!is.na(status)), .groups="drop"),
          "data/audit/board_coverage.csv")
write_csv(matched |> filter(is.na(status)), "data/audit/unmatched_boards.csv",na="")
latest <- S |> filter(year == max(year))
write_csv(E$shsm |> distinct(school_id,school_name_source) |> anti_join(latest,by="school_id"),
          "data/audit/unmatched_shsm.csv")
write_csv(latest |> anti_join(E$contacts,by="school_id") |> select(school_id,school_name,board_number),
          "data/audit/unmatched_contacts.csv")
write_csv(D$enrolment_series |> group_by(year,status) |> summarise(n=n(),.groups="drop"),
          "data/audit/enrolment_coverage.csv")
write_csv(E$board_enrolment |> filter(total_difference != 0) |>
  select(board_number, year, grade_sum, total, total_difference),
  "data/audit/board_total_differences.csv")
cat("Audit tables saved in data/audit\n")
