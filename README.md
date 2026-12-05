# Ontario School Explorer

**Live app:** <https://ruirax.shinyapps.io/ontario-school-explorer/> (shinyapps.io account: `ruirax`). The live deployment is separate from this repository: feature-branch changes appear there only after integration and redeployment.

**Working on the final version?** Start with [docs/TEAM_PLAN.md](docs/TEAM_PLAN.md) (modules, file ownership, timeline, task briefs) and [docs/DESIGN_DIRECTION.md](docs/DESIGN_DIRECTION.md) (visual and interaction standard).

An R Shiny app for parents and guardians of students about to start Grade 9 in Ontario. It helps them **explore and compare** the secondary schools in a municipality.

- **Explore:** a one-sentence summary of the municipality and year (how many schools, their size range, the range of results); choose one of ten major cities from a plain dropdown; filter by school type, teaching language/program and data year; search the matching list by school name; see the schools on a map and in a list with enrolment and an enrolment trend since 2017–18; hover a marker for a summary card; drop a home pin to sort by straight-line distance; colour the markers by one measure or by its change since 2017–18 (enrolment) or 2021–22 (Grade 9 math), and play the map's colours through the years; open a school's details on the map.
- **Around your home (Q1):** choose 2, 5 or 10 km to list every eligible school with a recorded location in that radius, including neighbouring municipalities. School-system counts, enrolment and math distributions, and enrolment histories compare nearby schools with the full city. School type and language/program filters update the nearby cohort; SHSM does not. The city background always includes all eligible city schools. SHSM sectors, contact links and board-wide Grade 9 enrolment appear under a school's More details; optional historical board outlines and SHSM filtering are in the rail below the comparison tray.
- **Compare (Q2 · Q3):** add 2–3 schools to compare size, adjacent-year change, four student-context indicators and mathematics/literacy in a full-city profile or exact table. Find schools with similar complete profiles, compare the separately dated Fraser Institute 2025 report (2023–24 results), open the three-step math explanation, and print evidence-based open-house questions. The report panel shows original Ontario ranks or ranks among verified report matches to local project schools; these are third-party academic ratings, not Ministry rankings.

In Compare, selection order assigns each school a blue circle (1), orange square (2), or purple diamond (3). These identities stay consistent across school names, profile charts and the published-rating comparison. Hover a mark or hover/Tab to a school name to follow that school across charts. Colours identify schools; they do not indicate quality. Equal values keep their true position and use separate selected-school lanes. The accessible exact-value table shares the profile model.

The app explains itself, so no report is needed to use it:
- A **How to use** line at the top gives the three steps and opens to the full strip, which also says who the tool is for.
- A **Find schools → Select 2–3 → Compare** guide explains the workflow. Compare is enabled only after two schools are selected, with the primary action in the desktop selection panel or the mobile bottom bar. The comparison page returns through **Edit school selection**.
- **ⓘ tooltips** explain the data year, total enrolment, "meeting the provincial standard" and the OSSLT first-attempt pass rate. The wording follows the Ministry of Education's School Information Finder glossary and EQAO's Explanation of terms.
- An **About the data** window, linked from both footers, covers the source, the licence, which schools are included, rounding, enrolment that is not published or unavailable, missing values, the 2021–22 assessment change and the 2019–21 gap.

The app does **not** create its own overall school score or recommend schools. The separately labelled Fraser panel shows external academic ratings and published Ontario ranks, or recalculated ranks among verified municipality matches. Colour only tells schools apart: on the map view, schools 1, 2 and 3 in the comparison are a blue circle, an orange square and a purple diamond, each with its number, and a dark ring marks the school whose details are open. No colour means "better".
Compare also preserves those identity colours during focus and uses emphasis to help follow a school across charts.

STA313 group project ("A Plus Please"). The design follows the group report in `docs/report.pdf`, and the build specification is `docs/CODER_BRIEF.md`.

## Requirements

