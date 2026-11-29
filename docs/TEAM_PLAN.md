# Ontario School Explorer：最终版分工与 Agent Prompts

> 最后更新：2026-11-29。审核人：Xinyao（B 组）。Step 0 已合并（PR #4），Module A 数据已合并（PR #6）。
> **最终结构已定稿：开始页（三个问题）→ Q1 Explore → Q2·Q3 Compare，详见 `docs/DESIGN_DIRECTION.md` §00。** 概念实验室（公开）：<https://xinyao-xu.shinyapps.io/ontario-school-lab/>。
> 用法：先读第 1–6 节，认领模块并确认第 6 节的决定，然后把第 8 节的 prompt 交给你自己的 agent。
> **视觉和交互标准见 `docs/DESIGN_DIRECTION.md`**（2026-11-28 新增，对标案例、配色验证结果、版式、优先级）。两者冲突时以 DESIGN_DIRECTION 为准。

---

## 1. 为什么要大改

- 当前版本已上线：<https://xinyao-xu.shinyapps.io/ontario-school-explorer/>，基本照 mock design 实现，测试全部通过。
- **mock design 得分 10.5/12。** 扣分全部在设计质量上，以下几项各扣 0.25：
  - Illustrations：Encoding、Interactions、Communication、Originality
  - Description：Visual design、Interaction
  
  当前 app 是照这份 mockup 做的，原样提交的话，同样的几项很可能继续扣分。
- **Final product 评分（15 分）**里，设计质量占 10 分：编码是否有意义、分析能力是否丰富、每个交互是否对应用户任务、是否超越默认图表的创意、是否满足受众需求。执行占 4 分：统一、精致、交互融入设计、自解释（从哪里开始、能做什么、怎么导航）。Contribution 占 1 分。
- 项目页"strongly encourage"使用外部数据。
- **截止日期：2026-12-07（周一）**：final product 链接、10 分钟 demo video、contribution.pdf，以及每个人的 reflection 和 contribution。

## 2. 升级后的三个核心问题

受众：安省 Grade 8 学生的家长或监护人，正在选高中。

| # | 问题 | 解决的痛点 |
|---|---|---|
| Q1 | **哪些学校是我们的现实选项？**（离家距离、属于哪个教育局、开了哪些专业项目） | 不知道哪些学校真的能去、适合去 |
| Q2 | **每所学校是什么样的学校？**（规模、增长或收缩、学生群体，放在全市背景里看） | 只看成绩无法了解学校 |
| Q3 | **学业结果放在本地和全省背景下怎么样，是否稳定？** | 一个百分比本身没有参照，读不出意义 |

app 的开始页直接列出这三个问题；**Q1 在 Explore 回答，Q2 和 Q3 在 Compare 回答**，每个部分的标题都带对应的 Q 徽章。Compare 最后给出"下一步"：相似学校入口和可打印的"开放日要问的问题"清单。全程**不排名、不推荐**。

## 3. 模块与认领

| 模块 | 负责的问题 | 主要内容 | 对应 rubric | 认领人 |
|---|---|---|---|---|
| **Step 0 地基** | — | 把代码按模块拆开，建立共享配色 token 和测试框架。**已完成，2026-11-28 合并（PR #4）** | 统一、可协作 | Xinyao |
| **开始页** | 三个问题 | 三张问题卡片（随城市变化的真实例子）、"不评分不排名"说明、"Start with question 1" | 自解释、受众价值 | Xinyao（集成） |
| **A 数据与背景层** | 为 Q1–Q3 供数 | 学生群体 8 列；每校历年规模；本地分布；EQAO 全省参考值；**老师给的另两个文件：教育局 9–12 年级注册人数、全省课程注册人数**；SHSM；联系方式；教育局边界 GeoJSON。**已交付，2026-11-28 合并（PR #6）** | 分析深度、外部数据、严谨 | Yiheng |
| **B Explore 页重构** | **Q1** | 新布局、悬停卡片、"我家"距离、身份色、按属性着色（含变化类 + 播放年份）**（PR 1 / 1b 已完成，待合并）**；下一步 PR 2：**邻里探针**、SHSM 标签和筛选、联系方式、教育局背景、边界图层、换用 A 的学生群体数据、Q1 徽章 | 交互、自解释、创意 | Xinyao |
| **C Compare 页重构** | **Q2、Q3** | 身份色；"学校画像矩阵"主视觉（含全省参考）；趋势小多图 + "为什么从 2021–22 开始"讲解链接；**下一步**：相似学校入口、开放日问题清单和打印版；Q2·Q3 徽章 | 创意、编码、受众价值 | ______ |
| 视频 | — | 10 分钟 demo，结构按 video rubric 的 4 部分 | Demo video 10% | ______ |

