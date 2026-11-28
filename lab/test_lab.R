# lab/test_lab.R
# Smoke test for the concept lab's core computations (no browser).
# Run from the repository root:  Rscript lab/test_lab.R
# Exits with status 1 if any check fails.

suppressMessages({
  library(shiny)
  source("R/data_processing.R"); source("R/theme.R")
  for (f in c("lab_data.R", "lab_palette.R", "landscape_engine.R", "landscape_plot.R", "tab_landscape.R",
              "tab_probe.R", "tab_timemachine.R", "tab_similar.R", "tab_story.R", "tab_systems.R"))
    source(file.path("lab", "R", f))
})

results <- character(0); failed <- 0
check <- function(id, what, ok, detail = "") {
  ok <- isTRUE(ok)
  if (!ok) failed <<- failed + 1
  line <- sprintf("%s %-6s %s %s", if (ok) "PASS" else "FAIL", id, what, detail)
  results <<- c(results, line); cat(line, "\n")
}

lab <- load_lab_data(".")
cities <- c("Toronto", "Ottawa", "Mississauga")
years <- c("2024-2025", "2019-2020")

# ---- 1. Landscape ---------------------------------------------------------------------
base_o <- list(system = "all", R = 5, h = 2, measure = "math", students = "total", demo = "low_income", diversity = "systems")
variants <- list(
  count = list(), nearest = list(), results = list(), results_osslt = list(measure = "osslt"),
  students = list(), students_avg = list(students = "average"), growth = list(), context = list(),
  context_lang = list(demo = "lang_not_english"), diversity = list(), diversity_spread = list(diversity = "spread"),
  count_ecath = list(system = "English Catholic", R = 2), results_fpub = list(system = "French public", h = 5))
min_support <- c("results", "context", "growth", "diversity_spread", "students_avg", "results_osslt", "context_lang", "results_fpub")
n_runs <- 0; errs <- character(0); mask_bad <- character(0); support_bad <- character(0); shape_bad <- character(0)
for (city in cities) for (yr in years) {
  fr <- city_frame(lab, city, yr)
  check("L0", sprintf("%s %s frame has mapped schools and a grid of at most 60 cells a side", city, yr),
        fr$ok && max(length(fr$xs), length(fr$ys)) <= GRID_N && nrow(fr$D) == length(fr$xs) * length(fr$ys))
  for (v in names(variants)) {
    id <- sub("_.*$", "", v)
    o <- modifyList(base_o, variants[[v]])
    r <- tryCatch(run_scheme(id, fr, o), error = function(e) e)
    n_runs <- n_runs + 1
    if (inherits(r, "error")) { errs <- c(errs, sprintf("%s/%s/%s: %s", city, yr, v, conditionMessage(r))); next }
    if (!identical(dim(r$z), c(length(fr$ys), length(fr$xs))) || length(r$pin_value) != nrow(fr$loc)) shape_bad <- c(shape_bad, paste(city, yr, v))
    if (any(!is.na(r$z[!r$inside]))) mask_bad <- c(mask_bad, paste(city, yr, v))
    drawn <- !is.na(r$z)
    if (v %in% min_support) {
      need <- if (v == "diversity_spread") MIN_SPREAD_SCHOOLS else MIN_KERNEL_SCHOOLS
      if (any(r$n_used[drawn] < need)) support_bad <- c(support_bad, paste(city, yr, v))
    }
    if (id == "count" && any(r$z[drawn] != r$n_used[drawn])) support_bad <- c(support_bad, paste(city, yr, v, "(count != n_used)"))
    if (id == "nearest" && any(r$n_used[drawn] != 1)) support_bad <- c(support_bad, paste(city, yr, v, "(nearest n_used)"))
    if (id == "diversity" && identical(o$diversity, "systems") && any(r$z[drawn] < 0 | r$z[drawn] > 4)) support_bad <- c(support_bad, paste(city, yr, v, "(0-4)"))
  }
}
check("L1", sprintf("every scheme and variant runs without error (%d runs: 3 cities x 2 years x %d variants)", n_runs, length(variants)),
      !length(errs), paste(head(errs, 3), collapse = "; "))
check("L2", "z and pin values have the grid's shape and one value per mapped school", !length(shape_bad), paste(head(shape_bad, 3), collapse = "; "))
check("L3", "masking: no value is drawn farther than 2.5 km from every school", !length(mask_bad), paste(head(mask_bad, 3), collapse = "; "))
check("L4", "n_used rule: kernel, growth and average-size cells use >= 3 schools, spread >= 4; count = n_used; nearest uses 1",
      !length(support_bad), paste(head(support_bad, 3), collapse = "; "))
