# scripts/run_tests.R
# Test runner for the Ontario School Explorer (DEV ONLY).
#
# Usage, from the repo root:
#   Rscript scripts/run_tests.R [output_dir]                         # all tests, local app
#   Rscript scripts/run_tests.R --url=https://... [output_dir]       # test a deployed app
#   Rscript scripts/run_tests.R --only=data,explore [output_dir]     # some test files only
#
# Test files (each owned by one module; IDs match docs/TESTING.md):
#   scripts/tests/test_data.R     data contract, no browser   (--only=data)
#   scripts/tests/test_explore.R  View 1 in a real browser    (--only=explore)
#   scripts/tests/test_compare.R  View 2 in a real browser    (--only=compare)
# Each browser file starts from a freshly loaded page, so the files run in any order.
#
# Without --url the runner starts the app itself on a free local port, drives it in a
# headless Chromium browser with real clicks and mouse events, prints PASS/FAIL for every
# check, saves screenshots and test_results.csv to output_dir (default: a temp folder),
# and fails if the app printed any warning or error while running.
#
# Dev-only requirements (NOT used by the app, excluded from deployment via .rscignore):
#   install.packages("chromote")   # brings processx and jsonlite
#   plus Google Chrome or Microsoft Edge. If chromote cannot find Chrome, the script
#   falls back to the default Edge path on Windows; or set CHROMOTE_CHROME yourself.

args <- commandArgs(TRUE)
remote_url <- sub("^--url=", "", grep("^--url=", args, value = TRUE))
only <- sub("^--only=", "", grep("^--only=", args, value = TRUE))
args <- grep("^--", args, value = TRUE, invert = TRUE)
out_dir <- if (length(args)) args[1] else file.path(tempdir(), "ose-tests")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
stopifnot(file.exists("app.R"))
modules <- if (length(only)) strsplit(only, ",", fixed = TRUE)[[1]] else c("data", "explore", "compare")
stopifnot(all(modules %in% c("data", "explore", "compare")))
use_browser <- any(c("explore", "compare") %in% modules)

results <- data.frame(id = character(), check = character(), ok = logical(), detail = character())
check <- function(id, label, ok, detail = "") {
  ok <- isTRUE(ok)
  results[nrow(results) + 1, ] <<- list(id, label, ok, as.character(detail))
  cat(sprintf("[%s] %-4s %s %s\n", if (ok) "PASS" else "FAIL", id, label, detail))
}

# Data facts used by the checks (same loaders the app uses).
suppressMessages({
  source("R/theme.R")
  source("R/data_processing.R")
  source("R/data_external.R")
})
D <- load_school_data()
S <- D$schools
n_in <- function(muni, yr = "2024-2025") sum(S$year == yr & S$municipality %in% muni)
cnt <- table(S$municipality[S$year == "2024-2025"])
single_muni <- names(cnt)[cnt == 1][1]
TOR <- n_in("Toronto")
trio <- c("890227", "890723", "890880")       # A Y Jackson, Agincourt, Albert Campbell
sp_id <- "901908"   # ALPHA II Alternative School: enrolment "SP", no results
na_id <- "899704"   # Caring and Safe School 3: enrolment "NA" in 2024-25
s25t <- S[S$year == "2024-2025" & S$municipality %in% "Toronto", ]
code_of <- function(id) s25t$enrolment_source_code[s25t$school_id == id]
name_of <- function(id) s25t$school_name[s25t$school_id == id]

