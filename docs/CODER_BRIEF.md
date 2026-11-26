# Ontario School Explorer — Brief for the Coding Agent

You are building the first working version (MVP) of **Ontario School Explorer**, an R Shiny app for an STA313 group project. The design is fixed by the group's report. Your job is to implement it faithfully, not to redesign it.

## 0. Files in this repo you must read first

| File | What it is |
|---|---|
| `docs/CODER_BRIEF.md` | This brief (the spec) |
| `docs/report.pdf` | The group's design report: mockups and written justification. Pages 4–5 explain *why* each design choice was made; follow them. |
| `docs/figure1_explore.png` | Mockup of View 1 (Explore / Select / Compare) |
| `docs/figure2_compare.png` | Mockup of View 2 (Compare schools) |
| `data/ont-school-demo-info.csv` | The course dataset (the only data source unless told otherwise) |

The mockups use **fictional schools (School A–F), a schematic map and illustrative values**. Reproduce the *layout, components and visual language*, never those values.

## 1. Purpose (do not drift from this)

A tool for parents/guardians of students about to enter Grade 9 in Ontario to **explore and compare** secondary schools in a municipality. It must **not rank schools, score them, or recommend one**. Teal marks *focus/selection*, never "better".

## 2. Tech stack (mandatory)

R, shiny, bslib, leaflet, plotly, dplyr, tidyr, readr. No React/Vue/separate JS frontend. Small amounts of custom CSS/JS in `www/` are fine (e.g. for cross-chart hover highlighting).

## 3. File structure

```
app.R                     # entry: source R/*, shinyApp(ui, server)
R/data_processing.R       # load, clean, standardize, derive fields
R/components.R            # reusable UI pieces (list row, number badge, tray chip, dot plot builder)
R/ui_explore.R            # View 1
R/ui_compare.R            # View 2
R/server.R                # shared state + all server logic
www/styles.css            # visual design
data/ont-school-demo-info.csv
docs/                     # brief, report, mockups, DATA_NOTES.md, TESTING.md
README.md
```

Keep UI, server and data processing separate. Comment the important reactive logic.

## 4. Work in stages — STOP after Stage 1

### Stage 1 — Inspect the data and STOP for review
Write a script (`R/inspect_data.R`) and produce `docs/DATA_NOTES.md` covering:

1. All column names, types, row count, number of distinct schools vs. rows.
2. The school identifier field and the record-year field; list all years present.
3. Which columns map to: municipality, school type (public/Catholic etc.), language, school level, grade range, board, address, enrolment, latitude/longitude.
4. **Are there latitude/longitude columns? What share of Grade-9 schools have valid coordinates?**
5. Assessment columns: exact names of every Grade 9 math and OSSLT column. For years before 2021–22, are there separate *Academic* and *Applied* math columns?
6. Non-numeric codes in numeric columns (e.g. `SP`, `N/A`, `NA`, `N/D`, blanks): list each code with counts. These are reporting statuses, not zeros.
7. How "secondary school offering Grade 9" can be identified (school level + grade range).
8. **Reference period**: does a record year's assessment value refer to the same year or an earlier one? (In the ministry source, some annual files carry EQAO results from a prior year, e.g. the 2019–20 file reports 2018–19 EQAO data.) Note any identical values repeated across consecutive years for the same school (carried forward).
9. Anything the design needs that the data does not have.

**Then stop and report back. Do not build the UI until the data notes are reviewed.**

### Stage 2 — Layout and styling (static, with real data loaded)
### Stage 3 — Filters, map, list, details panel, comparison tray
### Stage 4 — Comparison view and charts
### Stage 5 — Linked highlighting and state preservation
### Stage 6 — Test everything, write `docs/TESTING.md` and `README.md`

Commit after each stage with a clear message.

## 5. Data rules (non-negotiable)

