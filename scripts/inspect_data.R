# scripts/inspect_data.R
# Stage 1: inspect data/ont-school-demo-info.csv before building the app.
# Base R only (no package dependencies). Run from the repo root:
#   Rscript scripts/inspect_data.R
# Findings are summarised by hand in docs/DATA_NOTES.md.

path <- file.path("data", "ont-school-demo-info.csv")
# Read everything as character so non-numeric status codes are not silently
# coerced to NA.
raw <- read.csv(path, colClasses = "character", na.strings = character(0),
                check.names = FALSE, encoding = "UTF-8")

hr <- function(title) cat("\n==== ", title, " ====\n", sep = "")
num <- function(x) suppressWarnings(as.numeric(x))

# ---- 1. Schema -------------------------------------------------------------
hr("1. Dimensions")
cat("Rows:", nrow(raw), " Columns:", ncol(raw), "\n")

# Infer a type per column: numeric if every non-blank, non-"NA" value parses.
is_num_like <- function(x) {
  v <- x[!(x %in% c("", "NA"))]
  length(v) > 0 && all(!is.na(num(v)))
}
hr("1. Columns (inferred type, # blank, # 'NA', # distinct)")
for (nm in names(raw)) {
  x <- raw[[nm]]
  cat(sprintf("%-85s %-9s blank=%-6d NA=%-6d distinct=%d\n", nm,
              if (is_num_like(x)) "numeric" else "character",
              sum(x == ""), sum(x == "NA"), length(unique(x))))
}

# ---- 2. Identifier and year ------------------------------------------------
hr("2. Identifier / year")
cat("Distinct school_number:", length(unique(raw$school_number)), "\n")
cat("Distinct board_number+school_number:",
    nrow(unique(raw[c("board_number", "school_number")])), "\n")
cat("Duplicate (school_number, year) rows:",
    sum(duplicated(raw[c("school_number", "year")])), "\n")
cat("Years and row counts:\n"); print(table(raw$year))

# ---- 3. Categorical fields --------------------------------------------------
hr("3. Categorical values")
for (nm in c("board_type", "school_type", "school_special_condition_code",
             "school_level", "school_language")) {
  cat("\n--", nm, "\n"); print(sort(table(raw[[nm]]), decreasing = TRUE))
}
cat("\n-- grade_range (top 40)\n")
print(head(sort(table(raw$grade_range), decreasing = TRUE), 40))
cat("\nDistinct municipality:", length(unique(raw$municipality)),
    " Distinct city:", length(unique(raw$city)), "\n")
cat("municipality values containing 'Toronto':\n")
print(table(raw$municipality[grepl("Toronto", raw$municipality)]))

# ---- 7. Grade-9 secondary filter -------------------------------------------
hr("7. Secondary schools offering Grade 9")
# Parse the lower/upper grade from grade_range (e.g. "9-12", "7-12", "JK-12").
grade_num <- function(g) {
  g <- toupper(trimws(g))
  ifelse(g == "JK", -1, ifelse(g %in% c("K", "SK"), 0, num(g)))
}
parts <- strsplit(raw$grade_range, "-", fixed = TRUE)
first <- vapply(parts, function(p) if (length(p)) p[1] else NA_character_, "")
last  <- vapply(parts, function(p) if (length(p)) p[length(p)] else NA_character_, "")
lo <- grade_num(first); hi <- grade_num(last)
offers9 <- !is.na(lo) & !is.na(hi) & lo <= 9 & hi >= 9
cat("Unparseable grade_range values:\n")
print(table(raw$grade_range[is.na(lo) | is.na(hi)]))
cat("\nschool_level x offers Grade 9:\n")
print(table(raw$school_level, offers9, useNA = "ifany"))
g9 <- raw[raw$school_level == "Secondary" & offers9, ]
cat("\nSecondary & offers Grade 9 rows:", nrow(g9),
    " distinct schools:", length(unique(g9$school_number)), "\n")
cat("Rows per year:\n"); print(table(g9$year))
cat("\ngrade_range among these:\n"); print(sort(table(g9$grade_range), decreasing = TRUE))
cat("\nSecondary rows NOT offering Grade 9 (grade_range):\n")
print(table(raw$grade_range[raw$school_level == "Secondary" & !offers9]))
cat("\nNon-secondary rows that DO include Grade 9 (level x grade_range):\n")
print(table(raw$school_level[raw$school_level != "Secondary" & offers9],
            raw$grade_range[raw$school_level != "Secondary" & offers9]))
