# scripts/walkthrough.R
# Automated end-to-end walkthrough of the Ontario School Explorer (DEV ONLY).
#
# Usage, from the repo root:
#   Rscript scripts/walkthrough.R [output_dir]                 # starts the app locally
#   Rscript scripts/walkthrough.R --url=https://... [output_dir]   # tests a deployed app
#
# Without --url it starts the app itself on a free local port, drives it in a headless Chromium
# browser with real clicks and mouse events, prints PASS/FAIL for every check (IDs match
# docs/TESTING.md), saves screenshots to output_dir (default: a temp folder), and fails
# if the app printed any warning or error while running.
#
# Dev-only requirements (NOT used by the app, excluded from deployment via .rscignore):
#   install.packages("chromote")   # brings processx and jsonlite
#   plus Google Chrome or Microsoft Edge. If chromote cannot find Chrome, the script
#   falls back to the default Edge path on Windows; or set CHROMOTE_CHROME yourself.

args <- commandArgs(TRUE)
remote_url <- sub("^--url=", "", grep("^--url=", args, value = TRUE))
args <- grep("^--url=", args, value = TRUE, invert = TRUE)
out_dir <- if (length(args)) args[1] else file.path(tempdir(), "ose-walkthrough")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
stopifnot(file.exists("app.R"))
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

# Data facts used by the checks (same loader the app uses).
suppressMessages(source("R/data_processing.R"))
D <- load_school_data()
S <- D$schools
n_in <- function(muni, yr = "2024-2025") sum(S$year == yr & S$municipality %in% muni)
cnt <- table(S$municipality[S$year == "2024-2025"])
single_muni <- names(cnt)[cnt == 1][1]

# ---- Helpers ---------------------------------------------------------------------------
library(chromote)
b <- ChromoteSession$new(width = 1600, height = 1400)
js <- function(code) b$Runtime$evaluate(code, returnByValue = TRUE)$result$value
idle <- function(extra = 1) {
  Sys.sleep(0.3)
  for (i in 1:80) { if (isTRUE(js("!document.documentElement.classList.contains('shiny-busy')"))) break; Sys.sleep(0.25) }
  Sys.sleep(extra)
}
results <- data.frame(id = character(), check = character(), ok = logical(), detail = character())
check <- function(id, label, ok, detail = "") {
  ok <- isTRUE(ok)
  results[nrow(results) + 1, ] <<- list(id, label, ok, as.character(detail))
  cat(sprintf("[%s] %-4s %s %s\n", if (ok) "PASS" else "FAIL", id, label, detail))
}
shot <- function(name, selector = "body") b$screenshot(file.path(out_dir, name), selector = selector, wait_ = TRUE)
q <- function(x) jsonlite::toJSON(x, auto_unbox = TRUE)
set_muni <- function(m) { js(sprintf("$('#f_muni')[0].selectize.setValue(%s); null", q(m))); idle(2) }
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
  return {zoom: m.getZoom(), n: n, inside: inside, ring: ring, nums: nums};})()")
missing_loc <- function() { t <- js("$('.map-note').text()"); if (is.null(t) || !nzchar(t)) 0L else as.integer(sub(" .*", "", t)) }
map_fits <- function(id, label) {
  r <- mapstat()
  check(id, paste("map shows all markers:", label), r$n > 0 && r$inside == r$n && r$zoom <= 14,
        sprintf("(zoom %s, %s/%s in view)", r$zoom, r$inside, r$n))
}
mouse_to <- function(x, y) { b$Input$dispatchMouseEvent(type = "mouseMoved", x = x, y = y); Sys.sleep(0.6) }
el_center <- function(sel) js(sprintf("(function(){var e=document.querySelector(%s); e.scrollIntoView({block:'center'}); var r=e.getBoundingClientRect(); return [r.left+r.width/2, r.top+r.height/2];})()", q(sel)))
plot_point <- function(plot_id, meta, school, k = NULL) js(sprintf("(function(){var gd=document.getElementById(%s); gd.scrollIntoView({block:'center'});
  var i=gd.data.findIndex(function(t){var m=[].concat(t.meta)[0]; return m===%s && (%s===null || [].concat(t.customdata).indexOf(%s)>=0)});
  var t=gd.data[i], xs=[].concat(t.x), ys=[].concat(t.y), cd=[].concat(t.customdata);
  var k=%s; if (k===null) { k = cd.length>1 && %s!==null ? cd.indexOf(%s) : ys.length-1; while (k>0 && (ys[k]===null||ys[k]===undefined)) k--; }
  var fl=gd._fullLayout, r=gd.getBoundingClientRect();
  return [r.left + fl._size.l + fl.xaxis.l2p(xs[k]), r.top + fl._size.t + fl.yaxis.l2p(ys[k])];})()",
  q(plot_id), q(meta), q(school), q(school), if (is.null(k)) "null" else k, q(school), q(school)))