- Each row = one school in one year. Never count annual records as separate schools; counts are distinct school IDs within the selected year.
- Keep only secondary schools offering Grade 9.
- **Never treat missing as zero.** Keep `value` (numeric or NA) and `status` (e.g. "Reported", "Suppressed (fewer than 10 students)", "Not applicable", "Not available") as separate fields. Show the status text beside "N/A" wherever a value is missing.
- Missing enrolment → show "Enrolment unavailable"; exclude from the size dot plot with a note of how many were excluded.
- Missing coordinates → the school stays in the list and details panel with a small "location unavailable" note; it simply has no marker.
- **Never fabricate** locations, enrolment or assessment results. If a field the design needs does not exist, implement the empty/limited state and record it in `docs/DATA_NOTES.md`.
- Grade 9 math changed curriculum and assessment in 2021–22 (destreamed). Pre- and post-change values must never be one connected line or produce a single change figure. If pre-2021 data has separate Academic/Applied columns, do not merge them — flag it in DATA_NOTES and wait for a decision.
- If assessment years are carried forward across record years, plot each assessment period once, labelled by its *assessment* year.
- If any demo/sample data is ever needed for testing, it must be in a separate file and labelled **"Fictional demonstration data"** in the UI.

## 6. View 1 — Explore / Select / Compare (see `figure1_explore.png`)

**Header**: title "Ontario School Explorer", subtitle "Explore and compare secondary schools in Ontario", pill-shaped nav "Explore / Select / Compare" top-right.

**1a Filters** (single-select dropdowns in one row):
- Municipality — alphabetical, searchable (`selectizeInput`).
- School type — includes "All".
- Language — includes "All".
- Data year — latest year first, latest is default.
- Reset filters button → restores defaults.
- Below: "**N schools match your filters**" (distinct schools). Right-aligned hint: "Selection stays visible across the map and school list".
- Defaults: pick a sensible default municipality (e.g. Toronto if present), "All" type, "All" language, latest year.

All filters update map, list and count together via one filtered `reactive()`.

**1b School locations (leaflet)**
- Subtitle "Click a school to update its details"; legend line "Numbered: added to comparison · Outer ring: viewing details".
- Equal-size grey circle markers (size never encodes enrolment).
- Schools in the tray → numbered markers (1, 2, 3 in selection order).
- School being inspected → teal outer ring.
- Light basemap (e.g. CartoDB Positron) so roads/parks stay pale.
- Zoom/pan; fit bounds to filtered schools when filters change.
- Click marker → inspect that school (highlight list row + scroll it into view, update details). Does NOT add to comparison.
- Update markers with `leafletProxy`, not full re-render.

**1c Matching schools (list)**
- Columns: School (name; "Type · Language" underneath), Total school enrolment (students) bar + printed value, action button.
- Bars: teal, start at zero, **one shared scale across all matching schools** (including rows reached by scrolling).
- Button: "+ Compare" → becomes "✓ Added"; disabled when tray has 3 and school isn't in it.
- Numbered circle badge on rows that are in the tray.
- Inspected row: teal border, light background, teal name.
- Sort control (top-right): "Selected first" (default) and "Enrolment (high → low)". Sorting never changes school numbers.
- Scrollable with fixed height; footer "Showing X of N schools. Scroll for more".
- Click row → inspect (map + details). Does NOT add to comparison.
- Empty state when 0 matches: friendly message + reset button.

**1d School details: {name}** — grades offered, type, language, large total enrolment, board, address. Placeholder text before any school is inspected ("Click a school on the map or in the list").

**1e Comparison tray (n/3)** — "Choose 2–3 schools"; chips "1 School A ×" in selection order; empty slot "Add one more"; primary teal button "Compare N schools", disabled until ≥2. Removing a school renumbers the remaining ones in order.

**Footer**: small note "Viewing details does not add a school to comparison. Confirm admission requirements with the board." (Drop "schematic" wording once the map uses real coordinates.)

