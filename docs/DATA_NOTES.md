# Data Notes: `data/ont-school-demo-info.csv`

Stage 1 output. Every number below is reproduced by `R/inspect_data.R`, which is base R
only. Run `Rscript R/inspect_data.R` from the repo root.
"G9 secondary" means the app's population: `school_level == "Secondary"` and
`grade_range` includes Grade 9 (see §5).

---

## 0. Decisions needed before Stage 2

| # | Question | Recommendation |
|---|---|---|
| D1 | **Mixed percentage scale.** 1,759 G9 assessment cells are stored as proportions (0.44) instead of percentages (44). This includes almost all of 2023-24 (§8). | Rescale cell by cell using the rule in §8, keep a `scale_corrected` flag, and list the rule in the README limitations. The rule is validated: after rescaling, the carried-forward years match the 2018-19 values exactly (§9). |
| D2 | **Pre-2021 Grade 9 math is split into Academic and Applied**, with no combined value (§7). | **2c:** for 2017-18 to 2020-21, show two rows per school ("Academic", "Applied"). Never average them. **2f:** draw the math trend only from 2021-22 onward. The pre-change period is not one comparable series, so add a note explaining why it isn't shown. |
| D3 | **Carried-forward assessment results.** 2018-19, 2019-20 and 2020-21 contain identical EQAO values for 100% of schools after the §8 rescale (§9). | Treat the three record years as **one assessment period**. In 2f, plot it once and shade 2019-20 and 2020-21 as "No new assessment". In 2c/2d, label the period "assessment period shown in the 2018-19 file". Which assessment year this actually is needs confirming against the ministry data dictionary. |
| D4 | **Missing-value status.** Assessment columns contain only a bare `NA`. The file does not say whether a value was suppressed, not applicable, or not collected (§6). | Use only statuses the data can support: "Not applicable" for structural cases (§6) and "Not reported in source data" for everything else. **Do not** show "Suppressed (fewer than 10 students)", because the file doesn't say that. |
| D5 | **Municipality naming changed in 2021-22** ("Toronto" became "Toronto, City of"). Most Hamilton schools are mislabelled "Hamilton, Township of" (§10). | Add a derived `municipality_display`: take the text before the first comma, then merge "Hamilton, Township of" into "Hamilton". The filter and the "keep selection when the year changes" logic both use this field. |
| D6 | **Special-purpose schools** are inside the G9 population: Adult (13 in 2024-25), Alternative (46), Online (10), provincial schools for Deaf/Blind students (8), and Continuing Education (1). | Keep them, since the brief says "secondary schools offering Grade 9", and show `school_special_condition_code` in the details panel. **The group decides** whether to drop Adult, Online and Continuing Education, which a Grade 9 family can't usually choose. |
| D7 | **Default municipality.** No "Toronto" value exists in 2024-25. | Default to "Toronto" after D5 normalisation (156 G9 schools in 2024-25). |

---

## 1. Schema

- **Rows:** 39,072. **Columns:** 36.
- **Unit:** one row is one school in one record year. There are no duplicate `(school_number, year)` pairs.
- **Encoding:** UTF-8, with French accents. The 2019-20 file drops accents ("ESAC Mere-Teresa"), so names differ between years.
- All values are quoted strings, and missing values appear as the literal text `NA`. Read the file as character first, then convert, so codes like `SP` are not silently lost.