sel_colors <- function(plot_id) unlist(js(sprintf("(function(){var gd=document.getElementById(%s); var t=gd.data.filter(function(t){return [].concat(t.meta)[0]==='sel'})[0]; return [].concat(t.marker.color);})()", q(plot_id))))

# ---- Run ------------------------------------------------------------------------------
b$Page$navigate(url); b$Page$loadEventFired(timeout = 30)
for (i in 1:60) { if (isTRUE(js("$('.school-row').length > 0"))) break; Sys.sleep(0.5) }
idle(2.5)
TOR <- n_in("Toronto")

cat("\n== T1 filters update map, list and count together ==\n")
check("T1", "default Toronto: count = list rows = markers + unmapped", count() == TOR && rows() == TOR && mapstat()$n + missing_loc() == TOR,
      sprintf("(count %s, rows %s, markers %s)", count(), rows(), mapstat()$n))
for (st in list(list("f_type", "Catholic"), list("f_lang", "French"), list("f_year", "2023-2024"))) {
  set_sel(st[[1]], st[[2]])
  check("T1", sprintf("after %s = %s", st[[1]], st[[2]]), count() == rows() && mapstat()$n + missing_loc() == rows(),
        sprintf("(count %s, rows %s, markers %s)", count(), rows(), mapstat()$n))
}
set_muni("Ottawa")
check("T1", "after municipality = Ottawa", count() == rows() && mapstat()$n + missing_loc() == rows(),
      sprintf("(count %s, rows %s)", count(), rows()))

cat("\n== T2 reset ==\n")
js("$('#reset_filters').click(); null"); idle(2.5)
check("T2", "reset restores Toronto / All / All / latest year",
      identical(js("[$('#f_muni').val(), $('#f_type').val(), $('#f_lang').val(), $('#f_year').val()].join('|')"),
                "Toronto|All|All|2024-2025") && count() == TOR)

cat("\n== T14 empty state ==\n")
set_muni("Hamilton"); set_sel("f_type", "Provincial")
check("T14", "0 matches: count, list message, reset button, map overlay",
      count() == 0 && isTRUE(js("$('.empty-state').is(':visible') && $('.js-reset-filters').length===1 && $('.map-empty').is(':visible')")))
shot("T14_empty_state.png", ".main-grid")
js("$('.js-reset-filters').click(); null"); idle(2.5)
check("T14", "empty-state reset button restores defaults", count() == TOR)

cat("\n== E1 map fits all markers after every municipality change ==\n")
map_fits("E1", "Toronto")
set_muni("Ottawa");   map_fits("E1", "Ottawa")
shot("E1_ottawa_map.png", ".main-grid")
set_muni("Hamilton"); map_fits("E1", "Hamilton")
set_muni(single_muni); r <- mapstat()
check("E1", paste("single school uses zoom 14:", single_muni), r$n == 1 && r$inside == 1 && r$zoom == 14, sprintf("(zoom %s)", r$zoom))
set_muni("Toronto"); map_fits("E1", "Toronto again")

cat("\n== T3/T4/T5 inspect (marker click, row click) never adds ==\n")
ids <- unlist(js("$('.school-row').map(function(){return this.getAttribute('data-id')}).get()"))
target <- ids[120]
js(sprintf("(function(){var l=HTMLWidgets.find('#map').getMap().layerManager.getLayer('marker', %s);
  l._path.dispatchEvent(new MouseEvent('click', {bubbles:true, cancelable:true, view:window}));
  l._path.dispatchEvent(new MouseEvent('mouseout', {bubbles:true})); if (l.closeTooltip) l.closeTooltip(); return 1;})()", q(target)))
idle(1.2)
name_t <- S$school_name[S$year == "2024-2025" & S$school_id == target]
check("T3", "marker click highlights the row, scrolls it into view, fills details",
      identical(js("$('.school-row.is-inspected .school-name').text()"), name_t) &&
        grepl(name_t, js("$('#details .section-title').text()"), fixed = TRUE) &&
        isTRUE(js("(function(){var b=document.getElementById('school_list_scroll').getBoundingClientRect(), r=$('.school-row.is-inspected')[0].getBoundingClientRect(); return r.top>=b.top-1 && r.bottom<=b.bottom+1;})()")),
      paste0("(", name_t, ")"))