## 4. 文件归属（Step 0 完成后生效）

每个人**只改自己模块的文件**。需要改别人的文件时，写进自己的报告，由对方或集成方来改。

| 归属 | 文件 |
|---|---|
| 集成（审核人 Xinyao） | `app.R`, `R/server.R`, `R/theme.R`, `R/components_shared.R`, `www/base.css`, `www/shared.js`, `scripts/run_tests.R` |
| A 数据 | `R/data_processing.R`, `R/data_external.R`, `data/`, `scripts/build_*.R`, `scripts/tests/test_data.R`, `docs/DATA_NOTES.md` |
| B Explore | `R/ui_explore.R`, `R/server_explore.R`, `R/components_explore.R`, `www/explore.css`, `www/explore.js`, `scripts/tests/test_explore.R` |
| C Compare | `R/ui_compare.R`, `R/server_compare.R`, `R/components_compare.R`, `R/charts.R`, `www/compare.css`, `www/compare.js`, `scripts/tests/test_compare.R` |
| 共用文档 | `README.md`、`docs/TESTING.md`：各模块只改自己那一节 |

## 5. 协作规则与时间线

**规则**
- 每人从最新的 `origin/main` 开分支，命名为 `mod-a-…`、`mod-b-…` 或 `mod-c-…`，提交要小而频繁。
- **用自己的 GitHub 账号 commit**，作为 contribution 的直接证据。
- 每个 PR 先交给审核人（Xinyao）验收，通过后才能 merge。最后统一部署一次，部署命令见 README。
- 提交说明和 PR 里**不要出现 AI 署名**（如 "Co-Authored-By"、"Generated with"）。有些工具会自动加，开工前先告诉你的 agent。
- 绝不提交 `courses/`、`rubrics/`、`submitted files/`。

**时间线**

| 日期 | 事项 |
|---|---|
| 11/28 | ✅ P0 合并（PR #3）；✅ Step 0 合并（PR #4） |
| 11/29 | A 第一批数据交付（学生群体、规模序列、本地分布、全省参考、教育局注册人数、G9 数学课程注册） |
| 11/29–12/3 | A、B、C 并行开发 |
| 12/1 | 中期集成：A 第二批数据交付（SHSM、联系方式、边界），各模块先合一次 |
| 12/2 前 | **TA consultation（20 分钟）**：带原型去，重点问编码、原创性和"按属性着色"三件事 |
| 12/4 | 功能冻结，跑全量测试，重新部署 |
| 12/5–6 | 录制和剪辑视频；写 contribution 和 reflection |
| 12/7 | 提交 |

## 6. 待组内确认的决定

