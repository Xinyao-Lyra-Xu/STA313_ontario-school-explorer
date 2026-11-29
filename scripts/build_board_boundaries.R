# Dev-only dependency: sf. No spatial packages required at app startup.
# Rscript scripts/build_board_boundaries.R [source ZIP]
suppressPackageStartupMessages({library(sf); library(dplyr)})
args <- commandArgs(TRUE)
zip <- if (length(args)) args[1] else tempfile(fileext = ".zip")
if (!file.exists(zip)) download.file(
  "https://ws.gisetl.lrc.gov.on.ca/fmedatadownload/Packages/SchoolBoardBoundaries.zip", zip, mode = "wb")
folder <- tempfile("boards-"); dir.create(folder); unzip(zip, exdir = folder)
files <- list.files(folder, pattern = "\\.shp$", recursive = TRUE, full.names = TRUE)
stopifnot(length(files) == 4L)
x <- bind_rows(lapply(files, function(f) {
  st_read(f, quiet = TRUE) |> select(board_number = BOARD_NUM, board_name = BOARD_NAME,
                                    board_type = TYPE, school_language = LANGUAGE)
}))
stopifnot(!anyDuplicated(x$board_number), !anyNA(x$board_number))
# Source metadata explicitly describes 2015-16 boundaries. Do not call these current
# attendance/catchment areas or use them to decide admission eligibility.
x$source_period <- "2015-2016"
x <- st_make_valid(st_transform(x, 3347))
x <- st_simplify(x, dTolerance = 250, preserveTopology = TRUE) |> st_transform(4326)
stopifnot(all(st_is_valid(x)), !any(st_is_empty(x)))
st_write(x, "data/board_boundaries.geojson", driver = "GeoJSON", delete_dsn = file.exists("data/board_boundaries.geojson"),
         layer_options = "COORDINATE_PRECISION=7", quiet = TRUE)
written <- st_read("data/board_boundaries.geojson", quiet = TRUE)
stopifnot(file.info("data/board_boundaries.geojson")$size < 2e6,
          all(st_is_valid(written)), !any(st_is_empty(written)))
cat(nrow(x), "boards;", file.info("data/board_boundaries.geojson")$size, "bytes\n")
