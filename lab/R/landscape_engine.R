# lab/R/landscape_engine.R
# One engine for every "Height = ..." scheme in the Landscape lab.
#
# A city frame puts the city's schools (one record year) on a local km grid:
#   * equirectangular projection around the centre of the schools' bounding box
#     (X = km east, Y = km north; the error is negligible at city scale);
#   * the bounding box plus PAD_KM on each side, about GRID_N x GRID_N square cells;
#   * cells farther than MASK_KM from every school (any system) are masked (NA), as a
#     stand-in for "where people live". Lakes and parks are not removed.
#
# Each scheme is one function f(fr, D, o) where D holds the straight-line distances (km)
# from a set of query points (rows) to the frame's mapped schools (columns). It returns
#   value   the height at each point (NA = not drawn),
#   n_used  the number of schools that contributed to that value,
#   text    a plain-language hover line.
# The grid is just one set of query points (fr$D) and the school pins another (fr$Dloc),
# so a pin always sits exactly on the surface it belongs to.
#
# Data rules: values come only from real school rows; missing stays NA (never 0); before
# 2021-22 Grade 9 math is split into Academic and Applied, so result schemes use the OSSLT;
# 2018-19 to 2020-21 repeat the 2018-19 assessment (D3) and are labelled that way.

GRID_N     <- 60
PAD_KM     <- 2
MASK_KM    <- 2.5
KM_PER_DEG <- 111.32
MIN_KERNEL_SCHOOLS <- 3     # results, student context, growth, average size: fewer -> NA
MIN_SPREAD_SCHOOLS <- 4     # spread of results: fewer within R -> NA
GROWTH_BASE_YEAR   <- "2017-2018"

lab_fmt_int <- function(x) formatC(round(x), big.mark = ",", format = "d")
lab_fmt_pct <- function(x) paste0(round(x), "%")
lab_fmt_km  <- function(x) sprintf("%.1f km", x)
plural <- function(n, one, many = paste0(one, "s")) ifelse(n == 1, one, many)

dist_km <- function(x1, y1, x2, y2) sqrt(outer(x1, x2, "-")^2 + outer(y1, y2, "-")^2)

# ---- City frame ----------------------------------------------------------------------
city_frame <- local({
  cache <- new.env()
  function(lab, city, year) {
    key <- paste(city, year, sep = "|")
    if (!is.null(cache[[key]])) return(cache[[key]])
    if (length(ls(cache)) > 60) rm(list = ls(cache), envir = cache)
    s <- lab$schools
    all <- s[s$year == year & s$municipality %in% city, ]
    loc <- all[all$has_location & is.finite(all$latitude) & is.finite(all$longitude), ]
    fr <- list(ok = nrow(loc) > 0, city = city, year = year, all = all, loc = loc,
               n_noloc = nrow(all) - nrow(loc), enrol_notes = enrol_notes(lab, city))
    if (fr$ok) {
      lat_c <- mean(range(loc$latitude)); lon_c <- mean(range(loc$longitude))
      kx <- cos(lat_c * pi / 180) * KM_PER_DEG
      loc$X <- (loc$longitude - lon_c) * kx
      loc$Y <- (loc$latitude - lat_c) * KM_PER_DEG
      x0 <- min(loc$X) - PAD_KM; x1 <- max(loc$X) + PAD_KM
      y0 <- min(loc$Y) - PAD_KM; y1 <- max(loc$Y) + PAD_KM
      cell <- max(x1 - x0, y1 - y0) / (GRID_N - 1)
      xs <- x0 + (seq_len(ceiling((x1 - x0) / cell - 1e-9) + 1) - 1) * cell
      ys <- y0 + (seq_len(ceiling((y1 - y0) / cell - 1e-9) + 1) - 1) * cell
      P <- expand.grid(X = xs, Y = ys)                  # X varies fastest
      D <- dist_km(P$X, P$Y, loc$X, loc$Y)
      base <- s[s$year == GROWTH_BASE_YEAR, ]
      fr <- modifyList(fr, list(
        loc = loc, xs = xs, ys = ys, P = P, D = D, cell = cell,
        inside = apply(D, 1, min) <= MASK_KM,
        Dloc = dist_km(loc$X, loc$Y, loc$X, loc$Y),
        base_enrol = base$enrolment_value[match(loc$school_id, base$school_id)],
        centre = c(lat = lat_c, lng = lon_c), kx = kx))
    }
    cache[[key]] <- fr
    fr
  }
})