# ---- S1: design tokens in R/theme.R and www/base.css agree ---------------------------
cat("\n== S1 design tokens ==\n")
css <- paste(readLines("www/base.css", warn = FALSE), collapse = "\n")
root <- regmatches(css, regexpr(":root\\s*\\{[^}]*\\}", css))
decl <- regmatches(root, gregexpr("--[a-z0-9-]+\\s*:\\s*[^;]+;", root))[[1]]
css_vars <- setNames(trimws(sub("^[^:]+:\\s*([^;]+);$", "\\1", decl)), trimws(sub(":.*$", "", decl)))
want <- theme_css_vars()
mismatch <- names(want)[is.na(css_vars[names(want)]) | tolower(css_vars[names(want)]) != tolower(want)]
check("S1", "every token in R/theme.R is declared with the same value in www/base.css",
      length(want) > 30 && length(mismatch) == 0,
      if (length(mismatch)) paste("(differs:", paste(mismatch, collapse = ", "), ")") else sprintf("(%d tokens)", length(want)))

if ("data" %in% modules) source("scripts/tests/test_data.R", local = TRUE)

if (use_browser) {
  for (p in c("chromote", "processx", "jsonlite")) {
    if (!requireNamespace(p, quietly = TRUE)) stop("Dev-only package missing: install.packages('", p, "')")
  }

  # ---- Browser ------------------------------------------------------------------------
  if (!nzchar(Sys.getenv("CHROMOTE_CHROME"))) {
    found <- tryCatch(chromote::find_chrome(), error = function(e) NULL)
    edge <- "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"
    if (is.null(found) && file.exists(edge)) Sys.setenv(CHROMOTE_CHROME = edge)
  }
  options(chromote.headless = "new", chromote.timeout = 60)

  # ---- Start the app (or use a deployed one) -------------------------------------------
  app <- NULL
  if (length(remote_url)) {
    url <- remote_url
    cat("Testing deployed app at", url, "\n")
  } else {
    port <- 7300 + sample(0:400, 1)
    log_file <- tempfile("ose-app-", fileext = ".log")
    rscript <- file.path(R.home("bin"), if (.Platform$OS.type == "windows") "Rscript.exe" else "Rscript")
    app <- processx::process$new(
      rscript, c("-e", sprintf("options(warn = 1); shiny::runApp('.', port = %d, launch.browser = FALSE)", port)),
      stdout = log_file, stderr = "2>&1", cleanup = TRUE)   # killed at the end (or if R exits)
    for (i in 1:120) {
      if (file.exists(log_file) && any(grepl("Listening on", readLines(log_file, warn = FALSE)))) break
      if (!app$is_alive()) stop("App exited during start-up:\n", paste(readLines(log_file), collapse = "\n"))
      Sys.sleep(0.5)
    }
    url <- sprintf("http://127.0.0.1:%d/", port)
    cat("App running at", url, "\n")
  }

  library(chromote)
  b <- ChromoteSession$new(width = 1600, height = 1400)
}

# ---- Browser helpers (definitions only; used by test_explore.R and test_compare.R) -----
js <- function(code) b$Runtime$evaluate(code, returnByValue = TRUE)$result$value
idle <- function(extra = 1) {
  Sys.sleep(0.3)
  for (i in 1:80) { if (isTRUE(js("!document.documentElement.classList.contains('shiny-busy')"))) break; Sys.sleep(0.25) }
  Sys.sleep(extra)
}
# region = "border" keeps the element's padding (chromote crops to the content box by default).
shot <- function(name, selector = "body", region = "content", expand = NULL)
  b$screenshot(file.path(out_dir, name), selector = selector, region = region, expand = expand, wait_ = TRUE)