row_id <- ids[5]
js(sprintf("$('.school-row[data-id=\"%s\"] .school-name').click(); null", row_id)); idle(1)
name_r <- S$school_name[S$year == "2024-2025" & S$school_id == row_id]
t4 <- c(ring = mapstat()$ring == 1,
        details = grepl(name_r, js("$('#details .section-title').text()"), fixed = TRUE),
        label = identical(js("$('.leaflet-tooltip.map-name-inspected').text()"), name_r))
check("T4", "row click draws the outer ring on its marker and fills details", all(t4),
      paste0("(", name_r, "; ", paste(names(t4), t4, sep = "=", collapse = ", "), ")"))
check("T5", "inspecting (marker or row) did not add to comparison", length(tray()) == 0)

cat("\n== T6/T7/T8/T9 tray ==\n")
js("document.getElementById('school_list_scroll').scrollTop = 0; null")
add("895407")
check("T8", "Compare button disabled with 1 school", isTRUE(js("$('.js-go-compare').prop('disabled')")))
add("729019")
check("T8", "Compare button enabled with 2 schools", identical(js("$('.js-go-compare').prop('disabled')"), FALSE) &&
        identical(js("$('.js-go-compare').text()"), "Compare 2 schools"))
check("T6", "adding updates tray chips, row badges, buttons and numbered markers",
      length(tray()) == 2 && js("$('.school-row .num-badge').length") == 2 &&
        js("$('.btn-compare.is-added').length") == 2 && identical(sort(unlist(mapstat()$nums)), c("1", "2")))
check("T5", "adding did not change the inspected school", grepl(name_r, js("$('#details .section-title').text()"), fixed = TRUE))
add("949353")
check("T7", "max 3: all other + Compare buttons disabled", js("$('.btn-compare[disabled]').length") == rows() - 3)
js("$('.btn-compare[disabled]')[0].click(); null"); idle(0.5)
check("T7", "clicking a disabled button adds nothing", length(tray()) == 3)
check("T9", "numbers follow selection order",
      identical(tray(), c("Bloor Collegiate Institute", "Madonna Catholic Secondary School", "Victoria Park Collegiate Institute")))
shot("T7_three_added.png")
set_sel("sort_by", "enrolment")
badge_map <- function() unlist(js("$('.school-row .num-badge').map(function(){return $(this).text()+':'+$(this).closest('.school-row').attr('data-id')}).get()"))
check("T9", "sorting by enrolment keeps the numbers", identical(sort(badge_map()), c("1:895407", "2:729019", "3:949353")))
set_sel("sort_by", "selected")
js("$('.tray-chip-remove')[0].click(); null"); idle(0.8)
check("T9", "removing #1 renumbers the rest (tray, badges, markers)",
      identical(tray(), c("Madonna Catholic Secondary School", "Victoria Park Collegiate Institute")) &&
        identical(sort(badge_map()), c("1:729019", "2:949353")) && identical(sort(unlist(mapstat()$nums)), c("1", "2")))
add("895407")   # back to 3 for the next steps (now #3)
pos <- el_center(".btn-compare.is-added"); mouse_to(pos[[1]], pos[[2]])
check("E3", "hovered '✓ Added' button reads 'Remove'",
      identical(js("(function(){var b=$('.btn-compare.is-added:hover')[0]; return b ? b.innerText.trim() : '';})()"), "Remove"))
mouse_to(5, 5)
check("E3", "tray chips have a full-name tooltip", identical(unlist(js("$('.tray-chip:not(.tray-chip-empty)').map(function(){return this.getAttribute('title')}).get()")), tray()))

cat("\n== E2 tray drop rule ==\n")
set_sel("f_type", "Public")
check("E2", "type change keeps tray schools (even hidden ones), no notification",
      length(tray()) == 3 && !isTRUE(js("$('.shiny-notification').length > 0")))
set_sel("f_type", "All")

