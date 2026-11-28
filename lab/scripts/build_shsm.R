# lab/scripts/build_shsm.R
# Builds lab/data/shsm_program_list.csv, the SHSM data the Systems & pathways tab reads.
#
# Source: Ontario Data Catalogue, "Specialist High Skills Major (SHSM) Program List",
# 2025-26 English CSV (shsm_2025-26_program_list_en.csv, last updated 2026-02-24),
# https://data.ontario.ca/dataset/specialist-high-skills-major-shsm-program-list
# Licence: Open Government Licence - Ontario. Downloaded 2026-11-28.
# One row per school x sector. Kept columns: MIDENT (6-digit school number, the join key
# to the school data), school, board, sector, language of the program and how many years
# it has run. Values are kept as published (names trimmed); nothing is added. Some French
# school names are mis-encoded in the source itself (e.g. "…SAC MËre-Teresa"), so the lab
# never displays School_Name or Board_Name from this file: it shows names from the
# ministry school data, joined on MIDENT.
#
# Usage, from the repository root:
#   Rscript lab/scripts/build_shsm.R path/to/shsm_2025-26_program_list_en.csv

args <- commandArgs(TRUE)
if (!length(args) || !file.exists(args[1])) stop("Give the path to shsm_2025-26_program_list_en.csv")
raw <- utils::read.csv(args[1], colClasses = "character", check.names = FALSE, fileEncoding = "UTF-8-BOM")
need <- c("MIDENT", "School_Name", "Board_Name", "Sector", "Language", "Age_of_Program_in_25-26")
miss <- setdiff(need, names(raw))
if (length(miss)) stop("Columns missing from the source file: ", paste(miss, collapse = ", "))
out <- data.frame(MIDENT = trimws(raw$MIDENT), School_Name = trimws(raw$School_Name),
                  Board_Name = trimws(raw$Board_Name), Sector = trimws(raw$Sector),
                  Language = trimws(raw$Language), program_years = trimws(raw[["Age_of_Program_in_25-26"]]),
                  stringsAsFactors = FALSE)
if (any(!grepl("^[0-9]{6}$", out$MIDENT))) stop("Some MIDENT values are not 6-digit numbers")
out <- out[order(out$MIDENT, out$Sector), ]
utils::write.csv(out, file.path("lab", "data", "shsm_program_list.csv"), row.names = FALSE, fileEncoding = "UTF-8")
cat(sprintf("%d rows (%d schools, %d sectors) written to lab/data/shsm_program_list.csv\n",
            nrow(out), length(unique(out$MIDENT)), length(unique(out$Sector))))