# Vector over the grid (X fastest) -> matrix with rows = y, columns = x (plotly's layout).
to_grid <- function(fr, v) t(matrix(v, nrow = length(fr$xs), ncol = length(fr$ys)))

# ---- Labels shared by schemes ----------------------------------------------------------
sys_noun <- function(system, n = 2) {
  if (identical(system, "all")) plural(n, "secondary school") else paste(system, plural(n, "school"))
}
# Before 2021-22 math was split (D2): result schemes fall back to the OSSLT.
effective_measure <- function(measure, year) {
  if (identical(measure, "math") && year < MATH_DESTREAMED_START) "osslt" else measure
}
measure_label <- function(m) c(math = "Grade 9 math result (% meeting the provincial standard)",
                               osslt = "Grade 10 literacy result (% passing the OSSLT on the first attempt)")[[m]]
measure_short <- function(m) c(math = "Grade 9 math", osslt = "OSSLT")[[m]]
period_label <- function(year) {
  if (year %in% CARRIED_BLOCK) paste(year_label(CARRIED_BLOCK_PERIOD), "assessment (repeated in this file)")
  else year_label(year)
}
sys_cols <- function(fr, system) {
  if (identical(system, "all")) seq_len(nrow(fr$loc)) else which(fr$loc$system == system)
}
empty_result <- function(n, text) list(value = rep(NA_real_, n), n_used = rep(0L, n), text = rep(text, n))

# Gaussian kernel average, truncated at 2h so "the N schools near here" is exact.
kernel_avg <- function(D, v, h) {
  ok <- !is.na(v)
  near_all <- D <= 2 * h
  n_missing <- rowSums(near_all[, !ok, drop = FALSE])
  if (!any(ok)) return(list(value = rep(NA_real_, nrow(D)), n = rep(0L, nrow(D)), n_missing = n_missing))
  Dk <- D[, ok, drop = FALSE]
  near <- near_all[, ok, drop = FALSE]
  W <- exp(-Dk^2 / (2 * h^2)) * near
  n <- rowSums(near)
  val <- as.vector(W %*% v[ok]) / rowSums(W)
  val[n < MIN_KERNEL_SCHOOLS] <- NA
  list(value = val, n = as.integer(n), n_missing = n_missing)
}

# ---- Schemes ---------------------------------------------------------------------------
# o: list(system, R, h, measure, students = "total" | "average", demo,
#         diversity = "systems" | "spread")

scheme_count <- function(fr, D, o) {
  cols <- sys_cols(fr, o$system)
  n <- as.integer(rowSums(D[, cols, drop = FALSE] <= o$R))
  list(value = n, n_used = n,
       text = sprintf("%d %s within %g km (straight-line)", n, sys_noun(o$system, n), o$R))
}

scheme_nearest <- function(fr, D, o) {
  cols <- sys_cols(fr, o$system)
  if (!length(cols)) return(empty_result(nrow(D), paste("No", sys_noun(o$system), "on the map in this city")))
  Ds <- D[, cols, drop = FALSE]
  k <- max.col(-Ds, ties.method = "first")
  d <- Ds[cbind(seq_len(nrow(Ds)), k)]
  list(value = d, n_used = rep(1L, length(d)),
       text = sprintf("Closest %s: %s, %s away (straight-line, not travel time)",
                      sys_noun(o$system, 1), fr$loc$school_name[cols][k], lab_fmt_km(d)))
}