cat("\n== T10 navigation preserves state ==\n")
set_sel("sort_by", "enrolment")
js("document.getElementById('school_list_scroll').scrollTop = 500; HTMLWidgets.find('#map').getMap().setView([43.7, -79.4], 12, {animate:false}); null"); idle(1)
snap <- function() js("JSON.stringify({f: [$('#f_muni').val(), $('#f_type').val(), $('#f_lang').val(), $('#f_year').val()],
  sort: $('#sort_by').val(), scroll: document.getElementById('school_list_scroll').scrollTop,
  inspected: $('#details .section-title').text().replace(/\\s+/g,' ').trim(),
  tray: $('.tray-chip:not(.tray-chip-empty) .tray-chip-name').map(function(){return $(this).text()}).get(),
  zoom: HTMLWidgets.find('#map').getMap().getZoom(), c: HTMLWidgets.find('#map').getMap().getCenter().lat.toFixed(3)})")
before <- snap()
js("$('.js-go-compare').click(); null"); idle(3)
check("T10", "Compare button opens the comparison view", isTRUE(js("$('.view-compare').is(':visible')")))
js("$('#back_to_map').click(); null"); idle(1.5)
js("$('#nav_compare').click(); null"); idle(1.5); js("$('#nav_explore').click(); null"); idle(1.5)
check("T10", "two round trips keep filters, tray, inspected school, sort, list scroll, map view", identical(before, snap()))
set_sel("sort_by", "selected")

cat("\n== Comparison view ==\n")
js("$('.js-go-compare').click(); null"); idle(3)
check("E7", "comparison shows 2a + 5 charts", js("$('.view-compare .js-plotly-plot').length") == 5 &&
        js("$('#compare_selected .selected-item').length") == 3)
# T11 hover: 2a item and a chart mark (real mouse events)
pos <- el_center("#compare_selected .selected-item:nth-child(2)"); mouse_to(pos[[1]], pos[[2]])
hl <- js("String(window.oseHighlight)")
check("T11", "hovering a 2a name highlights it in every chart (teal), others fade",
      hl == "949353" && all(vapply(c("size_plot", "math_plot", "osslt_plot"), function(p) {
        cl <- sel_colors(p); sum(cl == "#0F8A7E") == 1 }, TRUE)) &&
        isTRUE(js("$('#compare_selected .selected-list.has-hl .selected-item:not(.is-hl)').length === 2")))
shot("T11_hover_teal.png")
mouse_to(5, 5); Sys.sleep(0.4)
check("T11", "moving away restores the default", identical(js("String(window.oseHighlight)"), "null") &&
        all(sel_colors("math_plot") == "#FFFFFF"))
pt <- plot_point("math_plot", "sel", "729019"); mouse_to(pt[[1]], pt[[2]])
check("T11", "hovering a 2c marker highlights that school", identical(js("String(window.oseHighlight)"), "729019"))
mouse_to(5, 5)
# T13 trend gaps
check("T13", "OSSLT trend: carried years have no point, gaps not bridged, band labelled",
      isTRUE(js("(function(){var gd=document.getElementById('trend_osslt'); var ls=gd.data.filter(function(t){return [].concat(t.meta)[0]==='line'});
        // x positions 3-4 are 2019-20 and 2020-21. No point may sit there, and no line
        // segment (two consecutive non-null points) may span from <= 2 to >= 5.
        return ls.every(function(t){var x=[].concat(t.x), y=[].concat(t.y), ok=t.connectgaps===false;
          for (var i=0;i<x.length;i++) { if (y[i]!==null && (x[i]===3||x[i]===4)) ok=false;
            if (i>0 && y[i]!==null && y[i-1]!==null && x[i-1]!==null && x[i]!==null && x[i-1]<=2 && x[i]>=5) ok=false; }
          return ok;}) &&
          gd.layout.annotations.some(function(a){return /No<br>new<br>assessment/.test(a.text)});})()")))
check("E6", "both trend panels share one y range",
      isTRUE(js("JSON.stringify(document.getElementById('trend_math').layout.yaxis.range) === JSON.stringify(document.getElementById('trend_osslt').layout.yaxis.range)")))
# E9 label dodging: labels on the same side and x are >= 12px apart
check("E9", "2f labels at the same position are at least 12px apart",
      isTRUE(js("(function(){var ok=true; ['trend_math','trend_osslt'].forEach(function(id){var gd=document.getElementById(id); var groups={};
        gd.layout.annotations.forEach(function(a,j){ if (!a.name) return; var el=gd.querySelector('.annotation[data-index=\"'+j+'\"] .annotation-text-g'); if (!el) return;
          var r=el.getBoundingClientRect(); var k=a.x+'|'+(a.ax>0?'R':'L'); (groups[k]=groups[k]||[]).push((r.top+r.bottom)/2); });
        Object.keys(groups).forEach(function(k){var v=groups[k].sort(function(a,b){return a-b}); for (var i=1;i<v.length;i++) if (v[i]-v[i-1] < 12) ok=false; }); }); return ok;})()")))
