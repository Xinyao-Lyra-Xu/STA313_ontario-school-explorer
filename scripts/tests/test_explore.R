# scripts/tests/test_explore.R
# View 1 (Explore) checks: How to use strip, step pill, tooltips, About link, filters,
# map, list, inspect, tray, navigation, enrolment wording in the list and details,
# responsive layout. Sourced by scripts/run_tests.R, which starts the app and the
# browser and defines the helpers. IDs match docs/TESTING.md.

fresh_start()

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
# Select step from the comparison view (tray still holds three schools).
step_click("explore", "compare")
step_click("compare", "select")
check("A2", "Select step opens the map view scrolled to the school list",
      isTRUE(js("$('.view-explore').is(':visible')")) && identical(cur_step("explore"), "select") &&
        isTRUE(js("(function(){var r=document.getElementById('explore-list').getBoundingClientRect(); return r.top >= -1 && r.top < window.innerHeight/2;})()")))

cat("\n== D4 enrolment wording in the list and details (SP vs NA) ==\n")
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

cat("\n== E2 municipality change drops tray ==\n")
clear_tray()
add("895407"); add("729019"); set_muni("Ottawa")
check("E2", "municipality change empties the tray and names the dropped schools",
      wait_js(paste0(n_tray, " === 0 && /Removed from comparison/.test($('.shiny-notification').text())")))
map_fits("E1", "Ottawa after tray drop")

cat("\n== Screenshots (View 1) ==\n")
set_muni("Toronto"); clear_tray(); js("$('#reset_filters').click(); null"); idle(2.5)
for (id in trio) add(id)
js("$('.school-row[data-id=\"890723\"] .school-name').click(); null"); idle(1)
full_page("view1_explore_1440.png")
viewport_shot("view1_explore_1440x900.png", 1440, 900)
viewport_shot("view1_explore_1366x768.png", 1366, 768)
reset_view()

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
