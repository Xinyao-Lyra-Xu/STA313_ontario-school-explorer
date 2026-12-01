# Published school-rating comparison

The 1 December 2026 user/team request replaces the three historical Compare cards with one published-source comparison. It supersedes the earlier prohibition on rankings for this panel only. Explore, the local profile matrix, the improved exact table, similarity and open-house questions retain their existing behavior.

## Source and dates

- Publisher: Fraser Institute, *Report Card on Ontario's Secondary Schools 2025*.
- Source: https://www.compareschoolrankings.org/pdf/ontario-secondary-school-rankings-2025.pdf
- Results year: **2023–2024**, not 2024–2025 and not the publication year.
- Retrieved: 1 December 2026. The CSV records the source PDF's SHA-256 and PDF page for every row.
- 747 published entries, including independent schools. Not all Ontario schools are covered.
- This is a third-party academic rating, not a Ministry ranking, overall school-quality measure or admission recommendation.
- Publisher material is not represented as Ontario open-government data. No open-data licence is asserted for the Fraser source; the CSV contains factual table fields and provenance, and the publisher PDF is linked rather than bundled.

## Rebuild and matching

Download the PDF separately, install the development-only Python dependency `pdfplumber`, then run:

```sh
python scripts/build_fraser_rankings.py /path/to/report.pdf
```

The script extracts the two ranking-table columns on PDF pages 12–19. It requires exactly 747 unique name/city entries, values in the expected table cells, and agreement between every source rank and the competition rank of the published rating. Original Ontario ranks and genuine zero ratings are preserved.

The ministry match uses the **2023–24** secondary-school records, the existing municipality crosswalk, normalised names and source cities. It permits only a unique name/city match or an explicit reviewed alias in `data/fraser_name_matches.csv`; it does not auto-accept fuzzy suggestions. Conflicting many-to-one matches are left unresolved. School IDs remain strings so leading zeroes survive.

Current extraction: **590** entries matched to ministry IDs; **157** unresolved or absent from that ministry file. These 157 must not be described as all private, all excluded or all ineligible. The UI distinguishes an unverified identity from evidence of exclusion. The CSV retains all 747 rows, including unresolved entries, for the complete published Ontario background.

## Comparison populations

**Ontario report:** all 747 source entries; retain original report rank. Map filters, language settings and the shortlist cannot change these ranks. Independent schools remain in the report denominator even though they are not in the app's school-selection population.

**Matched schools in this municipality:** report entries matched to eligible project schools in that municipality in **2023–24**. Use the existing Grade-9-secondary/special-condition eligibility rules via `data$schools`. Compute rank from the published rating using competition ties (1, 1, 3). This is explicitly a matched subset, not every local secondary school. Show matched count out of all eligible local project schools and retain the original Ontario rank in each selected school's accessible description.

The published snapshot stays fixed when Explore's record year changes. Do not silently relabel it or substitute another year. A school without a verified match stays visible with no numeric marker and no rank. A missing CSV produces an explicit source-unavailable state.

## Visual and interaction

One full-width horizontal 0–10 rating scale, grey report context, and separate lanes for the selected schools. Full school names, rating and rank are directly labelled. Identity colour, shape and selection-order number remain categorical. Linked hover and selected-header keyboard focus follow existing school IDs. There is no separate visible school key or Fraser table. A visually clipped semantic list retains exact rating, Ontario rank, local rank when applicable, status and results period; each existing selected-header item references its school entry with `aria-describedby`. The hidden list adds no Tab stops. The separate profile Exact table remains available.

## Preview and verification

![Published comparison preview](fraser_comparison_preview.png)

Validation on 1 December 2026: Compare 76/76 and Data/Explore 151/151 in separate runs (R 4.5.3; Chrome for Testing 134). Both app logs were free of warnings/errors. Screenshots were reviewed at desktop size; automated overflow/font checks include 1440, 1366 and 390px. The wholly empty chart also builds without warnings.

## Alternatives considered

| Candidate | Parent task / possible visual | Decision |
|---|---|---|
| Ontario SHSM program list: https://data.ontario.ca/dataset/specialist-high-skills-major-shsm-program-list | School-by-sector matrix: which schools offer an area of interest? | Strong alternative; `data/shsm.csv` is already in the repo. Confirm program/entry year; absence from list is not proof of no program. |
| TDSB specialized programs: https://www.tdsb.on.ca/cpao/Central-Program-Admissions-Office/Specialized-Programs | Program/admission comparison for arts, IB and other pathways. | Official directory, not a verified province-wide downloadable dataset; requires curated school-level records and explicit TDSB-only coverage. |
| Toronto TTC routes/schedules: https://open.toronto.ca/dataset/ttc-routes-and-schedules/ | School access by nearby stops/routes. | Downloadable transport data, but Toronto-only and greater scope. Stop distance is not a journey-time estimate. Deferred. |

## Audit of the preceding merges

- PR #16 (`dc991ec`): changed `R/charts.R`, `R/server_compare.R`, `R/ui_compare.R`, not an image-only update. It replaced historical outputs and removed the `math_story` entry point while retaining the server-side explainer.
- PR #17 (`c7454a3`): changed `R/components_compare.R` and `www/compare.css`, not an image-only update. Its exact-table markup and styles are retained.
- This update restores the math-explainer entry point within the profile panel and updates the introductory sentence to distinguish profiles from the new third-party rating. Historical helper functions remain available for the explainer and regression tests, but the three historical cards are intentionally absent.
- Regression checks that targeted deleted `trend_*` DOM nodes now test the published comparison's period, population, fixed scale, identity and scope switching. The original profile, similarity, navigation, missing-value and historical-stream checks remain.
