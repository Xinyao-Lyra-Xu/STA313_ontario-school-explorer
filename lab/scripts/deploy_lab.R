# lab/scripts/deploy_lab.R
# Deploys the concept lab to shinyapps.io as its own app, "ontario-school-lab", so people
# without git or R can open it. It never touches the main app (ontario-school-explorer).
#
# The lab reads shared files from one level up (R/data_processing.R, R/theme.R, data/),
# and rsconnect only uploads files inside the app folder. This script therefore stages a
# self-contained bundle OUTSIDE the repository:
#   app.R, R/ (the lab's R files plus data_processing.R and theme.R), www/,
#   data/ (ont-school-demo-info.csv, municipality_crosswalk.csv and lab/data/*).
# lab/app.R finds the shared files in either layout (lab_root_dir()). Screenshots, tests,
# scripts and the README are left out. rsconnect's deployment record is written inside
# the bundle, so nothing lands in the repository.
#
# Usage, from the repository root (dev only: the checks need chromote, processx and
# Chrome or Edge; deploying needs rsconnect and a configured shinyapps.io account):
#   Rscript lab/scripts/deploy_lab.R                  # stage the bundle + local browser check
#   Rscript lab/scripts/deploy_lab.R --deploy         # ... then deploy and check the live app
#   Rscript lab/scripts/deploy_lab.R --check-url=URL  # browser check of a running app only
# Option: --bundle=<folder> (default: a cache folder outside the repository).
#
# To delete the live app later: rsconnect::terminateApp("ontario-school-lab",
#   account = "xinyao-xu", server = "shinyapps.io")  (or use the shinyapps.io dashboard).

APP_NAME  <- "ontario-school-lab"
APP_TITLE <- "Ontario School Explorer: concept lab"
ACCOUNT   <- "xinyao-xu"
SERVER    <- "shinyapps.io"
stopifnot(APP_NAME != "ontario-school-explorer")      # never the main app

args <- commandArgs(TRUE)
opt <- function(name) { a <- grep(paste0("^--", name, "="), args, value = TRUE); if (length(a)) sub("^[^=]*=", "", a[1]) else NULL }
do_deploy <- "--deploy" %in% args
check_url <- opt("check-url")
`%||%` <- function(a, b) if (is.null(a)) b else a
bundle <- opt("bundle") %||% file.path(tools::R_user_dir("ontario-school-lab", "cache"), "bundle")
bundle <- gsub("\\", "/", bundle, fixed = TRUE)        # forward slashes (the path goes into R code)
repo <- normalizePath(".", winslash = "/")
if (!file.exists(file.path(repo, "lab", "app.R"))) stop("Run from the repository root.")