## 7. View 2 — Compare schools (see `figure2_compare.png`)

Header "Compare schools", subtitle "{Municipality} · {Year}", teal "‹ Back to map" button top-right. Hint top-right: "Hover a school to highlight it across all charts". Same selection order and numbers as View 1.

**2a Selected schools** — numbered badge, name, "Grades 9–12 · 800 students".

**2b School size** — horizontal dot plot (plotly). All other Grade-9 secondary schools in the same municipality and record year as grey dots (independent of type/language filters and the shortlist). Selected schools replace their grey dot with larger numbered markers. x = total enrolment from 0; small vertical jitter only to avoid overlap. Direct labels "School C · 600" with short leader lines. Legend "● Other schools".

**2c Grade 9 mathematics** — "Meeting the provincial standard". Horizontal dot plot, one row per selected school, 0–100% axis, numbered markers with printed values. Below: "School A leads by 8 percentage points" (for 3 schools, state the gap between highest and lowest, or each pairwise gap — keep it neutral). Show the assessment reference period. Missing → "N/A — {status}", no dot, no gap sentence for that school.

**2d Grade 10 literacy** — same design, "OSSLT first-attempt pass rate".

**2f Change over time** — two small-multiple line charts (math, literacy) in a light panel. x = assessment year, y = percentage; default 50–100% but **both panels expand together** if any value is below 50. One line per selected school, endpoint labels with number + value. Missing years = shaded "No data" band and a line break (never bridge gaps). Math: pre-2021–22 and post-change segments drawn as separate segments with a visible divider labelled "New curriculum and assessment from 2021–22". **Only render if the dataset has more than one comparable period; otherwise show a clear message explaining why the trend isn't shown.** Never display illustrative trend values.

**Linked hover**: hovering a school (name in 2a or any of its marks) highlights it in all charts (others fade); moving away restores the default. Implement with plotly hover events + a shared reactive (or `plotlyProxy` restyle).

**Footer**: "Results are not an overall school rating. Missing years remain unconnected."

**Validation**: if fewer than 2 schools are selected (e.g. direct navigation), show a message and a Back button instead of charts.

## 8. Shared state

```r
state <- reactiveValues(
  inspected_id = NULL,     # school currently in details panel
  selected_ids = character(0)  # ordered, max 3
)
```
Filters live in inputs; use `bslib::page_navbar` / `navset_hidden` + `nav_select()` so switching views never resets inputs or state. If the user changes the year/municipality, keep selected schools that still exist in the new filter set and tell the user if any were dropped.

## 9. Visual design

Match the mockups: white and very light grey (#F5F7F7-ish) panels, teal accent (≈ #0F8A7E), dark charcoal text (≈ #23313A), subtle 1px borders, rounded corners, generous spacing, small grey uppercase labels above dropdowns, section labels like "1b School locations". Use a clean sans-serif (e.g. Inter via `bslib::font_google`). No gradients, no rainbow palettes, no decorative charts, no default-Shiny look. Responsive: on narrow screens map and list stack.

## 10. Deliverables

1. Runnable app (`shiny::runApp()` from repo root).
2. `README.md`: requirements, install command, how to run, data source and licence (Open Government Licence – Ontario), known limitations.
3. `docs/DATA_NOTES.md`: schema, field mapping, missing-value codes, reference periods, limitations and open assumptions.
4. `docs/TESTING.md`: checklist covering every interaction below, with pass/fail.

Interactions to test: filters update map+list+count; reset; marker click → row highlight + details; row click → marker ring + details; inspect ≠ add; add/remove updates tray, markers, badges, buttons; max 3; compare disabled <2; numbers follow selection order; navigation both ways preserves filters and selection; hover highlights across all comparison charts; missing values show status not zero; trend gaps unconnected; empty state with 0 matches.

**Do not silently invent data or change the intended design. When something is ambiguous, write it down in DATA_NOTES.md and ask.**
