# scripts/tests/test_compare.R
# View 2 (Compare) checks: charts, linked hover, trends, missing values, enrolment
# wording in 2a/2b, pre-2021-22 years, validation, step pill, tooltips, full names,
# ties, 2b labels. Sourced by scripts/run_tests.R, which starts the app and the browser
# and defines the helpers. IDs match docs/TESTING.md.

# Synthetic edge cases only in tests: equal values, string IDs and true zero.
source("R/charts.R")
edge_selected <- data.frame(school_id = c("SC001", "000002", "A3"),
  school_name = c("Test One", "Test Two", "Test Three"), num = as.character(1:3), enrolment_value = 100)
edge_context <- data.frame(school_id = c("SC004", "000005"), school_name = c("Other A", "Other B"), enrolment_value = c(50, 200))
edge_size <- plotly_build(size_plot(edge_context, edge_selected))$x$data
edge_sel <- Filter(function(t) identical(as.character(unlist(t$meta))[1], "sel"), edge_size)[[1]]
edge_ctx <- Filter(function(t) identical(as.character(unlist(t$meta))[1], "ctx"), edge_size)[[1]]
check("C1", "equal size markers keep true x but separate vertically; alphanumeric context IDs stay finite",
      all(edge_sel$x == 100) && length(unique(edge_sel$y)) == 3 && all(is.finite(edge_ctx$y)))
edge_rows <- transform(edge_selected, label = school_name, label_suffix = "", value = c(0, NA, 100),
                       status = c(STATUS_REPORTED, STATUS_NOT_REPORTED, STATUS_REPORTED))
edge_dot <- plotly_build(dot_plot(edge_rows, "test"))
edge_marks <- Filter(function(t) identical(as.character(unlist(t$meta))[1], "sel"), edge_dot$x$data)[[1]]
check("C1", "true zero is plotted; missing is omitted; tracks stay behind numbered marks",
      identical(as.numeric(edge_marks$x), c(0, 100)) &&
      all(vapply(edge_dot$x$layout$shapes, function(x) identical(x$layer, "below"), TRUE)))
edge_tr <- data.frame(school_id = rep(c("SC001", "000002"), each = 2),
  num = rep(c("1", "2"), each = 2), school_name = rep(c("Missing", "Reported"), each = 2),
  x = rep(1:2, 2), value = c(NA, NA, 0, 50))
edge_traces <- plotly_build(trend_plot(edge_tr, c("2021–22", "2022–23"),
  data.frame(x0 = numeric(), x1 = numeric(), label = character()), c(0, 100), "test"))$x$data
withCallingHandlers(
  invisible(plotly_build(trend_plot(edge_tr[1:2, ], c("2021–22", "2022–23"),
    data.frame(x0 = numeric(), x1 = numeric(), label = character()), c(0, 100), "empty-test"))),
  warning = function(w) stop(w))
check("C1", "all-missing school has no phantom trend trace; reported zero retains school identity",
      length(edge_traces) == 1 && all(edge_traces[[1]]$customdata == "000002") &&
      identical(as.numeric(edge_traces[[1]]$y), c(0, 50)))
luminance <- function(hex) {
  rgb <- grDevices::col2rgb(hex) / 255
  z <- ifelse(rgb <= .04045, rgb / 12.92, ((rgb + .055) / 1.055)^2.4)
  as.numeric(c(.2126, .7152, .0722) %*% z)
}
fg <- luminance(identity_text(1:3)); bg <- luminance(id_colour(1:3))
ratios <- (pmax(fg,bg)+.05)/(pmin(fg,bg)+.05)
check("C1", "number text contrasts at least 4.5:1 against all identity fills", all(ratios >= 4.5),
      paste(round(ratios, 2), collapse = "/"))

fresh_start()
for (id in c("729019", "949353", "895407")) add(id)   # Madonna, Victoria Park, Bloor

cat("\n== Comparison view ==\n")
js("$('.js-go-compare').click(); null"); idle(3)
check("E7", "comparison shows 2a + 5 charts", js("$('.view-compare .js-plotly-plot').length") == 5 &&
        js("$('#compare_selected .selected-item').length") == 3)