scheme_results <- function(fr, D, o) {
  m <- effective_measure(o$measure, fr$year)
  cols <- sys_cols(fr, o$system)
  ka <- kernel_avg(D[, cols, drop = FALSE], fr$loc[[m]][cols], o$h)
  txt <- ifelse(is.na(ka$value),
    sprintf("Fewer than %d %s with a %s result within %g km: not drawn",
            MIN_KERNEL_SCHOOLS, sys_noun(o$system), measure_short(m), 2 * o$h),
    sprintf("%s: average of the %d %s within %g km, weighted by distance; not a prediction for any address%s",
            lab_fmt_pct(ka$value), ka$n, sys_noun(o$system, ka$n), 2 * o$h,
            ifelse(ka$n_missing > 0, sprintf(" (%d more without a published result)", ka$n_missing), "")))
  list(value = ka$value, n_used = ka$n, text = txt)
}

scheme_students <- function(fr, D, o) {
  cols <- sys_cols(fr, o$system)
  e <- fr$loc$enrolment_value[cols]
  pub <- !is.na(e)
  within <- D[, cols, drop = FALSE] <= o$R
  n_pub <- as.integer(rowSums(within[, pub, drop = FALSE]))
  n_unpub <- as.integer(rowSums(within[, !pub, drop = FALSE]))
  total <- as.vector(within[, pub, drop = FALSE] %*% e[pub])
  unpub_txt <- ifelse(n_unpub > 0, sprintf("; %d more with enrolment not published, left out", n_unpub), "")
  if (identical(o$students, "average")) {
    v <- ifelse(n_pub >= MIN_KERNEL_SCHOOLS, total / pmax(n_pub, 1), NA)
    txt <- ifelse(n_pub >= MIN_KERNEL_SCHOOLS,
      sprintf("Average size %s students across the %d %s within %g km%s",
              lab_fmt_int(v), n_pub, sys_noun(o$system, n_pub), o$R, unpub_txt),
      sprintf("Fewer than %d %s with a published enrolment within %g km (%d): not drawn%s", MIN_KERNEL_SCHOOLS, sys_noun(o$system), o$R, n_pub, unpub_txt))
  } else {
    # No school within R: the total really is 0 students at schools within R. Only
    # unpublished schools within R: unknown, so not drawn.
    v <- ifelse(n_pub == 0 & n_unpub > 0, NA, total)
    txt <- ifelse(is.na(v),
      sprintf("Only schools with enrolment not published within %g km: not drawn", o$R),
      ifelse(n_pub == 0, sprintf("No %s within %g km", sys_noun(o$system), o$R),
             sprintf("%s students at the %d %s within %g km%s",
                     lab_fmt_int(v), n_pub, sys_noun(o$system, n_pub), o$R, unpub_txt)))
  }
  list(value = v, n_used = n_pub, text = txt)
}

scheme_growth <- function(fr, D, o) {
  if (fr$year <= GROWTH_BASE_YEAR)
    return(empty_result(nrow(D), sprintf("Choose a data year after %s to see change", year_label(GROWTH_BASE_YEAR))))
  cols <- sys_cols(fr, o$system)
  e1 <- fr$loc$enrolment_value[cols]; e0 <- fr$base_enrol[cols]
  ok <- !is.na(e0) & !is.na(e1)
  within <- D[, cols, drop = FALSE] <= o$R
  n <- as.integer(rowSums(within[, ok, drop = FALSE]))
  n_out <- as.integer(rowSums(within[, !ok, drop = FALSE]))
  s1 <- as.vector(within[, ok, drop = FALSE] %*% e1[ok])
  s0 <- as.vector(within[, ok, drop = FALSE] %*% e0[ok])
  pct <- ifelse(n >= MIN_KERNEL_SCHOOLS & s0 > 0, 100 * (s1 - s0) / s0, NA)
  out_txt <- ifelse(n_out > 0, sprintf("; %d more left out (opened, closed or not published in one of the years)", n_out), "")
  txt <- ifelse(is.na(pct),
    sprintf("Fewer than %d %s within %g km with a published enrolment in both %s and %s (%d): not drawn%s", MIN_KERNEL_SCHOOLS,
            sys_noun(o$system), o$R, year_label(GROWTH_BASE_YEAR), year_label(fr$year), n, out_txt),
    sprintf("%s%s%%: %s → %s students at the same %d %s within %g km, %s to %s%s",
            ifelse(pct > 0, "+", ""), formatC(pct, format = "f", digits = 1), lab_fmt_int(s0), lab_fmt_int(s1),
            n, sys_noun(o$system, n), o$R, year_label(GROWTH_BASE_YEAR), year_label(fr$year), out_txt))
  list(value = pct, n_used = n, text = txt)
}

