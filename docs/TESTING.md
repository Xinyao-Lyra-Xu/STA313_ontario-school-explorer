# Testing

**Date tested:** 2026-11-26
**Environment:** Windows 11, R 4.6.2, Microsoft Edge (headless, Chromium), 1600 × 1400 window (plus a resize to 1200 × 1300)
**Packages:** shiny 1.15.0, bslib 0.12.0, leaflet 2.2.3, plotly 4.12.1, dplyr 1.2.1, tidyr 1.3.2, readr 2.2.0
**Result:** 47 of 47 automated checks passed; the app logged no warnings or errors.

Each check runs in a real browser with real clicks and mouse events, using the real dataset. Results are not computed in R directly.

## Deployed app (shinyapps.io)

**URL:** <https://xinyao-xu.shinyapps.io/ontario-school-explorer/>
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
| T10 | Navigation both ways preserves filters and selection | Two round trips to the comparison view (Compare button, Back to map, top navigation). Filters, tray, inspected school, sort, list scroll position and map zoom/centre were all unchanged. | ✅ Pass |
| T11 | Hover highlights across all comparison charts | Real mouse over a 2a name: that school's markers turn teal in 2b, 2c and 2d, its trend lines turn teal, and the other schools fade. Moving away restores the default. Hovering a 2c marker highlights its school. | ✅ Pass |
| T12 | Missing values show status, not zero | A school with no results shows "N/A — Not reported in source data" and no dot (it is not plotted at 0). Missing enrolment shows "Enrolment unavailable", and the school is left out of 2b with a note. | ✅ Pass |
| T13 | Trend gaps unconnected | The OSSLT trend has no points at 2019-20 or 2020-21, and no line segment crosses that gap (`connectgaps = false`). The band is labelled "No new assessment". | ✅ Pass |
| T14 | Empty state with 0 matches | Hamilton + Provincial gives "0 schools", a friendly message, a Reset button, and a "No schools to show" overlay on the map. The empty-state Reset restores the defaults. | ✅ Pass |

## Additional checks (design decisions and review fixes)

| ID | Check | Result |
|---|---|---|
| E1 | The map shows every filtered marker after every municipality change: Toronto 154/154, Ottawa 65/65, Hamilton 25/25. A one-school municipality uses zoom 14. Fits are capped at zoom 14. The map refits after an empty result and after the window is resized while the comparison view is open. (This was the Ottawa street-level zoom bug.) | ✅ Pass |
| E2 | Type/language changes keep tray schools, even when they are hidden from the list and map, with no notification. A municipality change empties the tray and the notification names the schools removed. | ✅ Pass |
| E3 | A hovered "✓ Added" button reads "Remove". Tray chips show the full school name as a tooltip. | ✅ Pass |
| E4 | Opening the comparison view with fewer than 2 schools shows a message and a Back button instead of charts. | ✅ Pass |
| E5 | For 2019-20, 2c shows separate Academic and Applied rows (D2), and the caption names the 2018–19 assessment (D3). | ✅ Pass |
| E6 | Both 2f panels share one y range (50–100%, widened together when any value is below 50). | ✅ Pass |
| E7 | The comparison view shows 2a and all five charts. | ✅ Pass |
| E9 | 2f labels at the same position are at least 12px apart, and each is joined to its own line by a short leader. | ✅ Pass |
| E10 | The app printed no warnings or errors during the whole walkthrough. | ✅ Pass |
| E11 | Responsive layout at 800, 1024 and 1280px: map and list stack below 1100px, school names wrap to at most 2 lines, no horizontal scrolling. | ✅ Pass |

## Checked by eye, not automated

| Check | Result |
|---|---|
| Layout matches the mockups (figure 1 and figure 2) at 1600px | ✅ Reviewed (Stage 2–5 screenshots) |
| Responsive layout at 800, 1024 and 1280px. Map and list stack below 1100px. School names wrap to at most 2 lines. No horizontal scrolling. | ✅ Pass, 2026-11-26, measured in the browser (column widths and line counts), locally and on the live app. Before the fix, names wrapped to 6 lines at 1024px. |
| Teal marks only focus or selection, never "better" | ✅ Reviewed |
| Keyboard: Tab to a list row and press Enter to inspect; Tab to a 2a name to highlight it | ⚠️ Implemented, **not tested** |

## Known gaps in testing

- Plotly's programmatic hover API (`Plotly.Fx.hover`) doesn't fire hover events, so T11 uses simulated real mouse movement instead.
- Only Chromium (Edge) was tested. Firefox and Safari were not.
- There is no screen-reader test beyond the aria labels on rows, buttons and 2a items.
