# scripts/build_municipality_crosswalk.R
# One-off helper that (re)generates data/municipality_crosswalk.csv.
# Run from the repo root:  Rscript scripts/build_municipality_crosswalk.R
#
# The crosswalk is an explicit lookup table: original -> clean, plus a reason column.
# It is committed and reviewed by hand. The app reads the CSV; it never strips names
# with a regex at runtime. Rules used to generate it:
#   1. "Name, City of" / "Name, Township of" / ... (2021-22 onward format): keep the
#      text before the first comma.
#   2. A short list of spelling changes between the 2017-21 and 2021-25 files, mapped
#      to the 2021-25 spelling (listed in SPELLING below).
#   3. "Hamilton, Township of": relabelled to "Hamilton" ONLY because every row with
#      that label lies inside the City of Hamilton (coordinate check below and in
#      docs/DATA_NOTES.md section 10). The real Hamilton Township is in Northumberland
#      County near Cobourg (about 44.0 N, 78.2 W). data_processing.R re-checks this
#      per row, so a future row east of 79 W would not be relabelled.
#   4. Anything else: unchanged.
# The literal "NA" municipality is not mapped; those rows stay without a municipality.

raw <- read.csv(file.path("data", "ont-school-demo-info.csv"), colClasses = "character",
                na.strings = character(0), check.names = FALSE)

SPELLING <- c(
  "Bradford-West Gwillimbury"      = "Bradford West Gwillimbury",
  "Whitchurch - Stouffville"       = "Whitchurch-Stouffville",
  "Brant County"                   = "Brant",
  "Prince Edward County"           = "Prince Edward",
  "Cavan-Millbrook-North Monaghan" = "Cavan Monaghan"
)

# Coordinate guard for Hamilton (rule 3): City of Hamilton lies west of 79.5 W.
ham <- raw[raw$municipality == "Hamilton, Township of", ]
ham_lon <- suppressWarnings(as.numeric(ham$longitude))
stopifnot(all(is.na(ham_lon) | ham_lon < -79.5))

orig <- sort(setdiff(unique(raw$municipality), "NA"))
clean <- orig
reason <- rep("unchanged", length(orig))

has_comma <- grepl(",", orig)
clean[has_comma] <- trimws(sub(",.*$", "", orig[has_comma]))
reason[has_comma] <- "type suffix removed (2021-22 naming format)"

sp <- orig %in% names(SPELLING)
clean[sp] <- SPELLING[orig[sp]]
reason[sp] <- "spelling differs between 2017-21 and 2021-25 files"

hm <- orig == "Hamilton, Township of"
clean[hm] <- "Hamilton"
reason[hm] <- paste0("coordinate-verified relabel: all ", nrow(ham),
                     " rows lie in the City of Hamilton, not Hamilton Township (Northumberland); see DATA_NOTES s.10")

out <- data.frame(original = orig, clean = clean, reason = reason)
write.csv(out, file.path("data", "municipality_crosswalk.csv"), row.names = FALSE,
          fileEncoding = "UTF-8")
cat("Wrote", nrow(out), "rows to data/municipality_crosswalk.csv\n")
print(table(out$reason))
