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
# region = "border" keeps the element's padding (chromote crops to the content box by default).
shot <- function(name, selector = "body", region = "content", expand = NULL)
  b$screenshot(file.path(out_dir, name), selector = selector, region = region, expand = expand, wait_ = TRUE)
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

# ---- Run ------------------------------------------------------------------------------
b$Page$navigate(url); b$Page$loadEventFired(timeout = 30)
for (i in 1:60) { if (isTRUE(js("$('.school-row').length > 0"))) break; Sys.sleep(0.5) }
idle(2.5)
TOR <- n_in("Toronto")

cat("\n== A1-A5 self-explanatory layer (map view) ==\n")
howto <- js("$('.howto').text().replace(/\\s+/g,' ')")
check("A1", "How to use strip: audience, no ranking, 3 steps (filters, inspect, + Compare)",
      js("$('.howto .howto-step').length") == 3 && grepl("Grade 9", howto) && grepl("does not rank", howto) &&
        grepl("municipality", howto) && grepl("map or list", howto) && grepl("+ Compare", howto, fixed = TRUE))
check("A2", "step pill: Explore is current with an empty tray", identical(cur_step("explore"), "explore"))
tips <- c(year = tip_text("year"), enrolment = tip_text("enrolment"))
check("A3", "Data year tooltip explains record year vs assessment period",
      grepl("school year of the ministry record", tips[["year"]]) && grepl("2018–19", tips[["year"]]), substr(tips[["year"]], 1, 60))
check("A3", "Total enrolment tooltip: all grades, rounded to the nearest 5, not published under 50 students",
      grepl("every grade", tips[["enrolment"]]) && grepl("nearest 5", tips[["enrolment"]]) &&
        grepl("fewer than 50 students", tips[["enrolment"]]), substr(tips[["enrolment"]], 1, 60))
about <- open_about("explore")
check("A4", "About the data (map view footer): source, licence, D2/D3/D4/D6, rounding, not a rating, glossary cited",
      all(vapply(c("Open Government Licence", "2017–18 to 2024–25", "continuing-education", "nearest 5",
                   "Not published: the school has fewer than 50 students", "Unavailable: the school board did not provide",
                   "neither is placed on the school-size chart",
                   "Not reported in source data", "never shown as 0", "EQAO assessments changed in 2021–22",
                   "both trends (math and literacy) start in 2021–22",
                   "No new assessment in 2019–20", "not an overall rating", "School Information Finder glossary"),
                 grepl, TRUE, x = about, fixed = TRUE)) &&
        !grepl("suppress", about, ignore.case = TRUE) &&
        isTRUE(js("$('.modal.show a[href*=\"glossary.asp\"]').length === 1")))
shot("A4_about_modal.png")
# The modal scrolls inside a fixed layer, so make the window tall enough to show it whole first.
b$Emulation$setDeviceMetricsOverride(width = 1600, height = 2400, deviceScaleFactor = 1, mobile = FALSE); Sys.sleep(1)
js("(function(){var s=$('.modal.show .about-sec').filter(function(){return $(this).find('.about-h').text()==='Enrolment'})[0]; s.id='about-enrol'; return 1;})()")
shot("D4_about_enrolment.png", "#about-enrol", region = "border", expand = 12); reset_view()
close_about()
check("A5", "no figure codes (1a, 1b, ...) in visible headings (map view)", visible_codes() == 0)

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
check("A2", "step pill: Select is current once a school is in the tray", identical(cur_step("explore"), "select"))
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
step_click("explore", "compare"); step_click("compare", "explore")
check("T10", "two round trips (Compare button + Back; step pill both ways) keep filters, tray, inspected school, sort, list scroll, map view",
      identical(before, snap()))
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
# D2: both trends start at the first comparable EQAO year (2021-22, ministry glossary).
yrs <- sort(unique(S$year))
want_x <- year_label(yrs[yrs >= EQAO_COMPARABLE_START])
ticks <- function(id) unlist(js(sprintf("[].concat(document.getElementById(%s).layout.xaxis.ticktext)", q(id))))
check("D2", "2f OSSLT trend starts at 2021–22: x labels are 2021–22 to 2024–25 only, none before",
      identical(ticks("trend_osslt"), want_x) && !any(substr(ticks("trend_osslt"), 1, 4) < "2021"),
      paste0("(", paste(ticks("trend_osslt"), collapse = ", "), ")"))
check("D2", "2f math trend uses the same years",
      identical(ticks("trend_math"), want_x))
