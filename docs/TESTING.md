## Published comparison update — 1 December 2026

The historical Compare cards are replaced by one Fraser report panel. `F0` checks source ranks, ties, zero, unresolved IDs, empty/missing cohorts, fixed results year and selection-independent denominators; `F1` checks the rating scale, report-period/coverage labels, linked hover and municipality switching. Existing profile, exact-table, similarity, navigation, missing-value and math-explainer checks remain. Earlier trend-UI results below describe previous versions, not the current page.

Current validation: Compare **76/76 passed** in R 4.5.3 with Chrome for Testing 134.0.6998.35. This includes 1440, 1366 and 390px layouts, linked hover, keyboard focus, the exact table, similarity replacement, restored explanation and empty/missing report cases. No app warnings or errors in that walkthrough. An additional targeted check builds the entirely empty chart without warnings. The separate Data/Explore run passed **151/151**, including neighbourhood/map interactions, filters, timeline, selection and mobile navigation, with no app warnings or errors. These are two module runs, not a single combined invocation. Both commands exited 0.

# Current verification status

The first combined run for the profile/nearby update passed 189/192 checks. Three C assertions required correction (empty references and Plotly gap coordinates); the coordinator follow-up passed 65/67 with only the two gap assertions remaining. Actual gaps were verified in the built trace and the revised assertions are checked separately. See the current delivery report for final evidence and limitations. Earlier dated results below describe historical versions.

# Testing

## Historical batch 1: school identity and linked focus (2026-11-29)

Compare now uses selection-order colour, shape and number in its header and all charts. T11 retains its hover/clear/mark-hover checks but expects identity colours to remain unchanged instead of turning teal. All 26 earlier Compare checks remain; 17 C1/C5 checks add coverage for numeric text contrast, alphanumeric IDs, equal values, true zero, missing values and empty trends, keyboard Tab/focus/blur, trace order, outline/opacity restoration, removal/reselection and historical Academic/Applied identities.

Additional real-browser review covers equal-enrolment schools at 1366×768 and 1440×900, label/leader geometry, grayscale readability, overlapping OSSLT values, mixed mouse/keyboard focus and uncaught exceptions in those paths. Number-to-fill contrast is 5.19:1 (blue), 6.54:1 (orange) and 4.81:1 (purple). Tracks are behind numbered marks; focus brings an overlapping trend to the foreground without moving its data coordinates.

Local evidence and failed-then-fixed iterations are retained in the ignored `courses/module_c_review/batch1/` folder. The initial clean-code baseline was 80/81: E10 detected package build-version warnings. The affected noncompiled packages were rebuilt from the same official CRAN source versions using R 4.6.1; E10 was neither removed nor weakened. No global locale or library configuration was changed.

**Final C verification:** `Rscript scripts/run_tests.R --only=compare [output_dir]` passed **45/45** (43 Compare checks, S1 and E10), exit 0, in R 4.6.1 and headless Edge. The preceding whole-app run passed all 9 token/data and 45 Explore checks; its one C failure was repaired and covered by this final C rerun. Supplemental focus checks passed 9/9 and two-viewport geometry checks passed 5/5, each including S1. Final screenshots are in `batch1/final_verified/`; geometry and grayscale evidence is in `batch1/geometry_review/`. The complete final source was not rerun as one combined all-module invocation after these C-only fixes.

This batch does not complete the Profile/Table mode or a full screen-reader audit. Explore identity styling remains a cross-module dependency. The Step 0 results below are historical, including their references to teal hover.

## Module B verification and earlier test history

