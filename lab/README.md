# Ontario School Explorer: concept lab

Six concepts for the group to try and discuss, built as one Shiny app. Some are rebuilt from the earlier design concepts; others are new. The lab uses the same data and data rules as the main app (`R/data_processing.R`, decisions D1–D7 in `docs/DATA_NOTES.md`) and the same design tokens (`R/theme.R`). It is **not** part of the main app's deploy bundle (`lab` is listed in the root `.rscignore`); it is deployed on its own as a temporary showcase.

**Live demo (temporary showcase):** <https://xinyao-xu.shinyapps.io/ontario-school-lab/>. It is a separate app from the main explorer, so it may take 10–30 seconds to wake up.

## Run it

From the repository root:

```r
shiny::runApp("lab")
```

Packages: shiny, bslib, plotly, leaflet, readr, dplyr, tidyr. The main app already uses all of them.

Check the core computations (no browser, about 4 seconds):

```
Rscript lab/test_lab.R
```

Retake the screenshots (dev only; needs chromote, processx and Chrome or Edge). `--readme` also refreshes the copies in `lab/screenshots/`:

```
Rscript lab/scripts/screenshots.R <output-folder> --readme
```

### How to redeploy or delete the live demo

The lab reads shared files from one level up, and shinyapps.io uploads only the app folder. `lab/scripts/deploy_lab.R` therefore copies the lab, `R/data_processing.R`, `R/theme.R` and the data it reads into a bundle folder outside the repository. It runs that bundle locally in a headless browser (all six tabs, no console errors, no R warnings), and only then deploys it as the app `ontario-school-lab`. The main app `ontario-school-explorer` is never named or touched. Screenshots, tests, scripts and this README are not uploaded.

```
Rscript lab/scripts/deploy_lab.R            # stage the bundle and check it locally
Rscript lab/scripts/deploy_lab.R --deploy   # ... then deploy and check the live app
Rscript lab/scripts/deploy_lab.R --check-url=https://xinyao-xu.shinyapps.io/ontario-school-lab/
```

To delete the live demo, run `rsconnect::terminateApp("ontario-school-lab", account = "xinyao-xu", server = "shinyapps.io")` or archive it in the shinyapps.io dashboard. The free plan allows 5 apps and 25 active hours a month across all of them.

## Rules every tab follows

- No ranking, scoring or "best / top / better / worse" wording. Positions are described as distributions.
- Missing is never 0. Enrolment that is not published (`SP`, fewer than 50 students; `NA`, not provided by the board) is left out and counted, or drawn hollow.
- Every value comes from real school rows. Nothing is imputed.
- Results before 2021–22 are not joined to later ones:
  - before 2021–22, Grade 9 math was split into Academic and Applied;
  - 2018–19 to 2020–21 repeat the 2018–19 assessment (D3).
- Colour: ordered data use the app's one-hue slate ramp. Change uses one diverging pair (orange = decline, purple = growth) with a grey midpoint. There is no rainbow, and teal and the school identity colours never appear on lab data marks.
- **Palette note:** the diverging pair lives in `lab/R/lab_palette.R`, not in `R/theme.R`. If a tab is adopted into the app, those colours move into `R/theme.R` and `www/base.css` as tokens.
- Enrolment data note: some years have a published total that moves more than 10% against both neighbouring years while almost the same number of schools report. Toronto 2020–21 is one example (−22%, 140 → 137 schools reporting). The source gives no reason for this. Wherever such a year is used (time machine, probe, growth, students nearby, systems), the lab shows a neutral note and does not guess a cause.

## 1. Landscape

**Question:** what does a city look like if one measure becomes terrain?

**How it works.** The city's schools for one record year are projected onto a local km grid: equirectangular, centred on the schools' bounding box, the box plus 2 km on each side, about 60 cells on the long side. Cells farther than 2.5 km from every school are blank. This stands in for "where people live"; lakes and parks are not removed. Each scheme is evaluated at the grid cells and at the schools, so every pin sits on its own surface value. Each scheme returns a height and `n_used`, the number of schools behind the value, which the hover shows.