notes <- c(math = js("$('#trend_math_note').text()"), osslt = js("$('#trend_osslt_note').text()"))
check("D2", "both trend notes explain the 2021–22 start; math keeps the Academic/Applied sentence",
      all(grepl("Starts at 2021–22: EQAO changed its assessments that year", notes, fixed = TRUE)) &&
        all(grepl("advises against comparing", notes, fixed = TRUE)) &&
        grepl("Academic and Applied", notes[["math"]], fixed = TRUE) &&
        grepl("literacy chart above", notes[["osslt"]], fixed = TRUE),
      substr(notes[["osslt"]], 1, 70))
# T13 trend gaps: lines are never joined across a missing year, and the 2019-21
# "No new assessment" band can no longer appear in 2f.
check("T13", "2f: gaps never bridged (connectgaps off), no 'No new assessment' band",
      isTRUE(js("['trend_math','trend_osslt'].every(function(id){var gd=document.getElementById(id);
        var ls=gd.data.filter(function(t){return [].concat(t.meta)[0]==='line'});
        return ls.length > 0 && ls.every(function(t){return t.connectgaps===false;}) &&
          !gd.layout.annotations.some(function(a){return /No<br>new<br>assessment/.test(a.text)});})")))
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

cat("\n== T12 / D4 missing values (results; enrolment SP vs NA) ==\n")
for (id in c("895407", "949353")) { js(sprintf("Shiny.setInputValue('tray_remove', '%s', {priority:'event'}); null", id)); idle(0.6) }
sp_id <- "901908"   # ALPHA II Alternative School: enrolment "SP", no results
na_id <- "899704"   # Caring and Safe School 3: enrolment "NA" in 2024-25
s25t <- S[S$year == "2024-2025" & S$municipality %in% "Toronto", ]
code_of <- function(id) s25t$enrolment_source_code[s25t$school_id == id]
name_of <- function(id) s25t$school_name[s25t$school_id == id]
enrol_box <- function() js("$('#details .details-enrol').text().replace(/\\s+/g,' ').trim()")
list_cell <- function(id) js(sprintf("(function(){var e=$('.school-row[data-id=\"%s\"] .enrol-value')[0]; return e ? e.textContent.trim()+'|'+(e.getAttribute('title')||'') : '';})()", id))
inspect_row <- function(id) {
  js(sprintf("(function(){var e=document.querySelector('.school-row[data-id=\"%s\"] .school-name'); e.scrollIntoView({block:'center', behavior:'instant'}); e.click(); return 1;})()", id))
  wait_js(sprintf("$('#details .section-title').text().indexOf(%s) >= 0", q(name_of(id))), 8); idle(0.5)
}
inspect_row(sp_id)
check("D4", "SP school, 1d details and list: 'Fewer than 50 students (enrolment not published)', list 'under 50', no bar",
      identical(code_of(sp_id), "SP") && startsWith(enrol_box(), "Fewer than 50 students (enrolment not published)") &&
        identical(list_cell(sp_id), "under 50|Enrolment not published (fewer than 50 students)") &&
        isTRUE(js(sprintf("$('.school-row[data-id=\"%s\"] .bar-fill').length === 0", sp_id))),
      paste0("(", enrol_box(), ")"))
js("document.querySelector('.panel-details').scrollIntoView({block:'center', behavior:'instant'}); null"); Sys.sleep(0.4)
shot("D4_sp_details_1d.png", ".panel-details", region = "border", expand = 4)
inspect_row(na_id)
check("D4", "NA school (2024-25), 1d details and list: 'Enrolment unavailable', list 'unavailable', no bar",
      identical(code_of(na_id), "NA") && identical(enrol_box(), "Enrolment unavailable") &&
        identical(list_cell(na_id), "unavailable|Enrolment unavailable") &&
        isTRUE(js(sprintf("$('.school-row[data-id=\"%s\"] .bar-fill').length === 0", na_id))),
      paste0("(", enrol_box(), ")"))
add_any(sp_id); add_any(na_id)                 # tray: 729019 (number), SP, NA
js("$('.js-go-compare').click(); null"); idle(3)
check("T12", "missing results show 'N/A — status', no dot, not drawn at 0",
      grepl("N/A — Not reported in source data", js("$('#math_plot').text()"), fixed = TRUE) &&
        isTRUE(js(sprintf("(function(){var gd=document.getElementById('math_plot'); var t=gd.data.filter(function(t){return [].concat(t.meta)[0]==='sel'})[0]; return [].concat(t.customdata).indexOf('%s') < 0;})()", sp_id))))
meta <- unlist(js("$('#compare_selected .selected-meta').map(function(){return $(this).text()}).get()"))
check("D4", "2a: SP school reads 'Under 50 students (not published)', NA school 'Enrolment unavailable'",
      length(meta) == 3 && grepl("Under 50 students (not published)", meta[2], fixed = TRUE) &&
        grepl("Enrolment unavailable", meta[3], fixed = TRUE) && grepl("[0-9] students$", meta[1]),
      paste0("(", paste(meta, collapse = " | "), ")"))
n_sp <- sum(s25t$enrolment_source_code %in% "SP"); n_na <- sum(s25t$enrolment_source_code %in% "NA")
want_note <- c(
  sprintf("%d schools in Toronto have fewer than 50 students (enrolment not published) and %d have no enrolment data; neither group is shown on this chart.", n_sp, n_na),
  sprintf("Of the selected schools, %s has fewer than 50 students (enrolment not published) and %s has no enrolment data.", name_of(sp_id), name_of(na_id)))
note <- js("$('#size_note').text().replace(/\\s+/g,' ').trim()")
check("D4", "2b note counts SP and NA schools separately and names the selected ones",
      identical(note, paste(want_note, collapse = " ")), paste0("(\"", note, "\")"))
n_num <- sum(!is.na(s25t$enrolment_value)) - 1   # numbered schools other than the one selected
check("T12", "schools without a published enrolment are left out of 2b (no dot, never drawn at 0)",
      isTRUE(js(sprintf("(function(){var gd=document.getElementById('size_plot');
        var ctx=gd.data.filter(function(t){return [].concat(t.meta)[0]==='ctx'})[0], sel=gd.data.filter(function(t){return [].concat(t.meta)[0]==='sel'})[0];
        var xs=[].concat(ctx.x, sel.x); return [].concat(ctx.x).length === %d && JSON.stringify([].concat(sel.customdata)) === '[\"729019\"]' &&
          xs.every(function(v){return v !== null && v >= 50;});})()", n_num))),
      sprintf("(%d other schools plotted; %d SP + %d NA left out)", n_num, n_sp, n_na))
shot("T12_missing_values.png")
full_page("D4_compare_sp_na_1440.png"); reset_view()
# Restore a tray that exists in 2019-20 for E5 (Caring and Safe School 3 has no 2019-20 record).
js("$('#back_to_map').click(); null"); idle(1)
js(sprintf("Shiny.setInputValue('tray_remove', '%s', {priority:'event'}); null", na_id)); idle(0.6)
add_any("949353")
js("$('.js-go-compare').click(); null"); idle(3)

cat("\n== E5 pre-2021-22 year ==\n")
set_sel("f_year", "2019-2020"); idle(1)
check("E5", "2019-20: Academic/Applied rows and the 2018-19 reference period",
      any(grepl("Academic", dot_labels("math_plot"))) && any(grepl("Applied", dot_labels("math_plot"))) &&
        grepl("2018\u201319 assessment", js("$('#math_period').text()")))
shot("E5_2019_academic_applied.png")
set_sel("f_year", "2024-2025")

cat("\n== E4 validation ==\n")
js("$('#back_to_map').click(); null"); idle(1); clear_tray()
step_click("explore", "compare")
check("E4", "Compare step with fewer than 2 schools shows a message and Back button",
      isTRUE(js("$('.compare-invalid').is(':visible') && $('#back_to_map_invalid').is(':visible')")))
js("$('#back_to_map_invalid').click(); null"); idle(1)

cat("\n== E2 municipality change drops tray ==\n")
add("895407"); add("729019"); set_muni("Ottawa")
check("E2", "municipality change empties the tray and names the dropped schools",
      wait_js(paste0(n_tray, " === 0 && /Removed from comparison/.test($('.shiny-notification').text())")))
map_fits("E1", "Ottawa after tray drop")

cat("\n== A2-A5, B1-B3 comparison view ==\n")
set_muni("Toronto")
trio <- c("890227", "890723", "890880")       # A Y Jackson, Agincourt, Albert Campbell
for (id in trio) add(id)
trio_names <- S$school_name[S$year == "2024-2025"][match(trio, S$school_id[S$year == "2024-2025"])]
step_click("explore", "compare")
check("A2", "step pill: Compare is current in the comparison view",
      isTRUE(js("$('.view-compare').is(':visible')")) && identical(cur_step("compare"), "compare"))
check("A5", "no figure codes in visible headings (comparison view)", visible_codes() == 0)
tips <- c(math = tip_text("math"), osslt = tip_text("osslt"))
check("A3", "2c tooltip: provincial standard = “B” / EQAO Level 3",
      grepl("met or exceeded the provincial", tips[["math"]]) && grepl("Level 3", tips[["math"]]), substr(tips[["math"]], 1, 60))
check("A3", "2d tooltip: OSSLT passed on the first attempt in Grade 10",
      grepl("first attempt", tips[["osslt"]]) && grepl("Grade 10", tips[["osslt"]]), substr(tips[["osslt"]], 1, 60))
want <- paste0(1:3, " · ", trio_names)
check("B1", "2c/2d rows show full school names (no ellipsis) inside the chart",
      identical(dot_labels("math_plot"), want) && identical(dot_labels("osslt_plot"), want) &&
        dot_labels_fit("math_plot") && dot_labels_fit("osslt_plot"),
      paste0("(", paste(dot_labels("osslt_plot"), collapse = " | "), ")"))
A <- D$assessments
ov <- A$value[A$year == "2024-2025" & A$measure == "osslt"][match(trio, A$school_id[A$year == "2024-2025" & A$measure == "osslt"])]
tied <- paste0(which(ov == max(ov)), " ", trio_names[ov == max(ov)])
gap <- js("$('#osslt_gap').text()")
check("B2", "gap sentence names every school tied on the highest value",
      length(tied) == 2 && all(vapply(tied, grepl, TRUE, x = gap, fixed = TRUE)),
      sprintf("(OSSLT %s; \"%s\")", paste(ov, collapse = "/"), gap))
probs <- size_label_problems()
check("B3", "2b labels: no overlaps, leaders attached to own marker and not crossing other labels, no dots covered (close trio)",
      length(probs) == 0, paste(probs, collapse = "; "))
about <- open_about("compare")
check("A4", "About the data opens from the comparison view footer",
      grepl("EQAO assessments changed in 2021–22", about, fixed = TRUE) && grepl("not an overall rating", about, fixed = TRUE))
close_about()
step_click("compare", "select")
check("A2", "Select step opens the map view scrolled to the school list",
      isTRUE(js("$('.view-explore').is(':visible')")) && identical(cur_step("explore"), "select") &&
        isTRUE(js("(function(){var r=document.getElementById('explore-list').getBoundingClientRect(); return r.top >= -1 && r.top < window.innerHeight/2;})()")))
# Long names: the longest school name in 2024-25 plus the longest other name in the same
# municipality.
s25 <- S[S$year == "2024-2025" & !is.na(S$municipality), ]
s25 <- s25[s25$municipality %in% names(which(table(s25$municipality) >= 2)), ]
long_muni <- s25$municipality[which.max(nchar(s25$school_name))]
ot <- s25[s25$municipality == long_muni, ]
ot <- ot[order(-nchar(ot$school_name)), ][1:2, ]
clear_tray(); set_muni(long_muni); for (id in ot$school_id) add(id)
js("$('.js-go-compare').click(); null"); idle(3)
lab <- dot_labels("math_plot")
check("B1", "long names (up to 67 characters) wrap inside 2c instead of being cut",
      identical(lab, paste0(1:2, " · ", ot$school_name)) && dot_labels_fit("math_plot") &&
        isTRUE(js("document.getElementById('math_plot').layout.annotations.some(function(a){return /<br>/.test(a.text)})")),
      paste0("(", paste(nchar(ot$school_name), collapse = ", "), " characters)"))
probs <- size_label_problems()
check("B3", "2b labels readable for the two long-named schools", length(probs) == 0, paste(probs, collapse = "; "))
shot("B1_long_names.png")
js("$('#back_to_map').click(); null"); idle(1)

cat("\n== Screenshots at 1440px (View 1 and View 2) ==\n")
clear_tray(); js("$('#reset_filters').click(); null"); idle(2.5)
for (id in trio) add(id)
js("$('.school-row[data-id=\"890723\"] .school-name').click(); null"); idle(1)
b$Emulation$setDeviceMetricsOverride(width = 1440, height = 1000, deviceScaleFactor = 1, mobile = FALSE); Sys.sleep(1)
full_page("view1_explore_1440.png")
b$Emulation$setDeviceMetricsOverride(width = 1440, height = 1000, deviceScaleFactor = 1, mobile = FALSE); Sys.sleep(1)
js("$('.js-go-compare').click(); null"); idle(3)
full_page("view2_compare_1440.png")
b$Emulation$setDeviceMetricsOverride(width = 1600, height = 1400, deviceScaleFactor = 1, mobile = FALSE); Sys.sleep(1)
js("$('#back_to_map').click(); null"); idle(1)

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