**Date tested:** 2026-11-29 (branch `codex/mod-b-context`, local run; main's Module A data plus B PR 1/1b and PR 2)
**Environment:** Windows 11, R 4.6.2, Microsoft Edge (headless, Chromium), 1600 × 1400 window (plus resizes to 800, 1024, 1280, 1366 and 1440 px wide)
**Packages:** shiny 1.15.0, bslib 0.12.0, leaflet 2.2.3, plotly 4.12.1, dplyr 1.2.1, tidyr 1.3.2, readr 2.2.0
**Result:** 150 of 150 automated checks passed; the app logged no warnings or errors (E10). A focused SHSM, board-link and desktop-layout run passed 9 of 9, including the sticky rail and E10. An earlier expanded-details stacking check passed 5 of 5 (tokens, both desktop sizes, legend restoration and E10). Screenshots at 1366 × 768 and 1440 × 900 were inspected. An earlier browser launch timed out waiting for Page.loadEventFired; the completed rerun used Edge explicitly.

Browser checks drive a real Shiny session through clicks, mouse events and Shiny inputs, using the real dataset. Data contract, token and neighbourhood calculation checks also run directly in R.

The `final-polish` branch adds 18 checks for the self-explanatory layer and the chart fixes (A1–A5, B1–B3, below). It also updates T10, E4 and E5 for the new step pill and the new 2c/2d labels. The previous version passed 47 of 47. A second round (2026-11-28) adds 7 checks for two data fixes taken from the ministry glossary (D2, D4, below): the enrolment wording and the trend start. It also rewrites T12 and T13, and the A3 and A4 checks, for those fixes.

Step 0 (branch `step0-foundation`) splits the code and the tests by view. The 72 earlier checks are unchanged and now run from `scripts/tests/test_explore.R` (View 1) and `scripts/tests/test_compare.R` (View 2). Each file starts from a freshly loaded page, so the files can run alone or in any order. Step 0 adds 9 checks: S1 (design tokens) and DC1–DC8 (data contract), in the last table below.

Module B PR 1 (branch `mod-b-explore`) redesigns View 1 and adds 19 checks (EX0–EX7, in the Module B table below). The earlier checks still pass. Two were adapted to the new layout: E11 at 800px now measures the list after switching to it with the Map/List toggle (below 900px the map and the list share one column), and the shared `mapstat()` helper also reads the numbers of the new identity markers.

Module B PR 1b (branch `mod-b-colour-time`) adds colour over time on the Explore map (two change measures, Play years, a fixed scale per measure) and 7 checks (EX8, below).

Module B PR 2 (`codex/mod-b-context`) adds checks EX9–EX14 for the full neighbourhood and Module A context. EX9 computes against real source data in R; EX10–EX14 also exercise the live local Shiny page. The boundary-pin regression is Toronto (43.78, -79.42), radius 5 km, record year 2024-2025: 18 eligible schools, including four outside Toronto. A city-only candidate set incorrectly returns 14. Tests cover fixed city denominators, empty/missing medians, broken history segments, pre-2021 math, a filtered-out same-city school joining the tray, multi-sector OR filtering, year gating, source-dated details, boundary-system switching, and all four population legends.

Cross-municipality Compare is deliberately unavailable pending shared/C integration; tests require its explanatory disabled state. The SHSM file, contacts and board history are not replaced with fabricated defaults. Screenshots `EX14_context_1440x900.png`, `EX14_context_1366x768.png` and `EX10_probe_1366x768.png` cover the new context controls and neighbourhood panel. On this Windows setup, run with `LC_ALL=English_United States.utf8` to avoid the host's unsupported `C.UTF-8` locale; the normal R library also needs to be accessible.

PR 2 adds 28 checks: 22 core context checks plus six checks for dated SHSM list/hover counts, the board source link, historical-year isolation and both desktop sizes. The integrated baseline already includes Module A's 15 additional data checks. The full run is recorded in `.Rproj.user/pr-verified/test_results.csv`; the focused run is in `.Rproj.user/pr-layout/test_results.csv` inside the review worktree (ignored local artifacts). Expanded details sit above map controls and temporarily hide the colour legend; closing details restores it. The earlier expanded-details checks and screenshots remain in `.Rproj.user/b2-expanded/`. The desktop rail stays visible while scrolling. Shared comparison state and all Module C files remain unchanged by PR 2; the existing B PR 1/1b token and runner changes are included in this combined B delivery. No deployment was performed or verified in this run.

## Deployed app (shinyapps.io)

**URL:** <https://xinyao-xu.shinyapps.io/ontario-school-explorer/>
**Not yet redeployed since `final-polish` (PR #3) and Step 0.** The live results below are for `main` at `76e7050`.
**Tested:** 2026-11-26. shinyapps.io runs R 4.6.2 and shiny 1.15.0, according to the app's startup log.
**Result:** 46 of 46 checks passed against the live URL after the responsive-fix redeploy (commit `86acc39`), including the E11 responsive checks; 43 of 43 on the first deploy. E10 (app log) can't be read from the browser, so it was checked separately with `rsconnect::showLogs()`: no warnings or errors.

Two notes on the live run:
- **One timeout.** In the first live run, a single browser command timed out after 60 s on the network. The rerun passed, and the app log showed no errors at that time.
- **Fixed waits replaced.** The live app answers more slowly than a local one. The browser tests wait for conditions (for example, "the tray has grown") instead of fixed delays. The local run then passed 47 of 47 (44 plus the 3 responsive checks added later).

```sh
Rscript scripts/run_tests.R --url=https://xinyao-xu.shinyapps.io/ontario-school-explorer/ [output_dir]
```

## How to rerun

```r
install.packages("chromote")            # dev-only; also installs processx and jsonlite
```

```sh
Rscript scripts/run_tests.R [output_dir]                       # everything
Rscript scripts/run_tests.R --only=data [output_dir]           # data contract only (no browser)
Rscript scripts/run_tests.R --only=explore,compare [output_dir]
```

What the runner does:
- Checks that every design token in `R/theme.R` is declared with the same value in `www/base.css` (S1).
- Runs `scripts/tests/test_data.R`: the data contract in DATA_NOTES §14 (DC1–DC8).
- Starts the app on a free local port and drives it in headless Chrome or Edge. If chromote can't find Chrome on Windows, it falls back to Edge. You can also set `CHROMOTE_CHROME`.
- Runs `scripts/tests/test_explore.R` and `scripts/tests/test_compare.R`, each from a freshly loaded page.
- Prints PASS/FAIL for each check, using the IDs below.
- Writes `test_results.csv` and screenshots to `output_dir`.
- Exits with status 1 if any check fails.

The app itself never loads `chromote`, and `.rscignore` keeps `scripts/` out of a shinyapps.io bundle.

## Interactions from CODER_BRIEF §10

| ID | Interaction | How it was checked | Result |
|---|---|---|---|
| T1 | Filters update map + list + count | Changed type (Catholic), language (French), year (2023-24) and municipality (Ottawa) in turn. After each change, the "N schools" count equals the number of list rows, and equals map markers plus schools with no location. Toronto starts at 154 / 154 / 154. | ✅ Pass |
| T2 | Reset | After changing all four filters, **Reset filters** restores Toronto / All / All / 2024–25, and the count returns to 154. | ✅ Pass |
| T3 | Marker click → row highlight + details | Real click on a map marker for a school far down the list. The row is highlighted, scrolled into view, and the details panel shows that school. | ✅ Pass |
| T4 | Row click → marker ring + details | Clicked a list row. A teal ring is drawn on its marker with a teal name label, and the details panel is filled. | ✅ Pass |
| T5 | Inspect ≠ add | After a marker click and a row click, the tray is still empty. Adding schools does not change the inspected school. | ✅ Pass |
| T6 | Add/remove updates tray, markers, badges, buttons | Adding 2 schools gives 2 tray chips, 2 row badges, 2 "✓ Added" buttons and map markers numbered 1 and 2. Removing updates all four. | ✅ Pass |
| T7 | Max 3 | With 3 selected, the other 151 "+ Compare" buttons are disabled, and clicking one adds nothing. | ✅ Pass |
| T8 | Compare disabled with fewer than 2 | Disabled with 1 school. Enabled and labelled "Compare 2 schools" with 2. | ✅ Pass |
| T9 | Numbers follow selection order | Tray order matches the order schools were added. Sorting by enrolment keeps the numbers. Removing #1 renumbers the tray, badges and markers to 1 and 2. | ✅ Pass |
| T10 | Navigation both ways preserves filters and selection | Two round trips to the comparison view: Compare button and Back to map, then the step pill both ways. Filters, tray, inspected school, sort, list scroll position and map zoom/centre were all unchanged. | ✅ Pass |
| T11 | Hover highlights across all comparison charts | Real mouse over a 2a name: that school's markers turn teal in 2b, 2c and 2d, its trend lines turn teal, and the other schools fade. Moving away restores the default. Hovering a 2c marker highlights its school. | ✅ Pass |
| T12 | Missing values show status, not zero | A school with no results shows "N/A — Not reported in source data" and no dot (it is not plotted at 0). Schools with no published enrolment are left out of 2b: the chart has a dot for every other Toronto school with a number, all at 50 or more, and none for the SP or NA schools. The wording is checked under D4 below. | ✅ Pass |
| T13 | Trend gaps unconnected | Every 2f line has `connectgaps = false`, so a missing year breaks the line. Both trends now start in 2021–22 (D2 below), so the "No new assessment" band can no longer appear in 2f; the check confirms it is absent. | ✅ Pass |
| T14 | Empty state with 0 matches | Hamilton + Provincial gives "0 schools", a friendly message, a Reset button, and a "No schools to show" overlay on the map. The empty-state Reset restores the defaults. | ✅ Pass |

## Additional checks (design decisions and review fixes)

| ID | Check | Result |
|---|---|---|
| E1 | The map shows every filtered marker after every municipality change: Toronto 154/154, Ottawa 65/65, Hamilton 25/25. A one-school municipality uses zoom 14. Fits are capped at zoom 14. The map refits after an empty result and after the window is resized while the comparison view is open. (This was the Ottawa street-level zoom bug.) | ✅ Pass |
| E2 | Type/language changes keep tray schools, even when they are hidden from the list and map, with no notification. A municipality change empties the tray and the notification names the schools removed. | ✅ Pass |
| E3 | A hovered "✓ Added" button reads "Remove". Tray chips show the full school name as a tooltip. | ✅ Pass |
| E4 | Pressing the Compare step with fewer than 2 schools shows a message and a Back button instead of charts. | ✅ Pass |
| E5 | For 2019-20, 2c shows separate rows labelled "— Academic" and "— Applied" (D2), and the caption names the 2018–19 assessment (D3). | ✅ Pass |
| E6 | Both 2f panels share one y range (50–100%, widened together when any value is below 50). | ✅ Pass |
| E7 | The comparison view shows 2a and all five charts. | ✅ Pass |
| E9 | 2f labels at the same position are at least 12px apart, and each is joined to its own line by a short leader. | ✅ Pass |
| E10 | The app printed no warnings or errors during the whole test run. | ✅ Pass |
| E11 | Responsive layout at 800, 1024 and 1280px: map and list side by side from 1200px and stacked below; below 900px they share one column behind a Map/List toggle (the list is measured after switching to it); school names wrap to at most 2 lines; no horizontal scrolling. | ✅ Pass |

## Self-explanatory layer and chart fixes (`final-polish`)

| ID | Check | Result |
|---|---|---|
| A1 | The How to use strip shows who the tool is for (families of students starting Grade 9), says it does not rank schools, and has three steps: choose a municipality, click a school on the map or list, add 2–3 schools with "+ Compare". | ✅ Pass |
| A2 | Step pill: Explore is current with an empty tray, Select once a school is in the tray, Compare in the comparison view. The Select step opens the map view scrolled to the school list. The Compare step with fewer than 2 schools shows the validation message (E4). | ✅ Pass (4 checks) |
| A3 | Each info tooltip opens on keyboard focus and shows its definition. Data year: record year, with the 2018–19 carried results. Total enrolment: all grades, rounded to the nearest 5, not published for schools with fewer than 50 students. 2c: met or exceeded the provincial standard, EQAO Level 3. 2d: passed the OSSLT on the first attempt in Grade 10. | ✅ Pass (4 checks) |
| A4 | "About the data" opens a modal from both footers. It covers source, licence, record years, the D6 exclusions, rounding, the two enrolment codes (not published under 50 students; not provided by the board), the D4 statuses ("never shown as 0"), the 2021–22 assessment change with both trends starting in 2021–22, the 2019–21 gap and "not an overall rating", and links the glossary. No text in it says "suppressed". | ✅ Pass (2 checks) |
| A5 | No visible heading in either view starts with a figure code (1a, 2c, ...). | ✅ Pass (2 checks) |
| B1 | 2c/2d rows show full school names with no ellipsis, inside the chart, for A Y Jackson, Agincourt and Albert Campbell (Toronto 2024–25). The longest name in a municipality with 2+ schools (61 characters) wraps to two lines and stays inside the chart. | ✅ Pass (2 checks) |
| B2 | Toronto 2024–25 OSSLT is 92 / 90 / 92 for those three schools. The sentence names both schools at 92%: "Results range from 90% (2 Agincourt Collegiate Institute) to 92% (1 A Y Jackson Secondary School and 3 Albert Campbell Collegiate Institute), a difference of 2 percentage points." | ✅ Pass |
| B3 | 2b labels, measured in the browser: no two labels overlap, every leader line starts at its own marker and crosses no other label, and no label covers a dot. Checked for the close Toronto trio (1,270 / 1,400 / 1,460) and for the two long-named schools. | ✅ Pass (2 checks) |

## Data fixes from the ministry glossary (D2, D4)

Added 2026-11-28. Toronto 2024–25 has 17 schools with enrolment code `SP` and 2 with `NA`.

| ID | Check | Result |
|---|---|---|
| D2 | The 2f OSSLT trend's x labels are exactly 2021–22, 2022–23, 2023–24 and 2024–25, with nothing before 2021. | ✅ Pass |
| D2 | The 2f math trend uses the same four years. | ✅ Pass |
| D2 | Both trend notes start "Starts at 2021–22: EQAO changed its assessments that year" and say the ministry advises against comparing with earlier years. The math note keeps the Academic/Applied sentence, and the literacy note points to the literacy chart for earlier years. | ✅ Pass |
| D4 | SP school (ALPHA II Alternative School, 901908): 1d shows "Fewer than 50 / students (enrolment not published)". The list shows "under 50" with the tooltip "Enrolment not published (fewer than 50 students)" and no bar. | ✅ Pass |
| D4 | NA school (Caring and Safe School 3, 899704, 2024–25): 1d shows "Enrolment unavailable"; the list shows "unavailable" and no bar. | ✅ Pass |
| D4 | 2a selected schools: the SP school reads "Under 50 students (not published)", the NA school "Enrolment unavailable" and the third school its number of students. | ✅ Pass |
| D4 | The 2b note reads, exactly: "17 schools in Toronto have fewer than 50 students (enrolment not published) and 2 have no enrolment data; neither group is shown on this chart. Of the selected schools, ALPHA II Alternative School has fewer than 50 students (enrolment not published) and Caring and Safe School 3 has no enrolment data." The expected counts are computed from the data. | ✅ Pass |

## Step 0: design tokens and data contract

| ID | Check | Result |
|---|---|---|
| S1 | Every design token in `R/theme.R` (theme_css_vars(), 37 tokens) is declared with the same value in the `:root` block of `www/base.css`. | ✅ Pass |
| DC1 | `data$schools` has all 21 contract columns with the documented types (DATA_NOTES §14.1). | ✅ Pass |
| DC2 | `data$assessments` has all 11 contract columns with the documented types (§14.2). | ✅ Pass |
| DC3 | Categorical columns use only the documented values: school type, language, measure, the four result statuses, the two enrolment statuses and the enrolment codes `SP` / `NA`. | ✅ Pass |
| DC4 | Value and status agree: "Reported" exactly when a value is present, for enrolment and for results; an enrolment code exactly when there is no number. | ✅ Pass |
| DC5 | Results are between 0 and 100%; every published enrolment is at least 50 and a multiple of 5. | ✅ Pass |
| DC6 | Counts match DATA_NOTES: 925 schools, 868–886 per record year, 514 `SP` and 49 `NA` enrolment rows. | ✅ Pass |
| DC7 | No adult, online or continuing-education school is included (D6). | ✅ Pass |
| DC8 | `load_external_data()` returns the six documented slots, all empty (§14.3). This check changes when a source is added. | ✅ Pass |

## Module B: Explore redesign (`mod-b-explore`)

| ID | Check | Result |
|---|---|---|
| EX0 | City at a glance for Toronto 2024–25: the sentence and the stats equal values computed from the data (school count, "under 50" to the largest enrolment, Grade 9 math range, "k of N report a Grade 9 math result"). No school is named. | ✅ Pass |
| EX0 | City at a glance for Ottawa 2019–20: uses the OSSLT (math was split into Academic and Applied), names the 2018–19 assessment, and says why. | ✅ Pass |
| EX1 | At 1366 × 768 the map, the list and the Compare button are all on the first screen, with no horizontal scroll: with an empty tray and with three schools in it. | ✅ Pass (2 checks) |
| EX1 | Linked hover: hovering a list row enlarges its map marker; hovering a map marker highlights its list row. | ✅ Pass |
| EX1 | At 800px: one column with a Map/List toggle; Map shows only the map, List shows only the list. | ✅ Pass |
| EX2 | A real click on the map sets a home pin with 2, 5 and 10 km rings, turns on and selects "Distance (near → far)", sorts rows near to far with km in each row, and adds the straight-line note to the list and the details card. | ✅ Pass |
| EX2 | Clear home removes the pin, the rings and the distance sort; "Home at map centre" (the keyboard alternative) sets the pin. | ✅ Pass |
| EX3 | Hover card for a school with results: name, type · language · grades, enrolment, Grade 9 math and OSSLT with their year, and an enrolment sparkline. | ✅ Pass |
| EX3 | Hover card for a school with enrolment code SP: "Enrolment not published (fewer than 50 students)", results "N/A — Not reported in source data", never 0. | ✅ Pass |
| EX4 | Schools 1, 2 and 3 are a blue circle, an orange square and a purple diamond, each with its number and a 1.5px dark outline, on the map marks, the list badges and the tray chips (computed styles and the SVG of each marker). | ✅ Pass |
| EX4 | Other schools are context grey on the map; the list enrolment bars use the neutral reference colour, never teal or an identity colour. | ✅ Pass |
| EX5 | Colour by Grade 9 math: the legend's "N/A: k schools" equals the count computed from the data and the number of hollow dashed markers; several ramp colours; the "Not a rating" caption. | ✅ Pass |
| EX5 | Colour by % low-income households for 2023–24 (stored as proportions in the source) is shown on the 0–100% scale. | ✅ Pass |
| EX5 | Colour by Grade 9 math before 2021–22 draws nothing (Academic and Applied are separate) and the legend says why. | ✅ Pass |
| EX6 | List sparklines draw one line per run of published years, so gaps (SP, NA or no record) are never bridged; a school with no published enrolment gets no line. | ✅ Pass |
| EX7 | At 1366 × 768 the docked details card is at most 40% of the map's height. With a school's marker placed exactly under the card, inspecting that school pans the map so the marker no longer intersects the card. | ✅ Pass |
| EX7 | At 1366 × 768 the colour-by legend never overlaps the compact card (checked with the two tallest legends, low-income and enrolment). | ✅ Pass |
| EX7 | "More details" is closed by default and opens to show the board and the address. | ✅ Pass |
| EX8 | Enrolment change, Toronto 2024–25: the diverging legend reads −40% · ±5% grey · +40% with base year 2017–18; "N/A: k schools" equals the schools with no published 2017–18 or 2024–25 figure and the number of hollow dashed markers; the "Not a rating" caption. | ✅ Pass |
| EX8 | The hover card adds the change for the shown year with both figures; for Agincourt Collegiate Institute (890723) it reads "+18% since 2017–18 (1,240 → 1,460)". | ✅ Pass |
| EX8 | Fixed scale: during Play, schools with the same enrolment in two consecutive years get the same fill in both frames, and the legend's ends do not change. | ✅ Pass |
| EX8 | Play steps the badge year from 2017–18; Pause keeps the frame and the badge; the data-year filter, the list, the city sentence, the tray and the map bounds are unchanged; "Back to" returns to the data year. | ✅ Pass |
| EX8 | Grade 9 math change for 2021–22 is disabled with its reason (destreamed math starts in 2021–22; the ministry advises against comparing with earlier years), and Play is hidden. | ✅ Pass |
| EX8 | With an enrolment measure, the 2020–21 map shows the neutral note "2020–21 figures are unusually low in the source; the reason isn't stated." | ✅ Pass |
| EX8 | At 1366 × 768 the enrolment-change legend and the compact details card do not overlap. | ✅ Pass |

## Screenshots

`scripts/run_tests.R` saves the screenshots to the output folder you pass it. These include `view1_explore_1440.png` and `view2_compare_1440.png` (full page at 1440px), the first screen of each view at 1440 × 900 and 1366 × 768 (`view1_explore_1440x900.png`, `view1_explore_1366x768.png`, `view2_compare_1440x900.png`, `view2_compare_1366x768.png`), `A4_about_modal.png` and `B1_long_names.png`. For the data fixes it also saves `D4_sp_details_1d.png` (1d for a school under 50 students), `D4_compare_sp_na_1440.png` (the comparison view with the 2b note and both trends) and `D4_about_enrolment.png` (the Enrolment section of About the data). They are kept outside the repository. The Explore tests also save `view1_explore_1366_full.png`, `EX2_home_rings.png`, `EX3_hover_card.png`, `EX5_colour_by.png`, `EX7_compact_card.png`, `EX1_toggle_800_list.png`, and for colour over time `EX8_enrol_change.png`, `EX8_play_badge.png`, `EX8_math_change.png`, `EX8_note_2020.png` and `EX8_1366_legend_card.png`.

## Checked by eye, not automated

| Check | Result |
|---|---|
| Layout matches the mockups (figure 1 and figure 2) at 1600px | ✅ Reviewed (Stage 2–5 screenshots) |
| Responsive layout at 800, 1024 and 1280px. Map and list stack below 1100px. School names wrap to at most 2 lines. No horizontal scrolling. | ✅ Pass, 2026-11-26, measured in the browser (column widths and line counts), locally and on the live app. Before the fix, names wrapped to 6 lines at 1024px. |
| Teal marks only focus or selection, never "better" | ✅ Reviewed |
| Keyboard: Tab to a list row and press Enter to inspect; Tab to a 2a name to highlight it | ⚠️ Implemented, **not tested** |
| How to use strip, step pill, tooltips and About modal at 1440px and 800px | ✅ Reviewed 2026-11-27 in the browser |

## Known gaps in testing

- Plotly's programmatic hover API (`Plotly.Fx.hover`) doesn't fire hover events, so T11 uses simulated real mouse movement instead.
- Bootstrap 5 turns on smooth scrolling, so the browser tests scroll with `behavior: 'instant'` before they measure positions.
- A3 opens tooltips with programmatic focus. Hover is checked by eye, and a real Tab key press is not tested.
- B3 estimates 2b label widths for a plot at least 1,000px wide. It was checked at 1600px and 1440px. On a phone-width screen, long labels can still crowd each other.
- Only Chromium (Edge) was tested. Firefox and Safari were not.
- There is no screen-reader test beyond the aria labels on rows, buttons and 2a items.

### Current Compare profile regression (C2–C11)

The profile matrix replaces legacy size/math/literacy DOM. E7 now checks grouped rows and three temporal panels; D4/T12 check distinct SP/NA and omission of missing numeric marks; E5 checks both historical streams and actual carried assessment period. B1/B3 now protect full identity labels and nonquantitative separation of ties. A3 definitions are persistent details rather than old tooltips. T11/C5 retain identity, opacity/outline and focus restoration protection; D2/T13 retain comparable start and gap protection.

Additional checks independently reconstruct city denominators/medians, exact table values, language/period references and eight-input similarity distances. Similarity includes invalid candidate events, replacement, missing and historical anchors, zero-variance dimensions and deterministic string-ID ties. Browser checks cover real hover, Tab, modal return focus, shared Explore selection, rendered label font size and page overflow at 1440, 1366 and 390px. Actual print PDFs and story viewport screenshots are reviewed separately; a generated artifact is not automatically a visual pass.

The user-authorized nearby update changes the former EX10 expectation: school type now filters nearby membership/history and candidates, while the full-city reference remains all eligible. That historical update left language unchanged; the subsequent language fix below now also filters nearby cohorts. SHSM remains independent. Both type controls use the same f_type state, and stale nearby compare events are rejected.

Current focused acceptance: 32/32 direct Compare checks pass (exit 0), including corrected Plotly gap assertions. Supplemental real mouse/keyboard and similarity append/anchor-replacement checks pass 8/8 (exit 0). Print acceptance passes 10/10 (exit 0); four actual scenarios produce populated one-page A4 PDFs. Whole-run record remains 189/192 and the coordinator browser follow-up 65/67, with the two gap assertions subsequently passing the direct check; these are separate runs, not a claimed new all-module pass. No live deployment or assistive-technology certification is implied.

The final print-position regression also passed 10/10 with exit 0 and E10 clean. Four populated, rendered PDFs (normal, missing, historical, long names) each fit one A4 page; titles, identity shapes, questions and caveats were visually checked. Final artifacts are local ignored `courses/module_c_review/batch2/print_final/`.
Print-only headings use a system font to avoid unreliable embedded serif heading paint in PDF renderers. The affected long-name final print check passed 4/4, exit 0, with a visually verified complete title and one A4 page.

## Search/program changes — 30 November 2026

City is a plain dropdown of ten cities (source eligibility and city denominators unchanged). Existing T14 now exercises an actually available empty French-Catholic combination in Richmond Hill, replacing the removed Provincial UI option. E1 still checks single-marker fitting via Hamilton's one French-Catholic result, replacing the now-unavailable one-school-city navigation. The test helper supports both native and Selectize city controls.

SEARCH-CITY/TYPE/NAME/LANG cover current controls, unchanged source records, case-insensitive name lookup, no-match list state, city background retention, verified immersion inclusion and historical exclusion. Browser/network smoke evidence is stored locally under `courses/module_c_review/search_fix/`; real public-address lookup is separated from deterministic regression. Postal results intentionally locate FSA areas, not exact homes. The immersion listing is partial TDSB/YRDSB coverage and is not validated as a complete province-wide inventory. No production deployment is implied by a local test pass.

Actual local evidence for this update: first data+Explore run 122/127, exit 1 (five layout/SHSM presentation failures); affected fixes subsequently passed desktop geometry 5/5, map-key separation 5/5 and new-control/program/postal/SHSM checks 12/12, all exit 0. Real NRCan public-address smoke passed 12/12. E10 was clean in the browser runs. These separate runs do not constitute a new combined all-module pass. Final evidence/report is ignored under `courses/module_c_review/search_fix/`.
The final map-key check (`legend_verified`) requires a nonempty, visible key and uses the real `enrol_change` option, preventing an empty-widget geometry pass; 5/5, exit 0. Colour keys now sit above the map, so they remain visible without covering docked school details.

## Map timeline and interface verification (30 November 2026)

TIME1–TIME4 protect map-only seeking, keyboard ArrowRight, rejection of invalid years and return to the selected snapshot. The current-year badge now remains visible whenever a timeline is available; the prior EX8 expectation that Back removed the badge is replaced by an assertion that it shows the snapshot year. Existing playback, fixed-scale, missing-data and selection-preservation protection remains.

Focused Edge validation covers initial discrete frames, seeking while paused/playing, keyboard interaction, unchanged snapshot/tray, invalid inputs, return, comparable math start, hidden unavailable timelines and narrow overflow. UI text contrast against the warm page is checked separately; identity and diverging token values are unchanged. Local artifacts are ignored under `courses/module_c_review/theme_timeline/`.

Actual focused validation: 14/14 timeline/UI checks, 24/24 data/token checks, and 4/4 final visual/state checks, each exit 0 and browser E10 clean. Active UI text contrast ratios span 4.68–12.19:1. Local report/screenshots: `courses/module_c_review/theme_timeline/`. No new combined all-module or production deployment pass is claimed.
Final tick-label geometry check also passes 5/5, exit 0, including non-overlap at 1366, 1440 and 390px. Compact axis labels retain full years in the prominent heading and accessible slider value.

## Integrated navigation regression

NAV-M1–NAV-M8 exercise 0/1/2/3 selected schools, stale Compare recovery, mobile list-to-map keyboard inspection, actual focus transfer, close-to-list focus restoration, valid comparison and return. The merge preserves the new theme, discrete map timeline and below-map key; these are checked together rather than assuming conflict-free text implies correct behavior. Evidence is saved locally under `courses/module_c_review/integration/`.

Integrated A+B+C run: 205/209, exit1,E10 clean. Two desktop geometry failures were repaired and validated5/5; two obsolete playback/snapshot assertions were corrected against the actual intended behavior and validated by focused4/4 playback plus4/4 historical-snapshot checks. Integrated mobile/navigation/theme checks passed12/12,exit0. These are separate runs; no second combined all-pass result is claimed. Full records: local ignored `courses/module_c_review/integration/`.


## Fraser compact school key (1 December 2026)

Historical implementation, superseded by the full-width chart update below.

Fraser compact-key update (1 December 2026): the duplicate “Exact ratings and ranks” table is replaced by a full-name school key beside the chart (below it on narrow screens). Updated C1/F1/C5 assertions check preserved chart labels, exact rating/Ontario/local ranks in accessible labels, real Tab highlighting and outline/opacity restoration. The separate profile Exact table remains. Affected Compare regression: 83/83, exit 0; supplemental two/three-school, unmatched, independent-source and 1440/1366/390px checks: 18/18, exit 0. Local evidence: `courses/module_c_review/compact_legend/`. These checks do not claim a manual screen-reader evaluation or a new all-module run.

## Full-width Fraser chart without a separate school key (1 December 2026)

The user withdrew the visible school key; the plot again occupies the panel width and the Fraser table remains removed. Exact values are retained in a visually clipped semantic list, referenced by existing selected-header `aria-describedby` attributes, without extra Tab stops. Targeted real-browser verification passed 22/22 (exit 0): two/three schools, unmatched identity, province/city ranks, exact source values, real header Tab and blur, full chart width, in-bounds school/value annotations and no page overflow at 1440/390px. Updated future C1/F1/C5 assertions use the hidden descriptions and header, not the deleted key. The unrelated 83-check suite was not repeated. Evidence: `courses/module_c_review/no_school_key/`; no manual screen-reader evaluation is claimed.

## Nearby language, address suggestions and compact Compare marks (30 November 2026)

Current EX10 checks that language/program changes nearby membership, counts and historical cohorts together, rejects stale language-excluded add events and preserves the full-city reference. SEARCH-ADDRESS uses deterministic browser responses to cover partial street input, selected-city context, unrelated-result exclusion, the minimum input length, real keyboard ArrowDown/Escape and FSA-only postal requests. Provider smoke tests use public street names separately; service coverage is not equivalent to Google Places.

Current C1 checks 12px profile marks and 10px trend marks with unchanged identity colours/shapes plus a numbered school-name legend for each trend. Chart points no longer draw numbers over the data; numbers remain in legends, value summaries and the selection header. Existing focus, overlapping-trace foreground/restore, missing-state, endpoint, typography and responsive checks remain. This supersedes earlier on-point number requirements for the current profile/trend charts.

Actual runs: first combined run 215/217 (exit 1), with compact-mode and E10 failures caused by Plotly automatically restoring text when textfont was supplied. After removing the conflicting textfont and obsolete text restyling, the complete affected Compare run passed 68/68 (exit 0), and the supplemental real-provider/keyboard/stale-response/layout/app-log run passed 13/13 (exit 0). The initial data/design-token and Explore checks passed 150/150. These are a combined initial run plus affected final reruns, not a second combined all-module pass. Local evidence is ignored under `courses/module_c_review/nearby_search_markers*`.