| Column | Inferred type | Literal `NA` (all rows) | Notes |
|---|---|---|---|
| `year` | char | 0 | "2017-2018" … "2024-2025" |
| `board_number` | char | 0 | 85 distinct |
| `board_name` | char | 0 | 93 distinct (renames over time) |
| `board_type` | char | 0 | e.g. "Pub Dist Sch Brd (E/F)" |
| `school_number` | char | 0 | **School ID**, 6 digits with leading zeros. 5,106 distinct |
| `school_name` | char | 0 | 5,369 distinct, because names change across years |
| `school_type` | char | 0 | Public / Catholic / Provincial / Hospital / Protestant Separate |
| `school_special_condition_code` | char | 0 | "Not applicable", Alternative, Adult, Online School, … |
| `school_level` | char | 0 | Elementary / Secondary |
| `school_language` | char | 1 | English / French |
| `grade_range` | char | 0 | e.g. "9-12", "JK-8" |
| `street` | char | 144 | |
| `municipality` | char | 192 | Format changes in 2021-22 (§10) |
| `city` | char | 143 | Postal city, e.g. "Stoney Creek" |
| `postal_code` | char | 143 | |
| `enrolment` | char (numeric + `SP`) | 234 | Total school enrolment |
| `latitude`, `longitude` | numeric | 177 | |
| `percentage_of_students_whose_first_language_is_not_english` … `_identified_as_gifted` (6 columns) | numeric | 1,526 | Demographics. Not used by the design |
| `percentage_of_grade_3_…` / `grade_6_…` (6 columns) | numeric | ~12–13k | Elementary only. Always `NA` for G9 secondary |
| `percentage_of_grade_9_students_achieving_the_provincial_standard_in_academic_mathematics` | numeric | 36,194 | 2017-18 to 2020-21 only |
| `percentage_of_grade_9_students_achieving_the_provincial_standard_in_applied_mathematics` | numeric | 36,349 | 2017-18 to 2020-21 only |
| `percentage_of_students_that_passed_the_grade_10_osslt_on_their_first_attempt` | numeric | 33,081 | All years |
| `percentage_of_school_aged_children_who_live_in_low_income_households` | numeric | 1,526 | Not used |
| `percentage_of_students_whose_parents_have_no_degree_diploma_or_certificate` | numeric | 1,526 | Not used |
| `percentage_of_grade_9_students_achieving_the_provincial_standard_in_mathematics` | numeric | 36,145 | 2021-22 to 2024-25 only (destreamed) |

"Numeric" means every non-`NA` value parses as a number. No blanks (`""`) occur anywhere.

## 2. Identifier and record year

- **School ID:** `school_number`. It is unique on its own: `board_number + school_number` gives the same 5,106 IDs.
- **Record year:** `year`, eight school years:

  | Year | 2017-18 | 2018-19 | 2019-20 | 2020-21 | 2021-22 | 2022-23 | 2023-24 | 2024-25 |
  |---|---|---|---|---|---|---|---|---|
  | All rows | 4,876 | 4,853 | 4,889 | 4,855 | 4,853 | 4,856 | 4,943 | 4,947 |
  | G9 secondary | 904 | 887 | 897 | 878 | 879 | 882 | 908 | 909 |

- **Distinct G9 secondary schools across all years:** 958. Of these, 853 appear in all eight years.
- Counts in the app must be distinct `school_number` within the selected year.
- **Names:** 177 G9 schools have more than one name across years. These are renames and the 2019-20 accent stripping. Display the name from the record year being viewed.

## 3. Field mapping

| Design need | Column(s) | Notes |
|---|---|---|
| Municipality filter | `municipality` → derived `municipality_display` | See §10 and D5. 197 municipalities have G9 schools in 2024-25 |
| School type filter | `school_type` | G9 secondary values in 2024-25: Public 607, Catholic 293, Provincial 9 |
| Language filter | `school_language` | English 791, French 117 in 2024-25. One `NA` (the TVO/ILC Continuing Education row) |
| School level | `school_level` | |
| Grades offered | `grade_range` | Always "9-12" for G9 secondary, apart from 2 rows (§5) |
| Board | `board_name` (`board_number` as key) | |
| Address | `street`, `city`, `postal_code` | `city` is the postal community, e.g. "Ancaster", and can differ from `municipality` |
| Enrolment | `enrolment` | Total school enrolment, all grades (§6) |
| Latitude / longitude | `latitude`, `longitude` | §4 |
| Grade 9 math | three columns (§7) | |
| Grade 10 literacy | `percentage_of_students_that_passed_the_grade_10_osslt_on_their_first_attempt` | |

## 4. Coordinates

