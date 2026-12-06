# scripts/tests/test_explore.R
# View 1 (Explore) checks: How to use strip, step pill, tooltips, About link, filters,
# map, list, inspect, tray, navigation, enrolment wording in the list and details,
# responsive layout. Sourced by scripts/run_tests.R, which starts the app and the
# browser and defines the helpers. IDs match docs/TESTING.md.

fresh_start()

# City navigation is intentionally restricted; data eligibility remains unchanged.
check("SEARCH-CITY","City is a non-searchable dropdown with ten supported cities",
 js("$('#f_muni option').length")==10 && isTRUE(js("!document.getElementById('f_muni').selectize")))
check("SEARCH-TYPE","Provincial is absent from both type controls without deleting source rows",
 !"Provincial" %in% unlist(js("$('#f_type option').map(function(){return this.value}).get()")) &&
 !"Provincial" %in% unlist(js("$('#list_type option').map(function(){return this.value}).get()")) && any(S$school_type=="Provincial"))
js("$('#school_query').val('aGiNcOuRt').trigger('input');null");idle(.5)
check("SEARCH-NAME","case-insensitive partial name filters only the list, not map context",
 rows()==1 && grepl("Agincourt",js("$('.school-row .school-name').text()")) && mapstat()$n+missing_loc()==TOR)
js("$('#school_query').val('no such school qqq').trigger('input');null");idle(.5)
check("SEARCH-NAME","unmatched school query has an explicit empty list",rows()==0 && grepl("No schools",js("$('#school_list').text()")))
js("$('#school_query').val('').trigger('input');null");idle(.5)
# Retain the non-default-context regression from #27, using the submitted
# search field rather than the post-submission Clear search button.
set_muni("Ottawa")
set_sel("f_year","2023-2024")
set_sel("f_type","Catholic")
set_sel("f_lang","English")
clear_id <- js("document.querySelector('.school-row .btn-compare').dataset.id")
add(clear_id)
js("$('#school_query').val('no such school qqq').trigger('input');null");idle(.5)
check('SEARCH-CLEAR','unmatched name keeps the selected school in a non-default context',
 rows()==0 && js("$('.tray-chip-remove').length")==1)
before_clear <- js("JSON.stringify({city:$('#f_muni').val(),year:$('#f_year').val(),type:$('#f_type').val(),language:$('#f_lang').val(),selected:$('.tray-chip-remove').map(function(){return this.dataset.id}).get()})")
js("$('#school_query').val('').trigger('input').trigger('change');null");idle(.5)
check('SEARCH-CLEAR','editing search back to empty preserves filters and selection',
 identical(before_clear,js("JSON.stringify({city:$('#f_muni').val(),year:$('#f_year').val(),type:$('#f_type').val(),language:$('#f_lang').val(),selected:$('.tray-chip-remove').map(function(){return this.dataset.id}).get()})")) && rows()>0)
fresh_start()
set_sel("f_lang","French")
check("SEARCH-LANG","current French filter includes the verified English-main Agincourt immersion listing",
 js("$('.school-row[data-id=890723]').length")==1 && grepl("French Immersion",js("$('.school-row[data-id=890723]').text()")))
set_sel("f_year","2019-2020")
check("SEARCH-LANG","current program list cannot become a historical offering",js("$('.school-row[data-id=890723]').length")==0)
js("$('#reset_filters').click();null");idle(2)

# Deterministic provider responses: no personal addresses leave the browser.
js("window.oseOriginalFetch=window.fetch;window.oseLookupQueries=[];window.fetch=async function(url){var u=new URL(url);window.oseLookupQueries.push(u.searchParams.get('q'));return {ok:true,json:async()=>u.searchParams.get('keys')==='fsa'?[{key:'fsa',name:'M5H',province:'Ontario',lat:43.65,lng:-79.38}]:[{key:'locate',category:'Street',name:'Yonge Street, City Of Toronto, Ontario',province:'Ontario',lat:43.689,lng:-79.394},{key:'locate',category:'Street',name:'Unrelated Road, Ontario',province:'Ontario',lat:43.6,lng:-79.3}]};};document.querySelector('.home-search-toggle').open=true;$('#home_address').val('Yo').trigger('input');null")
Sys.sleep(1)
check('SEARCH-ADDRESS','short input does not request suggestions',js('window.oseLookupQueries.length')==0)
js("$('#home_address').val('Yonge').trigger('input');null");Sys.sleep(1.2)
check('SEARCH-ADDRESS','partial street input supplies city context and excludes unrelated results',
 identical(js('window.oseLookupQueries[0]'),'Yonge, Toronto, Ontario') && js("$('.home-location-result').length")==1 && grepl('Yonge',js("$('.home-location-result').text()")))
js("$('#home_address')[0].focus();null")
b$Input$dispatchKeyEvent(type='keyDown',key='ArrowDown',code='ArrowDown',windowsVirtualKeyCode=40)
b$Input$dispatchKeyEvent(type='keyUp',key='ArrowDown',code='ArrowDown',windowsVirtualKeyCode=40)
check('SEARCH-ADDRESS','keyboard arrow reaches suggestion without moving home',isTRUE(js("document.activeElement.classList.contains('home-location-result')")))
b$Input$dispatchKeyEvent(type='keyDown',key='Escape',code='Escape',windowsVirtualKeyCode=27)
b$Input$dispatchKeyEvent(type='keyUp',key='Escape',code='Escape',windowsVirtualKeyCode=27)
check('SEARCH-ADDRESS','Escape clears suggestions and returns to search field',js("$('.home-location-result').length")==0 && identical(js('document.activeElement.id'),'home_address'))
js("$('#home_address').val('M5H 2N2').trigger('input');null");Sys.sleep(1.2)
check('SEARCH-ADDRESS','six-character postal input requests only FSA and labels approximation',identical(js('window.oseLookupQueries.at(-1)'),'M5H') && grepl('approximate postal area',js("$('.home-location-result').text()")))
js("$('#home_address').val('').trigger('input');window.fetch=window.oseOriginalFetch;delete window.oseOriginalFetch;document.querySelector('.home-search-toggle').open=false;null")

cat("\n== A1-A5 self-explanatory layer (map view) ==\n")
howto <- js("$('.howto').text().replace(/\\s+/g,' ')")
check("A1", "How to use strip: audience, context vs third-party rating, 3 steps (filters, inspect, + Compare)",
      js("$('.howto .howto-step').length") == 3 && grepl("Grade 9", howto) &&
        grepl("School profiles provide context", howto) && grepl("third-party academic rating", howto) &&
        grepl("city", howto) && grepl("map or list", howto) && grepl("+ Compare", howto, fixed = TRUE))
check("A2", "workflow guide is explanatory, not clickable navigation", js("$('.workflow-guide').length") == 1 && js("$('.step-btn').length") == 0)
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