# T11 hover: 2a item and a chart mark (real mouse events)
pos <- el_center("#compare_selected .selected-item:nth-child(2)"); mouse_to(pos[[1]], pos[[2]])
hl <- js("String(window.oseHighlight)")
check("T11", "hovering a 2a name keeps identity colours in every chart, others fade",
      hl == "949353" && all(vapply(c("size_plot", "math_plot", "osslt_plot"), function(p) {
        cl <- sel_colors(p); identical(tolower(cl), tolower(id_colour(1:3))) }, TRUE)) &&
        isTRUE(js("$('#compare_selected .selected-list.has-hl .selected-item:not(.is-hl)').length === 2")))
shot("T11_hover_identity.png")
mouse_to(5, 5); Sys.sleep(0.4)
check("T11", "moving away restores the default", identical(js("String(window.oseHighlight)"), "null") &&
        identical(tolower(sel_colors("math_plot")), tolower(id_colour(1:3))))
pt <- plot_point("math_plot", "sel", "729019"); mouse_to(pt[[1]], pt[[2]])
check("T11", "hovering a 2c marker highlights that school", identical(js("String(window.oseHighlight)"), "729019"))
mouse_to(5, 5)
# Batch 1 identity: check bindings against selection order, not trace order.
identity_issues <- function() unlist(js("(function(){var errors=[], root=getComputedStyle(document.documentElement), ids={};
 document.querySelectorAll('#compare_selected .selected-item').forEach(function(el,i){ids[el.dataset.id]=i+1;});
 var asArray=function(v,n){return Array.isArray(v)?v:Array(n).fill(v);};
 document.querySelectorAll('.view-compare .js-plotly-plot').forEach(function(gd){gd.data.forEach(function(t){
 var m=window.oseMetaOf(t); if(m!=='sel' && m!=='line')return;
 var keys=asArray(t.customdata,t.x.length), cs=asArray(t.marker.color,keys.length), ss=asArray(t.marker.symbol,keys.length), ns=asArray(t.text,keys.length);
 keys.forEach(function(id,k){if(id==null && !Number.isFinite(t.y[k]))return; var n=ids[id]; if(!n || cs[k].toLowerCase()!==root.getPropertyValue('--id-'+n).trim().toLowerCase() || ss[k]!==['circle','square','diamond'][n-1])errors.push(gd.id+': identity '+id);
 if(Number.isFinite(t.y[k]) && String(ns[k])!==String(n))errors.push(gd.id+': number '+id);});
 if(m==='line' && t.line.color.toLowerCase()!==root.getPropertyValue('--id-'+ids[keys[0]]).trim().toLowerCase())errors.push(gd.id+': line colour');
 });}); return errors;})()"))
check("C1", "selection-order colour/shape/number on every C chart and trend", length(identity_issues()) == 0, paste(identity_issues(), collapse = "; "))
# Real Tab moves between focusable school identities and must match hover behaviour.
mouse_to(5, 5)
js("document.querySelector('#compare_selected .selected-item').focus(); null")
b$Input$dispatchKeyEvent(type = "keyDown", key = "Tab", code = "Tab", windowsVirtualKeyCode = 9)
b$Input$dispatchKeyEvent(type = "keyUp", key = "Tab", code = "Tab", windowsVirtualKeyCode = 9)
Sys.sleep(.4)
check("C5", "Tab focuses school 2 and keeps identity colours", identical(js("String(window.oseHighlight)"), "949353") && length(identity_issues()) == 0)
js("document.querySelector('#compare_selected .selected-item').focus();null"); Sys.sleep(.4)
check("C5", "focused trend is on top at unchanged quantitative coordinates", isTRUE(js("['trend_math','trend_osslt'].every(function(id){var d=document.getElementById(id).data;return [].concat(d[d.length-1].customdata)[0]==='729019';})")))
shot("C5_keyboard_focus.png")
js("document.activeElement.blur(); null"); Sys.sleep(.4)
check("C5", "blur clears emphasis with no stale identity", identical(js("String(window.oseHighlight)"), "null") && length(identity_issues()) == 0)

