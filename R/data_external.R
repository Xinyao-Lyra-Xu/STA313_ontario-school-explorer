# Module A. Offline, preprocessed public context. See DATA_NOTES section 14.
# NULL means an optional asset is absent; missing rows/values never mean zero.
EXTERNAL_SLOTS <- c("eqao_provincial", "board_enrolment", "course_enrolment",
                    "shsm", "contacts", "board_boundaries")
load_external_data <- function(data_dir = "data") {
  out <- setNames(vector("list", length(EXTERNAL_SLOTS)), EXTERNAL_SLOTS)
  numeric_fields <- list(eqao_provincial = "value",
    board_enrolment = c("grade_9", "grade_10", "grade_11", "grade_12", "grade_9_12", "total", "grade_sum", "total_difference"),
    course_enrolment = "enrolment")
  for (slot in setdiff(EXTERNAL_SLOTS, "board_boundaries")) {
    path <- file.path(data_dir, paste0(slot, ".csv"))
    if (!file.exists(path)) next
    x <- readr::read_csv(path, col_types = readr::cols(.default = readr::col_character()),
                        na = "", progress = FALSE)
    for (field in numeric_fields[[slot]]) x[[field]] <- as.numeric(x[[field]])
    out[[slot]] <- x
  }
  boundary <- file.path(data_dir, "board_boundaries.geojson")
  if (file.exists(boundary)) out$board_boundaries <- boundary
  out
}

# Exact record-year join. Never substitute another year or school's enrolment.
board_context <- function(schools, board_enrolment) {
  keys <- unique(schools[c("school_id", "year", "board_number")])
  if (is.null(board_enrolment)) {
    keys$status <- "Board figures not in source data"
    for (n in c("grade_9", "grade_10", "grade_11", "grade_12", "grade_9_12", "total", "grade_sum", "total_difference")) keys[[n]] <- NA_real_
    keys$missing_reason <- "source_unavailable"
    keys$missing_note <- "The optional board enrolment source is unavailable."
    return(keys)
  }
  stopifnot(!anyDuplicated(board_enrolment[c("board_number", "year")]))
  board_rows <- board_enrolment
  board_rows$.missing_join_present <- TRUE
  out <- dplyr::left_join(keys, board_rows, by = c("board_number", "year")) |>
    dplyr::mutate(status = dplyr::coalesce(status, "Board figures not in source data"))
  absent <- is.na(out$.missing_join_present)
  out$missing_reason <- dplyr::case_when(
    absent & !out$board_number %in% board_enrolment$board_number ~ "unmatched",
    absent ~ "absent_record",
    !is.na(out$total) & !is.finite(out$total) ~ "invalid",
    is.finite(out$total) ~ "reported",
    TRUE ~ "not_reported")
  notes <- c(reported = NA_character_,
    unmatched = "No matching board identifier was found in the board source.",
    absent_record = "No board record exists for this academic year.",
    invalid = "The board total fails numeric validation.",
    not_reported = "The matching board record has no reported total; other fields may be available.")
  out$missing_note <- unname(notes[out$missing_reason])
  dplyr::select(out, -.missing_join_present)
}

# Provincial reference requires LANGUAGE + actual ASSESSMENT PERIOD + measure.
# French literacy is TPCL (the legacy school file uses the generic osslt key).
# These are contextual references, not interchangeable denominators or ratings.
provincial_reference <- function(external, measure, assessment_period, school_language) {
  x <- external$eqao_provincial
  if (is.null(x)) return(NULL)
  x[x$measure %in% measure & x$assessment_period %in% assessment_period &
      x$school_language %in% school_language, , drop = FALSE]
}

# Contacts are a dated current snapshot, not historical school attributes.
school_contacts <- function(schools, contacts, data_dir = "data") {
  keys <- schools |> dplyr::arrange(dplyr::desc(year)) |>
    dplyr::distinct(school_id, .keep_all = TRUE) |>
    dplyr::select(school_id, board_number)
  if (is.null(contacts)) {
    keys$phone <- keys$website <- keys$board_website <- NA_character_
  } else {
    stopifnot(!anyDuplicated(contacts$school_id))
    keys <- dplyr::left_join(keys, contacts |> dplyr::select(-board_number), by = "school_id")
  }
  path <- file.path(data_dir, "board_contacts.csv")
  if (file.exists(path)) {
    b <- readr::read_csv(path, col_types = readr::cols(.default = readr::col_character()),
                         na = "", progress = FALSE) |>
      dplyr::rename(fallback = board_website)
    keys <- dplyr::left_join(keys, b, by = "board_number") |>
      dplyr::mutate(board_website = dplyr::coalesce(board_website, fallback)) |>
      dplyr::select(-fallback)
  }
  keys |> dplyr::mutate(link = dplyr::coalesce(website, board_website),
    link_type = dplyr::case_when(!is.na(website) ~ "School website (source-provided)",
      !is.na(board_website) ~ "Board website", TRUE ~ "Contact not in source data"))
}

# A school absent from the list is NOT evidence that no program is offered.
shsm_context <- function(schools, shsm, record_year) {
  keys <- schools |> dplyr::filter(year == record_year) |> dplyr::select(school_id, year)
  if (is.null(shsm) || !record_year %in% shsm$source_period) {
    keys$sector <- NA_character_; keys$status <- "SHSM list unavailable for selected year"
    return(keys)
  }
  dplyr::left_join(keys, shsm |> dplyr::filter(source_period == record_year) |>
                    dplyr::select(school_id, sector), by = "school_id") |>
    dplyr::mutate(status = ifelse(is.na(sector), "Not listed in this SHSM source", "Listed"))
}