# ---- Browser check (local or live) ------------------------------------------------------
smoke <- function(url, timeout = 60) {
  for (p in c("chromote", "jsonlite")) if (!requireNamespace(p, quietly = TRUE)) stop("Dev-only package missing: ", p)
  if (!nzchar(Sys.getenv("CHROMOTE_CHROME")) && is.null(tryCatch(chromote::find_chrome(), error = function(e) NULL))) {
    edge <- "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"
    if (file.exists(edge)) Sys.setenv(CHROMOTE_CHROME = edge)
  }
  options(chromote.headless = "new", chromote.timeout = max(60, timeout))
  b <- chromote::ChromoteSession$new(width = 1440, height = 900)
  on.exit(try(b$close(), silent = TRUE))
  errs <- character(0)
  b$Runtime$enable()
  b$Runtime$consoleAPICalled(callback = function(e) if (e$type == "error")
    errs <<- c(errs, paste(vapply(e$args, function(a) as.character(a$value %||% a$description %||% ""), ""), collapse = " ")))
  b$Runtime$exceptionThrown(callback = function(e) errs <<- c(errs, e$exceptionDetails$text %||% "exception"))
  js <- function(code) b$Runtime$evaluate(code, returnByValue = TRUE)$result$value
  wait_for <- function(cond, secs) { t0 <- Sys.time(); repeat {
    if (isTRUE(tryCatch(js(cond), error = function(e) FALSE))) return(TRUE)
    if (difftime(Sys.time(), t0, units = "secs") > secs) return(FALSE); Sys.sleep(0.25) } }
  idle <- function(extra = 1) { Sys.sleep(0.4); wait_for("!document.documentElement.classList.contains('shiny-busy')", 30); Sys.sleep(extra) }
  res <- list()
  ok <- function(name, pass, detail = "") { res[[name]] <<- isTRUE(pass); cat(sprintf("%s %-34s %s\n", if (isTRUE(pass)) "PASS" else "FAIL", name, detail)) }
  tab <- function(label) { js(sprintf("$('a.nav-link:contains(\"%s\")').click(); null", label)); idle(2.5) }

  t0 <- Sys.time()
  b$Page$navigate(url)
  first <- wait_for("!!(document.getElementById('land-plot') && document.getElementById('land-plot').data && document.getElementById('land-plot').data.length)", timeout)
  cold <- round(as.numeric(difftime(Sys.time(), t0, units = "secs")), 1)
  ok("landscape renders", first, sprintf("(first plot after %s s)", cold))
  idle(1)
  js("$('#land-height').val('results').trigger('change'); null"); idle(1.5)
  js("var s=$('#land-year').data('ionRangeSlider'); s.update({from:2020}); $('#land-year').trigger('change'); null"); idle(2)
  foot <- js("(document.getElementById('land-foot')||{}).innerText || ''")
  ok("landscape scheme + year controls", grepl("2020–21", foot) && grepl("OSSLT|Grade 9 math", js("document.getElementById('land-head').innerText")),
     "(results scheme, 2020-21)")
  tab("Neighbourhood probe")
  js("Shiny.setInputValue('probe-map_click', {lat: 43.705, lng: -79.40, '.nonce': Math.random()}); null"); idle(2)
  ok("probe pin", grepl("within 5 km of your home pin", js("(document.getElementById('probe-panel')||{}).innerText || ''")))
  tab("Time machine")
  y0 <- js("document.getElementById('tm-year_label').innerText")
  js("$('#tm-year').parent().find('.slider-animate-button').click(); null"); Sys.sleep(3.5)
  y1 <- js("document.getElementById('tm-year_label').innerText")
  js("$('#tm-year').parent().find('.slider-animate-button').click(); null"); idle(1)
  ok("time machine play", !identical(y0, y1), sprintf("(%s -> %s)", y0, y1))
  tab("Similar schools")
  t_a <- js("document.getElementById('sim-title').innerText")
  js("var s=$('#sim-school')[0].selectize; var k=Object.keys(s.options).filter(function(x){return x!==s.getValue();})[0]; s.setValue(k); null"); idle(2.5)
  t_b <- js("document.getElementById('sim-title').innerText")
  ok("similar switches schools", nzchar(t_a) && !identical(t_a, t_b), sprintf("(%s)", sub("^Which Toronto schools have a profile like ", "", t_b)))
  tab("Math in 2021")
  js("$('#story-next').click(); null"); idle(1.5); js("$('#story-next').click(); null"); idle(2)
  ok("story steps", grepl("trends start in 2021", js("document.getElementById('story-head').innerText")))
  tab("Systems")
  n_dots <- js("document.querySelectorAll('#sys-shsm .shsm-dot').length")
  sun <- js("!!(document.getElementById('sys-tree').data && document.getElementById('sys-tree').data[0].type === 'sunburst')")
  ok("systems sunburst + SHSM matrix", sun && n_dots > 0, sprintf("(%d SHSM dots)", n_dots))
  ok("no browser console errors", !length(errs), if (length(errs)) paste(head(errs, 3), collapse = " | ") else "")
  invisible(list(pass = all(unlist(res)), cold = cold, errors = errs))
}

if (!is.null(check_url)) { r <- smoke(check_url, timeout = 120); quit(status = if (r$pass) 0 else 1) }

