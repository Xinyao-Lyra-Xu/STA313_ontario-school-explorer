# Review of the December 5–6 post-submission updates

Reviewed on December 6, 2026. The website was submitted on December 2.
Submission reference: `a7ccb64`. Fetched main: `4650d32`.

## Scope and evidence

The scope is ordinary commits whose Git **Author** is
`zhiqiwang87-eng <zhiqiwang87@gmail.com>` on December 5–6 in
`America/Toronto` (UTC−05:00 on these dates). It is not based on the merge
author, committer, GitHub contributor totals, or commit title alone.
All 17 ordinary commits introduced by these four merges meet that rule.
Each merge was compared with its first parent, as well as with `a7ccb64`.
There are no other ordinary commits between `a7ccb64` and this fetched main;
no out-of-scope product change in that interval needs a selective exception.

Actual first-parent merge order:

| PR | Merge | First parent | Ordinary commits introduced |
| --- | --- | --- | --- |
| #26 | `6533621` | `a7ccb64` | `5d6755e` |
| #25 | `7dbbe4a` | `6533621` | `d03d73d`, `af8bffa`, `16eb882`, `79ee166`, `7b79a71`, `4963eab`, `38259bc`, `81d590b`, `b25c8bc` |
| #27 | `2ea5b42` | `7dbbe4a` | `d894990`, `505dfbc`, `674a585`, `7945d56` |
| #28 | `4650d32` | `2ea5b42` | `a57b3ca`, `53ba0a5`, `0fec634` |

In particular, the six same-title/file-split commits specified in the request
were introduced by **#25**, not #26. The two branches originated independently
from the submission reference; authored order and merge order are different.

## Findings by final behavior

These changes are removed to restore the submitted product boundary. That is
not a finding that all post-submission work is redundant or defective.
Useful wording, accessibility and comparability improvements below are real
changes, but were not part of the website submitted on December 2. No product
exception is retained in this rollback; the existing source caveats are restored
with the original product. The test exceptions are described separately below.

### #26 — `6533621` / `5d6755e`

| Change | Classification and evidence |
| --- | --- |
| Empty-name-search recovery | **New post-submission behavior.** `R/server_explore.R` introduces a search-specific empty state and Clear search action; `www/explore.js` clears only `school_query`. City, year, type, language and selected schools are preserved. The submitted empty state offered Reset filters. Manually editing the submitted search field back to empty already worked; the one-click recovery action was new. |
| Profile marker numbers | **New presentation of existing identities.** `R/charts.R` changes profile traces from markers to markers+text and marker diameter 12→24px. Existing colour, shape, selection order and comparison values predate this change. This does not introduce school comparison itself. |
| Position guidance | **Additional explanation of existing semantics.** Adds the same position/rank warning to every measure and to the exact-table caption. #27 later replaces the repeated per-measure warning with one profile-view warning. |
| Print question columns | **New layout adjustment to an existing print feature.** Adds `--print-school-count` and changes the fixed three-column question grid to match two or three selected schools. The old table, question generation and print route already exist at `a7ccb64`. |

### #25 — `7dbbe4a`

