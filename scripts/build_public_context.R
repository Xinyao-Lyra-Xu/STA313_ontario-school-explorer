# Rscript scripts/build_public_context.R [download-directory]
# All web access happens here, never at app startup. Reuse downloaded snapshots.
suppressPackageStartupMessages({library(readr); library(dplyr)})
args <- commandArgs(TRUE)
input <- if (length(args)) args[1] else file.path(tempdir(), "ose-public-data")
dir.create(input, recursive = TRUE, showWarnings = FALSE)
manifest <- read_csv("data/external_sources.csv", show_col_types = FALSE)
for (i in seq_len(nrow(manifest))) {
  dest <- file.path(input, manifest$filename[i])
  if (!file.exists(dest)) download.file(manifest$url[i], dest, mode = "wb")
}
chars <- cols(.default = col_character())
shsm <- read_csv(file.path(input, "shsm.csv"), col_types = chars, progress = FALSE) |>
  transmute(school_id = trimws(MIDENT), sector = trimws(Sector),
            school_name_source = `School Name`, school_language = Language,
            source_period = "2024-2025") |> distinct()
stopifnot(!anyDuplicated(shsm[c("school_id", "sector", "source_period")]))
write_csv(shsm, "data/shsm.csv", na = "")
safe_url <- function(x) {
  x <- trimws(x)
  x[is.na(x) | x %in% c("", "NA", "N/A")] <- NA_character_
  x <- ifelse(!is.na(x) & grepl("^www\\.", x), paste0("https://", x), x)
  x[!is.na(x) & !grepl("^https?://[^[:space:]]+$", x)] <- NA_character_
  x
}
boards <- read_csv(file.path(input, "board_contacts.csv"), col_types = chars, locale = locale(encoding = "Windows-1252"), progress = FALSE) |>
  transmute(board_number = `Board Number`, fallback_board_website = safe_url(Website)) |> distinct()
stopifnot(!anyDuplicated(boards$board_number))
contacts <- read_delim(file.path(input, "contacts.txt"), delim = "|", col_types = chars, progress = FALSE) |>
  transmute(school_id = `School Number`, board_number = `Board Number`,
            phone = Phone, website = safe_url(Website), board_website = safe_url(`Board Website`)) |>
  left_join(boards, by = "board_number") |>
  mutate(board_website = coalesce(board_website, fallback_board_website),
         source_period = "2026-11", website_status = ifelse(is.na(website),
           "School website not in source data", "Reported")) |>
  select(-fallback_board_website)
stopifnot(!anyDuplicated(contacts$school_id))
write_csv(contacts, "data/contacts.csv", na = "")
write_csv(boards |> rename(board_website = fallback_board_website), "data/board_contacts.csv", na = "")
cat("SHSM rows:", nrow(shsm), "Contact rows:", nrow(contacts), "\n")
