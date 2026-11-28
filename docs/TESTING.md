# Testing

**Date tested:** 2026-11-28 (branch `final-polish`, local run)
**Environment:** Windows 11, R 4.6.2, Microsoft Edge (headless, Chromium), 1600 × 1400 window (plus resizes to 800, 1024, 1280 and 1440 px wide)
**Packages:** shiny 1.15.0, bslib 0.12.0, leaflet 2.2.3, plotly 4.12.1, dplyr 1.2.1, tidyr 1.3.2, readr 2.2.0
**Result:** 72 of 72 automated checks passed; the app logged no warnings or errors.

Each check runs in a real browser with real clicks and mouse events, using the real dataset. Results are not computed in R directly.

The `final-polish` branch adds 18 checks for the self-explanatory layer and the chart fixes (A1–A5, B1–B3, below). It also updates T10, E4 and E5 for the new step pill and the new 2c/2d labels. The previous version passed 47 of 47. A second round (2026-11-28) adds 7 checks for two data fixes taken from the ministry glossary (D2, D4, below): the enrolment wording and the trend start. It also rewrites T12 and T13, and the A3 and A4 checks, for those fixes.

## Deployed app (shinyapps.io)

**URL:** <https://xinyao-xu.shinyapps.io/ontario-school-explorer/>
**Not yet redeployed with `final-polish`.** The live results below are for the previous version (`main` at `76e7050`).
**Tested:** 2026-11-26. shinyapps.io runs R 4.6.2 and shiny 1.15.0, according to the app's startup log.
**Result:** 46 of 46 checks passed against the live URL after the responsive-fix redeploy (commit `86acc39`), including the E11 responsive checks; 43 of 43 on the first deploy. E10 (app log) can't be read from the browser, so it was checked separately with `rsconnect::showLogs()`: no warnings or errors.

Two notes on the live run:
- **One timeout.** In the first live run, a single browser command timed out after 60 s on the network. The rerun passed, and the app log showed no errors at that time.
- **Fixed waits replaced.** The live app answers more slowly than a local one. The walkthrough now waits for conditions (for example, "the tray has grown") instead of fixed delays. The local run passes 47 of 47 (44 plus the 3 responsive checks added later).

```sh
Rscript scripts/walkthrough.R --url=https://xinyao-xu.shinyapps.io/ontario-school-explorer/ [output_dir]
```

## How to rerun

```r
install.packages("chromote")            # dev-only; also installs processx and jsonlite
```

```sh
Rscript scripts/walkthrough.R [output_dir]
```

What the script does:
- Starts the app on a free local port.
- Drives it in headless Chrome or Edge. If chromote can't find Chrome on Windows, it falls back to Edge. You can also set `CHROMOTE_CHROME`.
- Prints PASS/FAIL for each check, using the IDs below.
- Writes `walkthrough_results.csv` and screenshots to `output_dir`.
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
| E10 | The app printed no warnings or errors during the whole walkthrough. | ✅ Pass |
| E11 | Responsive layout at 800, 1024 and 1280px: map and list stack below 1100px, school names wrap to at most 2 lines, no horizontal scrolling (the How to use strip included). | ✅ Pass |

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

## Screenshots

`scripts/walkthrough.R` saves its screenshots to the output folder you pass it. These include `view1_explore_1440.png` and `view2_compare_1440.png` (full page at 1440px), `A4_about_modal.png` and `B1_long_names.png`. For the data fixes it also saves `D4_sp_details_1d.png` (1d for a school under 50 students), `D4_compare_sp_na_1440.png` (the comparison view with the 2b note and both trends) and `D4_about_enrolment.png` (the Enrolment section of About the data). They are kept outside the repository.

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
- Bootstrap 5 turns on smooth scrolling, so the walkthrough scrolls with `behavior: 'instant'` before it measures positions.
- A3 opens tooltips with programmatic focus. Hover is checked by eye, and a real Tab key press is not tested.
- B3 estimates 2b label widths for a plot at least 1,000px wide. It was checked at 1600px and 1440px. On a phone-width screen, long labels can still crowd each other.
- Only Chromium (Edge) was tested. Firefox and Safari were not.
- There is no screen-reader test beyond the aria labels on rows, buttons and 2a items.