scheme_context <- function(fr, D, o) {
  cols <- sys_cols(fr, o$system)
  ka <- kernel_avg(D[, cols, drop = FALSE], fr$loc[[o$demo]][cols], o$h)
  txt <- ifelse(is.na(ka$value),
    sprintf("Fewer than %d %s with a published value within %g km: not drawn", MIN_KERNEL_SCHOOLS, sys_noun(o$system), 2 * o$h),
    sprintf("%s %s: average of the %d %s within %g km, weighted by distance; describes those schools, not this address%s",
            lab_fmt_pct(ka$value), DEMO_LABELS[[o$demo]], ka$n, sys_noun(o$system, ka$n), 2 * o$h,
            ifelse(ka$n_missing > 0, sprintf(" (%d more without a published value)", ka$n_missing), "")))
  list(value = ka$value, n_used = ka$n, text = txt)
}

scheme_diversity <- function(fr, D, o) {
  if (identical(o$diversity, "spread")) {
    m <- effective_measure(o$measure, fr$year)
    cols <- sys_cols(fr, o$system)
    v <- fr$loc[[m]][cols]; ok <- !is.na(v); vv <- v[ok]
    within <- D[, cols[ok], drop = FALSE] <= o$R
    q <- vapply(seq_len(nrow(within)), function(i) {
      x <- vv[within[i, ]]
      if (length(x) >= MIN_SPREAD_SCHOOLS) c(stats::quantile(x, c(.25, .75), names = FALSE), length(x))
      else c(NA, NA, length(x))
    }, numeric(3))
    iqr <- q[2, ] - q[1, ]
    txt <- ifelse(is.na(iqr),
      sprintf("Fewer than %d %s with a %s result within %g km: not drawn", MIN_SPREAD_SCHOOLS, sys_noun(o$system), measure_short(m), o$R),
      sprintf("Spread %s points: the middle half of the %d %s within %g km report %s to %s",
              round(iqr), q[3, ], sys_noun(o$system, q[3, ]), o$R, lab_fmt_pct(q[1, ]), lab_fmt_pct(q[2, ])))
    return(list(value = iqr, n_used = as.integer(q[3, ]), text = txt))
  }
  # Distinct systems within R; ignores the system filter (it is about all four).
  within <- D <= o$R
  has <- vapply(LAB_SYSTEMS, function(sy) rowSums(within[, fr$loc$system == sy, drop = FALSE]) > 0,
                logical(nrow(D)))
  if (is.null(dim(has))) has <- matrix(has, nrow = nrow(D), dimnames = list(NULL, LAB_SYSTEMS))
  n_sys <- as.integer(rowSums(has))
  which_txt <- apply(has, 1, function(r) if (any(r)) paste(LAB_SYSTEMS[r], collapse = ", ") else "none")
  list(value = n_sys, n_used = as.integer(rowSums(within)),
       text = sprintf("%d of 4 systems have a school within %g km: %s", n_sys, o$R, which_txt))
}

# ---- Registry: labels, definitions and honesty captions ----------------------------------
# Each text function gets (o, fr). Captions say what the height is, what it is not, and
# the masking rule.
# The city's enrolment data note (enrol_notes() in lab_data.R) for any of `years`, or NULL.
enrol_note_for <- function(fr, years) {
  n <- fr$enrol_notes[names(fr$enrol_notes) %in% years]
  if (length(n)) unname(n[1]) else NULL
}
MASK_TXT <- sprintf("The surface is drawn only within %s km of a secondary school (a stand-in for where people live; lakes and parks are not removed).", MASK_KM)
NOT_RATING <- "Not a school rating; schools are not assigned by distance."

