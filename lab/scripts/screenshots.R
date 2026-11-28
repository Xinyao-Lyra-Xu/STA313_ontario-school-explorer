# lab/scripts/screenshots.R
# Takes the lab's screenshots at 1440 x 900 in a headless Chromium browser (dev only:
# needs the chromote and processx packages plus Chrome or Edge).
#
# Usage, from the repository root:
#   Rscript lab/scripts/screenshots.R <output-folder> [--readme]
# With --readme it also copies the README set into lab/screenshots/.

args <- commandArgs(TRUE)
out <- if (length(args) && !startsWith(args[1], "--")) args[1] else stop("Give an output folder.")
readme <- "--readme" %in% args
dir.create(out, showWarnings = FALSE, recursive = TRUE)
for (p in c("chromote", "processx", "jsonlite"))
  if (!requireNamespace(p, quietly = TRUE)) stop("Dev-only package missing: install.packages('", p, "')")
if (!nzchar(Sys.getenv("CHROMOTE_CHROME")) && is.null(tryCatch(chromote::find_chrome(), error = function(e) NULL))) {
  edge <- "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"
  if (file.exists(edge)) Sys.setenv(CHROMOTE_CHROME = edge)
}
options(chromote.headless = "new", chromote.timeout = 60)

port <- 7700 + sample(0:150, 1); log <- tempfile("lab-", fileext = ".log")
rs <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
app <- processx::process$new(rs, c("-e", sprintf("options(warn = 1); shiny::runApp('lab', port = %d, launch.browser = FALSE)", port)),
                             stdout = log, stderr = "2>&1", cleanup = TRUE)
for (i in 1:120) {
  if (file.exists(log) && any(grepl("Listening on", readLines(log, warn = FALSE)))) break
  if (!app$is_alive()) stop("The lab exited during start-up:\n", paste(readLines(log), collapse = "\n"))
  Sys.sleep(0.5)
}
b <- chromote::ChromoteSession$new(width = 1440, height = 900)
b$Emulation$setDeviceMetricsOverride(width = 1440, height = 900, deviceScaleFactor = 1, mobile = FALSE)
js <- function(code) b$Runtime$evaluate(code, returnByValue = TRUE)$result$value
idle <- function(extra = 1) {
  Sys.sleep(0.4)
  for (i in 1:120) { if (isTRUE(js("!document.documentElement.classList.contains('shiny-busy')"))) break; Sys.sleep(0.25) }
  Sys.sleep(extra)
}
README_SET <- c("landscape_count_3d.png", "landscape_bivariate_topview.png", "probe_toronto_5km.png", "timemachine_toronto_2024.png",
                "similar_toronto_agincourt.png", "story_step1.png", "story_step3.png", "systems_sunburst_toronto.png")
if (readme) dir.create(file.path("lab", "screenshots"), showWarnings = FALSE)
shot <- function(name) {
  writeBin(jsonlite::base64_dec(b$Page$captureScreenshot(format = "png")$data), file.path(out, name))
  # README copies: the same view rendered at 0.85 scale, to stay under about 300 KB.
  if (readme && name %in% README_SET) {
    clip <- list(x = 0, y = 0, width = 1440, height = 900, scale = 0.85)
    writeBin(jsonlite::base64_dec(b$Page$captureScreenshot(format = "png", clip = clip)$data),
             file.path("lab", "screenshots", name))
  }
  cat("saved", name, "\n")
}
top <- function() js("window.scrollTo(0, 0); null")
setsel <- function(id, v) js(sprintf("$('#%s').val('%s').trigger('change'); null", id, v))
radio <- function(name, v) js(sprintf("$('input[name=\"%s\"][value=\"%s\"]').click(); null", name, v))
tab <- function(label) { js(sprintf("$('a.nav-link:contains(\"%s\")').click(); null", label)); idle(3); top() }

b$Page$navigate(sprintf("http://127.0.0.1:%d/", port)); b$Page$loadEventFired(wait_ = TRUE); idle(3)

# 1. Landscape: every scheme in 3D, a top view and a bivariate example.
for (sc in names(SCHEME_IDS <- c(count = 1, nearest = 2, results = 3, students = 4, growth = 5, context = 6, diversity = 7))) {
  setsel("land-height", sc); idle(1.5); top(); shot(sprintf("landscape_%s_3d.png", sc))
}
radio("land-diversity", "spread"); idle(1.5); shot("landscape_diversity_spread_3d.png"); radio("land-diversity", "systems")
radio("land-students", "average"); setsel("land-height", "students"); idle(1.5); shot("landscape_students_average_3d.png")
radio("land-students", "total")
setsel("land-height", "count"); setsel("land-colour", "results"); idle(1.5); shot("landscape_bivariate_count_results_3d.png")
radio("land-view", "2d"); idle(2); shot("landscape_bivariate_topview.png")
setsel("land-colour", "same"); idle(1.5); shot("landscape_count_topview.png")
radio("land-view", "3d"); idle(1)

# 2. Neighbourhood probe, with a pin set as a map click would.
tab("Neighbourhood probe")
js("Shiny.setInputValue('probe-map_click', {lat: 43.705, lng: -79.40, '.nonce': Math.random()}); null"); idle(2)
shot("probe_toronto_5km.png")
radio("probe-R", "2"); idle(1.5); shot("probe_toronto_2km.png")

# 3. Time machine.
tab("Time machine"); shot("timemachine_toronto_2024.png")
js("var s=$('#tm-year').data('ionRangeSlider'); s.update({from:2020}); null"); idle(2); shot("timemachine_toronto_2020.png")

# 4. Similar schools.
tab("Similar schools"); shot("similar_toronto_agincourt.png")
js("window.scrollTo(0, 560); null"); Sys.sleep(0.6); shot("similar_table.png")

# 5. Story.
tab("Math in 2021"); shot("story_step1.png")
js("$('#story-next').click(); null"); idle(2); shot("story_step2.png")
js("$('#story-next').click(); null"); idle(2); shot("story_step3.png")

# 6. Systems & pathways.
tab("Systems"); shot("systems_sunburst_toronto.png")
radio("sys-type", "treemap"); idle(2); shot("systems_treemap_toronto.png")

app$kill()
if (readme) {
  sz <- file.size(file.path("lab", "screenshots", README_SET)) / 1024
  cat("README set:", paste(sprintf("%s %.0f KB", README_SET, sz), collapse = "; "), "\n")
  if (any(sz > 300)) warning("Some README screenshots are over 300 KB: ", paste(README_SET[sz > 300], collapse = ", "))
}