q <- function(x) jsonlite::toJSON(x, auto_unbox = TRUE)
set_muni <- function(m) { js(sprintf("var e=$('#f_muni')[0]; if(e.selectize)e.selectize.setValue(%s);else $(e).val(%s).trigger('change'); null", q(m), q(m))); idle(2) }
set_sel  <- function(id, v) { js(sprintf("$('#%s').val(%s).trigger('change'); null", id, q(v))); idle(2) }
# Wait for a JS condition instead of a fixed delay (a deployed app adds network latency).
wait_js <- function(cond, timeout = 10) {
  t0 <- Sys.time()
  while (as.numeric(difftime(Sys.time(), t0, units = "secs")) < timeout) {
    if (isTRUE(js(cond))) return(TRUE)
    Sys.sleep(0.25)
  }
  FALSE
}
n_tray <- "$('.tray-chip:not(.tray-chip-empty)').length"
add_and_wait <- function(click_js) {
  before <- js(n_tray)
  js(click_js)
  wait_js(sprintf("%s > %d", n_tray, before)); idle(0.4)
}
add     <- function(id) add_and_wait(sprintf("document.querySelector('.btn-compare[data-id=\"%s\"]').click(); null", id))
add_any <- function(id) add_and_wait(sprintf("Shiny.setInputValue('compare_click', '%s', {priority:'event'}); null", id))
clear_tray <- function() {
  for (k in 1:3) { js("var r=$('.tray-chip-remove')[0]; if (r) r.click(); null"); idle(0.4) }
}
tray  <- function() unlist(js("$('.tray-chip:not(.tray-chip-empty) .tray-chip-name').map(function(){return $(this).text()}).get()"))
count <- function() as.integer(sub(" .*", "", js("$('#match_count').text()")))
rows  <- function() js("$('.school-row').length")
mapstat <- function() js("(function(){var m=HTMLWidgets.find('#map').getMap(); var b=m.getBounds(), n=0, inside=0, ring=0, nums=[];
  m.eachLayer(function(l){ var p = l.options && l.options.pane;
    if (p==='base' && l.getLatLng) { n++; if (b.contains(l.getLatLng())) inside++; } });
  ring = document.querySelectorAll('.leaflet-ring-pane path').length;   // drawn ring circles
  $('.leaflet-tooltip.map-num').each(function(){ nums.push($(this).text()); });
  // Selected-school marks drawn as identity icons carry their number in the class name.
  $('.leaflet-marker-icon.sel-icon').each(function(){ var k=/sel-num-([0-9]+)/.exec(this.className); if (k) nums.push(k[1]); });
  return {zoom: m.getZoom(), n: n, inside: inside, ring: ring, nums: nums};})()")
missing_loc <- function() { t <- js("$('.map-note').text()"); if (is.null(t) || !nzchar(t)) 0L else as.integer(sub(" .*", "", t)) }
map_fits <- function(id, label) {
  r <- mapstat()
  check(id, paste("map shows all markers:", label), r$n > 0 && r$inside == r$n && r$zoom <= 14,
        sprintf("(zoom %s, %s/%s in view)", r$zoom, r$inside, r$n))
}
mouse_to <- function(x, y) { b$Input$dispatchMouseEvent(type = "mouseMoved", x = x, y = y); Sys.sleep(0.6) }
el_center <- function(sel) js(sprintf("(function(){var e=document.querySelector(%s); e.scrollIntoView({block:'center', behavior:'instant'}); var r=e.getBoundingClientRect(); return [r.left+r.width/2, r.top+r.height/2];})()", q(sel)))
plot_point <- function(plot_id, meta, school, k = NULL) js(sprintf("(function(){var gd=document.getElementById(%s); gd.scrollIntoView({block:'center', behavior:'instant'});
  var i=gd.data.findIndex(function(t){var m=[].concat(t.meta)[0]; return m===%s && (%s===null || [].concat(t.customdata).indexOf(%s)>=0)});
  var t=gd.data[i], xs=[].concat(t.x), ys=[].concat(t.y), cd=[].concat(t.customdata);
  var k=%s; if (k===null) { k = cd.length>1 && %s!==null ? cd.indexOf(%s) : ys.length-1; while (k>0 && (ys[k]===null||ys[k]===undefined)) k--; }
  var fl=gd._fullLayout, r=gd.getBoundingClientRect();
  return [r.left + fl._size.l + fl.xaxis.l2p(xs[k]), r.top + fl._size.t + fl.yaxis.l2p(ys[k])];})()",
  q(plot_id), q(meta), q(school), q(school), if (is.null(k)) "null" else k, q(school), q(school)))