- Latitude/longitude columns **exist**.
- **Valid coordinates for G9 secondary:** 7,083 of 7,144 rows (99.1%). "Valid" means numeric and inside a generous Ontario bounding box. No numeric value falls outside the box.
- **By year:** 96.1% (2017-18), 98.1%, 99.4%, 99.9%, 100%, 100%, 99.9%, 99.8% (2024-25).
- Missing coordinates are the literal `NA`. These schools get no marker plus the "location unavailable" note.
- **Co-located schools:** in 2024-25, 20 G9 schools share their exact coordinates with another school. Examples: Sir James Whitney and Sagonaska in Belleville; Robarts and Amethyst in London. Their markers will sit exactly on top of each other. We must not move them to fake positions. Options: keep the overlap and let the list handle selection, or show one marker whose popup lists both schools. **Decide in Stage 3.**

## 5. Identifying "secondary school offering Grade 9"

```
school_level == "Secondary" AND grade_range covers 9
```

`grade_range` always has the form `<low>-<high>` or a single grade, using JK/K/1–12. The cross-tab below shows the rule is clean:

| `school_level` | offers Grade 9 | does not |
|---|---|---|
| Elementary | 0 | 31,918 |
| Secondary | 7,144 | 10 (all "11-12") |

- No elementary row includes Grade 9, so `grade_range` alone would give the same result. Keep both conditions for clarity.
- The G9 secondary set is "9-12" (7,142 rows) plus "9" (2 rows). The two "9" rows are 2017-18 "Junior High School" schools with `municipality = NA`, so they can't appear under any municipality filter.
- The ten "11-12" Secondary rows are excluded.

## 6. Missing values and non-numeric codes

Across every percentage column, `enrolment`, `latitude` and `longitude`, only **two non-numeric codes** occur:

| Code | Count (all rows) | Where |
|---|---|---|
| `NA` | 230,101 | Every column listed. Literal text `NA`, never blank |
| `SP` | 1,292 | **`enrolment` only.** 155–170 rows per year; 544 G9 secondary rows |

There is no `N/A`, `N/D`, blank, or any other code.

**Enrolment (G9 secondary):**
- 6,528 numeric values, 544 `SP`, 72 `NA`.
- Every numeric value is a multiple of 5. The minimum is 50 and the maximum 2,695.
- My reading, which is an inference and not documented in the file: values are **rounded to the nearest 5**, and `SP` means **suppressed** for small enrolments.
- `SP` rows are often special-purpose schools (Alternative 133, Deaf/Demonstration 44, Adult 24), but 328 are ordinary schools. 68 `SP` rows still have an OSSLT value.
- **Proposed display:** `SP` → "Enrolment unavailable (suppressed in source)"; `NA` → "Enrolment unavailable". Both are excluded from the 2b dot plot and counted in the "N excluded" note. The 1c bar is empty and the printed value reads "unavailable".

**Assessment columns:** the only missing code is `NA`. The file gives no reason for it. The statuses the data can honestly support:

| Case | Proposed `status` |
|---|---|
| Academic or Applied math in 2021-22 or later | "Not applicable (destreamed math from 2021-22)" |
| Combined math before 2021-22 | "Not applicable (separate Academic/Applied results before 2021-22)" |
| Any other `NA` | "Not reported in source data" |
| Numeric | "Reported" |

Each assessment variable should be stored as a `value` (numeric or `NA`) plus a `status` (text). A missing value must never be turned into 0.

**Genuine zeros exist** and are kept as 0, for example `applied_math = 0` in 2–4 rows per year. Zeros are rare, so treat them as real values.

## 7. Assessment columns

| Measure | Column | Years with values | G9 rows with a number per year |
|---|---|---|---|
| Grade 9 math, Academic | `percentage_of_grade_9_students_achieving_the_provincial_standard_in_academic_mathematics` | 2017-18 to 2020-21 | 715–728 |
| Grade 9 math, Applied | `percentage_of_grade_9_students_achieving_the_provincial_standard_in_applied_mathematics` | 2017-18 to 2020-21 | 674–692 |
| Grade 9 math, destreamed | `percentage_of_grade_9_students_achieving_the_provincial_standard_in_mathematics` | 2021-22 to 2024-25 | 692–747 |
| Grade 10 OSSLT, first attempt | `percentage_of_students_that_passed_the_grade_10_osslt_on_their_first_attempt` | all 8 years | 745–752 |