cat("\n== EX0-EX1 city at a glance and the first screen (Module B) ==\n")
A <- D$assessments
fmt_n <- function(x) format(x, big.mark = ",", trim = TRUE)
# Expected sentence, built from the data with the rules in R/components_explore.R.
glance_expect <- function(muni, yr) {
  d <- S[S$year == yr & S$municipality %in% muni, ]
  pre <- yr < MATH_DESTREAMED_START
  v <- round(A$value[A$year == yr & A$measure == (if (pre) "osslt" else "math") & A$school_id %in% d$school_id])
  v <- v[!is.na(v)]
  nums <- d$enrolment_value[!is.na(d$enrolment_value)]
  lo <- if (any(d$enrolment_source_code %in% "SP")) "under 50" else fmt_n(min(nums))
  s <- sprintf("%s has %d secondary schools offering Grade 9 in %s. They range from %s to %s students, and their %s results%s range from %d%% to %d%%.",
               muni, nrow(d), year_label(yr), lo, fmt_n(max(nums)),
               if (pre) "Grade 10 literacy (OSSLT)" else "Grade 9 math",
               if (yr %in% CARRIED_BLOCK) " from the 2018–19 assessment" else "", min(v), max(v))
  if (pre) s <- paste(s, "Before 2021–22, Grade 9 math was reported separately for Academic and Applied courses, so this summary uses the OSSLT.")
  list(sentence = s, stats = c(as.character(nrow(d)), sprintf("%d of %d", length(v), nrow(d))))
}
hero <- function() js("$('.hero-sentence').text()")
stat_values <- function() unlist(js("$('.stat-card .stat-value').map(function(){return $(this).text()}).get()"))
g <- glance_expect("Toronto", "2024-2025")
check("EX0", "city at a glance, Toronto 2024–25: sentence and stats match the data (ranges only, no school named)",
      identical(hero(), g$sentence) && identical(stat_values()[c(1, 3)], g$stats), paste0("(\"", hero(), "\")"))
set_muni("Ottawa"); set_sel("f_year", "2019-2020")
g <- glance_expect("Ottawa", "2019-2020")
check("EX0", "city at a glance, Ottawa 2019–20: uses the OSSLT (math was split), names the 2018–19 assessment, says why",
      identical(hero(), g$sentence) && identical(stat_values()[c(1, 3)], g$stats), paste0("(\"", substr(hero(), 1, 120), "...\")"))
js("$('#reset_filters').click(); null"); idle(2.5)
first_screen <- function() js("(function(){function r(s){var b=document.querySelector(s).getBoundingClientRect(); return {t:b.top, b:b.bottom};}
  return {map:r('#map'), list:r('.school-list'), go:r('.js-go-compare'), h:window.innerHeight, w:window.innerWidth, sw:document.documentElement.scrollWidth};})()")
on_first_screen <- function(f) f$map$t < f$h - 300 && f$list$t < f$h - 250 && f$go$t >= 0 && f$go$b <= f$h && f$sw <= f$w
b$Emulation$setDeviceMetricsOverride(width = 1366, height = 768, deviceScaleFactor = 1, mobile = FALSE); Sys.sleep(1.5)
js("window.scrollTo(0,0); null"); Sys.sleep(0.3)
fs <- first_screen()
check("EX1", "1366 × 768: the map, the list and the Compare button are all on the first screen; no horizontal scroll",
      on_first_screen(fs), sprintf("(map top %d, list top %d, Compare bottom %d of %d)", round(fs$map$t), round(fs$list$t), round(fs$go$b), fs$h))
reset_view()

# B PR2: Module A context and province-wide proximity. These tests deliberately use
# a Toronto boundary pin: a city-only implementation would omit four actual schools.
cat("\n== EX9-EX13 neighbourhood and Module A context ==\n")
fresh_start()
library(shiny)
BE <- new.env(parent = globalenv())
sys.source("R/components_shared.R", envir = BE)
sys.source("R/components_explore.R", envir = BE)
sys.source("R/server_explore.R", envir = BE)
BD <- D; BD$external <- load_external_data()
bp <- BE$explore_probe(BD, "Toronto", "2024-2025", 43.78, -79.42, 5)
check("EX9", "boundary pin: all 18 schools within 5 km, including 4 outside Toronto; distance-sorted",
  nrow(bp$near) == 18 && sum(!bp$near$municipality %in% "Toronto") == 4 && !is.unsorted(bp$near$distance))
check("EX9", "city reference includes all Toronto schools; medians exclude missing values",
  nrow(bp$city) == TOR && isTRUE(all.equal(bp$enrolment$city_median, median(s25t$enrolment_value, na.rm = TRUE))))
empty_probe <- BE$explore_probe(BD, "Toronto", "2024-2025", 0, 0, 2)
check("EX9", "empty radius has NA medians and a fully missing nearby history, never zero",
  nrow(empty_probe$near) == 0 && is.na(empty_probe$enrolment$near_median) && all(is.na(empty_probe$near_history$value)))
old_probe <- BE$explore_probe(BD, "Toronto", "2020-2021", 43.78, -79.42, 5)
check("EX9", "pre-change math is not combined and history stops at the selected record year",
  all(is.na(old_probe$math$near)) && max(old_probe$years) == "2020-2021")
broken <- bp; broken$near_history$value[3] <- NA_real_
check("EX9", "an internal missing year starts a new SVG segment",
  grepl("M[^\"]+M", as.character(BE$probe_history(broken))))
without_external <- BD
without_external$external <- setNames(vector("list", length(EXTERNAL_SLOTS)), EXTERNAL_SLOTS)
no_context <- BE$explore_static(without_external)
empty_card <- as.character(BE$explore_context_card(s25t[s25t$school_id == "890723", ], "2024-2025", no_context))
check("EX12", "absent optional SHSM/board/boundary sources produce explicit unavailable states",
  grepl("source file unavailable", empty_card) && grepl("Board figures not in source data", empty_card) && is.null(no_context$boundaries))
js("Shiny.setInputValue('map_click', {lat:43.78, lng:-79.42}, {priority:'event'}); null"); idle(2)
probe_ids <- function() unlist(js("$('.probe-row').map(function(){return this.dataset.id}).get()"))
check("EX10", "browser lists every nearby school; cross-city Compare is explicitly unavailable",
  identical(probe_ids(), bp$near$school_id) && js("$('.probe-row button:disabled').length") == 4 &&
    grepl("Compare currently supports one municipality", js("$('#probe_panel').text()")))
set_sel("f_type", "Catholic")
cath <- BE$explore_probe(BD,"Toronto","2024-2025",43.78,-79.42,5,"Catholic")
check("EX10","type filters nearby cohort while full-city context stays all eligible",
 identical(probe_ids(),cath$near$school_id) && all(cath$near$school_type=="Catholic") && nrow(cath$city)==TOR && identical(cath$city_history,bp$city_history))
fi_ids <- BE$explore_static(BD)$immersion$school_id
fr <- BE$explore_probe(BD,"Toronto","2024-2025",43.78,-79.42,5,"Catholic","French",fi_ids)
want_fr <- cath$near[cath$near$school_language=='French' | cath$near$school_id %in% fi_ids, ]
set_sel('f_lang','French')
check('EX10','French nearby list/count/history cohort follows main language plus verified immersion',
 identical(fr$near$school_id,want_fr$school_id) && identical(probe_ids(),want_fr$school_id) &&
 grepl(paste0(nrow(want_fr),' schools within'),js("$('#probe_panel h4').first().text()"),fixed=TRUE) &&
 identical(fr$city_history,bp$city_history))