| # | 决定 | 审核建议 | 组内结论 |
|---|---|---|---|
| 1 | 用身份色区分 1、2、3 号学校 | **做**：蓝 `#0072B2`、橙 `#E69F00`、紫红 `#CC79A7`，配圆、方、菱形（已用脚本验证色盲安全）。颜色只表示是哪所学校，不表示好坏；编号继续保留 | ☐ |
| 2 | 地图"按属性着色" | **做，但默认关闭**。只用单一色相，附"不是评分"的说明；标记大小保持一致 | ☐ |
| 3 | 使用学生群体数据（ESL、特教、低收入等） | **用**，作为中性背景，并引用 ministry 的定义 | ☐ |
| 4 | 外部数据范围 | SHSM、EQAO 全省参考、教育局边界、联系方式；**不做**人口普查 | ☐ |
| 5 | 用画像矩阵替代现在的 2b、2c、2d | **替代** | ☐ |
| 6 | 页面上的 "1a / 2b" 编号 | **去掉**（P0 已完成） | ☑ |
| 7 | teal 退出数据图层，只留给按钮、链接和焦点 | **做**。验证发现 teal 读起来接近灰色，且和蓝色身份色太近；"正在查看"改用深色外圈 | ☐ |
| 8 | "背景镜头"：成绩对低收入比例的散点 | **做，但不画拟合线、不算"超出预期"**；先由 A 核实这一列的定义 | ☐ |
| 9 | 分享链接 + 打印版 | **做**。URL 带城市、年份、已选学校 | ☐ |
| 10 | 用老师给的另两个文件：教育局 9–12 年级注册人数、全省课程注册人数 | **做**。前者作为"所在教育局"的背景，后者做一张小图解释 2021–22 数学去分流。社会救助和小学注册人数不用 | ☑ 2026-11-28 决定 |

## 7. 数据来源

### 7.1 老师提供的文件（都在 `data/`，同一批下发）

| 文件 | 用途 | 状态 |
|---|---|---|
| `ont-school-demo-info.csv` | 主数据：每所学校每年一行 | 在用 |
| `ont-school-enrlmnt-secondary.csv` | 教育局层面 9–12 年级注册人数，2011–12 到 2024–25；用 `board_number` 关联（最新年份 74 个有中学的教育局匹配上 71 个，B80509、B76686、B74900 对不上） | **A8 新增** |
| `ont-school-enrlmnt-secondary-courses.csv` | 全省每门课的注册人数，2011–12 到 2024–25；G9 数学看 MPM1D（Academic）、MFM1P（Applied）、MTH1W（去分流）；含 "<10" 不公布标记 | **A9 新增** |
| `ont-school-enrlmnt-elementary.csv` | 教育局层面 JK–8 年级注册人数 | 不用（受众是选高中的家长） |
| `ont-sa-characteristic-*.csv` ×4 | 社会救助个案，全省 / 城市圈 | 不用（只到城市圈层面，容易给地区贴标签） |

注意：这两个新文件目前被 `.gitignore` 忽略，A 模块要把实际用到的文件（或预处理后的小文件）从忽略列表里放出来，并确认部署包里有它们。

### 7.2 外部数据（A 模块使用前需核实列名和许可）

| 数据 | 链接 | 备注 |
|---|---|---|
| SHSM Program List | <https://data.ontario.ca/dataset/specialist-high-skills-major-shsm-program-list> | 按学校和行业列出，用 MIDENT 关联；OGL-Ontario |
| EQAO 全省结果 | <https://eqao.com/highlights-provincial-results-2024-g9>、<https://eqao.com/highlights-provincial-results-2024-osslt> | 每年的值必须取自 EQAO 官方发布，每行注明来源 |
| 学校联系方式 | <https://data.ontario.ca/dataset/ontario-public-school-contact-information> | 是否有学校网址列，需要核实 |
| 教育局联系方式 | <https://data.ontario.ca/dataset/school-board-and-school-authority-contact-information> | 有教育局网址 |
| 教育局边界 | <https://geohub.lio.gov.on.ca/documents/601abb68588c4a258c23a12c911f18f9/about> | 项目页给出的链接；需要简化成 GeoJSON |

---

## 8. Agent Prompts

**用法：**把 **8.1 共享开头** 和**你自己的模块**（8.2、8.3 或 8.4）一起贴给你的 agent。8.5 是已完成的 Step 0 记录，组员不用管。