- **Before 2021-22 there are separate Academic and Applied columns** and no combined math value. The two programmes have very different levels: median Academic is 85% and median Applied is 46%. Averaging them would be meaningless, and so would joining them to the post-2021 series. I have not merged anything; see D2.
- The math columns never overlap: no school-year has both an Academic/Applied value and a combined value. The column switch happens exactly at 2021-22.

## 8. Mixed percentage / proportion scale (data error)

Some cells hold proportions instead of percentages. For example, a 2023-24 row has math 0.44 where the true figure is 44%.

Cells changed by the proposed rule, by year and measure (G9 secondary):

| Record year | Math (destreamed) | OSSLT | Academic | Applied | Where |
|---|---|---|---|---|---|
| 2017-18, 2018-19, 2020-21, 2024-25 | 0 | 0 | 0 | 0 | – |
| 2019-20 | – | 17 | 15 | 6 | French-language boards, plus one York Region DSB school |
| 2021-22 | 53 | 59 | – | – | French-language boards. Sometimes mixed with percentages inside the same board |
| 2022-23 | 58 | 60 | – | – | French-language boards |
| **2023-24** | **741** | **750** | – | – | **Almost every board.** The demographic columns are affected too (792 of 908 rows) |
| **Total** | | | | | **1,759 cells** |

**Why a whole-row or whole-board rule fails:**
- 134 rows mix proportions and percentages across their columns.
- Two 2023-24 schools have `math = 100` alongside `osslt = 1`; both mean 100%.

**Proposed rule (D1), applied cell by cell to each percentage column:**
1. A non-integer value strictly between 0 and 1 → multiply by 100 and round.
2. A value of exactly `1` → treat as 100% if the same (year, board, column) group contains proportion-style values; otherwise keep it as 1%. This affects 23 cells: OSSLT 22, Academic 1.
3. Values of 0 or greater than 1 → unchanged.
4. Record `scale_corrected = TRUE` on every changed cell, so the fix can be audited.

**Validation:**
- The 2019-20 file repeats the 2018-19 results (§9).
- Before the rescale, 2018-19 → 2019-20 matched for 98–99% of schools. After it, the match is **100%** for Academic, Applied and OSSLT. The rescaled cells, including the `1` → 100% cases, reproduce the 2018-19 percentages exactly.

## 9. Reference period and carried-forward values

**Share of schools with the identical value as the previous record year.** G9 secondary only, schools with a number in both years, computed after the §8 rescale:

| Transition | Academic | Applied | OSSLT | Math (destreamed) | Enrolment (baseline) |
|---|---|---|---|---|---|
| 2017-18 → 2018-19 | 6% | 4% | 9% | – | 7% |
| **2018-19 → 2019-20** | **100%** | **100%** | **100%** | – | 7% |
| **2019-20 → 2020-21** | **100%** | **100%** | **100%** | – | 6% |
| 2020-21 → 2021-22 | – | – | 5% | – | 5% |
| 2021-22 → 2022-23 | – | – | 7% | 5% | 8% |
| 2022-23 → 2023-24 | – | – | 9% | 7% | 7% |
| 2023-24 → 2024-25 | – | – | 10% | 5% | 6% |

Without the rescale, the carried years match for only 98–99% of schools, and the 2023-24 comparisons are distorted. The `R/inspect_data.R` output shows the raw, unrescaled figures.

**What this shows:**
- Record years **2018-19, 2019-20 and 2020-21 carry exactly one set of EQAO results**. This matches the COVID-19 suspension of EQAO testing in 2019-20 and 2020-21.
- Every other transition looks like fresh data. The 4–10% identical rate is about what you'd expect by chance with integer percentages, and enrolment shows the same rate.