# ---- Stage the bundle -------------------------------------------------------------------
if (startsWith(normalizePath(bundle, winslash = "/", mustWork = FALSE), repo)) stop("The bundle must be outside the repository.")
keep_record <- file.path(bundle, "rsconnect")          # keep rsconnect's record between deploys
rec_tmp <- NULL
if (dir.exists(keep_record)) {
  rec_tmp <- tempfile("rsconnect-")
  if (!file.copy(keep_record, tempdir(), recursive = TRUE) || !file.rename(file.path(tempdir(), "rsconnect"), rec_tmp))
    stop("Could not keep the rsconnect record.")
}
unlink(bundle, recursive = TRUE)
for (d in c("R", "www", "data")) dir.create(file.path(bundle, d), recursive = TRUE, showWarnings = FALSE)
lab_r <- list.files(file.path(repo, "lab", "R"), full.names = TRUE, all.files = TRUE, no.. = TRUE)
shared_r <- file.path(repo, "R", c("data_processing.R", "theme.R"))
if (any(basename(lab_r) %in% basename(shared_r))) stop("A lab R file has the same name as a shared file.")
copies <- list(
  list(file.path(repo, "lab", "app.R"), bundle),
  list(lab_r, file.path(bundle, "R")),
  list(shared_r, file.path(bundle, "R")),
  list(list.files(file.path(repo, "lab", "www"), full.names = TRUE), file.path(bundle, "www")),
  list(list.files(file.path(repo, "lab", "data"), full.names = TRUE), file.path(bundle, "data")),
  list(file.path(repo, "data", c("ont-school-demo-info.csv", "municipality_crosswalk.csv")), file.path(bundle, "data")))
for (cp in copies) if (!all(file.copy(cp[[1]], cp[[2]], overwrite = TRUE))) stop("Copy failed: ", paste(cp[[1]], collapse = ", "))
if (!is.null(rec_tmp)) file.rename(rec_tmp, keep_record)

files <- list.files(bundle, recursive = TRUE, all.files = TRUE)
files <- files[!startsWith(files, "rsconnect/")]
mb <- sum(file.size(file.path(bundle, files))) / 1024^2
cat(sprintf("Bundle: %s\n  %d files, %.1f MB\n", bundle, length(files), mb))
cat(paste0("  ", files, collapse = "\n"), "\n")
odd <- files[!grepl("\\.(R|js|css|csv)$", files)]
if (length(odd)) stop("Unexpected files in the bundle: ", paste(odd, collapse = ", "))

# ---- Local check of the bundle ----------------------------------------------------------
port <- 7600 + sample(0:150, 1); log <- tempfile("lab-bundle-", fileext = ".log")
rs <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
app <- processx::process$new(rs, c("-e", sprintf("options(warn = 1); shiny::runApp('%s', port = %d, launch.browser = FALSE)", bundle, port)),
                             stdout = log, stderr = "2>&1", cleanup = TRUE)
for (i in 1:120) {
  if (file.exists(log) && any(grepl("Listening on", readLines(log, warn = FALSE)))) break
  if (!app$is_alive()) stop("The bundle exited during start-up:\n", paste(readLines(log), collapse = "\n"))
  Sys.sleep(0.5)
}
cat("\nLocal check of the bundle:\n")
local <- smoke(sprintf("http://127.0.0.1:%d/", port))
app$kill()
warn <- grep("^Warning|Error", readLines(log, warn = FALSE), value = TRUE)
cat(if (length(warn)) paste("  R log:", warn, collapse = "\n") else "  R log: no warnings or errors", "\n")
if (!local$pass || length(warn)) stop("Local check failed; not deploying.")
if (!do_deploy) { cat("\nLocal check passed. Run again with --deploy to publish.\n"); quit(status = 0) }

# ---- Deploy (a separate app; the main app is never named here) ---------------------------
t0 <- Sys.time()
rsconnect::deployApp(appDir = bundle, appName = APP_NAME, appTitle = APP_TITLE, account = ACCOUNT, server = SERVER,
                     launch.browser = FALSE, forceUpdate = TRUE, lint = FALSE)
cat(sprintf("Deployed in %.0f s\n", as.numeric(difftime(Sys.time(), t0, units = "secs"))))
apps <- rsconnect::applications(account = ACCOUNT, server = SERVER)
url <- apps$url[apps$name == APP_NAME][1]
cat("Live URL:", url, "\n\nLive check:\n")
live <- smoke(url, timeout = 180)
cat(sprintf("\nCold start (navigate -> first landscape plot): %s s\n", live$cold))
cat("\nshinyapps.io log (last 60 lines):\n")
try(rsconnect::showLogs(appName = APP_NAME, account = ACCOUNT, server = SERVER, entries = 60))
quit(status = if (live$pass) 0 else 1)