| Scheme | Height = | Caveat |
|---|---|---|
| 1. Choice count | schools of the chosen system within R km | Counts options only: not quality, admission rules or travel time |
| 2. Distance to the nearest option | straight-line km to the closest school of the system | Not travel time, not the assigned school |
| 3. Neighbourhood results | Gaussian-weighted average (bandwidth h, cut at 2h) of nearby schools' Grade 9 math or OSSLT | Blank with fewer than 3 schools within 2h. Not a prediction for any address. Uses the OSSLT before 2021–22 |
| 4. Students nearby | total enrolment of schools within R km, or their average size | Students at nearby schools, not residents. The average is blank with fewer than 3 published schools |
| 5. Growth hotspots | % change in combined enrolment of the same schools within R km, 2017–18 to the chosen year | Diverging scale. Blank with fewer than 3 schools published in both years. Not population change |
| 6. Student context | weighted average of one student-population column (same rule as 3) | Describes nearby schools' students, not any address |
| 7. Diversity of options | how many of the 4 systems have a school within R km, or the spread (IQR) of results among at least 4 schools | Availability is not eligibility |
| 8. Over time | the year slider's play button re-renders any scheme year by year; the camera is kept | Result years before 2021–22 are not comparable with later ones |

**Colour = a second scheme** makes the view bivariate: height shows one scheme and colour another. A cell is drawn only where both are defined. **Top view (2D)** shows the colour scheme as a heatmap with contour lines of the height scheme. A small orientation map shows the grid extent, the drawn area and the 0, 0 km centre, and a dot follows the pointer.

Every scheme shows a one-line definition and a caption saying what the height is, what it is not, and the blank-area rules. Result-based schemes add "Not a school rating; schools are not assigned by distance." When every value sits well above 0 (for example OSSLT results), the 3D height axis starts just below the lowest value, and the caption says so: "The height axis starts at X%, not 0, so the relief looks larger than the differences are."

![Choice count landscape, Toronto 2024–25](screenshots/landscape_count_3d.png)
![Top view: neighbourhood results with choice-count contours](screenshots/landscape_bivariate_topview.png)

## 2. Neighbourhood probe

**Question:** what are the schools near a spot like, compared with the whole city?

Click the map to drop a home pin. It is not stored and no address is looked up. Then choose a radius of 2, 5 or 10 km. The panel summarises the actual schools within that radius:
- counts for each of the four systems;
- two strip plots, enrolment and the year's Grade 9 math (OSSLT before 2021–22): nearby schools are dark dots, the rest of the city grey ticks, and the city median is dashed;
- the median enrolment of the same school sets over all years, skipping unpublished years and never joining across a gap;
- the three closest schools, with distances.

Caveat: this summarises real schools; it is not an estimate for the address. Admission depends on board boundaries.

![Neighbourhood probe, Toronto, 5 km](screenshots/probe_toronto_5km.png)

## 3. Time machine

**Question:** which schools grew and which shrank, and where?

The map has one circle per school, with area proportional to that year's enrolment. Colour shows the % change since 2017–18 or since the previous year: grey within ±5%, full colour at ±40%.
- Years with unpublished enrolment are hollow and dashed.
- Schools without a record that year are not drawn.
- A missing base figure is shown white and is never replaced with another year.

The side panel shows:
- the city's total published enrolment, with the current year marked (the axis does not start at 0);
- the five largest growing and shrinking schools with at least 100 students in both years, labelled as change in size, not a judgement.

![Time machine, Toronto 2024–25](screenshots/timemachine_toronto_2024.png)

## 4. Similar schools

**Question:** which schools in the same city have a profile like this one?

The profile uses these 2024–25 measures, in three groups that can be switched on and off:
- **Size and growth:** enrolment (log) and change since 2019–20;
- **Students:** first language not English, new to Canada, special education, low-income households;
- **Results:** Grade 9 math and OSSLT.

Only schools with every chosen measure are used, and the excluded count is stated. The measures are standardised. A PCA scatter shows the whole city and states how much variation the 2-D view keeps. The five nearest neighbours are found in the full standardised space, not in the 2-D view. A map places them, and a table lists distances, values and a "profile gap" bar scaled to the median gap. Click a dot to switch schools.

As a check, in Toronto the closest neighbour of Agincourt CI is A Y Jackson SS.

Caveat: close together means a similar profile. The axes have no meaning, and similar is not better or worse.