### 8.1 共享开头（每个人都要贴）

```
[Shared context — paste first]
You are a coding agent on the STA313 group project "Ontario School Explorer" (R Shiny, deployed on shinyapps.io). Three teammates work in parallel, each with their own agent; a reviewer (Xinyao) reviews every PR.
Read first: docs/DESIGN_DIRECTION.md (the visual and interaction standard: references, colour tokens, layout, chart anatomy, priorities — it wins over anything else here), docs/TEAM_PLAN.md (file ownership), docs/CODER_BRIEF.md, README.md, docs/DATA_NOTES.md (incl. §14 data contract). Run the app (shiny::runApp()) and try both views before changing anything.
Goal: a full-marks final product. Rubric: perceptually and semantically meaningful encodings; rich analytical capabilities through interaction; every interaction supports a user task; creative beyond default charts; self-explanatory (where to start, what is possible); polished and cohesive, as if made by one team. The mock design lost points on encoding, interactions, communication, originality and visual design — fix those.
Audience: Ontario parents/guardians of a Grade 8 student choosing a secondary school. Three questions: Q1 which schools are real options for us (distance, board, programs); Q2 what kind of school is each (size, growth, student population, in local context); Q3 how are results in local and provincial context, and are they stable. Bold changes are allowed if they serve the audience; the old mockup is a reference, not a constraint.
Non-negotiable rules:
- Never rank, score or recommend schools; no "best/top/better/worse" wording; describe differences neutrally.
- Never fabricate data. Every external value has a cited source (URL, access date, licence) in docs/DATA_NOTES.md. If something can't be sourced, show an empty/limited state.
- Missing ≠ 0: keep value + status, show "N/A — <status>". Never connect lines across missing periods or across the 2021–22 math change.
- Colour (DESIGN_DIRECTION §4.1): schools 1/2/3 = #0072B2 / #E69F00 / #CC79A7 with circle / square / diamond and the number on every mark (plus a 1.5px dark outline); other schools light grey #C3CBD0; ordered data use one sequential slate ramp, missing = hollow; teal #0F8A7E only for buttons, links, step nav and focus rings — never on data marks; "viewing" = dark #1D2A30 ring. Use tokens from R/theme.R / www/base.css; no hard-coded new colours.
- Every chart follows the anatomy in DESIGN_DIRECTION §4.5 (question title, definition subtitle with ⓘ, optional data-driven annotation, footer with "N of M shown", missing reasons, source). Check layouts at 1366×768 and 1440×900.
- Edit only your module's files (docs/TEAM_PLAN.md §4). Needed changes elsewhere go in your report.
- New R packages only if they install on shinyapps.io; list them in README.
Git: branch from up-to-date origin/main as `mod-<letter>-<short-name>`; small commits under your own GitHub account; no AI co-author or "Generated with" lines in commit messages or PR text; never commit courses/, rubrics/, "submitted files/"; don't merge, force-push or deploy.
Done = app runs with no warnings; your tests and scripts/run_tests.R pass; README (your section), DATA_NOTES (data) and TESTING (checks) updated; screenshots at 1440×900 and 1366×768 saved outside the repo.
Report to your human (to forward to the reviewer): changes by file, which task/rubric row each change serves, test output, screenshot paths, open questions, anything not done.
```

### 8.2 Module A：数据与背景层