SCHEMES <- list(
  count = list(
    label = "Choice count", fn = scheme_count, uses = "R", diverging = FALSE,
    unit = function(o) "schools",
    title = function(o, fr) sprintf("How many %s are within %g km of each part of %s?", sys_noun(o$system), o$R, fr$city),
    definition = function(o, fr) sprintf("Height = the number of %s with a recorded location within %g km, in a straight line, of each spot.", sys_noun(o$system), o$R),
    caption = function(o, fr) paste(
      "It counts options only: it says nothing about quality, admission rules or travel time.",
      if (fr$n_noloc) sprintf("%d %s without a recorded location %s not counted.", fr$n_noloc, plural(fr$n_noloc, "school"), if (fr$n_noloc == 1) "is" else "are"),
      MASK_TXT)),
  nearest = list(
    label = "Distance to the nearest option", fn = scheme_nearest, uses = character(0), diverging = FALSE,
    unit = function(o) "km",
    title = function(o, fr) sprintf("How far is the closest %s from each part of %s?", sys_noun(o$system, 1), fr$city),
    definition = function(o, fr) sprintf("Height = how far is the closest option: the straight-line distance to the nearest %s. Higher ground means the closest option is farther away.", sys_noun(o$system, 1)),
    caption = function(o, fr) paste("Straight-line distance, not travel time, and not the school a student would be assigned to.", MASK_TXT)),
  results = list(
    label = "Neighbourhood results", fn = scheme_results, uses = c("h", "measure"), diverging = FALSE,
    unit = function(o) "%",
    title = function(o, fr) sprintf("What do the %s near each part of %s report for %s?", sys_noun(o$system), fr$city, measure_short(effective_measure(o$measure, fr$year))),
    definition = function(o, fr) {
      m <- effective_measure(o$measure, fr$year)
      sprintf("Height = the distance-weighted average %s of the %s within %g km (Gaussian weights, bandwidth %g km), %s.",
              measure_label(m), sys_noun(o$system), 2 * o$h, o$h, period_label(fr$year))
    },
    caption = function(o, fr) paste(NOT_RATING,
      "It averages nearby schools' published results; it is not a prediction for any address or student.",
      sprintf("Spots with fewer than %d schools with a result within %g km are left blank.", MIN_KERNEL_SCHOOLS, 2 * o$h),
      if (identical(o$measure, "math") && fr$year < MATH_DESTREAMED_START)
        paste0("Before ", year_label(MATH_DESTREAMED_START), " Grade 9 math was split into Academic and Applied, so this year uses the OSSLT."),
      MASK_TXT)),
  students = list(
    label = "Students nearby", fn = scheme_students, uses = c("R", "students"), diverging = FALSE,
    unit = function(o) "students",
    title = function(o, fr) if (identical(o$students, "average"))
      sprintf("How big are the %s within %g km of each part of %s?", sys_noun(o$system), o$R, fr$city)
      else sprintf("How many students attend the %s within %g km of each part of %s?", sys_noun(o$system), o$R, fr$city),
    definition = function(o, fr) if (identical(o$students, "average"))
      sprintf("Height = the average total enrolment of the %s within %g km, %s.", sys_noun(o$system), o$R, year_label(fr$year))
      else sprintf("Height = the combined total enrolment (all grades) of the %s within %g km, %s.", sys_noun(o$system), o$R, year_label(fr$year)),
    caption = function(o, fr) paste(
      "It counts students at nearby schools, not students who live nearby; a school counts at every spot within its radius.",
      "Schools whose enrolment is not published (fewer than 50 students, or not provided by the board) are left out and counted in the hover, never as 0.",
      if (identical(o$students, "average")) sprintf("The average is left blank where fewer than %d schools with a published figure are within %g km.", MIN_KERNEL_SCHOOLS, o$R),
      enrol_note_for(fr, fr$year), MASK_TXT)),
  growth = list(
    label = "Growth hotspots", fn = scheme_growth, uses = "R", diverging = TRUE,
    unit = function(o) "% change",
    title = function(o, fr) sprintf("Where has enrolment at nearby %s grown or shrunk since %s?", sys_noun(o$system), year_label(GROWTH_BASE_YEAR)),
    definition = function(o, fr) sprintf("Height = the %% change in combined enrolment of the %s within %g km, %s to %s. Hills are growth, pits are decline, grey is little change.",
                                         sys_noun(o$system), o$R, year_label(GROWTH_BASE_YEAR), year_label(fr$year)),
    caption = function(o, fr) paste(NOT_RATING,
      "Only schools with a published enrolment in both years are compared; schools that opened, closed or were not published in either year are left out and counted in the hover.",
      sprintf("Spots with fewer than %d such schools within %g km are left blank.", MIN_KERNEL_SCHOOLS, o$R),
      "It describes enrolment at nearby schools, not population change.",
      enrol_note_for(fr, c(GROWTH_BASE_YEAR, fr$year)), MASK_TXT)),
  context = list(
    label = "Student context", fn = scheme_context, uses = c("h", "demo"), diverging = FALSE,
    unit = function(o) "%",
    title = function(o, fr) sprintf("What share of %s do the %s near each part of %s report?", DEMO_LABELS[[o$demo]], sys_noun(o$system), fr$city),
    definition = function(o, fr) sprintf("Height = the distance-weighted average %% of %s at the %s within %g km (Gaussian weights, bandwidth %g km), %s.",
                                         DEMO_LABELS[[o$demo]], sys_noun(o$system), 2 * o$h, o$h, year_label(fr$year)),
    caption = function(o, fr) paste(NOT_RATING,
      "It describes the student populations of nearby schools as published by the ministry, not the people at any address.",
      sprintf("Spots with fewer than %d schools with a value within %g km are left blank.", MIN_KERNEL_SCHOOLS, 2 * o$h),
      if (identical(o$demo, "low_income")) "The published low-income values drop across the province from 2022–23 (the highest school goes from 46% to 28%), so compare years with care.",
      MASK_TXT)),
  diversity = list(
    label = "Diversity of options", fn = scheme_diversity, uses = c("R", "diversity", "measure"), diverging = FALSE,
    unit = function(o) if (identical(o$diversity, "spread")) "points" else "systems",
    title = function(o, fr) if (identical(o$diversity, "spread"))
      sprintf("Are the %s within %g km alike or different on %s?", sys_noun(o$system), o$R, measure_short(effective_measure(o$measure, fr$year)))
      else sprintf("How many of Ontario's four school systems have a school within %g km of each part of %s?", o$R, fr$city),
    definition = function(o, fr) if (identical(o$diversity, "spread"))
      sprintf("Height = the spread (interquartile range: the middle half) of the %s among the %s within %g km, %s. High ground: nearby options differ; low ground: they are alike.",
              measure_label(effective_measure(o$measure, fr$year)), sys_noun(o$system), o$R, period_label(fr$year))
      else sprintf("Height = how many of the four publicly funded systems (English public, English Catholic, French public, French Catholic) have a school within %g km (0 to 4).", o$R),
    caption = function(o, fr) if (identical(o$diversity, "spread"))
      paste(NOT_RATING, sprintf("Needs at least %d schools with a result within %g km; otherwise blank.", MIN_SPREAD_SCHOOLS, o$R), MASK_TXT)
      else paste("Having a school nearby is not the same as being eligible: Catholic and French-language boards set their own admission rules.",
                 "This scheme ignores the school-system filter.", MASK_TXT))
)

SCHEME_CHOICES <- setNames(names(SCHEMES),
                           paste0(seq_along(SCHEMES), ". ", vapply(SCHEMES, `[[`, "", "label")))

# ---- Evaluate a scheme on the grid and at the pins ---------------------------------------
# Returns z (matrix, rows = y), n_used and text (same shape), pin values and texts, plus
# the scheme's labels. Masked cells are NA in z.
run_scheme <- function(id, fr, o) {
  sc <- SCHEMES[[id]]
  g <- sc$fn(fr, fr$D, o)
  v <- g$value; v[!fr$inside] <- NA
  p <- sc$fn(fr, fr$Dloc, o)
  list(id = id, z = to_grid(fr, v), n_used = to_grid(fr, g$n_used), text = to_grid(fr, g$text),
       inside = to_grid(fr, fr$inside),
       pin_value = p$value, pin_text = p$text, diverging = sc$diverging,
       ignores_system = identical(id, "diversity") && !identical(o$diversity, "spread"),
       ms = NA_real_,
       label = sc$label, unit = sc$unit(o),
       title = sc$title(o, fr), definition = sc$definition(o, fr), caption = sc$caption(o, fr))
}