sel_colors <- function(plot_id) unlist(js(sprintf("(function(){var gd=document.getElementById(%s); var t=gd.data.filter(function(t){return [].concat(t.meta)[0]==='sel'})[0]; return [].concat(t.marker.color);})()", q(plot_id))))
# Full-page screenshot at 1440px wide; reset_view() returns to the 1600 x 1400 window.
full_page <- function(name) {
  b$Emulation$setDeviceMetricsOverride(width = 1440, height = 1000, deviceScaleFactor = 1, mobile = FALSE); Sys.sleep(1)
  h <- js("document.documentElement.scrollHeight")
  b$Emulation$setDeviceMetricsOverride(width = 1440, height = h, deviceScaleFactor = 1, mobile = FALSE)
  Sys.sleep(1.5); js("window.scrollTo(0,0); null"); shot(name)
}
reset_view <- function() { b$Emulation$setDeviceMetricsOverride(width = 1600, height = 1400, deviceScaleFactor = 1, mobile = FALSE); Sys.sleep(1) }
# Final-polish helpers (A1-A5, B1-B3).
cur_step <- function(view) js(sprintf("$('.view-%s .step-btn.is-current').map(function(){return this.getAttribute('data-step')}).get().join('|')", view))
step_click <- function(view, step) { js(sprintf("$('.view-%s .step-btn[data-step=\"%s\"]').click(); null", view, step)); idle(1.5) }
# Show the tooltip of an info button (keyboard focus) and return its text.
tip_text <- function(key) {
  t <- js(sprintf("(function(){var b=$('.info-tip[data-tip=\"%s\"]:visible')[0]; if (!b) return ''; b.scrollIntoView({block:'center', behavior:'instant'}); b.focus(); return 1;})()", key))
  if (identical(t, "")) return("")
  wait_js("!!document.querySelector('.tooltip.show .tooltip-inner')", 5)
  txt <- js("(function(){var e=document.querySelector('.tooltip.show .tooltip-inner'); return e ? e.textContent : '';})()")
  js("document.activeElement.blur(); null"); Sys.sleep(0.4)
  txt
}
open_about <- function(view) {
  js(sprintf("$('.view-%s .app-footer .js-about-data').click(); null", view))
  wait_js("$('.modal.show .modal-body').length === 1", 8); Sys.sleep(0.5)
  js("$('.modal.show').text().replace(/\\s+/g,' ')")
}
close_about <- function() { js("$('.modal.show .modal-footer button').click(); null"); wait_js("$('.modal.show').length === 0", 5); Sys.sleep(0.4) }
visible_codes <- function() js("$('.section-title:visible, .section-mini:visible, h2:visible, h3:visible').filter(function(){return /^\\s*[12][a-f]\\b/.test($(this).text())}).length + $('.section-id').length")
# 2b label geometry: label/label overlaps, leader lines crossing other labels, labels
# covering dots, and leader lines that do not start at their own marker.
size_label_problems <- function() unlist(js("(function(){var gd=document.getElementById('size_plot'); var bad=[], labs=[], arrows=[];
  function hit(a,b){return a.left<b.right && b.left<a.right && a.top<b.bottom && b.top<a.bottom;}
  var fl=gd._fullLayout, r0=gd.getBoundingClientRect(), sel=gd.data.filter(function(t){return [].concat(t.meta)[0]==='sel'})[0];
  gd.layout.annotations.forEach(function(a,j){ if (!a.name) return; var g=gd.querySelector('.annotation[data-index=\"'+j+'\"]');
    var t=g.querySelector('.annotation-text-g rect.bg')||g.querySelector('.annotation-text-g'), ar=g.querySelector('.annotation-arrow-g path');
    labs.push({id:String(a.name), r:t.getBoundingClientRect()}); arrows.push({id:String(a.name), r: ar ? ar.getBoundingClientRect() : null});
    var k=[].concat(sel.customdata).map(String).indexOf(String(a.name)), mx=r0.left+fl._size.l+fl.xaxis.l2p([].concat(sel.x)[k]);
    var ab=ar ? ar.getBoundingClientRect() : null;
    if (!ab || Math.min(Math.abs(ab.left-mx), Math.abs(ab.right-mx)) > 8) bad.push('leader not at marker '+a.name); });
  for (var i=0;i<labs.length;i++) for (var k=0;k<labs.length;k++) { if (i===k) continue;
    if (i<k && hit(labs[i].r, labs[k].r)) bad.push('labels overlap '+labs[i].id+'/'+labs[k].id);
    if (arrows[k].r && hit(labs[i].r, arrows[k].r)) bad.push('leader '+arrows[k].id+' crosses label '+labs[i].id); }
  var pts=[].slice.call(gd.querySelectorAll('.scatterlayer .point')).map(function(p){return p.getBoundingClientRect()});
  labs.forEach(function(l){ var n=pts.filter(function(p){return hit(l.r,p)}).length; if (n) bad.push('label '+l.id+' covers '+n+' dots'); });
  return bad;})()"))