```
[Module A — Data & context layer]
Deliver in two drops; announce each by updating DATA_NOTES §14 (column names, types, statuses, coverage per year).
Drop 1 (target Nov 29):
A1. The 8 student-population columns in ont-school-demo-info.csv (first language not English / not French, new to Canada ×2, special education, gifted, low-income households, parents without degree). Apply the D1 scale logic (2023-24 is mostly proportions); value + status; record the ministry definition and caveats for each (check the School Information Finder glossary, https://www.app.edu.gov.on.ca/eng/sift/glossary.asp, e.g. whether low-income/parent-education describe the school's area rather than its students).
A2. Per-school enrolment series across record years, with status for SP/NA years, plus a neutral change measure.
A3. Local context: for each record year × municipality, every school-level measure for all eligible schools (for strip plots), with counts of schools with data.
A4. data/eqao_provincial.csv: provincial Grade 9 math (% meeting standard) and OSSLT (% first-time eligible successful) per assessment year, typed from EQAO's official releases, one source URL per row; note definition differences vs the school columns. Never label a mean of school rows as "provincial".
A8. Board context from the course-provided data/ont-school-enrlmnt-secondary.csv (board × year, Grade 9–12 and total enrolment, 2011-12 to 2024-25): a tidy board × year series joined to schools on board_number. Report the match rate (in 2024-25, 71 of the 74 boards with secondary schools match; B80509, B76686 and B74900 do not) and give unmatched boards a "Board figures not in source data" status. These are board-wide totals across all of a board's schools, never a school's own numbers; label them that way.
A9. Grade 9 math course shift from the course-provided data/ont-school-enrlmnt-secondary-courses.csv: per year, province-wide enrolment in MPM1D (Academic), MFM1P (Applied) and MTH1W (destreamed). The file uses "<10" for small counts: keep it as status "Fewer than 10 (not published)", never 0. This feeds Module C's explainer for why the math trend starts in 2021-22.
For A8/A9: these files are currently in .gitignore. Un-ignore only what the app reads (or commit a small preprocessed .rds/.csv), make sure the deploy bundle includes it, and document both in DATA_NOTES (source = course-provided Ontario Ministry of Education open data, columns, statuses, row counts).
Drop 2 (target Dec 1):
A5. SHSM Program List (data.ontario.ca, OGL-Ontario): school × sector, joined on school number (MIDENT); report match rate and unmatched schools.
A6. Ontario public school contact information (data.ontario.ca): phone/website if present (verify columns); otherwise board website from "School board and school authority contact information".
A7. Ontario School Board Boundaries (geohub.lio.gov.on.ca, linked from the course project page): simplified GeoJSON (< 2 MB) with board name/number; processing script in scripts/.
For each source: download/build script, licence, access date, row counts, join diagnostics. Keep app start-up on shinyapps.io under ~5 s (precompute .rds if needed).
```

### 8.3 Module B：Explore 页重构

```
[Module B — Explore view: Q1 + Q2 discovery]  (spec: DESIGN_DIRECTION §3.1–3.2, §5)
B0. Opening "city at a glance": replace the static subtitle with one data-generated sentence that updates with municipality and year (number of schools, enrolment range, result ranges — ranges only, never naming a school), plus three small stat blocks. Make the P0 how-to strip lighter and collapsible.
B1. Layout: redesign View 1 so the full flow fits a 1366×768 laptop: sticky ~300px left rail (filters, comparison tray, Compare button), map ~60% and list ~40% of the main area, details as a card/drawer docked on the map (not below the fold). Quieter, lighter basemap so markers lead. Keep the P0 About panel. Two-way hover between map and list; clicking a marker scrolls the list to its row; below 900px switch to a map/list toggle.
B2. "Set my home": click the map to drop a home pin (no address search, no external geocoding, nothing stored). Straight-line distance in list and details, sort "Distance (near → far)", optional distance rings. Label it straight-line distance, not travel time.
B3. Hover card on markers: name, type · language, enrolment, latest math and OSSLT with their periods, distance if set. Hover never selects; click still inspects.
B4. Board boundaries layer (Module A drop 2): pale outlines, hover shows board name, toggle on/off, one-line explanation that boards set admission/eligibility rules with links to board websites; never invent rules.
B5. "Colour markers by" (default none; build behind a flag until the group confirms): enrolment, enrolment change, math, OSSLT, a student-population measure. One sequential hue, legend with N/A count and hollow style for missing, "not a rating" note; markers stay equal size.
B6. SHSM sector filter; program chips, contact links and an enrolment sparkline in the details card.
B7. Board context in the details card (Module A's A8): "<Board name>: Grade 9 enrolment across all its schools", a small sparkline from 2011–12 to the selected year with the latest value. Label it as board-wide, never as the school's own figure; boards without figures show the status text.
B8 (Must, added 2026-11-29). Neighbourhood probe: once a home pin is set, a panel under the map with radius pills (2/5/10 km), "N schools within R km of your home pin", counts for the four systems, where nearby schools' enrolment and Grade 9 math sit within the city, nearby-vs-city median enrolment over the years, and a scrollable list of ALL nearby schools with distance and "+ Compare". Caption: a summary of the actual nearby schools, not an estimate for the address; admission depends on board boundaries. Reference: lab/R/tab_probe.R.
B9 (Must). Question badges: "Q1 · Which schools are realistic options?" on the map, "Q1 · Around your home" on the probe (DESIGN_DIRECTION §00).
Module A's data is merged (PR #6): use the helpers in R/data_external.R (shsm_context, school_contacts, board_context) and data$population instead of stubs.
For each new interaction, name the task it supports (select, navigate, filter, change mapping, details-on-demand, linked views).
```