| Change | Classification and evidence |
| --- | --- |
| School-type entry points | **UI consolidation, not a new filtering algorithm.** `d03d73d` removes `list_type`; the accompanying JavaScript removes its two-way synchronization with `f_type`. The submitted left and right controls already shared one filter state, including nearby candidates and server-side rejection of stale Public selections under Catholic. Restore both synchronized controls and their existing tests. `af8bffa` only updates tests to the single-control design. |
| Search recovery | **No additional recovery implementation in this merge diff.** The Clear search action was already introduced by #26 and remains unchanged by #25. |
| Discovery/view wording | **Post-submission clarification of existing behavior.** `d03d73d` changes “realistic options” to “nearby”, qualifies app-created scores versus the existing external Fraser ranking, moves independent-scale guidance into the profile view, and adds table-specific missing-value guidance. The map, table and Fraser panel predate these edits. |
| Enrolment sparkline accessibility | **Specific wording correction.** `d03d73d` clarifies that the spoken min/max are the range of reported values, rather than implying chronological endpoints. The numeric series and rendering are unchanged. |
| Context preview | **Independent accessibility/layout effect.** `16eb882` converts an existing preview's spans into a table with column and row headers. `38259bc` supplies full-width/fixed-layout/wrapping CSS for that same preview; it does not add another analysis module. |
| Literacy and language reference semantics | **Real visual comparability correction, not a new data analysis.** `79ee166` stops drawing the Ontario literacy benchmark because school first-attempt and provincial first-time-eligible denominators differ; it also distinguishes French/English mathematics reference strokes. `7b79a71` supplies the corresponding row labels/caveat and `4963eab` updates the shared legend. These three file edits implement one coordinated reference-display adjustment. The source data and denominator caveats already exist at the submission reference; this rollback restores that display and its warnings. |
| Profile marker identities | **Overlapping work later superseded.** `79ee166` also introduces 22px markers with 11px numbers on its branch. #26 independently introduced 24px/12px; `b25c8bc` aligns to #26, so the #25 first-parent diff adds no further marker-sizing change. |
| Similarity explanations | **More visible explanation of existing analysis.** `7b79a71` repeats the existing eight-input/baseline/mixed-language method closer to the results. It changes no distances, candidates or missing-input exclusions. |
| Portable print labels | **New presentation within existing print.** `7b79a71` adds unit and period beneath each printed measure label; no new comparison computation. |
| English-based background indicators | **Independent contextual clarification.** `81d590b` explains that English-relative indicators remain English-relative at French-language schools and do not measure proficiency/support need. It changes no indicator values or definitions. |

`16eb882`, `79ee166`, `7b79a71`, `4963eab` were authored at
16:43:02, 16:43:03, 16:43:05 and 16:43:06 on December 5, respectively,
with the same title and one file each. They are a four-file batch covering
several effects above, not four separate comparison systems. `38259bc` and
`81d590b` were authored at 16:46:24 and 16:46:26 with another shared title:
the former completes preview layout, while the latter independently clarifies
background-indicator interpretation. Those facts explain commit counts, not
whether the work has value.

### #27 — `2ea5b42`

| Change | Classification and evidence |
| --- | --- |
| Repeated position text | **Repair of #26's repeated explanation.** `d894990` removes the warning from each measure and appends one equivalent warning to #25's profile-view hint. This supersedes that portion of #26, not an independent new analytical feature. |
| Similarity-distance text | **New visible explanation of existing distances.** `d894990` explains smaller means more similar and distances are not kilometres or comparable across city-years. No calculation changes. |
| Marker separation | **Repair of the enlarged-marker presentation in #25/#26.** `674a585` changes plot height 140→180px. It does not alter the numerical y-lane formula or comparison values. `7945d56` tests actual rendered lane separation. Restore the original 12px markers and 140px plots together. |
| Browser regressions | **Real test coverage.** `d894990` adds marker/readability, literacy-reference and Clear search checks; `505dfbc` strengthens recovery with non-default filters and a selected school. Retain the applicable context-preservation and actual-pixel-spacing checks, adapted to the submitted search field and marker size. Remove assertions that require the reverted one-click action, 24px text markers or omitted literacy benchmark. Existing comparison/identity/filter coverage remains. |

### #28 — `4650d32`