excluded_lang <- cath$near$school_id[!cath$near$school_id %in% want_fr$school_id][1]
if(!is.na(excluded_lang)) {
 js(sprintf("Shiny.setInputValue('probe_compare',%s,{priority:'event'});null",q(excluded_lang)));idle(.5)
 check('EX10','language-excluded stale nearby action is rejected',js("$('.tray-chip-remove').length")==0)
}
set_sel('f_lang','All')
hidden_id <- bp$near$school_id[bp$near$municipality %in% "Toronto" & bp$near$school_type=="Public"][1]
js(sprintf("Shiny.setInputValue('probe_compare',%s,{priority:'event'});null",q(hidden_id)));idle(1)
check("EX10","stale Public probe event is rejected under Catholic filter",js("$('.tray-chip-remove').length")==0)
check("EX10","left type syncs visible list control",identical(js("$('#list_type').val()"),"Catholic"))
js("$('#list_type').val('Public').trigger('change');null");idle(1)
check("EX10","list control updates the single type state and nearby candidates",identical(js("$('#f_type').val()"),"Public") && identical(probe_ids(),bp$near$school_id[bp$near$school_type=="Public"]))
set_sel("f_type","All")
js("document.querySelector('.probe-data-point').focus();null");idle(.5)
check("EX10","keyboard preview shows school/value/year without selecting",grepl("2024",js("$('.probe-hover-value').text()")) && js("$('.tray-chip-remove').length")==0)
clear_tray(); set_sel("f_type", "All")
js("$('input[name=probe_radius][value=2]').prop('checked',true).trigger('change'); null"); idle(1)
bp2 <- BE$explore_probe(BD, "Toronto", "2024-2025", 43.78, -79.42, 2)
check("EX10", "radius changes the complete list and highlights its corresponding map ring",
  identical(probe_ids(), bp2$near$school_id) && isTRUE(js("(function(){var yes=false; HTMLWidgets.find('#map').getMap().eachLayer(function(l){if(l.getRadius && l.options.pane==='homerings' && l.getRadius()===2000 && l.options.weight===2.5)yes=true;});return yes;})()")))
js("$('input[name=probe_radius][value=5]').prop('checked',true).trigger('change'); null"); idle(1)

sh <- BD$external$shsm
sectors <- c("Arts and Culture", "Health and Wellness")
expect_sector <- S[S$year == "2024-2025" & S$municipality %in% "Toronto" & S$school_id %in% sh$school_id[sh$sector %in% sectors], ]
js(sprintf("$('#f_sector')[0].selectize.setValue(%s); null", q(sectors))); idle(2)
check("EX11", "multi-sector filter uses OR semantics without duplicate schools",
  rows() == nrow(expect_sector) && count() == nrow(expect_sector) && identical(probe_ids(), bp$near$school_id))
set_sel("f_year", "2023-2024")
check("EX11", "leaving 2024-25 clears and disables SHSM filtering with a reason",
  isTRUE(js("$('#f_sector')[0].selectize.isDisabled && $('#f_sector')[0].selectize.items.length===0")) && count() == n_in("Toronto", "2023-2024") && grepl("2024–25 only", js("$('#sector_note').text()")))
set_sel("f_year", "2024-2025")
check("EX11", "returning to the source year enables SHSM filtering", isTRUE(js("!$('#f_sector')[0].selectize.isDisabled")))
js("$('.school-row[data-id=890723]').click(); null"); idle(1)
js("$('#details .details-more').prop('open',true); null"); idle(0.5)
detail_context <- js("$('#details .detail-context').text()")
school_sectors <- unique(sh$sector[sh$school_id == "890723"])
check("EX12", "details show sourced SHSM sectors, dated contact, and board-wide 2011-12 history",
  all(vapply(school_sectors, grepl, logical(1), x = detail_context, fixed = TRUE)) &&
    grepl("November 2026", detail_context) && grepl("2011–12", detail_context) && grepl("across all its schools", detail_context) &&
    js("$('#details .detail-context a[href^=http]').length") >= 1)
js("$('#details').scrollTop($('#details')[0].scrollHeight); null"); idle(0.5)
shot("EX12_board_context.png", "#details", region = "border")
set_sel("f_year", "2023-2024")
js("$('.school-row[data-id=890723]').click(); null"); idle(1)
check("EX12", "historical details do not present current SHSM sectors as historical offerings",
  grepl("SHSM list available for 2024–25 only", js("$('#details').text()")))
set_sel("f_year", "2024-2025")

js("$('#show_boundaries').prop('checked',true).trigger('change'); null"); idle(2)
check("EX13", "historical boundary layer uses the chosen system and retains the admission caveat",
  isTRUE(js("(function(){var g=HTMLWidgets.find('#map').getMap()._oseBoundaries;return !!g && g.getLayers().length>0 && g.getLayers().every(function(l){return l.feature.properties.school_language==='English' && l.feature.properties.board_type==='Public';});})()")) && grepl("2015–16", js("$('#boundary_note').text()")))
set_sel("boundary_system", "French Catholic")
check("EX13", "changing boundary system replaces the layer", isTRUE(js("HTMLWidgets.find('#map').getMap()._oseBoundaries.getLayers().every(function(l){return l.feature.properties.school_language==='French' && l.feature.properties.board_type==='Catholic';})")))
js("$('#show_boundaries').prop('checked',false).trigger('change'); null"); idle(1)
check("EX13", "turning boundaries off removes their layer", isTRUE(js("HTMLWidgets.find('#map').getMap()._oseBoundaries===null")))
for (measure in c("low_income", "first_language_not_english", "new_to_canada_non_english", "special_education")) {
  set_sel("colour_by", measure)
  pop <- D$population[D$population$year == "2024-2025" & D$population$measure == measure, ]
  mapped_ids <- s25t$school_id[s25t$has_location]
  missing <- sum(is.na(pop$value[match(mapped_ids, pop$school_id)]))
  legend <- js("$('#colour_legend').text()")
  check("EX14", paste("population colour uses Module A and a sourced definition:", measure),
    grepl(sprintf("N/A: %d schools", missing), legend, fixed = TRUE) && grepl("Definition and limitations", legend) && grepl("Not a rating", legend) &&
      js("$('#colour_legend .population-definition a').length") == 1)
}
js("$('#details .details-more').prop('open',false); null"); idle(0.5)
viewport_shot("EX14_context_1440x900.png", 1440, 900)
viewport_shot("EX14_context_1366x768.png", 1366, 768)
js("document.querySelector('.probe-panel').scrollIntoView({block:'start',behavior:'instant'}); null"); idle(0.5)
writeBin(jsonlite::base64_dec(b$Page$captureScreenshot(format = "png")$data), file.path(out_dir, "EX10_probe_1366x768.png"))
reset_view()
fresh_start()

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
set_muni("Richmond Hill"); set_sel("f_type", "Catholic"); set_sel("f_lang", "French")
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
set_muni("Hamilton"); set_sel("f_type","Catholic"); set_sel("f_lang","French"); r <- mapstat()
check("E1", "single matching French Catholic school uses zoom 14 in Hamilton", r$n == 1 && r$inside == 1 && r$zoom == 14, sprintf("(zoom %s)", r$zoom))
set_sel("f_type","All"); set_sel("f_lang","All"); set_muni("Toronto"); map_fits("E1", "Toronto again")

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
check("T8", "Compare button disabled with 1 school", isTRUE(js("$('.js-go-compare:visible').prop('disabled')")))
check("A2", "one selection explains the next action", grepl("Add one more", js("$('#selection_hint').text()")))
add("729019")
check("T8", "Compare button enabled with 2 schools", identical(js("$('.js-go-compare:visible').prop('disabled')"), FALSE) &&
        identical(js("$('.js-go-compare:visible').text()"), "Compare 2 schools"))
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

