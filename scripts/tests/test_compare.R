# Module C regression. Legacy E7/T11/T12/D2/D4/E5/E4/A2-A5/B1-B3 protections
# now target the profile model and matrix (replacing old 2b/2c/2d DOM).
source('R/components_shared.R'); source('R/components_compare.R')
source('R/charts.R'); source('R/server_compare.R')
D$external <- load_external_data()
defs <- readr::read_csv('data/population_definitions.csv',show_col_types=FALSE)
model <- compare_profile(D,'Toronto','2024-2025',trio,defs)
for(r in model$rows) {
  raw <- D$local_context[D$local_context$municipality %in% 'Toronto' & D$local_context$year=='2024-2025' & D$local_context$measure==r$key, ]
  check('C2',paste(r$key,'full eligible denominator and independently computed school median'),
    r$total==nrow(s25t) && r$n==sum(is.finite(raw$value)) && identical(r$median,median(raw$value,na.rm=TRUE)))
  check('C6',paste(r$key,'selected values come from same model as table'),
    identical(r$selected$value,raw$value[match(trio,raw$school_id)]) &&
    all(vapply(r$selected$display,function(v)grepl(v,as.character(compare_table_ui(model)),fixed=TRUE),TRUE)))
}
check('C2','quartile boundary ties, sparse and degenerate contexts are explicit',
  compare_position(3,0:12)=='Middle half' && compare_position(9,0:12)=='Middle half' &&
  compare_position(2,1:3)=='Limited local distribution' && compare_position(0,rep(0,20))=='Limited local distribution')
edge <- model$rows[[1]]; edge$selected$school_id <- c('A1','00002','C3'); edge$selected$value <- 100
edge$context$school_id[1] <- 'STRING_ID'; bld <- plotly_build(profile_strip(edge))
tr <- Filter(function(t)as.character(unlist(t$meta))[1]=='sel',bld$x$data)[[1]]
check('B3','tied string-ID schools keep true coordinates and separate identity lanes',all(tr$x==100) && length(unique(tr$y))==3)
edge$selected$value <- c(0,NA,100)
bld <- plotly_build(profile_strip(edge))
tr <- Filter(function(t)as.character(unlist(t$meta))[1]=='sel',bld$x$data)[[1]]
check('T12','true zero survives; missing does not become a plotted zero',identical(as.numeric(tr$x),c(0,100)))
missing <- compare_profile(D,'Toronto','2024-2025',c(trio[1],sp_id,na_id),defs)
check('D4','SP and NA distinguish both source reasons',grepl('SP:',missing$rows[[1]]$selected$status[2]) && grepl('NA:',missing$rows[[1]]$selected$status[3]))
historical <- compare_profile(D,'Toronto','2019-2020',trio,defs)
check('E5','historical streams separate, actual 2018–19 assessment and no invented references',
  all(c('math_academic','math_applied') %in% vapply(historical$rows,`[[`,'','key')) &&
  all(vapply(Filter(function(r)r$group=='Results',historical$rows),function(r)grepl('2018',r$period) && (is.null(r$references) || nrow(r$references)==0),TRUE)))