shot("E9_trend_labels.png", ".panel-trend")
js("$('#back_to_map').click(); null"); idle(1)

cat("\n== T12 missing values ==\n")
js("Shiny.setInputValue('tray_remove', '895407', {priority:'event'}); null"); idle(0.6)
add_any("901908")                      # ALPHA II Alternative School: no enrolment, no results
js("$('.js-go-compare').click(); null"); idle(3)
check("T12", "missing results show 'N/A — status', no dot, not drawn at 0",
      grepl("N/A \u2014 Not reported in source data", js("$('#math_plot').text()"), fixed = TRUE) &&
        isTRUE(js("(function(){var gd=document.getElementById('math_plot'); var t=gd.data.filter(function(t){return [].concat(t.meta)[0]==='sel'})[0]; return [].concat(t.customdata).indexOf('901908') < 0;})()")))
check("T12", "missing enrolment says 'Enrolment unavailable' and is excluded from 2b",
      grepl("Enrolment unavailable", js("$('#compare_selected').text()")) && grepl("without enrolment data", js("$('#size_note').text()")))
shot("T12_missing_values.png")

cat("\n== E5 pre-2021-22 year ==\n")
set_sel("f_year", "2019-2020"); idle(1)
check("E5", "2019-20: Academic/Applied rows and the 2018-19 reference period",
      grepl("Academic", js("$('#math_plot .ytick text').text()")) && grepl("2018\u201319 assessment", js("$('#math_period').text()")))
shot("E5_2019_academic_applied.png")
set_sel("f_year", "2024-2025")

cat("\n== E4 validation ==\n")
js("$('#back_to_map').click(); null"); idle(1); clear_tray()
js("$('#nav_compare').click(); null"); idle(1.5)
check("E4", "comparison view with fewer than 2 schools shows a message and Back button",
      isTRUE(js("$('.compare-invalid').is(':visible') && $('#back_to_map_invalid').is(':visible')")))
js("$('#back_to_map_invalid').click(); null"); idle(1)

cat("\n== E2 municipality change drops tray ==\n")
add("895407"); add("729019"); set_muni("Ottawa")
check("E2", "municipality change empties the tray and names the dropped schools",
      wait_js(paste0(n_tray, " === 0 && /Removed from comparison/.test($('.shiny-notification').text())")))
map_fits("E1", "Ottawa after tray drop")

cat("\n== E11 responsive layout ==\n")
set_muni("Toronto")
for (w in c(800, 1024, 1280)) {
  b$Emulation$setDeviceMetricsOverride(width = w, height = 1000, deviceScaleFactor = 1, mobile = FALSE)
  Sys.sleep(1.5)
  r <- js("(function(){var m=document.querySelector('.panel-map').getBoundingClientRect(), l=document.querySelector('.panel-list').getBoundingClientRect(), lines=0;
    document.querySelectorAll('.school-row .school-name').forEach(function(e){var lh=parseFloat(getComputedStyle(e).lineHeight)||16;
      lines=Math.max(lines, Math.round(e.getBoundingClientRect().height/lh));});
    return {stacked: l.top >= m.bottom - 1, lines: lines, overflow: document.documentElement.scrollWidth > window.innerWidth + 1};})()")
  check("E11", sprintf("%dpx: %s, school names <= 2 lines, no horizontal scroll", w,
                       if (w < 1100) "map and list stacked" else "side by side"),
        r$lines <= 2 && !r$overflow && identical(r$stacked, w < 1100),
        sprintf("(stacked %s, max %s lines)", r$stacked, r$lines))
  if (w == 800) shot("E11_responsive_800.png")
}
b$Emulation$setDeviceMetricsOverride(width = 1600, height = 1400, deviceScaleFactor = 1, mobile = FALSE)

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
cat(sprintf("\nTOTAL: %d passed, %d failed. Screenshots in %s\n", sum(results$ok), sum(!results$ok), normalizePath(out_dir)))
write.csv(results, file.path(out_dir, "walkthrough_results.csv"), row.names = FALSE)
quit(status = if (all(results$ok)) 0 else 1)