cat("\n== EX4 identity colours and shapes on View 1 (Module B) ==\n")
idc <- c(THEME$id_1, THEME$id_2, THEME$id_3)
rgb_of <- function(hex) { v <- grDevices::col2rgb(hex); sprintf("rgb(%d, %d, %d)", v[1], v[2], v[3]) }
badges <- js("(function(){var out=[]; document.querySelectorAll('.school-row .id-badge, .tray-chip .id-badge').forEach(function(e){var cs=getComputedStyle(e);
  out.push({n:e.textContent, bg:cs.backgroundColor, br:cs.borderTopLeftRadius, tf:cs.transform, bw:cs.borderTopWidth, bc:cs.borderTopColor, row:!!e.closest('.school-row')});}); return out;})()")
badge_ok <- vapply(badges, function(x) {
  n <- as.integer(x$n)
  shape_ok <- switch(n, x$br == "50%" && x$tf == "none", x$br != "50%" && x$tf == "none", x$tf != "none")
  # Chrome draws the 1.5px border as 1px on a 1x screen; the SVG map marks are checked for 1.5 exactly.
  x$bg == rgb_of(idc[n]) && x$bw %in% c("1px", "1.5px") && x$bc == rgb_of(THEME$id_outline) && isTRUE(shape_ok)
}, TRUE)
marks <- js("(function(){return [].map.call(document.querySelectorAll('.leaflet-marker-icon.sel-icon'), function(e){return {cls:e.className, src:decodeURIComponent(e.getAttribute('src'))};});})()")
shape_el <- c(circle = "<circle", square = "<rect", diamond = "<polygon")
mark_ok <- vapply(marks, function(x) {
  n <- as.integer(sub(".*sel-num-([0-9]+).*", "\\1", x$cls)); shp <- THEME$id_shape[n]
  grepl(paste0("sel-shape-", shp), x$cls) && grepl(shape_el[[shp]], x$src, fixed = TRUE) &&
    grepl(sprintf('fill="%s"', idc[n]), x$src, fixed = TRUE) && grepl(sprintf('stroke="%s"', THEME$id_outline), x$src, fixed = TRUE) &&
    grepl('stroke-width="1.5"', x$src, fixed = TRUE) && grepl(sprintf(">%d</text>", n), x$src, fixed = TRUE)
}, TRUE)
check("EX4", "schools 1/2/3: blue circle, orange square, purple diamond with number and 1.5px outline on the map, the list badges and the tray chips",
      length(badges) == 6 && sum(vapply(badges, function(x) x$row, TRUE)) == 3 && all(badge_ok) && length(marks) == 3 && all(mark_ok),
      sprintf("(%d badges, %d map marks)", length(badges), length(marks)))
ctx <- js("(function(){var m=HTMLWidgets.find('#map').getMap(), f={}; m.eachLayer(function(l){ if (l.options && l.options.pane==='base' && l.setStyle) f[l.options.fillColor]=1; });
  return {fills:Object.keys(f), bar:getComputedStyle(document.querySelector('.bar-fill')).backgroundColor};})()")
check("EX4", "other schools are context grey on the map; list enrolment bars use the neutral reference colour (never teal or an identity colour)",
      identical(unlist(ctx$fills), THEME$context) && identical(ctx$bar, rgb_of(THEME$reference)), paste0("(bar ", ctx$bar, ")"))
b$Emulation$setDeviceMetricsOverride(width = 1366, height = 768, deviceScaleFactor = 1, mobile = FALSE); Sys.sleep(1.5)
js("window.scrollTo(0,0); null"); Sys.sleep(0.3)
fs <- first_screen()
check("EX1", "1366 × 768 with three schools in the tray: the Compare button is still on the first screen",
      on_first_screen(fs), sprintf("(Compare bottom %d of %d)", round(fs$go$b), fs$h))
reset_view()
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
js("$('.js-go-compare:visible').click(); null"); idle(3)
check("T10", "Compare button opens the comparison view", isTRUE(js("$('.view-compare').is(':visible')")))
js("$('#back_to_map').click(); null"); idle(1.5)
js("$('.js-go-compare:visible').click(); null"); idle(2)
js("$('#back_to_map').click(); null"); idle(1.5)
check("T10", "two round trips (Compare button + Edit school selection) keep filters, tray, inspected school, sort, list scroll, map view",
      identical(before, snap()))
set_sel("sort_by", "selected")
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

cat("\n== EX1-EX6 map and list interactions (Module B) ==\n")
base_marker <- function(id, code) js(sprintf("(function(){var l=HTMLWidgets.find('#map').getMap().layerManager.getLayer('marker', %s); %s})()", q(id), code))
card_text <- function() js("(function(){var t=document.querySelector('.leaflet-tooltip.hover-card'); return t ? t.textContent.replace(/\\s+/g,' ').trim() : '';})()")
# Two-way hover: a list row enlarges its marker; a marker highlights its row.
pos <- el_center(".school-row[data-id=\"890723\"]"); mouse_to(pos[[1]], pos[[2]])
r_on <- base_marker("890723", "return l.getRadius();")
mouse_to(5, 5); Sys.sleep(0.3)
r_off <- base_marker("890723", "return l.getRadius();")
js("document.getElementById('map').scrollIntoView({block:'center', behavior:'instant'}); null"); Sys.sleep(0.3)
# Centre the map on the school (an earlier check zoomed in elsewhere) so the card is in view.
base_marker("890723", "HTMLWidgets.find('#map').getMap().setView(l.getLatLng(), 12, {animate:false}); return 1;"); Sys.sleep(0.8)
base_marker("890723", "l.fire('mouseover'); return 1;"); Sys.sleep(0.6)
row_hl <- js("$('.school-row[data-id=\"890723\"]').hasClass('is-hover')")
check("EX1", "linked hover: a list row enlarges its map marker; a map marker highlights its list row",
      isTRUE(r_on == 9) && isTRUE(r_off == 7) && isTRUE(row_hl),
      sprintf("(radius %s -> %s, row highlighted %s)", r_on, r_off, row_hl))
# Hover card for a school with results.
card <- card_text()
has_spark <- js("!!document.querySelector('.leaflet-tooltip.hover-card svg.spark path.spark-line')")
ag <- s25t[s25t$school_id == "890723", ]
a25 <- A[A$year == "2024-2025" & A$school_id == "890723", ]
want_card <- c(ag$school_name, paste(ag$school_type, ag$school_language, "Grades 9–12", sep = " · "),
               paste(fmt_n(ag$enrolment_value), "students"),
               sprintf("Grade 9 math %d%% 2024–25", round(a25$value[a25$measure == "math"])),
               sprintf("Grade 10 literacy (OSSLT) %d%% 2024–25", round(a25$value[a25$measure == "osslt"])))