### 8.4 Module C：Compare 页重构

```
[Module C — Compare view: Q2 + Q3 + shortlist synthesis]  (spec: DESIGN_DIRECTION §3.3–3.4, §4, §5)
C0. Sticky header bar: identity chips for the three schools, municipality · year, "Copy link" and "Print" (link plumbing is integration's; you place the buttons). Under it, one data-driven takeaway sentence for the whole comparison (neutral, distribution language, rules in commented code; the mock had this and the current app lost it).
C1. Identity colours: schools 1/2/3 = #0072B2 / #E69F00 / #CC79A7 with circle / square / diamond (validated with a CVD palette checker; orange and purple are under 3:1 on white, so the number on every mark, a 1.5px dark outline and a table view are mandatory). Use them in the tray, View 1 badges/markers (coordinate with Module B via your report) and every chart. Never teal on data marks.
C2. Signature "school profile" panel: aligned horizontal strips, one row per measure, grouped School (enrolment, change) · Students (population measures) · Results (Grade 9 math, OSSLT). Each row: all eligible schools in the municipality/year as light grey dots (beeswarm/jitter), selected schools as coloured numbered markers, provincial reference tick where Module A provides one, N/A text for missing, ⓘ definition. Replaces separate 2b/2c/2d unless a block adds something the strips can't.
C3. Trends: small multiples (enrolment, math, OSSLT) with identity colours, provincial reference line, shaded no-data periods; never bridge gaps or the 2021–22 change. Add a neutral stability cue (e.g. range across available years) that does not imply quality.
C4. Shortlist summary: per school, a short neutral data-triggered "Questions to ask" list (e.g. results not reported → ask for recent results; enrolment changing quickly → ask about classes/programs; SHSM sectors → ask about entry). Rules in commented code; no recommendations. Print-friendly layout (print CSS + Print button) for open houses.
C5. Keep linked hover across all charts; labels readable at 1366px. Row labels describe position with distribution language ("middle half / lower quarter of Toronto schools"), never a rank number.
C6. "Profile / Table" toggle: the same numbers as an accessible table (value + status, period, source).
C7 (dropped on 2026-11-29, see DESIGN_DIRECTION §00). The "context lens" scatter is not in the final app.
C8 (Could). On hover in the profile matrix, a thin "fingerprint" line joining the hovered school's markers across rows.
C9 (Must). "Why the math trend starts in 2021–22" explainer beside the math trend (Module A's A9): a small stacked bar per year of province-wide Grade 9 math course enrolment, with Academic (MPM1D) and Applied (MFM1P) up to 2020–21 and destreamed MTH1W from 2021–22. Example: 114,475 + 35,300 in 2020–21, then 154,360 in MTH1W in 2021–22. Use neutral greys (not identity colours) and show "<10" as "fewer than 10 (not published)". Add one sentence linking it to the trend note. Show it in the About-the-data panel too if integration agrees. Since 2026-11-29 this explainer opens from a link beside the trends titled "Why do math trends start in 2021–22?". It runs as three short steps (two courses become one → the results distribution changes track → so trends start here), then returns to Compare. Reference: lab/R/tab_story.R.
C10 (Must, added 2026-11-29). "Next step · schools with a profile like <school>": pick one of the selected schools, list the 5 most similar schools in the city (standardised distance over enrolment (log), change since 2019–20, the 4 student-population measures, math and OSSLT; only schools with every measure), each with distance and "+ Compare" (swaps in for school 3 if the tray is full). Caption: similar is not better or worse. Reference: lab/R/tab_similar.R.
C11 (Must). Question badges: "Q2 · Q3" on the profile matrix, "Q3 · Are results steady over time?" on the trends, "Next step" on the similar-schools entry and the open-house questions (DESIGN_DIRECTION §00).
Module A's data is merged (PR #6): the Ontario reference comes from provincial_reference() in R/data_external.R (language + assessment period + measure; label it "Ontario, English-language schools" etc.). Student-population values come from data$population.
```

