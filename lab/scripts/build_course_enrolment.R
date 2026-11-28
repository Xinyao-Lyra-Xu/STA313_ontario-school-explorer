# lab/scripts/build_course_enrolment.R
# Builds lab/data/grade9_math_course_enrolment.csv, the only course data the lab reads.
#
# Source: Ontario Ministry of Education, secondary school course enrolment, 2011-12 to
# 2024-25 (course-provided open data file `ont-school-enrlmnt-secondary-courses.csv`,
# Open Government Licence - Ontario). The full file is not committed (it is in the
# repository's .gitignore); this script keeps only the three Grade 9 math courses:
#   MPM1D  Principles of Mathematics (Academic)
#   MFM1P  Foundations of Mathematics (Applied)
#   MTH1W  Mathematics, Grade 9 (destreamed, from 2021-22)
# Counts shown as "<10" in the source are kept as NA with status
# "Fewer than 10 (not published)", never 0.
#
# Usage, from the repository root:
#   Rscript lab/scripts/build_course_enrolment.R [path/to/ont-school-enrlmnt-secondary-courses.csv]

args <- commandArgs(TRUE)
src <- if (length(args)) args[1] else file.path("data", "ont-school-enrlmnt-secondary-courses.csv")
if (!file.exists(src)) stop("Course enrolment file not found: ", src)
raw <- utils::read.csv(src, colClasses = "character", check.names = FALSE)
keep <- raw[raw$course_code %in% c("MPM1D", "MFM1P", "MTH1W"), ]
lab_of <- c(MPM1D = "Academic (MPM1D)", MFM1P = "Applied (MFM1P)", MTH1W = "Destreamed (MTH1W)")
out <- data.frame(
  year = keep$year, course_code = keep$course_code, course = unname(lab_of[keep$course_code]),
  enrolment = suppressWarnings(as.numeric(keep$enrolment)),
  status = ifelse(keep$enrolment == "<10", "Fewer than 10 (not published)", "Published"),
  stringsAsFactors = FALSE)
out <- out[order(out$year, out$course_code), ]
utils::write.csv(out, file.path("lab", "data", "grade9_math_course_enrolment.csv"), row.names = FALSE)
cat(nrow(out), "rows written to lab/data/grade9_math_course_enrolment.csv\n")
