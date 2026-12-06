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

# Presentation changes must preserve real values and distinguish missing reasons.
cell <- function(value, status, reason) data.frame(value=value, status=status,
  missing_reason=reason, display=compare_value(value,status,'%'))
check('CL1','zero remains numeric; unavailable labels retain distinct meanings',
  compare_cell_label(cell(0,'Reported','reported'))=='0%' &&
  compare_cell_label(cell(NA,'Not reported in source data','not_reported'))=='Not reported' &&
  compare_cell_label(cell(NA,'Not applicable','not_applicable'))=='Not applicable' &&
  compare_cell_label(cell(NA,'SP: fewer than 50 students (not published)','privacy_withheld'))=='Not published (<50 students)' &&
  compare_cell_label(cell(NA,'No source record','absent_record'))=='No record for this year')
check('CL1','display order retains all model rows and historical mathematics streams',
  identical(sort(vapply(compare_display_rows(model$rows),`[[`,'','key')),sort(vapply(model$rows,`[[`,'','key'))) &&
  identical(head(vapply(compare_display_rows(historical$rows),`[[`,'','key'),4),c('enrolment','math_academic','math_applied','osslt')))

# Published source invariants and selection-independent cohorts.
fr <- load_fraser_rankings()
check('F0','747 published rows, original ranks agree with rating ties and zero is retained',
  nrow(fr)==747 && identical(as.numeric(fr$ontario_rank),as.numeric(rank(-fr$rating,ties.method='min'))) && any(fr$rating==0))
fp <- compare_fraser(D,model,fr)
fl <- compare_fraser(D,model,fr,'city')
check('F0','Ontario uses the entire report, local uses report-year eligible city matches',
  fp$n==747 && fl$n==sum(fr$school_id %in% S$school_id[S$year=='2023-2024' & S$municipality %in% 'Toronto']))
smaller <- model; smaller$schools <- smaller$schools[1:2, ]
check('F0','changing shortlist does not change cohort or existing ranks',
  compare_fraser(D,smaller,fr,'city')$n==fl$n && identical(compare_fraser(D,smaller,fr,'city')$selected$scope_rank,head(fl$selected$scope_rank,2)))
unmatched <- model; unmatched$schools$school_id[1] <- 'UNVERIFIED'
fu <- compare_fraser(D,unmatched,fr)
check('F0','unverified school remains in selection and is not assigned zero or a rank',
  nrow(fu$selected)==3 && is.na(fu$selected$rating[1]) && is.na(fu$selected$scope_rank[1]) && fu$selected$status[1]=='No verified report match')
check('F0','missing optional source is a usable empty state',
  compare_fraser(D,model,NULL)$report_n==0 && all(is.na(compare_fraser(D,model,NULL)$selected$rating)))
empty_city <- model; empty_city$city <- 'NO SUCH CITY'
check('F0','empty local cohort builds a chart and retains selected identities',
  compare_fraser(D,empty_city,fr,'city')$n==0 && length(plotly_build(fraser_comparison_plot(compare_fraser(D,empty_city,fr,'city')))$x$data)>0)
old_model <- model; old_model$year <- '2019-2020'
check('F0','report snapshot never changes with Explore record year',
  identical(compare_fraser(D,old_model,fr)$selected$rating,fp$selected$rating))
# A controlled published-style cohort verifies tie handling and a genuine zero.
test_fr <- head(fr,4);test_fr$school_id <- c(trio,'OTHER');test_fr$rating <- c(8,8,0,9);test_fr$ontario_rank <- c(2L,2L,4L,1L)
tf <- compare_fraser(D,model,test_fr)
check('F0','ties share competition rank and zero remains a plotted result',
  identical(as.numeric(tf$selected$scope_rank),c(2,2,4)) && tf$selected$rating[3]==0 && all(grepl('Tied rank',tf$selected$rank_label[1:2])))

fresh_start();for(id in trio)add_any(id)
js("$('.js-go-compare:visible').click();null");idle(3)
check('E7','eight profile rows, one published-ranking chart, three persistent identities',js("$('.profile-row').length")==8 && js("$('#fraser_plot.js-plotly-plot').length")==1 && js("$('#compare_selected .selected-item').length")==3)
check('CL2','size and results are primary; context and optional tasks start collapsed',
  identical(unlist(js("$('.profile-core .profile-row').map(function(){return this.dataset.measure}).get()")),c('enrolment','math','osslt')) &&
  isTRUE(js("Array.from(document.querySelectorAll('.compare-disclosure')).every(e=>!e.open)")))