check("C1", "default outlines use the shared 1.5px token", isTRUE(js("(function(){return ['size_plot','math_plot','osslt_plot','trend_math','trend_osslt'].every(function(id){return document.getElementById(id).data.filter(function(t){return ['sel','line'].indexOf(window.oseMetaOf(t))>=0;}).every(function(t){return [].concat(t.marker.line.width).every(function(w){return w===1.5;});});});})()")))
check("C5", "blur restores actual opacity, outline widths and trend trace order", isTRUE(js("(function(){return ['size_plot','math_plot','osslt_plot','trend_math','trend_osslt'].every(function(id){var gd=document.getElementById(id);return gd.data.every(function(t){var m=window.oseMetaOf(t); if(m==='sel')return [].concat(t.marker.opacity).every(function(o){return o===1;}); if(m==='line'||m==='ctx')return t.opacity===1;return true;}) && (!gd._oseLineOrder || JSON.stringify(gd.data.map(function(t){return [].concat(t.customdata)[0];}))===JSON.stringify(gd._oseLineOrder));});})()")))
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
check("C1", "missing-result schools keep header identity and valid remaining chart bindings", length(identity_issues()) == 0 && js("document.querySelectorAll('#compare_selected .compare-badge').length") == 3)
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
check("C1", "historical Academic/Applied rows retain school identity", length(identity_issues()) == 0)
shot("E5_2019_academic_applied.png")
set_sel("f_year", "2024-2025")

cat("\n== E4 validation ==\n")
js("$('#back_to_map').click(); null"); idle(1); clear_tray()
step_click("explore", "compare")
check("E4", "Compare step with fewer than 2 schools shows a message and Back button",
      isTRUE(js("$('.compare-invalid').is(':visible') && $('#back_to_map_invalid').is(':visible')")))
js("$('#back_to_map_invalid').click(); null"); idle(1)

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
js("$('#back_to_map').click(); null"); idle(1)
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

# Re-selection: remove a middle school, retain others, then append it again.
set_muni("Toronto"); clear_tray()
for (id in c("895407", "729019", "949353")) add(id)
js("$('.js-go-compare').click(); null"); idle(2)
check("C1", "nonalphabetical selection order maps to every chart", length(identity_issues()) == 0)
js("$('#back_to_map').click(); null"); idle(1)
js("Shiny.setInputValue('tray_remove', '729019', {priority:'event'}); null"); idle(1)
js("$('.js-go-compare').click(); null"); idle(2)
check("C1", "two-school removal renumbers shapes and colours", length(identity_issues()) == 0 && js("$('#compare_selected .selected-item').length") == 2)
js("$('#back_to_map').click(); null"); idle(1); add("729019")
js("$('.js-go-compare').click(); null"); idle(2)
check("C1", "re-added school gets new selection-order identity without stale focus", length(identity_issues()) == 0 && identical(js("String(window.oseHighlight)"), "null"))
js("$('#back_to_map').click(); null"); idle(1)

# Real equal-enrolment schools: no quantitative displacement or clipping.
same <- s25t[!is.na(s25t$enrolment_value), ]
counts <- table(same$enrolment_value)
v <- as.numeric(names(counts)[which(counts >= 3)[1]])
same <- same[same$enrolment_value == v, ][1:3, ]
clear_tray(); for (id in same$school_id) add_any(id)
js("$('.js-go-compare').click(); null"); idle(2)
check("C1", "real equal-size trio remains identifiable without shifting enrolment", length(identity_issues()) == 0 && isTRUE(js("(function(){var gd=document.getElementById('size_plot'),t=gd.data.filter(function(t){return window.oseMetaOf(t)==='sel';})[0]; return new Set(t.x).size===1 && new Set(t.y).size===3;})()")))
check("C1", "equal-size numbered markers fit fully inside the plot", isTRUE(js("(function(){var gd=document.getElementById('size_plot'),r=gd.getBoundingClientRect(),fl=gd._fullLayout;return Array.from(gd.querySelectorAll('.scatterlayer .trace:last-child .point')).every(function(p){var b=p.getBoundingClientRect();return b.top>=r.top+fl._size.t && b.bottom<=r.top+fl._size.t+fl._size.h;});})()")))
shot("C1_equal_size.png")
js("$('#back_to_map').click(); null"); idle(1)

cat("\n== Screenshots (View 2) ==\n")
set_muni("Toronto"); clear_tray(); js("$('#reset_filters').click(); null"); idle(2.5)
for (id in trio) add(id)
js("$('.js-go-compare').click(); null"); idle(3)
full_page("view2_compare_1440.png")
viewport_shot("view2_compare_1440x900.png", 1440, 900)
viewport_shot("view2_compare_1366x768.png", 1366, 768)
reset_view()
js("$('#back_to_map').click(); null"); idle(1)