for(k in c('math','osslt')) {
 sr <- compare_series(D,model,k)
 check('D2',paste(k,'starts 2021–22, ends selected record year'),min(sr$years)==EQAO_COMPARABLE_START && max(sr$years)==model$year)
 gap_id <- model$schools$school_id[1]; gap_year <- sr$years[2]
 sr$data$value[sr$data$school_id==gap_id & sr$data$year==gap_year] <- NA
 traces <- plotly_build(compare_trend_plot(sr))$x$data
 lines <- Filter(function(t)as.character(unlist(t$meta))[1]=='line',traces)
 check('T13',paste(k,'missing grid cells survive and lines do not bridge'),any(vapply(lines,function(t) any(as.character(t$customdata)==gap_id,na.rm=TRUE) && length(t$y)>=3 && is.na(t$y[2]) && is.na(t$x[2]) && is.finite(t$y[1]) && is.finite(t$y[3]) && t$x[1]==1 && t$x[3]==3,TRUE)) && all(vapply(lines,function(t)identical(t$connectgaps,FALSE),TRUE)))
}
mixed_ids <- c(s25t$school_id[s25t$school_language=='English'][1],s25t$school_id[s25t$school_language=='French'][1])
mixed <- compare_profile(D,'Toronto','2024-2025',mixed_ids,defs)
refs <- Filter(function(r)r$key=='math',mixed$rows)[[1]]$references
check('C3','official reference matched to measure/period/language independently',nrow(refs)==2 && all(refs$measure=='math') && all(refs$assessment_period=='2024-2025') && setequal(refs$school_language,c('English','French')))
# Independent similarity calculation using school, population and assessment tables.
cand <- s25t; baseline <- S[S$year=='2019-2020', ]
x <- cbind(log(cand$enrolment_value),100*(cand$enrolment_value/baseline$enrolment_value[match(cand$school_id,baseline$school_id)]-1))
for(k in c('first_language_not_english','new_to_canada_non_english','special_education','low_income')) {
 p <- D$population[D$population$year=='2024-2025' & D$population$measure==k, ]; x <- cbind(x,p$value[match(cand$school_id,p$school_id)])
}
for(k in c('math','osslt')) {a <- D$assessments[D$assessments$year=='2024-2025' & D$assessments$measure==k, ]; x <- cbind(x,a$value[match(cand$school_id,a$school_id)])}
keep <- rowSums(!is.finite(x))==0; z <- scale(x[keep,]); ids <- cand$school_id[keep]; anchor <- '890723'
gap <- sqrt(rowSums(sweep(z,2,z[match(anchor,ids),],'-')^2)); ord <- order(gap,ids); ord <- head(ord[ids[ord]!=anchor],5)
sim <- compare_similar(D,'Toronto','2024-2025',anchor)
check('C10','full-space distances match independent calculation and stable IDs',sim$complete==sum(keep) && identical(sim$matches$school_id,ids[ord]) && max(abs(sim$matches$distance-gap[ord]))<1e-10)
check('C10','NULL anchor, empty city, missing anchor and historical year are safe',
  !compare_similar(D,'Toronto','2024-2025',NULL)$ok && !compare_similar(D,'No such city','2024-2025','x')$ok &&
  !compare_similar(D,'Toronto','2024-2025',sp_id)$ok && !compare_similar(D,'Toronto','2019-2020',anchor)$ok)
# Three identical complete profiles: every SD is zero and ties resolve by ID.
tiny <- D; tids <- c('X3','A1','B2'); orig <- '890723'
clone <- function(df) do.call(rbind,lapply(tids,function(id){r<-df[df$school_id==orig, ];r$school_id<-id;r}))
tiny$schools<-clone(D$schools);tiny$population<-clone(D$population);tiny$assessments<-clone(D$assessments);tiny$enrolment_series<-clone(D$enrolment_series)
ts <- compare_similar(tiny,'Toronto','2024-2025','X3')
check('C10','zero SD contributes zero; fewer than five candidates; deterministic string-ID ties',ts$ok && identical(ts$matches$school_id,c('A1','B2')) && all(ts$matches$distance==0))
ce <- D$external$course_enrolment
check('C9','old courses remain in 2021 and suppressed registrations never turn zero',
  identical(ce$enrolment[match(paste('2021-2022',c('MPM1D','MFM1P')),paste(ce$year,ce$course_code))],c(360,520)) &&
  all(is.na(ce$enrolment[ce$year=='2024-2025' & ce$course_code %in% c('MPM1D','MFM1P')])))
md <- compare_story_distribution(D)
check('C9','no carried-forward duplicate observations in story distribution',!any(md$year %in% c('2019-2020','2020-2021')))
check('C4','each selected school gets four evidence/practical questions',all(vapply(trio,function(id)length(compare_school_questions(model,D,id))==4,TRUE)))