| Change | Classification and evidence |
| --- | --- |
| Pairwise differences | **Actual post-submission functional extension.** `a57b3ca` adds `compare_pair_differences()` and difference-related questions. `53ba0a5` guards assessment language/period, missing endpoints, displayed precision and equal values; these are meaningful safeguards for that new feature. The calculations are real, even where the original plots/table already show both input values. |
| Integrated rows and printing | **Integration of that extension into existing modules.** `0fec634` places linked pair identities, gap text and questions beneath profile/exact-table measures and into print. It is not the creation of school comparison, open-house questions or printing: `compare_school_questions()`, `compare_questions_ui()` and `compare_print_ui()` all exist at `a7ccb64`. Restore those functions and the existing print route while removing only the later extension. |
| How-to wording | **Post-submission guidance change.** Adds admission confirmation and corrects the stated detail-card location from below the map to on the map. It introduces no detail-card/admission functionality. Reverted with this merge to keep the submitted product unchanged. |
| Pair-difference tests | Remove `scripts/tests/test_pair_differences.R` with the feature it exclusively tests. Original questions and printing receive explicit browser regression coverage instead. |

## Rollback and retained work

From fetched `origin/main` (`4650d32`), create
`codex/revert-post-submission-updates` and apply four ordinary merge reverts:

1. `git revert -m 1 4650d32` → `8fa27e9` (#28).
2. `git revert -m 1 2ea5b42` → `278512b` (#27).
3. `git revert -m 1 7dbbe4a` → `bf4e814` (#25).
4. `git revert -m 1 6533621` → `b7d503e` (#26).

No conflicts or history rewriting were needed. All submission-era product
files, data and README match `a7ccb64`; only this audit and development tests
are added beyond that reference. All earlier commits remain ancestors,
including `8f560c0` (December 1, third-school replacement Undo), this author's
other pre-submission contributions, and other contributors' work. This is a
content rollback, not deletion or reassignment of authorship.

Retained/adapted #27 tests exercise the still-valid search-context and
marker-separation behavior. Additional regressions verify Undo after navigation,
the original four open-house questions per selected school, the print button,
and real two-/three-school print PDFs. All original submission-era tests remain.

## Validation

Final verification covers all 259 checks in the full runner. There are no
unresolved product/test failures. Commands and follow-up evidence:

```powershell
Rscript scripts/run_tests.R --only=data,explore,compare courses/module_c_review/post_submission_revert
Rscript scripts/run_tests.R --only=explore courses/module_c_review/post_submission_revert_explore_final
```

| Area | Result |
| --- | --- |
| Data contract and missing-reason metadata | 40/40 passed in the full run; shared design-token check also passed. No source data changed. |
| Explore final run | 130/130 passed (128 Explore checks plus shared design-token and application-log checks): type/language/year/city, synchronized type controls, nearby restrictions, non-default search context, selection, navigation, mobile layout. |
| Compare | All 89 checks verified: 83 passed in the full run; the six open-house/print checks passed in a focused final browser rerun. This includes actual marker separation, exact values, missingness, school replacement and Undo after navigation. |
| Focused open-house/print final run | 8/8 passed: six open-house/print checks, design tokens and application log. Two and three schools retain eight measures and original question cards; the actual print button invokes browser printing. |
| Printed artifacts | Two- and three-school PDFs generated, both one A4 page. Both pages rendered and visually inspected: complete school names, values, four questions per school and source/denominator caveats; no clipping. The submitted fixed-three-column question layout remains, including the unused third column for two schools. |
| Application logs | No warnings or errors during full walkthrough, final Explore run or final print check. |
| Git checks | `git diff --check` passed; `git diff a7ccb64 -- R www app.R data README.md` is empty; `8f560c0` remains an ancestor. |

For transparency, the initial full run reported 256 passed / 3 failed. One was
an already-stale pre-submission A1 assertion demanding “does not rank” although
the actual submitted how-to distinguishes profiles from third-party ratings;
the updated assertion passed in the full Explore rerun. The other two were new
print assertions testing jQuery `:visible` on Shiny's `display: contents` output
wrapper. Its lack of a box is not missing printed content. Testing actual print
media/container styles plus the existing table/cards and generated PDFs fixed
those assertions; both passed in the focused rerun. No product changes were
made to make these checks pass.

Test outputs are local ignored review evidence, not deployment assets.
The rollback is submitted for team review only. Do not merge automatically or
redeploy shinyapps.io as part of this change.