**What the data cannot tell us:** whether a record year's EQAO value comes from the same school year or the year before. The brief says the 2019-20 file reports 2018-19 EQAO data. That fits the 2018-19 file holding 2018-19 results (record year = assessment year), with 2019-20 and 2020-21 carrying them forward. It's equally consistent with an older period being carried. Confirm this with the ministry's data dictionary or the dataset's notes.

**Effect on 2f**, assuming D2 and D3 are accepted:

| Series | Distinct periods | Trend? |
|---|---|---|
| Math (destreamed) | 2021-22, 2022-23, 2023-24, 2024-25 → 4 periods | Yes |
| Math pre-2021 (Academic / Applied) | 2017-18, 2018-19 (×3) → 2 periods each | Not drawn; not comparable with the post-2021 series |
| OSSLT | 2017-18, 2018-19 period, 2021-22 … 2024-25 → 6 periods | Yes, with 2019-20 and 2020-21 shaded "No new assessment" and the line broken there |

## 10. Municipality naming

**The format changes in 2021-22:**
- 2017-18 to 2020-21: bare names, e.g. "Toronto", "Ottawa", "Brant County".
- 2021-22 onward: "Toronto, City of", "Ottawa, City of", "Brant, County of".
- Some suffixes are truncated: "Township o", "Municipa", "Twp.".
- About 15 values have no comma, e.g. "Norfolk County", "LaSalle".
- As a result, 880 of 958 schools change `municipality` text across years.

**Hamilton is mislabelled:**
- From 2021-22, 22 of the 25 Hamilton G9 schools are labelled "Hamilton, Township of". The other 3 are "Hamilton, City of".
- Their coordinates (≈ 43.2 N, 79.9 W) and their cities (Ancaster, Dundas, Stoney Creek, Waterdown, Hamilton) all place them in the **City of Hamilton**. The real Hamilton Township is in Northumberland County, near Cobourg.
- Without a fix, choosing Hamilton in the latest year would show only 3 schools.

**Other renames between eras:**
- Bradford-West Gwillimbury → Bradford West Gwillimbury
- Whitchurch - Stouffville → Whitchurch-Stouffville
- Brant County → Brant
- Prince Edward County → Prince Edward
- Cavan-Millbrook-North Monaghan → Cavan Monaghan

**Missing municipality:** 61 G9 secondary rows have `municipality = NA`, 34 of them in 2017-18 and 1 in 2024-25. These schools can't appear under any municipality filter. I'm not filling them in from `city`; flag only.

**Proposal (D5):**
- `municipality_display` = the text before the first comma, trimmed.
- "Hamilton, Township of" → "Hamilton".
- Small manual map for the renames above, so that "keep selection when the year changes" works.
- Stage 3 must check the final mapping for collisions. With this rule, the only collision found is Hamilton.

## 11. Data gaps (the design needs these; the data doesn't have them)

| Design element | Gap | Planned handling |
|---|---|---|
| 2c/2d missing-value status text | No reason codes (D4) | Show "N/A — Not reported in source data" or "N/A — Not applicable (…)" |
| 2c Grade 9 math before 2021-22 | No single math value (D2) | Show Academic and Applied separately, or the group decides otherwise |
| Assessment reference year | Not stated in the file (§9) | Label with the record year plus a caveat until confirmed |
| Exact enrolment | Rounded to 5; small schools suppressed | Show as given and note the rounding in the README |
| Grade 9 cohort size | Only total enrolment per school | Use total enrolment, as the design already specifies |
| School website, admissions, programmes | Not in the data | Out of scope. The footer already points users to the board |
| Distinct markers for co-located schools | Identical coordinates (§4) | Decide in Stage 3; never offset coordinates |
| "Grades offered" variety | Always "9-12" | Show as is |

## 12. Other files in `data/`

`data/` also holds board-level enrolment files and Ontario Works / ODSP social-assistance files:
- `ont-school-enrlmnt-*.csv`
- `ont-sa-characteristic-*.csv`

They have no school ID and the brief doesn't use them, so they aren't used and aren't committed. Only `ont-school-demo-info.csv` is tracked.