shot("EX3_hover_card.png", ".map-wrap", region = "border")
check("EX3", "hover card: name, type · language · grades, enrolment, Grade 9 math and OSSLT with their year, and an enrolment sparkline",
      all(vapply(want_card, grepl, TRUE, x = card, fixed = TRUE)) && isTRUE(has_spark), paste0("(", substr(card, 1, 110), ")"))
base_marker("890723", "l.fire('mouseout'); return 1;")
base_marker(sp_id, "l.fire('mouseover'); return 1;"); Sys.sleep(0.6)
card_sp <- card_text()
base_marker(sp_id, "l.fire('mouseout'); return 1;")
check("EX3", "hover card for an SP school: 'Enrolment not published (fewer than 50 students)', results 'N/A — <status>', never 0",
      grepl("Enrolment not published (fewer than 50 students)", card_sp, fixed = TRUE) &&
        grepl("N/A — Not reported in source data", card_sp, fixed = TRUE) && !grepl(" 0%", card_sp, fixed = TRUE),
      paste0("(", substr(card_sp, 1, 110), ")"))
# Sparklines: one line per run of published years; gaps (SP, NA, no record) never bridged.
yrs_all <- sort(unique(S$year))
series <- function(id) vapply(yrs_all, function(y) { e <- S$enrolment_value[S$school_id == id & S$year == y]; if (length(e)) e[1] else NA_real_ }, 0)
runs <- function(v) sum(diff(c(FALSE, !is.na(v))) == 1)
r_all <- vapply(s25t$school_id, function(id) runs(series(id)), 0)
n_ok <- vapply(s25t$school_id, function(id) sum(!is.na(series(id))), 0)
gap_id <- s25t$school_id[r_all >= 2 & n_ok >= 3][1]
none_id <- s25t$school_id[n_ok == 0][1]
m_count <- function(id) js(sprintf("(function(){var p=document.querySelector('.school-row[data-id=\"%s\"] svg.spark path.spark-line'); return p ? (p.getAttribute('d').match(/M/g)||[]).length : 0;})()", id))
has_svg <- function(id) isTRUE(js(sprintf("!!document.querySelector('.school-row[data-id=\"%s\"] svg.spark')", id)))
check("EX6", "list sparklines: one line per run of published years (gaps never bridged); no line for a school with no published enrolment",
      !is.na(gap_id) && m_count(gap_id) == r_all[[gap_id]] && m_count("890723") == 1 && (is.na(none_id) || !has_svg(none_id)),
      sprintf("(school %s: %d runs; no-data school %s)", gap_id, r_all[[gap_id]], none_id))

# EX7 compact details card (F1), at 1366 x 768.
geom <- function() js("(function(){function R(e){if(!e) return null; var b=e.getBoundingClientRect(); return {l:b.left,t:b.top,r:b.right,b:b.bottom,h:b.height};}
  var l=HTMLWidgets.find('#map').getMap().layerManager.getLayer('marker','890723');
  return {card:R(document.getElementById('details')), mk:R(l && l._path), map:R(document.getElementById('map')),
          legend:R(document.querySelector('#colour_legend .colour-legend') && document.getElementById('colour_legend'))};})()")
hit <- function(a, b) !is.null(a) && !is.null(b) && a$l < b$r && b$l < a$r && a$t < b$b && b$t < a$b
b$Emulation$setDeviceMetricsOverride(width = 1366, height = 768, deviceScaleFactor = 1, mobile = FALSE); Sys.sleep(1.5)
js("document.getElementById('map').scrollIntoView({block:'center', behavior:'instant'}); null"); Sys.sleep(0.3)
# Put the school's marker exactly under the open card, then inspect it: the map must pan.
base_marker("890723", "var m=HTMLWidgets.find('#map').getMap(), c=document.getElementById('details').getBoundingClientRect(),
  r=document.getElementById('map').getBoundingClientRect(), p=m.latLngToContainerPoint(l.getLatLng());
  m.panBy([p.x-(c.left-r.left+c.width/2), p.y-(c.top-r.top+c.height/2)], {animate:false}); return 1;")
Sys.sleep(0.5)
before <- geom(); under_before <- hit(before$mk, before$card)
js("$('.school-row[data-id=\"890723\"] .school-name').click(); null")
wait_js(sprintf("$('#details .section-title').text().indexOf(%s) >= 0", q(name_of("890723"))), 8); idle(1)
g7 <- geom()
check("EX7", "1366 × 768: the details card is at most 40% of the map's height, and the inspected school's marker is never under it (the map pans)",
      isTRUE(under_before) && g7$card$h <= 0.4 * g7$map$h + 1 && !hit(g7$mk, g7$card),
      sprintf("(card %d of %d px; marker under the card before %s, after %s)", round(g7$card$h), round(g7$map$h),
              under_before, hit(g7$mk, g7$card)))
leg_ok <- TRUE
for (opt in c("low_income", "enrolment")) {
  set_sel("colour_by", opt); idle(0.8)
  g <- geom(); leg_ok <- leg_ok && !is.null(g$legend) && !hit(g$legend, g$card)
}
# Whole 1366 x 768 screen with the map panel at the top (an element shot is offset once
# the page has scrolled).
js("document.querySelector('.panel-map').scrollIntoView({block:'start', behavior:'instant'}); null"); Sys.sleep(0.4)
writeBin(jsonlite::base64_dec(b$Page$captureScreenshot(format = "png")$data), file.path(out_dir, "EX7_compact_card.png"))
set_sel("colour_by", "none")
check("EX7", "1366 × 768: the colour-by legend never overlaps the compact card (longest legends: low-income, enrolment)", leg_ok)
js("$('#details .details-more > summary').click(); null"); Sys.sleep(0.5)
more <- js("(function(){var d=document.querySelector('#details .details-more'); return {open: d.open, text: d.textContent.replace(/\\s+/g,' ')};})()")
js("$('#details .details-more > summary').click(); null"); Sys.sleep(0.3)
check("EX7", "'More details' opens to show the board and the address (hidden by default)",
      isTRUE(more$open) && grepl("Board:", more$text, fixed = TRUE) && grepl("Address:", more$text, fixed = TRUE))
reset_view()

# Home pin: a real click on empty map. The view is first moved over Lake Ontario so the
# click lands on water, not on a school marker or a card.
js("HTMLWidgets.find('#map').getMap().setView([43.60, -79.37], 11, {animate:false}); null"); Sys.sleep(0.6)
mp <- js("(function(){var e=document.getElementById('map'); e.scrollIntoView({block:'center', behavior:'instant'}); var r=e.getBoundingClientRect(); return [r.left+r.width/2, r.top+r.height*0.45];})()")
Sys.sleep(0.3)
b$Input$dispatchMouseEvent(type = "mousePressed", x = mp[[1]], y = mp[[2]], button = "left", clickCount = 1)
b$Input$dispatchMouseEvent(type = "mouseReleased", x = mp[[1]], y = mp[[2]], button = "left", clickCount = 1)
idle(1.5)
home_state <- function() js("(function(){return {rings: document.querySelectorAll('.leaflet-homerings-pane path').length,
  labels: $('.leaflet-tooltip.ring-label').map(function(){return $(this).text()}).get(),
  pin: document.querySelectorAll('.leaflet-homepin-pane img').length, sort: $('#sort_by').val(),
  opts: $('#sort_by option').map(function(){return this.value}).get(), clear: $('#home_clear').prop('disabled'),
  km: $('.school-row .school-meta').slice(0,6).map(function(){var m=/([0-9.]+) km/.exec($(this).text()); return m ? parseFloat(m[1]) : -1}).get(),
  note: $('#list_note').text(), details: $('#details').text()};})()")