### 8.5 Step 0：地基（已完成，2026-11-28 合并为 PR #4）

Step 0 给出的基础：
- 按模块拆好的文件，见 §4；
- `R/theme.R` 和 `www/base.css` 里的配色、字体 token；
- `R/data_external.R` 里的 6 个外部数据槽位，以及 DATA_NOTES §14 的数据约定；
- `scripts/run_tests.R` 测试入口：`--only=data,explore,compare`，共 81 项。

各模块在此基础上开工。下面是当时的指令，留作记录：

```
[Step 0 — foundation for parallel work]
Setup: branch `step0-foundation` from main after P0 (PR #3) was merged.
Goal: no behaviour change. The one allowed visible change is the base theme in item 2.
1. Split R/server.R into R/server.R (shared state, view switching, wiring), R/server_explore.R and R/server_compare.R (functions taking input, output, session, state, data). Split R/components.R into components_shared.R, components_explore.R and components_compare.R. R/content.R stays shared. Keep app.R's sourcing order explicit.
2. Create R/theme.R with every token in docs/DESIGN_DIRECTION.md §4:
   - identity colours #0072B2 / #E69F00 / #CC79A7 with shapes circle / square / diamond and a #1D2A30 outline;
   - context grey #C3CBD0;
   - slate sequential ramp #E6EBEE → #1D2A30;
   - teal #0F8A7E for UI only (button background #0B7268 for contrast);
   - dark "viewing" ring #1D2A30;
   - page #FAFAF8, card border #E6E8EA, radius 12;
   - Source Serif 4 headings and Inter UI via bslib::font_google, with Georgia / system fallbacks;
   - the type scale and 8px spacing.
   Mirror the tokens as CSS variables in www/base.css. Split styles into www/base.css, www/explore.css and www/compare.css, and www/app.js into shared.js, explore.js and compare.js.
   Apply only the base theme now: page, cards, fonts, buttons, and the "viewing" ring changing from teal to dark. Identity colours on markers, badges and chart lines are left to Modules B (View 1) and C (View 2); only define them here.
3. Create R/data_external.R with load_external_data() returning an empty, documented list. Add DATA_NOTES §14 "Data contract for modules" listing every column the UI may use today, with type and status values.
4. Split scripts/walkthrough.R into scripts/tests/test_explore.R, test_compare.R and test_data.R, plus scripts/run_tests.R. No current check may be lost; all must still pass.
5. Make sure the file paths you create match TEAM_PLAN §4.
Run all tests and save screenshots of both views at 1440×900 and 1366×768 outside the repo. Do not merge, push or deploy.
```