- R ≥ 4.3 (developed and tested on R 4.6.2)
- An internet connection in the browser, for the basemap tiles (Esri Light Gray Canvas) and the Inter and Source Serif 4 web fonts (the app falls back to system fonts and Georgia without it)

## Install

```r
install.packages(c("shiny", "bslib", "leaflet", "plotly", "dplyr", "tidyr", "readr"))
```

`htmltools` and `htmlwidgets` are installed with these packages.

## Run

From the repository root:

```r
shiny::runApp()
```

## Data

- **Source:** Ontario Ministry of Education, *School information and student demographics* (Ontario Data Catalogue), file `data/ont-school-demo-info.csv`, record years 2017-18 to 2024-25.
  <https://data.ontario.ca/dataset/school-information-and-student-demographics>
- **Licence:** [Open Government Licence – Ontario](https://www.ontario.ca/page/open-government-licence-ontario).
- `data/municipality_crosswalk.csv` is our own lookup table that standardises municipality names. It is generated by `scripts/build_municipality_crosswalk.R`.
- **Definitions** in the tooltips and the About window come from the Ministry of Education [School Information Finder glossary](https://web.archive.org/web/20250120224658/https://www.app.edu.gov.on.ca/eng/sift/glossary.asp) (archived copy; the live page has moved) and EQAO's [Explanation of terms](https://www.eqao.com/explanation-of-terms/).
- Only secondary schools that offer Grade 9 are included: 925 distinct schools, 868–886 per record year.

How the data was inspected, every cleaning rule, and all counts are in **[docs/DATA_NOTES.md](docs/DATA_NOTES.md)**.

## Data decisions (summary)

| # | Decision |
|---|---|
| D1 | About 1,750 assessment values are stored as proportions (0.44) rather than percentages (44). The scale is decided per column and year, and proportions are converted to percentages. A value of exactly `1` that can't be resolved is shown as N/A, "Ambiguous in source data". |
| D2 | Before 2021-22, Grade 9 math was reported separately for Academic and Applied courses. The app shows both separately and never combines them. Both trends (math and OSSLT) start in 2021-22: the ministry's glossary says EQAO changed its assessments that year and results from then on should not be compared with earlier years. |
| D3 | The 2018-19, 2019-20 and 2020-21 files repeat the same EQAO results; testing paused during COVID-19. For those data years, the math and literacy charts label the results as the 2018–19 assessment. The trends start in 2021-22 (D2), so they never include this block. |
| D4 | Missing results show "N/A" plus the reason the data supports: "Not applicable" or "Not reported in source data". Missing enrolment follows the ministry glossary: `SP` (fewer than 50 students) shows "Enrolment not published (fewer than 50 students)", and `NA` (not provided by the board) shows "Enrolment unavailable". A missing value is never shown as 0, and neither enrolment code is placed on the size chart. |
| D5 | Municipality names changed format in 2021-22, and most City of Hamilton schools are labelled "Hamilton, Township of". An explicit crosswalk fixes both; the Hamilton change was verified using school coordinates. |
| D6 | Adult, online and continuing-education schools are excluded by default; Grade 9 families can't usually choose them. |
| D7 | The app opens on Toronto, the latest year, and all types and languages. |

Full detail, with counts, is in [docs/DATA_NOTES.md](docs/DATA_NOTES.md) §0 and §13.

## Known limitations

- **Enrolment is rounded to the nearest 5 by the ministry, and not published for schools with fewer than 50 students.** The app says "not published (fewer than 50 students)" for those schools and "Enrolment unavailable" when the board gave no figure. Both are left out of the size chart, and its note counts each group.
- **Published ranking coverage is incomplete.** The Fraser panel is a fixed 2023–24 snapshot from the 2025 report. Ontario ranks retain all 747 source entries, including independent schools. Local ranks include only verified matches to report-year eligible project schools. Unresolved identities are labelled, not assigned zero. See [docs/FRASER_COMPARISON.md](docs/FRASER_COMPARISON.md) for extraction, matching, source and alternatives. Historical assessment streams remain separate in the profile and explainer.
- **The assessment year isn't stated in the file.** Values are labelled by record year. The exception is the 2018-19 block, confirmed by the ministry's note for the 2019-20 file.
- **Special-purpose schools are excluded** (D6). Alternative, vocational and provincial schools for Deaf and Blind students are kept.
- A few cells can't be resolved (D1). 51 school-year rows (after the D6 exclusion) have no municipality in the source, so they never appear under a municipality filter.
- Schools that share an address share one map position, so their markers overlap. Use the list to pick between them.
- Profile rows retain complete school names in the identity header and exact table; the table scrolls within its own container on narrow screens.
- **Distances are straight-line, not travel time.** The home pin resets when the page reloads or the city changes. Optional address lookup sends the entered query to Natural Resources Canada as you type (after a short pause) or press Find location; postal codes use their first-three-character area centre and require map refinement. A matched result must be selected. Outside-current-map-area locations produce a warning and do not change City. This is not a city-boundary or admission eligibility determination.
- **"Colour markers by" shows one measure at a time** on one slate scale, with missing values drawn hollow. It is not a rating. Grade 9 math can't colour the map before 2021-22 (Academic and Applied were separate). Population options use Module A's `population` values: low-income context, first language other than English, new to Canada from non-English-speaking countries, and special education. The legend's expandable definition gives the ministry definition, limitations and source. Low-income context is weighted from pupils' home postal-code neighbourhoods, not an observation of individual families or of the area around the school building.
- **Neighbourhood scope:** nearby schools are selected province-wide by distance in the data year, across municipality boundaries and filtered by school type and language/program. French includes the verified current immersion overlay only in the latest record year. SHSM does not narrow the nearby cohort. City context includes all eligible city schools, including those without coordinates when they report a value. History follows the two selected-year school sets back; the table shows how many published figures contribute each year. Missing periods remain gaps. Toronto's 2020-21 enrolment dip is flagged wherever that cohort contributes.
- **Cross-municipality comparison remains an integration dependency.** All nearby schools are listed, but Compare currently supports one municipality. Out-of-city actions are disabled with an explanation; select the school's municipality to compare it there. Same-city schools matching the current school type and language/program can be added from the neighbourhood list, including schools hidden by the SHSM filter.
- **Dated context:** SHSM is the 2024-25 list only (multi-select uses any selected sector); dated sector counts appear in the list and hover card, and another data year clears/disables the filter. An unlisted school may still offer programs. Contacts are a November 2026 snapshot, with school/board links labelled separately. Boundary outlines show one English/French × Public/Catholic system at a time and date from 2015-16; they are not catchments or admission eligibility. Board enrolment covers all the board's schools from 2011-12 to the selected year, not this school's enrolment. Optional missing sources produce an explanatory state.
- **Colour over time** changes only the map's colours: Play never changes the data-year filter, the list, the summary or the tray. Each scale is fixed across the years it can show. A change needs a published figure in both the base year and the shown year; otherwise the school is drawn hollow (N/A), and no other base year is used. Grade 9 math change starts in 2022-23. The source's 2020-21 enrolment figures are unusually low and it gives no reason, so the map says so.
- **No overall school score is created by this app.** Ministry assessment results describe individual assessments; the separate Fraser panel reports third-party academic ratings and ranks. Neither establishes which school is best for a particular child. Confirm admission requirements with the school board.

## Testing

[docs/TESTING.md](docs/TESTING.md) has the checklist of every interaction, with results. The Module B 2026-11-29 local run passed 150 of 150 checks; a focused SHSM, source-link and desktop-layout run also passed 9 of 9, including the sticky rail and app log. The Module C identity update and its separate verification are recorded there; these earlier runs do not replace testing the combined version.

The automated tests (dev only; the browser tests need the `chromote` package and Chrome or Edge):

```sh
Rscript scripts/run_tests.R [output_dir]                      # all tests; starts the app locally
Rscript scripts/run_tests.R --only=data,explore [output_dir]  # some test files only
Rscript scripts/run_tests.R --url=https://ruirax.shinyapps.io/ontario-school-explorer/   # live app
```

`scripts/run_tests.R` checks the design tokens, then runs `scripts/tests/test_data.R` (data contract, no browser), `test_explore.R` (View 1) and `test_compare.R` (View 2).

## Deployment

The app is deployed to shinyapps.io from the repository root:

```r
rsconnect::deployApp(
  appDir = ".",
  appName = "ontario-school-explorer",
  account = "ruirax",
  server = "shinyapps.io"
)
```

**shinyapps.io does not update itself from GitHub.** The live app only changes when someone runs `deployApp()` again. After a pull request is merged into `main`, check out the updated `main` and redeploy with the command above. It updates the existing app at the same URL.

`.rscignore` and `data/.rscignore` keep `scripts/`, `docs/`, `report.pdf`, the unused data files and the local course folders (`courses/`, `rubrics/`, `submitted files/`) out of the upload. Check the current upload list with `rsconnect::listDeploymentFiles(".")`; its size changes as app assets are added. rsconnect applies each `.rscignore` only to its own folder. Deployment credentials live in your local rsconnect configuration and are never committed (`rsconnect/` is in `.gitignore`).

## Project structure

Each view has its own server module, components, styles, script and test file, so View 1 and View 2 can change independently. Colours, fonts and spacing come only from the tokens in `R/theme.R`, mirrored as CSS variables in `www/base.css`.

```
app.R                          entry point: loads packages, sources R/ in a fixed order, builds UI, shinyApp()
R/
  theme.R                      design tokens (colours, shapes, fonts, type scale, spacing) and the bslib theme
  data_processing.R            load, clean and standardise the data; decision constants (D1–D7)
  data_external.R              slots for extra data sources (empty until they are added)
  components_shared.R          UI helpers used by both views (enrolment wording, headings, badges)
  components_explore.R         View 1 pieces (filter boxes, list rows, details panel, tray chips)
  components_compare.R         View 2 pieces (selected-school items)
  content.R                    user-facing text: How to use strip, step pill, tooltips, About the data
  charts.R                     plotly builders for 2b (incl. label placement), 2c/2d and 2f
  ui_explore.R                 View 1 layout: Explore / Select / Compare
  ui_compare.R                 View 2 layout: Compare schools
  server.R                     shared state, view switching, comparison scope; calls the two modules
  server_explore.R             View 1 logic: filters, map, list, details, tray
  server_compare.R             View 2 logic: selected schools, charts, trends
  _disable_autoload.R          stops runApp() auto-sourcing R/ (app.R sources files in order)
www/
  base.css                     tokens as CSS variables and the shared base theme
  explore.css, compare.css     styles for View 1 and View 2
  shared.js                    step pill, page scroll between views, About link
  explore.js                   list footer, inspect/selection events, map fit
  compare.js                   linked hover across the comparison charts
data/
  ont-school-demo-info.csv     ministry dataset (the only data source)
  municipality_crosswalk.csv   municipality name crosswalk (D5)
scripts/                       dev-only, not used by the app
  inspect_data.R               Stage 1 data inspection
  build_municipality_crosswalk.R
  run_tests.R                  test runner (token check, then the test files below)
  tests/test_data.R            data contract checks
  tests/test_explore.R         View 1 browser checks
  tests/test_compare.R         View 2 browser checks
docs/
  CODER_BRIEF.md  report.pdf  figure1_explore.png  figure2_compare.png
  DATA_NOTES.md   TESTING.md
.rscignore, data/.rscignore    files left out of a shinyapps.io bundle
```

### Compare profile and next steps (Module C)

Compare uses compact 12px profile marks and 10px trend marks to reduce overlap. Blue circles, orange squares and purple diamonds remain consistent with the map and tray; numbered school-name legends beside each trend support hover and keyboard focus. Equal trend values retain their true coordinates; focusing a school brings its trace forward.

Compare groups school size, adjacent-year enrolment change, four student-context indicators and assessment results in a profile matrix. Every row retains all eligible city schools as context; the exact table uses the same display model. Dashed city medians are unweighted school medians across languages. Official Ontario result references match assessment period and selected school language. Historical Academic/Applied results remain separate.

The next-step similarity tool uses eight complete inputs, with equal-weight Euclidean distance after within-city standardisation, and a stable school-ID tie break. It compares the selected record year, with endpoint enrolment change from 2019–20; missing inputs are never filled. Similarity describes profiles, not quality. A full tray replaces school 3 with an explicit action and notification.

Trends end at the selected record year; assessment trends start in 2021–22. The linked three-step explanation uses actual provincial course registrations and separate school-level result distributions. Exact values and sources remain available by keyboard. The open-house print sheet uses the same profile and evidence-triggered questions. No new runtime package is required. Share-link state restoration and the three-question start page remain integration tasks.


## City, school search and current language programs

The map's **Search address or postal code** disclosure is collapsed by default. Expand it to show the address field, lookup action and precision/privacy notes.

City navigation currently offers Toronto, Ottawa, Mississauga, Brampton, Hamilton, London, Markham, Vaughan, Richmond Hill and Windsor (at least eight eligible schools in each source year). Provincial is removed from type choices; real provincial-school records and all-eligible city context remain in the dataset. School-name search filters Matching schools only, retaining all-city analytical context.

French matches the source's main teaching language plus verified current French Immersion listings in the latest-record-year view. `data/french_immersion_verified.csv` contains 20 official TDSB/YRDSB listings checked on 30 November 2026, joined by school ID. This is partial program coverage, not an Ontario-wide inventory. Core French does not qualify, and absence is not proof that a program is unavailable. Current 2026–27 listings are labelled separately from school-data years; historical filters use the historical main teaching language only. Rebuild the factual listing with `scripts/build_french_immersion_verified.R` after checking its linked official board sources. Assessment-language references continue using the original school-language field.

Location search uses the [Natural Resources Canada Geolocator API](https://natural-resources.canada.ca/maps-tools-publications/satellite-elevation-air-photos/geolocation-service), HTTPS, debounced suggestions after at least three typed characters or explicit submission, no API key or added R dependency. Short street queries use the selected city, accept common street abbreviations and return selectable suggestions; keyboard arrows navigate suggestions and Escape dismisses them. Incomplete street-name matches depend on source coverage and do not offer Google Places business or typo coverage. Street results are approximate geocodes; postal results use FSA area centres. Results are restricted to Ontario and the intended source category, with timeout/no-match fallbacks and manual map placement. The query is sent from the browser to NRCan and is not written to this app's storage. It does not search or guarantee a precise six-character postal-code address.

## Ink-blue interface and map timeline (30 November 2026)

The interface uses a warm-white page with deep ink-blue buttons/navigation and darker supporting text. School identity colours/shapes/numbers and the orange–grey–purple change scale remain unchanged. Legacy `teal` token names are retained for compatibility and now contain the ink-blue UI accent; R and CSS tokens remain synchronized.

The map timeline combines Play/Pause, a native keyboard-accessible discrete-year slider and a prominent current map year. Dragging pauses playback; only valid measure-specific years can be selected. It previews the map only: the left Data year continues to set school profiles, list values, city summary and Compare. The timeline labels that distinction and offers a return-to-snapshot action. Mathematics change starts at 2022–23 relative to 2021–22; no historical streamed results are joined to the comparable series.

The secondary controls are named **Career-focused programs (SHSM)** and **School board areas — historical**, with Grade 11–12 and 2015–16 context explained. Board areas are not school catchments or current admission checks.

## Integrated selection flow and map layout

The teammate selection-flow change is retained: the header is instructional text, not three separate page controls; selected-school hints and a guarded Compare action are consistent across desktop and the mobile bottom bar. The main branch's original commits are preserved by a normal merge. Mobile keyboard inspection now focuses the revealed school-details region, and closing those details restores the original list row.

Map controls stay compact above the map; the orange–grey–purple key and its missing counts sit below it. Detailed scale/missing explanations can be expanded. This preserves map space without discarding reference years or interpretation limits.