hs <- home_state()
km <- unlist(hs$km)
check("EX2", "clicking the map sets a home pin: 2, 5 and 10 km rings, 'Distance (near → far)' sort turned on, rows near to far, straight-line note",
      hs$rings == 3 && identical(unlist(hs$labels), c("2 km", "5 km", "10 km")) && hs$pin == 1 && identical(hs$sort, "distance") &&
        "distance" %in% unlist(hs$opts) && identical(hs$clear, FALSE) && length(km) == 6 && all(km >= 0) && !is.unsorted(km) &&
        grepl("straight-line", hs$note) && grepl("from home", hs$details),
      sprintf("(rings %s, sort %s, first km %s)", hs$rings, hs$sort, paste(km, collapse = ", ")))
shot("EX2_home_rings.png", ".panel-map", region = "border")
js("$('#home_clear').click(); null"); idle(1.5)
hs <- home_state()
cleared <- hs$rings == 0 && hs$pin == 0 && identical(hs$sort, "selected") && !"distance" %in% unlist(hs$opts) && isTRUE(hs$clear)
js("$('#home_centre').click(); null"); idle(1.5)
centred <- home_state()$rings == 3
js("$('#home_clear').click(); null"); idle(1.5)
check("EX2", "Clear home removes the pin, rings and distance sort; 'Home at map centre' (keyboard alternative) sets the pin",
      cleared && centred, sprintf("(cleared %s, centre %s)", cleared, centred))
# Colour markers by (B5).
set_sel("colour_by", "math"); idle(1)
mapped <- s25t[s25t$has_location, ]
m25 <- A[A$year == "2024-2025" & A$measure == "math", ]
n_na <- sum(is.na(m25$value[match(mapped$school_id, m25$school_id)]))
legend_text <- function() js("$('#colour_legend').text().replace(/\\s+/g,' ').trim()")
leg <- legend_text()
mk <- js("(function(){var m=HTMLWidgets.find('#map').getMap(), dashed=0, f={}; m.eachLayer(function(l){ if (l.options && l.options.pane==='base' && l.setStyle) { if (l.options.dashArray) dashed++; else f[l.options.fillColor]=1; } }); return {dashed:dashed, nfill:Object.keys(f).length};})()")
check("EX5", sprintf("colour by Grade 9 math: legend 'N/A: %d schools' matches the hollow dashed markers; slate ramp; 'Not a rating' caption", n_na),
      grepl(sprintf("N/A: %d schools", n_na), leg, fixed = TRUE) && mk$dashed == n_na && mk$nfill > 5 &&
        grepl("Not a rating: it shows how one measure varies across the city.", leg, fixed = TRUE),
      sprintf("(%d dashed, %d fill colours)", mk$dashed, mk$nfill))
shot("EX5_colour_by.png", ".panel-map", region = "border")
set_sel("colour_by", "low_income"); set_sel("f_year", "2023-2024"); idle(1)
leg <- legend_text()
ends <- as.numeric(sub("%", "", unlist(js("$('#colour_legend .legend-ends span').map(function(){return $(this).text()}).get()"))))
check("EX5", "colour by % low-income for 2023–24 (stored as proportions in the source) is shown on the 0–100% scale",
      grepl("2023–24", leg, fixed = TRUE) && length(ends) == 2 && ends[2] > 1 && ends[2] <= 100,
      sprintf("(legend %s%% to %s%%)", ends[1], ends[2]))
set_sel("colour_by", "math"); set_sel("f_year", "2019-2020"); idle(1)
leg <- legend_text()
grey <- js("(function(){var m=HTMLWidgets.find('#map').getMap(), f={}; m.eachLayer(function(l){ if (l.options && l.options.pane==='base' && l.setStyle) f[l.options.fillColor]=1; }); return Object.keys(f);})()")
check("EX5", "colour by Grade 9 math before 2021–22 is not drawn (Academic/Applied are separate); the legend says why",
      grepl("can't colour the map for 2019–20", leg, fixed = TRUE) && identical(unlist(grey), THEME$context), substr(leg, 1, 90))
set_sel("colour_by", "none"); js("$('#reset_filters').click(); null"); idle(2.5)

cat("\n== EX8 colour over time (Module B PR 1b) ==\n")
enrol_in <- function(ids, y) S$enrolment_value[S$year == y][match(ids, S$school_id[S$year == y])]
fills_of <- function(ids) unlist(js(sprintf("(function(){var m=HTMLWidgets.find('#map').getMap(); return %s.map(function(id){var l=m.layerManager.getLayer('marker', id); return l ? l.options.fillColor : null;});})()",
                                            jsonlite::toJSON(ids))))
dashed_n <- function() js("(function(){var m=HTMLWidgets.find('#map').getMap(), n=0; m.eachLayer(function(l){ if (l.options && l.options.pane==='base' && l.setStyle && l.options.dashArray) n++; }); return n;})()")
badge_year <- function() { t <- js("$('#map_badge .map-badge-year').text()"); if (is.null(t) || !nzchar(t)) "" else sub("Map showing ", "", t, fixed = TRUE) }
view_state <- function() js("JSON.stringify({y: $('#f_year').val(), rows: $('.school-row').length, tray: $('.tray-chip:not(.tray-chip-empty) .tray-chip-name').map(function(){return $(this).text()}).get(), hero: $('.hero-sentence').text(), b: HTMLWidgets.find('#map').getMap().getBounds().toBBoxString()})")
# Enrolment change, Toronto 2024-25: diverging legend and N/A count.
set_sel("colour_by", "enrol_change"); idle(1)
n_na_c <- sum(is.na(enrol_in(mapped$school_id, "2017-2018")) | is.na(mapped$enrolment_value))
leg <- legend_text()
check("EX8", sprintf("enrolment change, Toronto 2024–25: diverging legend −40%% · ±5%% grey · +40%%, base 2017–18, 'N/A: %d schools' (no published 2017–18 or 2024–25 figure) = hollow dashed markers", n_na_c),
      all(vapply(c("−40%", "±5% grey", "+40%", "Base year 2017–18", sprintf("N/A: %d schools", n_na_c),
                   "Not a rating: change in size or results, not quality."), grepl, TRUE, x = leg, fixed = TRUE)) &&
        dashed_n() == n_na_c, sprintf("(%d dashed)", dashed_n()))
shot("EX8_enrol_change.png", ".panel-map", region = "border")
# Hover card change line for a school with both figures.
e0 <- enrol_in("890723", "2017-2018"); e1 <- enrol_in("890723", "2024-2025"); pc <- round((e1 - e0) / e0 * 100)
want_chg <- sprintf("%s%d%% since 2017–18 (%s → %s)", if (pc > 0) "+" else if (pc < 0) "−" else "", abs(pc), fmt_n(e0), fmt_n(e1))
base_marker("890723", "l.fire('mouseover'); return 1;"); Sys.sleep(0.6)
card_c <- card_text()
base_marker("890723", "l.fire('mouseout'); return 1;")
check("EX8", "hover card adds the change for the shown year, with both figures", grepl(want_chg, card_c, fixed = TRUE),
      paste0("(want \"", want_chg, "\")"))