cat("\nschool_special_condition_code among G9 secondary:\n")
print(sort(table(g9$school_special_condition_code), decreasing = TRUE))

# ---- 4. Coordinates ----------------------------------------------------------
hr("4. Coordinates (Grade-9 secondary rows)")
lat <- num(g9$latitude); lon <- num(g9$longitude)
# Generous Ontario bounding box: lat 41.6-57, lon -95.2 to -74.3
valid <- !is.na(lat) & !is.na(lon) & lat > 41.6 & lat < 57 & lon > -95.2 & lon < -74.3
cat("Non-numeric latitude codes:\n"); print(table(g9$latitude[is.na(lat)]))
cat("Valid coordinates:", sum(valid), "/", nrow(g9),
    sprintf("(%.1f%%)\n", 100 * mean(valid)))
cat("Numeric but outside Ontario box:", sum(!is.na(lat) & !is.na(lon) & !valid), "\n")
cat("Valid % by year:\n"); print(round(100 * tapply(valid, g9$year, mean), 1))

# ---- Enrolment ---------------------------------------------------------------
hr("Enrolment (Grade-9 secondary rows)")
en <- num(g9$enrolment)
cat("Non-numeric enrolment codes:\n"); print(table(g9$enrolment[is.na(en)], useNA = "ifany"))
cat("Summary of numeric enrolment:\n"); print(summary(en))
cat("Values divisible by 10 (rounding check):", sum(en %% 10 == 0, na.rm = TRUE),
    "/", sum(!is.na(en)), "\n")

# ---- 5/6. Assessment and percentage columns ----------------------------------
hr("5/6. Percentage columns: value codes by year (Grade-9 secondary rows)")
pct_cols <- grep("^percentage_", names(raw), value = TRUE)
for (nm in pct_cols) {
  x <- g9[[nm]]
  code <- ifelse(x == "", "<blank>", ifelse(is.na(num(x)), x, "<number>"))
  cat("\n--", nm, "\n"); print(table(g9$year, code))
}
hr("6. Non-numeric codes across ALL rows (percentage, enrolment, coordinate cols)")
chk <- c(pct_cols, "enrolment", "latitude", "longitude")
codes <- unlist(lapply(chk, function(nm) { x <- raw[[nm]]; x[is.na(num(x))] }))
print(sort(table(ifelse(codes == "", "<blank>", codes)), decreasing = TRUE))

asmt <- c(
  acad   = "percentage_of_grade_9_students_achieving_the_provincial_standard_in_academic_mathematics",
  appl   = "percentage_of_grade_9_students_achieving_the_provincial_standard_in_applied_mathematics",
  math   = "percentage_of_grade_9_students_achieving_the_provincial_standard_in_mathematics",
  osslt  = "percentage_of_students_that_passed_the_grade_10_osslt_on_their_first_attempt")
hr("Numeric range of G9 assessment columns")
for (k in names(asmt)) {
  v <- num(g9[[asmt[k]]])
  cat(sprintf("%-6s ", k)); print(summary(v))
  cat("       share integer:", round(mean(v == round(v), na.rm = TRUE), 3),
      " share multiple of 10:", round(mean(v %% 10 == 0, na.rm = TRUE), 3), "\n")
}

# ---- 8. Carried-forward values -----------------------------------------------
hr("8. Identical values in consecutive record years (same school)")
years <- sort(unique(g9$year))
same_rate <- function(col) {
  for (i in seq_along(years)[-1]) {
    a <- g9[g9$year == years[i - 1], c("school_number", col)]
    b <- g9[g9$year == years[i], c("school_number", col)]
    m <- merge(a, b, by = "school_number")
    va <- num(m[[2]]); vb <- num(m[[3]])
    both <- !is.na(va) & !is.na(vb)
    cat(sprintf("  %s -> %s: both numeric = %4d, identical = %4d (%s)\n",
                years[i - 1], years[i], sum(both), sum(va[both] == vb[both]),
                if (sum(both)) sprintf("%.0f%%", 100 * mean(va[both] == vb[both])) else "-"))
  }
}
for (k in names(asmt)) { cat("\n--", k, "\n"); same_rate(asmt[[k]]) }
cat("\n-- enrolment (baseline)\n"); same_rate("enrolment")

