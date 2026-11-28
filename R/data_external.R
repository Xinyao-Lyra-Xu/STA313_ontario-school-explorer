# R/data_external.R
# Data beyond the main school file. load_external_data() returns one named slot per
# planned source, so modules can test is.null(data$external$<slot>) and show an empty or
# limited state until the data exists. Every slot is NULL today. When a source lands,
# fill its slot here, keep the shape documented below, and record the source (URL, access
# date, licence, row counts, join diagnostics) in docs/DATA_NOTES.md (section 14).
#
# Planned slots (shapes are the target contract, not yet built):
#   eqao_provincial   data frame: measure ("math", "osslt"), assessment_period ("2021-2022"),
#                     value (% province-wide), source_url. From EQAO's official releases;
#                     never a mean of school rows.
#   board_enrolment   data frame: board_number, year, grade_9_12, total, status. Board-wide
#                     totals from the course-provided ont-school-enrlmnt-secondary.csv;
#                     never a school's own figure.
#   course_enrolment  data frame: year, course_code (MPM1D, MFM1P, MTH1W), enrolment,
#                     status ("<10" kept as "Fewer than 10 (not published)", never 0).
#   shsm              data frame: school_id, sector. Specialist High Skills Major program
#                     list (Ontario Data Catalogue, OGL-Ontario).
#   contacts          data frame: school_id, phone, website, board_website (columns as the
#                     source provides them; missing stays NA).
#   board_boundaries  sf object or GeoJSON path: board_number, board_name, geometry
#                     (simplified, under 2 MB).

EXTERNAL_SLOTS <- c("eqao_provincial", "board_enrolment", "course_enrolment",
                    "shsm", "contacts", "board_boundaries")

load_external_data <- function() {
  setNames(vector("list", length(EXTERNAL_SLOTS)), EXTERNAL_SLOTS)
}