js("document.querySelector('.profile-extra').open=true;null");idle(1)
check('CL2','expanding context renders its charts at a usable width',isTRUE(js("(function(){let d=document.getElementById('profile_first_language_not_english');return d && d.data && d.getBoundingClientRect().width>100;})()")))
js("document.querySelector('.profile-extra').open=false;null");idle(1)
check('C1','ranking keeps numbered chart labels and hidden precise descriptions without a table/key',isTRUE(js("(function(){let t=document.getElementById('fraser_plot').data.find(t=>oseMetaOf(t)==='sel');return t.mode==='markers+text' && t.marker.size===24 && document.querySelectorAll('#fraser_accessible li').length===3 && !document.querySelector('#fraser_table,#fraser_legend');})()")))
identity_issues <- function() unlist(js("(function(){let errors=[],root=getComputedStyle(document.documentElement),ids={};document.querySelectorAll('#compare_selected .selected-item').forEach((e,i)=>ids[e.dataset.id]=i+1);let arr=(v,n)=>Array.isArray(v)?v:Array(n).fill(v);document.querySelectorAll('.view-compare .js-plotly-plot').forEach(g=>g.data.forEach(t=>{let m=oseMetaOf(t);if(!['sel','line'].includes(m))return;let keys=arr(t.customdata,t.x.length),colors=arr(t.marker.color,keys.length),shapes=arr(t.marker.symbol,keys.length),nums=arr(t.text,keys.length);keys.forEach((id,k)=>{if(id==null&&!Number.isFinite(t.y[k]))return;let n=ids[id];if(!n||colors[k].toLowerCase()!==root.getPropertyValue('--id-'+n).trim().toLowerCase()||shapes[k]!==['circle','square','diamond'][n-1]||String(nums[k])!==String(n))errors.push(g.id+':'+id);});}));return errors;})()"))
check('C1','all charts preserve selection-order colour/shape/number',length(identity_issues())==0,paste(identity_issues(),collapse=';'))
# Keep #27's actual-browser geometry check, relative to the submitted marker
# diameter rather than requiring the reverted 24px numbered-marker design.
check('PROFILE-SPACING','three selected-school lanes leave a gap between actual marker edges',
 isTRUE(js("(function(){let g=document.getElementById('profile_math'),t=g.data.find(t=>oseMetaOf(t)==='sel'),ys=t.y.map(y=>g._fullLayout.yaxis.l2p(y)).sort((a,b)=>a-b),size=Math.max(...[].concat(t.marker.size)),stroke=Math.max(...[].concat(t.marker.line.width));return ys.length===3 && ys.slice(1).every((y,i)=>y-ys[i]>=size+stroke+2);})()")))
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
check('CL3','table has one source disclosure per measure and hides chart-only guidance',
  js("$('.exact-profile-table details details').length")==0 &&
  js("$('.profile-legend:visible').length")==0 &&
  js("$('.context-inspector:visible').length")==0 &&
  js("$('.exact-status').length")==0)
js("$('input[name=profile_mode][value=profile]').click();null");idle(1)
check('A2','Compare has an explicit edit-selection return action',grepl('Edit school selection',js("$('#back_to_map').text()")))
check('A5','no figure codes in visible headings',visible_codes()==0)
check('A3','math and literacy definitions are accessible without hover',grepl('Levels 3 and 4',js("$('#profile_rows').text()"),fixed=TRUE) && grepl('first-attempt',js("$('#profile_rows').text()"),fixed=TRUE))
check('B1','full names retained in identity header',identical(unlist(js("$('#compare_selected .selected-name').map(function(){return $(this).text()}).get()")),model$schools$school_name))
check('B2','equal literacy values retained for every tied school',isTRUE(js("(function(){let t=document.getElementById('profile_osslt').data.find(t=>oseMetaOf(t)==='sel');return t.x[t.customdata.indexOf('890227')]===t.x[t.customdata.indexOf('890880')] && new Set(t.y).size===3})()")))
check('F1','published rating scale is fixed from 0 to 10 with endpoint padding',isTRUE(js("(function(){let a=document.getElementById('fraser_plot').layout.xaxis;return a.range[0]<0 && a.range[1]>10 && a.tickvals[0]===0 && a.tickvals.at(-1)===10;})()")))
check('F1','report period and independent-school coverage are explicit',grepl('2023–24',js("$('#fraser_context').text()"),fixed=TRUE) && grepl('independent schools',js("$('#fraser_context').text()"),fixed=TRUE))
pt <- plot_point('fraser_plot','sel',trio[1]);mouse_to(pt[[1]],pt[[2]])
check('F1','ranking hover links back to profile without changing selection',identical(js('String(window.oseHighlight)'),trio[1]) && js("$('#compare_selected .selected-item').length")==3)
mouse_to(5,5);Sys.sleep(.4)
js("$('input[name=fraser_scope][value=city]').click();null");idle(1)
local_rank <- compare_fraser(D,model,load_fraser_rankings(),'city')
local_labels <- unlist(js("$('#fraser_accessible li').map(function(){return this.textContent}).get()"))
check('F1','local mode retains denominator and exact local/Ontario ranks in accessible descriptions',
 grepl(paste0(local_rank$matched_n,' of ',local_rank$eligible_n),js("$('#fraser_context').text()"),fixed=TRUE) &&
 all(vapply(seq_len(nrow(local_rank$selected)),function(i) grepl(local_rank$selected$rank_label[i],local_labels[i],fixed=TRUE) &&
   grepl(paste('Ontario report rank',local_rank$selected$ontario_rank[i],'of',local_rank$report_n),local_labels[i],fixed=TRUE),TRUE)))