# 2c/2d row labels as displayed (line breaks as spaces) and whether any is cut off.
dot_labels <- function(plot_id) unlist(js(sprintf("(function(){var gd=document.getElementById(%s);
  return gd.layout.annotations.filter(function(a){return a.yanchor==='top'}).map(function(a){return a.text.replace(/<br>/g,' ');});})()", q(plot_id))))
dot_labels_fit <- function(plot_id) isTRUE(js(sprintf("(function(){var gd=document.getElementById(%s), r=gd.getBoundingClientRect(), ok=true;
  gd.layout.annotations.forEach(function(a,j){ if (a.yanchor!=='top') return; var e=gd.querySelector('.annotation[data-index=\"'+j+'\"] .annotation-text-g');
    var b=e.getBoundingClientRect(); if (b.left < r.left-1 || b.right > r.right+1) ok=false; }); return ok;})()", q(plot_id))))
# Load the app in a fresh page (new Shiny session) and wait until the list is filled.
fresh_start <- function() {
  reset_view()
  loaded <- b$Page$loadEventFired(wait_ = FALSE)
  b$Page$navigate(url, wait_ = FALSE)
  b$wait_for(loaded)
  for (i in 1:60) { if (isTRUE(js("$('.school-row').length > 0"))) break; Sys.sleep(0.5) }
  idle(2.5)
}
# Screenshot of exactly what fits in a w x h window (top of the page).
viewport_shot <- function(name, w, h) {
  b$Emulation$setDeviceMetricsOverride(width = w, height = h, deviceScaleFactor = 1, mobile = FALSE)
  Sys.sleep(1.5); js("window.scrollTo(0,0); null"); Sys.sleep(0.4)
  writeBin(jsonlite::base64_dec(b$Page$captureScreenshot(format = "png")$data), file.path(out_dir, name))
}

if (use_browser) {
  if ("explore" %in% modules) source("scripts/tests/test_explore.R", local = TRUE)
  if ("compare" %in% modules) source("scripts/tests/test_compare.R", local = TRUE)

  cat("\n== E10 app log ==\n")
  if (is.null(app)) {
    cat("[SKIP] E10  app log not available for a deployed app (see rsconnect::showLogs())\n")
  } else {
    Sys.sleep(1)
    log <- readLines(log_file, warn = FALSE)
    bad <- grep("Warning|Error", log, value = TRUE)
    check("E10", "app printed no warnings or errors during the walkthrough", length(bad) == 0,
          if (length(bad)) paste(head(bad, 3), collapse = " | ") else "")
  }
  b$close()
  if (!is.null(app)) app$kill()
}

cat(sprintf("\nTOTAL: %d passed, %d failed. Screenshots in %s\n", sum(results$ok), sum(!results$ok), normalizePath(out_dir)))
write.csv(results, file.path(out_dir, "test_results.csv"), row.names = FALSE)
quit(status = if (all(results$ok)) 0 else 1)