fresh_start();for(id in trio)add_any(id)
js("$('.js-go-compare:visible').click();null");idle(3)
check('E7','eight profile rows, three trends, three persistent identities',js("$('.profile-row').length")==8 && js("$('.compare-trends .js-plotly-plot').length")==3 && js("$('#compare_selected .selected-item').length")==3)
check('C1','compact marks retain shapes; each trend has a numbered school-name legend',isTRUE(js("(function(){return ['enrolment','math','osslt'].every(k=>{var g=document.getElementById('trend_'+k);return g.data.filter(t=>oseMetaOf(t)==='line').every(t=>t.mode==='lines+markers' && t.marker.size===10) && document.querySelectorAll('#trend_'+k+'_legend .identity-key').length===3;}) && document.getElementById('profile_math').data.filter(t=>oseMetaOf(t)==='sel').every(t=>t.mode==='markers' && t.marker.size===12);})()")))
identity_issues <- function() unlist(js("(function(){let errors=[],root=getComputedStyle(document.documentElement),ids={};document.querySelectorAll('#compare_selected .selected-item').forEach((e,i)=>ids[e.dataset.id]=i+1);let arr=(v,n)=>Array.isArray(v)?v:Array(n).fill(v);document.querySelectorAll('.view-compare .js-plotly-plot').forEach(g=>g.data.forEach(t=>{let m=oseMetaOf(t);if(!['sel','line'].includes(m))return;let keys=arr(t.customdata,t.x.length),colors=arr(t.marker.color,keys.length),shapes=arr(t.marker.symbol,keys.length),nums=arr(t.text,keys.length);keys.forEach((id,k)=>{if(id==null&&!Number.isFinite(t.y[k]))return;let n=ids[id];if(!n||colors[k].toLowerCase()!==root.getPropertyValue('--id-'+n).trim().toLowerCase()||shapes[k]!==['circle','square','diamond'][n-1]||String(nums[k])!==String(n))errors.push(g.id+':'+id);});}));return errors;})()"))
check('C1','all charts preserve selection-order colour/shape/number',length(identity_issues())==0,paste(identity_issues(),collapse=';'))
js("document.querySelector('#compare_selected .selected-item').focus();null")
b$Input$dispatchKeyEvent(type="keyDown",key="Tab",code="Tab",windowsVirtualKeyCode=9)
b$Input$dispatchKeyEvent(type="keyUp",key="Tab",code="Tab",windowsVirtualKeyCode=9)
Sys.sleep(.5)
check('C5','keyboard focus preserves identity and emphasizes outline/opacity',identical(js('String(window.oseHighlight)'),trio[2]) && length(identity_issues())==0 && isTRUE(js("(function(){let t=document.getElementById('profile_math').data.find(t=>oseMetaOf(t)==='sel');return t.marker.line.width[1]===2.5 && t.marker.opacity[0]===.2 && t.marker.opacity[1]===1})()")))
js('document.activeElement.blur();null');mouse_to(5,5);Sys.sleep(.5)
check('T11','blur restores outlines, opacity and trace order',isTRUE(js("(function(){let t=document.getElementById('profile_math').data.find(t=>oseMetaOf(t)==='sel');return t.marker.line.width.every(v=>v===1.5)&&t.marker.opacity.every(v=>v===1)})()")) && identical(js('String(window.oseHighlight)'),'null'))
pt <- plot_point('profile_math','sel',trio[1]);mouse_to(pt[[1]],pt[[2]])
check('T11','real chart hover links school without selecting',identical(js('String(window.oseHighlight)'),trio[1]) && js("$('#compare_selected .selected-item').length")==3)
mouse_to(5,5);Sys.sleep(.4)
js("$('input[name=profile_mode][value=table]').click();null");idle(1)
check('C6','exact accessible table uses school/row headers',js("$('.compare-table').first().find('tbody tr').length")==8 && js("$('.compare-table').first().find('thead th[scope=col]').length")==5)
js("$('input[name=profile_mode][value=profile]').click();null");idle(1)
check('A2','Compare has an explicit edit-selection return action',grepl('Edit school selection',js("$('#back_to_map').text()")))
check('A5','no figure codes in visible headings',visible_codes()==0)
check('A3','math and literacy definitions are accessible without hover',grepl('Levels 3 and 4',js("$('#profile_rows').text()"),fixed=TRUE) && grepl('first-attempt',js("$('#profile_rows').text()"),fixed=TRUE))
check('B1','full names retained in identity header',identical(unlist(js("$('#compare_selected .selected-name').map(function(){return $(this).text()}).get()")),model$schools$school_name))
check('B2','equal literacy values retained for every tied school',isTRUE(js("(function(){let t=document.getElementById('profile_osslt').data.find(t=>oseMetaOf(t)==='sel');return t.x[t.customdata.indexOf('890227')]===t.x[t.customdata.indexOf('890880')] && new Set(t.y).size===3})()")))
check('E6','result trends share percentage scale with padding at both endpoints',isTRUE(js("JSON.stringify(document.getElementById('trend_math').layout.yaxis.range)===JSON.stringify(document.getElementById('trend_osslt').layout.yaxis.range)&&document.getElementById('trend_math').layout.yaxis.range[0]<0&&document.getElementById('trend_math').layout.yaxis.range[1]>100")))
check('E9','external trend labels cannot overlap plotted points; persistent header identifies every line',js("$('#compare_selected .selected-name').length")==3 && isTRUE(js("['trend_math','trend_osslt'].every(id=>!(document.getElementById(id).layout.annotations||[]).length)")))
# Line ordering must preserve reference traces and restore after focus clears.
line_order <- function() unlist(js("document.getElementById('trend_math').data.map(t=>oseMetaOf(t)==='line'?String(t.customdata[0]):t.name)"))
initial_order <- line_order()
js("document.querySelector('#compare_selected .selected-item').focus();null");Sys.sleep(.5)
check('C5','focused school rises above overlapping trend traces, including references',tail(line_order(),1)==trio[1])
js("document.activeElement.blur();null");mouse_to(5,5);Sys.sleep(.5)
check('C5','cleared focus restores original reference/school trace order',identical(line_order(),initial_order))
# Similarity: already-selected matches remain among the closest five; reject injection.
js("$('#similar_anchor')[0].selectize.setValue('890723');null");idle(1)
check('C10','already selected nearest candidate retained',grepl('Already compared',js("$('#similar_results').text()"),fixed=TRUE))
js("Shiny.setInputValue('similar_add','INJECTED',{priority:'event'});null");idle(.5)
check('C10','invalid client candidate cannot enter selection',!grepl('INJECTED',js("$('#compare_selected').text()"),fixed=TRUE) && js("$('#compare_selected .selected-item').length")==3)
js("document.querySelector('.js-similar-add').click();null");idle(2)
new_ids <- unlist(js("$('#compare_selected .selected-item').map(function(){return this.dataset.id}).get()"))
check('C10','full shortlist replaces only school 3 and rebuilds identities',identical(new_ids[1:2],trio[1:2]) && new_ids[3]!=trio[3] && length(identity_issues())==0)
js("$('#back_to_map').click();null");idle(1)
check('C10','return Explore shares the replaced selection',all(new_ids %in% unlist(js("$('.tray-chip-remove').map(function(){return this.dataset.id}).get()"))))
js("$('.js-go-compare:visible').click();null");idle(1)
# Three-step narrative and keyboard return.
js("document.getElementById('math_story').scrollIntoView();document.getElementById('math_story').focus();document.getElementById('math_story').click();null");idle(1)
check('C9','step 1 retains registrations/denominator caveat',grepl('360 and 520',js("$('#compare-story').text()"),fixed=TRUE))
js("$('#story_next').click();null");idle(1)
check('C9','step 2 explains carried gap and school-median denominator',grepl('no new assessment',js("$('#compare-story').text()"),fixed=TRUE) && grepl('unweighted school median',js("$('#compare-story').text()"),fixed=TRUE))
js("$('#story_next').click();null");idle(1)
check('C9','step 3 exact table restricts to comparable periods',!grepl('Academic',js("$('#compare-story table').text()"),fixed=TRUE))
js("$('.modal-footer [data-bs-dismiss=modal]').click();null");idle(1)
check('C9','closing story restores keyboard focus',identical(js('document.activeElement.id'),'math_story'))
# Missing and historical flows preserve identities and honest status.
js("$('#back_to_map').click();null");idle(1);clear_tray();for(id in c(trio[1],sp_id,na_id))add_any(id)
js("$('.js-go-compare:visible').click();null");idle(2)
check('T12','SP/NA remain explicit and missing schools have no numeric marker',grepl('SP:',js("$('#profile_rows').text()"),fixed=TRUE) && grepl('NA:',js("$('#profile_rows').text()"),fixed=TRUE) && isTRUE(js("document.getElementById('profile_enrolment').data.find(t=>oseMetaOf(t)==='sel').customdata.length===1")))
shot('missing.png')
set_sel('f_year','2019-2020');idle(1)
check('E5','historical UI displays both streams and actual assessment year',js("$('#profile_math_academic').length")==1 && js("$('#profile_math_applied').length")==1 && grepl('Assessment 2018',js("$('#profile_rows').text()"),fixed=TRUE))
set_sel('f_year','2024-2025')
js("$('#back_to_map').click();null");idle(1);clear_tray()
# A stale or manually dispatched input must not bypass the server guard.
js("Shiny.setInputValue('go_compare',Date.now(),{priority:'event'});null");idle(1)
check('E4','invalid comparison stays in Explore with selection guidance',isTRUE(js("$('.view-explore').is(':visible') && $('.js-go-compare:visible').prop('disabled')")))
for(id in trio)add_any(id);js("$('.js-go-compare:visible').click();null");idle(2)
about <- open_about('compare');check('A4','About opens with assessment context',grepl('2021',about));close_about()
# Final screenshots plus actual typography/overflow checks at each required width.
for(w in c(1440,1366,390)) {
 viewport_shot(paste0('compare_',w,'.png'),w,if(w==1440)900 else 768)
 check('C11',paste('no page overflow at',w),isTRUE(js('document.documentElement.scrollWidth<=innerWidth+1')))
 check('C11',paste('visible chart labels at least 12px at',w),isTRUE(js("Array.from(document.querySelectorAll('.view-compare .js-plotly-plot text')).filter(e=>e.getBoundingClientRect().width).every(e=>parseFloat(getComputedStyle(e).fontSize)>=12)")))
}
full_page('compare_full_1440.png');reset_view()
js("$('#back_to_map').click();null");idle(1)