![Similar schools, Agincourt CI](screenshots/similar_toronto_agincourt.png)

## 5. Math in 2021–22 (story)

**Question:** why do Grade 9 math trends start in 2021–22?

This is an author-driven, three-step story with Back and Next buttons, in neutral greys:
1. Province-wide Grade 9 math course enrolment, 2011–12 to 2024–25. In 2020–21, 149,775 students were in two courses (Academic MPM1D, Applied MFM1P); in 2021–22, 154,360 were in one (destreamed MTH1W). Counts shown as "<10" are not published and draw no bar.
2. School-level results as boxes (10th, 25th, 50th, 75th and 90th percentile): Academic and Applied for 2017–18 and 2018–19, destreamed for 2021–22 to 2024–25. The years 2019–20 and 2020–21 repeat the 2018–19 assessment and are shaded.
3. The old boxes fade. The destreamed band and the median school's line (48% → 55%) remain, behind an "EQAO changed the assessment" divider.

Data: `lab/data/grade9_math_course_enrolment.csv` holds only the three courses. It is built by `lab/scripts/build_course_enrolment.R` from the course-provided `ont-school-enrlmnt-secondary-courses.csv` (Ontario Ministry of Education, OGL-Ontario), which is not committed.

![Story, step 1](screenshots/story_step1.png)
![Story, step 3](screenshots/story_step3.png)

## 6. Systems & pathways

**Question:** which school systems and programs are realistically open to us here?

The sunburst (or treemap) shows the four publicly funded systems → board → school for one city, sized by enrolment.
- The four systems use neutral slate shades from light to dark (English public, English Catholic, French public, French Catholic) and the inner ring names them; the shades are not an order or a rating. School names appear in the hover only.
- Schools with unpublished enrolment get a small, fixed, hollow wedge, labelled as not their real size, so they are never hidden.
- Click a sector to drill down.

Beside it is the SHSM matrix: schools (A–Z) × Specialist High Skills Major sectors, with a dot where a sector is offered; hovering a dot shows the program's language and how many years it has run. The data is the Ontario Data Catalogue's "Specialist High Skills Major (SHSM) Program List", 2025–26 English CSV (<https://data.ontario.ca/dataset/specialist-high-skills-major-shsm-program-list>, Open Government Licence – Ontario, last updated 2026-02-24, downloaded 2026-11-28). `lab/scripts/build_shsm.R` turns it into `lab/data/shsm_program_list.csv` (2,660 school × sector rows, 736 schools, 19 sectors), joined on the school number (MIDENT). 732 of the 736 schools match the 2024–25 school list. The other four are three adult or continuing-education schools, which D6 excludes, and one school that is not in the 2024–25 file. The programs are the 2025–26 list and are not checked against earlier data years. Some French school names are mis-encoded in the source itself, so the matrix shows names from the ministry school data. If the file is removed, the tab falls back to a labelled "SHSM data pending" state and never invents a sector.

Caveat: having a system nearby is not the same as being eligible; boards set admission rules.

![Systems sunburst, Toronto 2024–25](screenshots/systems_sunburst_toronto.png)

## Files

| Path | What it is |
|---|---|
| `lab/app.R` | The app: sources `../R/data_processing.R`, `../R/theme.R` and `lab/R/*.R` |
| `lab/R/lab_data.R` | Loads the data with the app's loader; adds `system`, four student-population columns (D1 scale fix) and the enrolment data note |
| `lab/R/lab_palette.R` | The lab's diverging pair and colour scales |
| `lab/R/landscape_engine.R`, `landscape_plot.R`, `tab_landscape.R` | Tab 1 |
| `lab/R/tab_probe.R`, `tab_timemachine.R`, `tab_similar.R`, `tab_story.R`, `tab_systems.R` | Tabs 2–6 |
| `lab/www/lab.css`, `lab.js` | Styles (app tokens as CSS variables); a fix that stops plotly event listeners piling up on re-render |
| `lab/data/` | Small derived data the lab commits: Grade 9 math course enrolment, SHSM program list |
| `lab/scripts/` | Build scripts for the course data and the SHSM list; screenshot script |
| `lab/test_lab.R` | Smoke test for every tab's core computations |