fr19 <- city_frame(lab, "Toronto", "2019-2020")
r19 <- run_scheme("results", fr19, base_o)
check("L5", "before 2021-22 the results scheme uses the OSSLT and names the repeated 2018-19 assessment",
      grepl("OSSLT", r19$definition) && grepl("2018–19 assessment", r19$definition))
g17 <- run_scheme("growth", city_frame(lab, "Toronto", "2017-2018"), base_o)
check("L6", "growth for the base year 2017-18 draws nothing (no change to show)", all(is.na(g17$z)))
gT <- run_scheme("growth", city_frame(lab, "Toronto", "2020-2021"), base_o)
check("L7", "the Toronto 2020-21 enrolment data note appears in the growth caption for 2020-21", grepl("Data note", gT$caption))
fr <- city_frame(lab, "Toronto", "2024-2025")
p3 <- lab_landscape_plot(fr, run_scheme("count", fr, base_o), run_scheme("results", fr, base_o), view = "3d")
p2 <- lab_landscape_plot(fr, run_scheme("growth", fr, base_o), NULL, view = "2d")
check("L8", "3D (bivariate) and top-view plots build", inherits(p3, "plotly") && inherits(p2, "plotly"))
r_res <- run_scheme("results", fr, modifyList(base_o, list(measure = "osslt"))); r_cnt <- run_scheme("count", fr, base_o)
zn <- z_axis_note(r_res); z0_res <- z_floor(drawn_height(r_res))
p_res <- lab_landscape_plot(fr, r_res, NULL, view = "3d")
check("L9", "zoomed height axis: Results (OSSLT, all above 50%) gets the 'starts at X%, not 0' caption line with the real axis start; Choice count gets none",
      !is.null(zn) && grepl(sprintf("starts at %s%%, not 0", z0_res), zn, fixed = TRUE) &&
        isTRUE(all.equal(p_res$x$layoutAttrs[[1]]$scene$zaxis$range[1], z0_res)) && is.null(z_axis_note(r_cnt)),
      sprintf("(results axis starts at %s%%)", z0_res))

# ---- 2. Neighbourhood probe -----------------------------------------------------------
sm <- probe_summary(lab, "Toronto", "2024-2025", 43.705, -79.40, 2)
check("P1", "probe: nearby schools are within R, sorted by distance, and the system counts add up",
      nrow(sm$near) > 0 && all(sm$near$dist <= 2) && !is.unsorted(sm$near$dist) &&
        sum(sm$systems) == sum(sm$near$system %in% LAB_SYSTEMS), sprintf("(%d schools within 2 km)", nrow(sm$near)))
check("P2", "probe: strip plots hold only published values; nearby subset of the city's",
      !anyNA(sm$strip_enrol$all) && length(sm$strip_enrol$near) <= nrow(sm$near) &&
        all(sm$strip_enrol$near %in% sm$strip_enrol$all))
check("P3", "probe: one median per record year for the city and the nearby schools",
      length(sm$city_line) == length(lab$years) && length(sm$near_line) == length(lab$years))

# ---- 3. Time machine ------------------------------------------------------------------
td <- tm_data(lab, "Toronto")
check("T1", "time machine: enrolment is NA exactly where the code is SP, NA or absent",
      all(is.na(td$E) == (td$code != "num")))
ch <- tm_change(td, length(td$years), "first")
check("T2", "time machine: change is NA where either year has no published figure (never another base year)",
      all(is.na(ch$pct[is.na(td$E[, 1]) | is.na(td$E[, length(td$years)])])))
cl <- tm_changes(td, length(td$years), "first")
check("T3", "time machine: 'biggest changes' lists have at most 5 schools each, with >= 100 students in both years",
      nrow(cl$grow) <= 5 && nrow(cl$shrink) <= 5 && all(c(cl$grow$e0, cl$grow$e1, cl$shrink$e0, cl$shrink$e1) >= TM_MIN_SIZE) &&
        all(cl$grow$pct > 0) && all(cl$shrink$pct < 0))
check("T4", "enrolment data note flags Toronto 2020-21 and not Ottawa or Mississauga",
      identical(names(enrol_notes(lab, "Toronto")), "2020-2021") && !length(enrol_notes(lab, "Ottawa")) && !length(enrol_notes(lab, "Mississauga")))

# ---- 4. Similar schools ---------------------------------------------------------------
m <- similar_model(lab, "Toronto", names(SIM_GROUPS))
ag <- m$comp$school_id[m$comp$school_name == "Agincourt Collegiate Institute"]
nb <- similar_neighbours(m, ag)
check("S1", "similar: Agincourt CI's closest neighbour (all measures) is A Y Jackson SS",
      length(ag) == 1 && m$comp$school_name[nb$idx[1]] == "A Y Jackson Secondary School")