# ---- 8b. Proportion-scale cells and the proposed cell-level rescale ------------
hr("8b. Proportion-scale cells (proposed rescale rule, DATA_NOTES s.8)")
# Rule: non-integer in (0,1) -> x100; exact 1 -> 100 when the same
# (year, board, column) group contains proportion-style values.
rescale <- function(col) {
  v <- num(g9[[col]])
  frac <- !is.na(v) & v > 0 & v < 1 & v != round(v)
  grp <- paste(g9$year, g9$board_number)
  one100 <- !is.na(v) & v == 1 & grp %in% grp[frac]
  out <- v; out[frac] <- round(v[frac] * 100); out[one100] <- 100
  list(v = out, changed = frac | one100, one100 = one100)
}
R <- lapply(asmt, rescale)
cat("Cells changed, by year x measure:\n")
print(sapply(R, function(r) tapply(r$changed, g9$year, sum)))
cat("Total changed:", sum(sapply(R, function(r) sum(r$changed))),
    "  of which exact 1 -> 100:", sum(sapply(R, function(r) sum(r$one100))), "\n")
cat("Rows mixing proportion-style and >1 values across percentage columns:",
    sum(apply(sapply(pct_cols, function(nm) num(g9[[nm]])), 1, function(r) {
      r <- r[!is.na(r)]; any(r > 0 & r < 1 & r != round(r)) && any(r > 1) })), "\n")

hr("8c. Identical consecutive values AFTER rescale")
for (k in names(asmt)) {
  cat("\n--", k, "\n")
  for (i in seq_along(years)[-1]) {
    d <- data.frame(s = g9$school_number, v = R[[k]]$v)
    m <- merge(d[g9$year == years[i - 1], ], d[g9$year == years[i], ], by = "s")
    both <- !is.na(m$v.x) & !is.na(m$v.y)
    if (sum(both)) cat(sprintf("  %s -> %s: identical %d / %d (%.0f%%)\n", years[i - 1], years[i],
                               sum(m$v.x[both] == m$v.y[both]), sum(both),
                               100 * mean(m$v.x[both] == m$v.y[both])))
  }
}

# ---- 10. Municipality naming ---------------------------------------------------
hr("10. Municipality naming")
cat("G9 rows whose municipality contains a comma, by year:\n")
print(table(g9$year, grepl(",", g9$municipality)))
cat("G9 rows with municipality 'NA', by year:\n"); print(table(g9$year[g9$municipality == "NA"]))
cat("Schools whose municipality text changes across years:",
    sum(tapply(g9$municipality, g9$school_number, function(x) length(unique(x))) > 1), "\n")
before_comma <- trimws(sub(",.*$", "", g9$municipality))
for (y in years) {
  d <- unique(data.frame(m = g9$municipality, s = before_comma)[g9$year == y, ])
  col <- d[d$s %in% d$s[duplicated(d$s)], ]
  if (nrow(col)) { cat("Collisions after taking text before first comma,", y, ":\n"); print(col, row.names = FALSE) }
}
h <- g9[grepl("^Hamilton", g9$municipality), ]
cat("\nHamilton-labelled G9 rows: municipality x year\n"); print(table(h$municipality, h$year))
cat("Coordinate range of 'Hamilton, Township of' rows: lat",
    range(num(h$latitude[h$municipality == "Hamilton, Township of"]), na.rm = TRUE), " lon",
    range(num(h$longitude[h$municipality == "Hamilton, Township of"]), na.rm = TRUE), "\n")
cat("Cities of 'Hamilton, Township of' rows:\n")
print(table(h$city[h$municipality == "Hamilton, Township of"]))

# ---- Co-located schools ---------------------------------------------------------
hr("Co-located schools (identical coordinates)")
latest <- max(years)
l <- g9[g9$year == latest & g9$latitude != "NA", ]
key <- paste(l$latitude, l$longitude)
cat("G9 schools in", latest, "sharing exact coordinates with another:",
    sum(duplicated(key) | duplicated(key, fromLast = TRUE)), "\n")

# ---- Default municipality / filter values -------------------------------------
hr("Default municipality and filter values")
cat("Latest record year:", latest, "\n")
tor <- g9[g9$year == latest & g9$municipality == "Toronto", ]
cat("Toronto G9 secondary schools in", latest, ":", length(unique(tor$school_number)), "\n")
cat("Top municipalities by G9 schools in", latest, ":\n")
print(head(sort(table(g9$municipality[g9$year == latest]), decreasing = TRUE), 10))
cat("Municipalities with G9 schools in", latest, ":",
    length(unique(g9$municipality[g9$year == latest])), "\n")
cat("\nschool_type x school_language in", latest, ":\n")
print(table(g9$school_type[g9$year == latest], g9$school_language[g9$year == latest]))