# Play: fixed scale across years, and nothing else moves.
set_sel("colour_by", "enrolment"); idle(1)
eq_ids <- character(0); y_pair <- NULL
for (k in seq_len(length(yrs_all) - 1)) {
  v1 <- enrol_in(mapped$school_id, yrs_all[k]); v2 <- enrol_in(mapped$school_id, yrs_all[k + 1])
  same <- mapped$school_id[!is.na(v1) & !is.na(v2) & v1 == v2]
  if (length(same)) { eq_ids <- same; y_pair <- yrs_all[k:(k + 1)]; break }
}
before_v <- view_state()
js("$('#map_play').click(); null")
# The badge now always shows the snapshot while idle. Wait for the first server
# playback frame before sampling, rather than counting that old idle badge.
wait_js(sprintf("$('#map_badge .map-badge-year').text() === %s", q(paste("Map showing", year_label(yrs_all[1])))))
seen <- character(0); fills <- list(); ends <- list(); t0 <- Sys.time()
while (as.numeric(difftime(Sys.time(), t0, units = "secs")) < 25) {
  y <- badge_year()
  if (nzchar(y) && !y %in% seen) {
    Sys.sleep(0.35); seen <- c(seen, y)
    fills[[y]] <- fills_of(eq_ids)
    ends[[y]] <- unlist(js("$('#colour_legend .legend-ends span').map(function(){return $(this).text()}).get()"))
    if (length(seen) == 2) shot("EX8_play_badge.png", ".panel-map", region = "border")
    if (length(seen) >= 4) break
  }
  Sys.sleep(0.2)
}
js("$('#map_play').click(); null"); idle(0.8)              # pause: stays on this frame
paused_on <- badge_year()
after_v <- view_state()
l1 <- year_label(y_pair[1]); l2 <- year_label(y_pair[2])
check("EX8", sprintf("fixed scale: schools with the same enrolment in %s and %s get the same fill in both frames; legend ends unchanged", l1, l2),
      !is.null(fills[[l1]]) && !is.null(fills[[l2]]) && identical(fills[[l1]], fills[[l2]]) && identical(ends[[l1]], ends[[l2]]),
      sprintf("(%d schools)", length(eq_ids)))
check("EX8", "Play steps the badge year (2017–18 on); pausing keeps the frame; data year, list, city summary, tray and map bounds unchanged",
      length(seen) >= 3 && identical(seen[1:3], year_label(yrs_all[1:3])) && nzchar(paused_on) && identical(before_v, after_v),
      sprintf("(frames %s; paused on %s)", paste(seen, collapse = ", "), paused_on))
js("$('#map_badge .js-map-back').click(); null"); idle(1)
back_ok <- identical(badge_year(), "2024–25") && grepl("2024–25", js("$('#colour_legend .legend-period').text()"), fixed = TRUE)
# Math change: disabled before 2022-23 with its reason.
set_sel("colour_by", "math_change"); set_sel("f_year", "2021-2022"); idle(1)
leg <- legend_text()
play_hidden <- isTRUE(js("document.querySelector('.view-explore .map-time').hidden"))
check("EX8", "math change for 2021–22 is disabled with its reason (destreamed math starts in 2021–22; no comparison with earlier years); Play hidden; 'Back to' returned to the data year",
      grepl("Grade 9 math change starts in 2022–23", leg, fixed = TRUE) && grepl("advises against", leg, fixed = TRUE) && play_hidden && back_ok,
      substr(leg, 1, 80))
set_sel("f_year", "2024-2025"); idle(1)
shot("EX8_math_change.png", ".panel-map", region = "border")
# 2020-21 note for enrolment measures.
set_sel("colour_by", "enrolment"); set_sel("f_year", "2020-2021"); idle(1)
leg <- legend_text()
check("EX8", "when the map shows 2020–21 with an enrolment measure, the legend notes the unusually low source figures (no cause given)",
      grepl("2020–21 figures are unusually low in the source; the reason isn't stated.", leg, fixed = TRUE))
shot("EX8_note_2020.png", ".panel-map", region = "border")
# Map-only native timeline: seeking cannot change the school snapshot.
set_sel("colour_by","enrol_change")
profile_year <- js("$('#f_year').val()")
js("let r=document.getElementById('map_timeline');r.value=2;r.dispatchEvent(new Event('input',{bubbles:true}));null");idle(.5)
check("TIME1","dragging seeks a real year and pauses, retaining the snapshot year",
 identical(badge_year(),"2019–20") && identical(js("$('#f_year').val()"),profile_year) && identical(js("$('#map_play').attr('aria-pressed')"),"false"))
js("document.getElementById('map_timeline').focus();null")
b$Input$dispatchKeyEvent(type="keyDown",key="ArrowRight",code="ArrowRight",windowsVirtualKeyCode=39)
b$Input$dispatchKeyEvent(type="keyUp",key="ArrowRight",code="ArrowRight",windowsVirtualKeyCode=39);idle(.5)
check("TIME2","keyboard seeks the next school year",identical(badge_year(),"2020–21"))
js("Shiny.setInputValue('map_seek','2099-2100',{priority:'event'});null");idle(.3)
check("TIME3","invalid frame cannot enter timeline",identical(badge_year(),"2020–21"))
js("$('.js-map-back').click();null");idle(.5)
check("TIME4","return restores the actual selected snapshot and slider",
 identical(badge_year(),year_label(profile_year)) &&
 as.integer(js("document.getElementById('map_timeline').value"))==sum(yrs_all<=profile_year)-1L)
# 1366 x 768: change legend and compact card together, never overlapping.
set_sel("f_year", "2024-2025"); set_sel("colour_by", "enrol_change"); idle(1)
b$Emulation$setDeviceMetricsOverride(width = 1366, height = 768, deviceScaleFactor = 1, mobile = FALSE); Sys.sleep(1.5)
js("$('.school-row[data-id=\"890723\"] .school-name').click(); null"); idle(1.2)
js("document.querySelector('.panel-map').scrollIntoView({block:'start', behavior:'instant'}); null"); Sys.sleep(0.4)
g8 <- geom()
writeBin(jsonlite::base64_dec(b$Page$captureScreenshot(format = "png")$data), file.path(out_dir, "EX8_1366_legend_card.png"))
check("EX8", "1366 × 768: the enrolment-change legend and the compact card do not overlap",
      !is.null(g8$legend) && !is.null(g8$card) && !hit(g8$legend, g8$card),
      sprintf("(legend bottom %d, card top %d)", round(g8$legend$b), round(g8$card$t)))
reset_view()
set_sel("colour_by", "none"); js("$('#reset_filters').click(); null"); idle(2.5)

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
# Park the pointer in the page corner so no hover card is open in the screenshots.
mouse_to(1, 1)
full_page("view1_explore_1440.png")
viewport_shot("view1_explore_1440x900.png", 1440, 900)
viewport_shot("view1_explore_1366x768.png", 1366, 768)
h <- js("document.documentElement.scrollHeight")
b$Emulation$setDeviceMetricsOverride(width = 1366, height = h, deviceScaleFactor = 1, mobile = FALSE)
Sys.sleep(1.5); js("window.scrollTo(0,0); null"); shot("view1_explore_1366_full.png")
reset_view()