js("$('input[name=fraser_scope][value=province]').click();null");idle(1)
js("document.querySelector('#compare_selected .selected-item').focus();null")
b$Input$dispatchKeyEvent(type='keyDown',key='Tab',code='Tab',windowsVirtualKeyCode=9)
b$Input$dispatchKeyEvent(type='keyUp',key='Tab',code='Tab',windowsVirtualKeyCode=9);Sys.sleep(.5)
check('C5','real Tab in selected header highlights the school and describes its exact Fraser values',
 identical(js('String(window.oseHighlight)'),trio[2]) &&
 grepl(sprintf('Fraser rating %.1f out of 10',fp$selected$rating[2]),js('document.getElementById(document.activeElement.getAttribute("aria-describedby")).textContent'),fixed=TRUE) &&
 js("$('#compare_selected .selected-item').length")==3)
js('document.activeElement.blur();null');mouse_to(5,5);Sys.sleep(.4)
check('C5','leaving header restores plotted outlines and opacity',isTRUE(js("(function(){var t=document.getElementById('fraser_plot').data.find(t=>oseMetaOf(t)==='sel');return t.marker.opacity.every(v=>v===1) && t.marker.line.width.every(v=>v===1.5);})()")))
# Similarity: already-selected matches remain among the closest five; reject injection.
js("document.querySelector('#similar_anchor').closest('details').open=true;null");idle(1)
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
js("document.getElementById('undo_school_replacement').click();null");idle(1)
check('UNDO','pre-submission Undo restores the original three schools after navigation',
 identical(unlist(js("$('#compare_selected .selected-item').map(function(){return this.dataset.id}).get()")),trio) &&
 identical(js("$('#similar_anchor').val()"),'890723') && length(identity_issues())==0)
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
# The submitted open-house questions and print route must survive removing #28.
js("document.querySelector('.js-compare-print').closest('details').open=true;null");idle(1)
check('OPEN-HOUSE','all three schools retain four original open-house questions',
 js("$('#questions .question-school').length")==3 && js("$('#questions .question-school li').length")==12)
js("window.oseSavedPrint=window.print;window.osePrintCalls=0;window.print=()=>{window.osePrintCalls++};document.querySelector('.js-compare-print').click();null")
check('PRINT','open-house print button invokes browser printing',js('window.osePrintCalls')==1)
js("window.print=window.oseSavedPrint;delete window.oseSavedPrint;null")
for (n in c(3,2)) {
 if(n==2) {js("$('#back_to_map').click();null");idle(1);clear_tray();for(id in trio[1:2])add_any(id);js("$('.js-go-compare:visible').click();null");idle(2)}
 b$Emulation$setEmulatedMedia(media='print');idle(1)
 # Shiny's output wrapper uses display:contents; test its printable container,
 # not jQuery :visible on the wrapper (which has no box of its own).
 print_state <- js("({rows:$('#print_summary .print-profile tbody tr').length,headers:$('#print_summary .print-profile thead th').length,schools:$('#print_summary .question-school').length,media:matchMedia('print').matches,outputDisplay:getComputedStyle(document.getElementById('print_summary')).display,printDisplay:getComputedStyle(document.querySelector('.compare-print-only')).display,explore:$('.view-explore:visible').length})")
 check('PRINT',paste(n,'schools retain the original eight-measure print table and question cards'),
  js("$('#print_summary .print-profile tbody tr').length")==8 &&
  js("$('#print_summary .print-profile thead th').length")==n+1 &&
  js("$('#print_summary .question-school').length")==n &&
  isTRUE(js("matchMedia('print').matches && getComputedStyle(document.querySelector('.compare-print-only')).display==='block' && $('.view-explore:visible').length===0")),
  as.character(jsonlite::toJSON(print_state,auto_unbox=TRUE)))
 pdf <- b$Page$printToPDF(printBackground=TRUE,preferCSSPageSize=TRUE)
 writeBin(jsonlite::base64_dec(pdf$data),file.path(out_dir,paste0('open_house_',n,'_schools.pdf')))
 check('PRINT',paste(n,'school print produces a PDF'),file.info(file.path(out_dir,paste0('open_house_',n,'_schools.pdf')))$size>5000)
 b$Emulation$setEmulatedMedia(media='screen');idle(.5)
}
js("$('#back_to_map').click();null");idle(1)