check("S2", "similar: 5 neighbours, sorted by gap, the school itself excluded", nrow(nb) == 5 && !is.unsorted(nb$gap) && !ag %in% nb$school_id)
check("S3", "similar: excluded count = schools - complete cases; 2-D share of variance in (0, 1]",
      m$excluded == nrow(m$d) - nrow(m$comp) && m$kept > 0 && m$kept <= 1, sprintf("(%d of %d used; 2-D keeps %d%%)", nrow(m$comp), nrow(m$d), round(100 * m$kept)))
for (g in list("size", "students", "results")) {
  mg <- similar_model(lab, "Ottawa", g)
  check("S4", sprintf("similar: group '%s' alone builds a model for Ottawa", g), mg$ok)
}

# ---- 5. Math in 2021-22 story ---------------------------------------------------------
ce <- load_course_enrolment("lab")
two <- sum(ce$enrolment[ce$year == "2020-2021" & ce$course_code %in% c("MPM1D", "MFM1P")])
one <- ce$enrolment[ce$year == "2021-2022" & ce$course_code == "MTH1W"]
check("M1", "story: 149,775 students in two courses (2020-21) against 154,360 in one (2021-22)", two == 149775 && one == 154360)
check("M2", "story: '<10' counts are NA with a 'not published' status, never 0",
      all(is.na(ce$enrolment[ce$status != "Published"])) && any(ce$status == "Fewer than 10 (not published)") && !any(ce$enrolment %in% 0))
md <- story_math_dist(lab)
d <- md[md$track == "destreamed", ]
check("M3", "story: destreamed median school 48% (2021-22) to 55% (2024-25); pre-change boxes only for 2017-18 and 2018-19",
      round(d$p50[1]) == 48 && round(d$p50[nrow(d)]) == 55 && setequal(unique(md$year[md$track != "destreamed"]), c("2017-2018", "2018-2019")))
check("M4", "story: percentiles are ordered p10 <= p25 <= median <= p75 <= p90",
      all(md$p10 <= md$p25 & md$p25 <= md$p50 & md$p50 <= md$p75 & md$p75 <= md$p90))

# ---- 6. Systems & pathways ------------------------------------------------------------
tr <- systems_tree(lab, "Toronto", "2024-2025")
kids_ok <- all(vapply(tr$id[tr$level != "school"], function(i) {
  k <- tr$value[tr$parent == i]; !length(k) || abs(sum(k) - tr$value[tr$id == i]) < 1e-6 }, logical(1)))
check("Y1", "systems: every parent's value equals the sum of its children (branchvalues = total)", kids_ok)
check("Y2", "systems: unpublished schools get the fixed wedge (never 0) and are drawn hollow",
      all(tr$value[tr$unpub] == attr(tr, "fixed")) && attr(tr, "fixed") > 0 && all(tr$colour[tr$unpub] == THEME$card),
      sprintf("(%d unpublished, wedge = %s)", attr(tr, "n_unpub"), attr(tr, "fixed")))
sh <- load_shsm("lab")
if (is.null(sh)) {
  check("Y3", "systems: SHSM file absent -> load_shsm() returns NULL (pending state, no invented sectors)", TRUE)
} else {
  sc25 <- lab$schools[lab$schools$year == "2024-2025", ]
  u <- unique(sh$school_id)
  check("Y3", "systems: SHSM list has 6-digit school numbers, one row per school x sector, 19 published sectors",
        all(grepl("^[0-9]{6}$", sh$school_id)) && !any(duplicated(sh[, c("school_id", "Sector")])) && length(unique(sh$Sector)) == 19,
        sprintf("(%d rows, %d schools)", nrow(sh), length(u)))
  check("Y4", "systems: at least 99% of SHSM schools join to the 2024-25 school list on the school number",
        mean(u %in% sc25$school_id) >= 0.99, sprintf("(%d of %d match)", sum(u %in% sc25$school_id), length(u)))
}

# ---- Colour rule ----------------------------------------------------------------------
lab_cols <- toupper(c(LAB_DIV, SYS_COLOURS, LAB_INK, LAB_CONTEXT, STORY_GREYS))
check("C1", "no teal or identity colour among the lab's data colours",
      !any(lab_cols %in% toupper(c(THEME$teal, THEME$btn, THEME$id_1, THEME$id_2, THEME$id_3))))
check("C2", "systems colours are neutral slate / context grey, never the orange-purple pair that means change",
      all(toupper(SYS_COLOURS) %in% toupper(c(THEME$ramp, THEME$context))) && !any(toupper(SYS_COLOURS) %in% toupper(LAB_DIV)))

cat(sprintf("\n%d checks, %d failed\n", length(results), failed))
if (failed) quit(status = 1)