cat("\n== E11 responsive layout ==\n")
set_muni("Toronto")
vis <- "function(s){var e=document.querySelector(s); return !!(e && e.offsetParent!==null);}"
for (w in c(800, 1024, 1280)) {
  b$Emulation$setDeviceMetricsOverride(width = w, height = 1000, deviceScaleFactor = 1, mobile = FALSE)
  Sys.sleep(1.5)
  # Below 900px the map and the list share one column behind a Map/List toggle (EX1);
  # the list is measured after switching to it.
  if (w < 900) {
    tg <- js(sprintf("(function(){var vis=%s; var o={btn:vis('.view-toggle'), map0:vis('.panel-map'), list0:vis('.panel-list')};
      document.querySelector('.toggle-btn[data-show=\"list\"]').click();
      o.map1=vis('.panel-map'); o.list1=vis('.panel-list'); o.pressed=document.querySelector('.toggle-btn[data-show=\"list\"]').getAttribute('aria-pressed'); return o;})()", vis))
    Sys.sleep(0.6)
    check("EX1", sprintf("%dpx: one column with a Map/List toggle; Map shows only the map, List shows only the list", w),
          isTRUE(tg$btn) && isTRUE(tg$map0) && !isTRUE(tg$list0) && !isTRUE(tg$map1) && isTRUE(tg$list1) && identical(tg$pressed, "true"))
    js("document.querySelector('.view-toggle').scrollIntoView({block:'start', behavior:'instant'}); null"); Sys.sleep(0.4)
    writeBin(jsonlite::base64_dec(b$Page$captureScreenshot(format = "png")$data), file.path(out_dir, "EX1_toggle_800_list.png"))
  }
  r <- js("(function(){var m=document.querySelector('.panel-map').getBoundingClientRect(), l=document.querySelector('.panel-list').getBoundingClientRect(), lines=0;
    document.querySelectorAll('.school-row .school-name').forEach(function(e){var lh=parseFloat(getComputedStyle(e).lineHeight)||16;
      lines=Math.max(lines, Math.round(e.getBoundingClientRect().height/lh));});
    return {stacked: l.top >= m.bottom - 1, lines: lines, overflow: document.documentElement.scrollWidth > window.innerWidth + 1};})()")
  check("E11", sprintf("%dpx: %s, school names <= 2 lines, no horizontal scroll", w,
                       if (w < 1100) "map and list stacked" else "side by side"),
        r$lines <= 2 && !r$overflow && identical(r$stacked, w < 1100),
        sprintf("(stacked %s, max %s lines)", r$stacked, r$lines))
  if (w == 800) shot("E11_responsive_800.png")
  if (w < 900) { js("document.querySelector('.toggle-btn[data-show=\"map\"]').click(); null"); Sys.sleep(0.5) }
}
b$Emulation$setDeviceMetricsOverride(width = 1600, height = 1400, deviceScaleFactor = 1, mobile = FALSE)

fresh_start()
check("B-SHSM", "list shows the four source-listed sectors for Agincourt", identical(js("$('.school-row[data-id=890723] .school-shsm').text()"), "SHSM: 4 listed sectors (2024–25)"))
js("$('.school-row[data-id=890723]').click(); null"); idle(1)
js("$('#details .details-more').prop('open',true); null"); idle(.5)
check("B-BOARD", "details offer the source board website for admission questions", isTRUE(js("$('#details a').filter(function(){return $(this).text()==='Board website — confirm admission rules' && /^https?:/.test(this.href)}).length===1")))
check("B-HOVER", "map tooltip contains dated SHSM sector count", isTRUE(js("(function(){var m=HTMLWidgets.find('#map').getMap(),l=m.layerManager.getLayer('marker','890723');return !!l && String(l.getTooltip().getContent()).indexOf('SHSM: 4 listed sectors (2024–25)')>=0;})()")))
set_sel("f_year", "2023-2024")
check("B-SHSM", "historical list does not reuse current counts", identical(js("$('.school-row[data-id=890723] .school-shsm').text()"), "SHSM list available for 2024–25 only"))
set_sel("f_year", "2024-2025")
for (size in list(c(1366,768), c(1440,900))) {
  viewport_shot(sprintf("shsm_%dx%d.png",size[1],size[2]),size[1],size[2])
  check("B-LAYOUT", paste(size,collapse="x"), isTRUE(js("document.documentElement.scrollWidth<=window.innerWidth && document.querySelector('.js-go-compare').getBoundingClientRect().bottom<=window.innerHeight")))
}

# Integrated mobile flow: selection guard, panel reveal, focus and return.
fresh_start()
b$Emulation$setDeviceMetricsOverride(width=390,height=844,deviceScaleFactor=1,mobile=FALSE);Sys.sleep(.5)
check('NAV-M1','mobile has one disabled Compare at zero selections',js("$('.js-go-compare:visible').length")==1&&isTRUE(js("$('.js-go-compare:visible').prop('disabled')")))
js("Shiny.setInputValue('go_compare',Date.now(),{priority:'event'});null");idle(.5)
check('NAV-M2','invalid comparison reveals the mobile selection list',isTRUE(js("$('.view-explore').is(':visible')&&$('.panel-list').is(':visible')")))
add_any('890227')
check('NAV-M3','one school shows the next step and stays disabled',isTRUE(js("$('.js-go-compare:visible').prop('disabled')"))&&grepl('Add one more',js("$('#mobile_selection_hint').text()"),fixed=TRUE))
add_any('890723')
check('NAV-M4','two schools enable the mobile comparison action',identical(js("$('.js-go-compare:visible').prop('disabled')"),FALSE))
js("document.querySelector('.school-row[data-id=\"890723\"]').focus();null")
b$Input$dispatchKeyEvent(type='keyDown',key='Enter',code='Enter',windowsVirtualKeyCode=13)
b$Input$dispatchKeyEvent(type='keyUp',key='Enter',code='Enter',windowsVirtualKeyCode=13);idle(.8)
check('NAV-M5','keyboard inspection reveals details and moves focus there',isTRUE(js("$('.panel-map').is(':visible')&&document.activeElement.id==='details'&&$('#details').text().includes('Agincourt')")))
js("$('#details .details-close').click();null");idle(.5)
check('NAV-M6','closing details returns to the original school row',isTRUE(js("$('.panel-list').is(':visible')&&document.activeElement.dataset.id==='890723'")))
js("$('.js-go-compare:visible').click();null");idle(1)
check('NAV-M7','mobile Compare opens; fixed bar is not on Compare',isTRUE(js("$('.view-compare').is(':visible')&&!$('.mobile-compare-bar').is(':visible')")))
js("$('#back_to_map').click();null");idle(.5);add_any('890880')
check('NAV-M8','three-school selection and identity order survive return',identical(unlist(js("$('.tray-chip-remove').map(function(){return this.dataset.id}).get()")),trio))
viewport_shot('integrated_mobile_selection.png',390,844)
reset_view()
