> 2026-12-01 Compare update (user/team request): replace the three historical cards with one explicitly attributed Fraser Institute comparison. Published 2025 report / 2023–24 results; retain original Ontario ranks, label the matched local subset, and never invent ratings for unresolved schools. This supersedes the earlier no-ranking rule for this panel only. Profile, exact table, similarity, Explore and the math explainer retain their scope. See FRASER_COMPARISON.md.

> 2026-11-30 用户确认的界面更新：暖白底色与深墨蓝 UI 取代旧白绿 UI；学校身份三色和橙—灰—紫增减色阶保持不变。R/theme.R 与 www/base.css 同步维护；旧 teal 变量名仅为兼容，不再表示实际绿色。地图时间轴支持播放、暂停、拖动和键盘选年，与左侧数据快照年份分开标注。以下旧 UI teal 描述以本条更新为准。

# Ontario School Explorer：设计方向（项目级）

> 起草：Xinyao（B 组 / 审核），2026-11-28。配合 `docs/TEAM_PLAN.md` 使用：TEAM_PLAN 定**做什么、谁来做**，本文件定**做成什么样**。
> 每个模块的 agent 开工前都要读完本文件；与 TEAM_PLAN 冲突时以本文件为准。
> **可点击的概念实验室（公开，不用登录）**：<https://xinyao-xu.shinyapps.io/ontario-school-lab/>，代码在仓库 `lab/` 文件夹（`shiny::runApp("lab")`）。实验室是讨论和取舍用的，不是最终作品；最终作品按下面 §00 的结构做在正式 app 里。数据规则仍以 DATA_NOTES 为准。

---

## 00. 最终结构（2026-11-29 定稿，以此为准）

原则：**不靠图多拿分**，每个视图都对应受众的一个问题，整体统一、一眼能懂。本节和后面各节冲突时，以本节为准。

### 三个问题（贯穿全 app）
| 编号 | 问题 | 在哪里回答 |
|---|---|---|
| **Q1** | 哪些学校是我们的现实选项？（离家多远、属于哪个体系、开了哪些专业项目） | Explore |
| **Q2** | 每所学校是什么样的？（规模、增长、学生群体，放在全市背景里） | Compare |
| **Q3** | 成绩放在本地和全省背景下怎么样，稳不稳定？ | Compare |

### 流程：开始页 → Q1 Explore → Q2·Q3 Compare
1. **开始页：三个问题**。三张卡片，每张写问题、在哪一部分回答、怎么看，配一个随城市变化的真实数据例子（例如各体系学校数、规模范围、成绩范围）；一句"不评分、不排名，能否入学看教育局边界"；按钮"Start with question 1"。没选学校就点 Q2/Q3 时，先带到 Explore 并提示选 2–3 所。
2. **Q1 Explore**（B）
   - 地图 + 列表，开场速览句，悬停卡片，紧凑详情卡，比较托盘。
   - "按属性着色"：数值类用灰阶；**变化类**（规模变化、G9 数学变化）用橙—灰—紫发散色，色标固定，带"播放年份"。
   - **"我家" + 邻里探针**：半径 2/5/10 km 内的**全部**学校（滚动列表）、四个体系计数、规模和成绩在全市的位置、历年走势。
   - 详情卡：SHSM 专业标签、学校或教育局网站、所在教育局的 G9 人数走势（A 的数据）；可选教育局边界图层。
   - 标题徽章："Q1 · Which schools are realistic options?"、"Q1 · Around your home"。
3. **Q2·Q3 Compare**（C）
   - 一句话结论。
   - **学校画像矩阵**：每个指标一行（规模、变化、学生群体、G9 数学、OSSLT），全市所有学校作背景点，加城市中位数、全省参考（A 的 `provincial_reference()`），三所学校用身份色和形状；位置用"lower quarter / middle half / upper quarter"描述；可选指纹线；可切换成表格。标题徽章 "Q2 · Q3"。
   - **趋势小多图**：规模、数学、OSSLT，成绩从 2021–22 开始，加全省参考线。标题 "Q3 · Are results steady over time?"，旁边一个链接 **"Why do math trends start in 2021–22?"**，点开是三步小讲解（两门课合一 → 成绩分布换轨 → 所以从这里开始），看完回到比较页。
   - **Next step**：①"相似学校"入口（选一所学校，列出画像最像的 5 所，一键加入比较）；② 开放日问题清单（可打印）。

### 不进正式 app（留在实验室，作为视频里"科学过程"的取舍证据）
3D 地形、时间机器（核心已由"变化类着色 + 播放年份"覆盖）、体系旭日图、降维星图、任何"把特质抹成一片"的插值热力图。若需要区域视图，只考虑六边形聚合（每格至少 3 所学校，固定色标，注明 not a rating）。

### 每个视图必须有
问题式标题（带 Q 徽章）、定义副标题、"N of M shown"与缺失原因、来源；不排名、缺失不当 0、不跨缺失年份连线、2020–21 多伦多人数偏低的中性说明。

---

## 0. 一句话定位

**"Context, not ranking."** 把每所学校放回它所在城市（和全省）的背景里看：家长看到的是一所学校在一群学校中的位置，而不是孤立的一个百分比，更不是排名。

对标的形态是**新闻机构的数据产品**（ProPublica、NYT Upshot、Stanford Educational Opportunity Explorer），不是课堂作业式的仪表盘。判断标准是：一个不认识我们的家长，打开 10 秒内知道这是什么、从哪开始；3 分钟内得到一个可以带去开放日的结论。

---

## 1. 现状诊断：当前版本、mock 和目标

| 维度 | mock design（10.5/12） | 当前上线版（P0 后） | 目标 |
|---|---|---|---|
| 背景信息 | 数学和读写图都画出了全市其他学校的灰点和中位数线 | **只有 2b 规模图保留了背景**；2c/2d 只画 3 所学校，0–100% 的轴大部分是空的 | 每个指标都放在全市分布里，加全省参考值 |
| 学校身份 | 1/2/3 号用白、teal、琥珀三种样式 | 全部是黑色描边加数字，趋势线全是黑色 | 经过验证的三种身份色，用在所有视图 |
| 结论 | 顶部有一句自动生成的对比结论 | 只有每张图下的差距句 | 页首一句结论，每张图配一句数据驱动的标注 |
| 地图 | 示意图 | 灰底灰点，所有标记一样，悬停没有信息 | 悬停卡片、"我家"距离、教育局边界、可选按属性着色 |
| 学生群体数据 | 无 | 数据集里有 8 列，一列都没用 | 作为中性背景进入画像 |
| 老师给的其他文件 | 无 | 8 个文件只用了 1 个 | 再加两个：教育局 9–12 年级注册人数（教育局背景）、全省课程注册人数（解释 2021–22 数学去分流） |
| 外部数据 | 无 | 无 | SHSM 专业项目、EQAO 全省值、教育局边界、联系方式 |
| 视觉 | 干净但单调 | 干净但单调，信息密度低（截图里大量留白） | 有编辑感的排版，有层次和节奏 |
| 带走 | 无 | 无 | 可分享链接 + 可打印的"开放日要问的问题" |

**结论：当前 Compare 页在"背景"这一点上比 mock 还弱。** 这正是 mock 被扣 Encoding 和 Communication 分的地方，必须优先补。

---

## 2. 对标案例：我们借什么

| 案例 | 做得好的地方 | 我们借什么 | 用在哪 |
|---|---|---|---|
| [ProPublica Miseducation](https://projects.propublica.org/miseducation/) | 每个学区一个画像页，按主题分组（构成、机会、纪律、结果）；"本学区"与"全州"并排；样本太小时直接说"无法比较"；关键发现用大字标出 | 分组画像 + 本地/全省并排 + 坦白缺失 | Compare 画像矩阵、缺失状态 |
| [Stanford Educational Opportunity Explorer](https://edopportunity.org/opportunity)（[Hyperobjekt 案例](https://hyperobjekt-site.netlify.app/case-studies/educational-opportunity-project)） | 地图、散点、分屏三种看法；散点把成绩和社会经济指标放在一起 | 把成绩放进社会经济背景的"背景镜头" | Compare 背景散点（§3.3） |
| NYT Upshot "Money, Race and Success"（2016，[Stanford CEPA 介绍](https://cepa.stanford.edu/news/money-race-and-success-how-your-school-district-compares)） | 输入你的学区名，它在全国点云中被高亮 | "在一群学校里找到你的学校" | 所有分布图的高亮方式 |
| [GOV.UK Compare school performance](https://www.gov.uk/school-performance-tables) | 跨页面持续存在的比较清单，语言平实，附全国平均作为参照 | 比较托盘一直可见 + 全省参照 | 左侧栏托盘、全省参考刻度 |
| [Our World in Data Grapher](https://ourworldindata.org/owid-grapher) | 每张图结构统一：标题是问题，副标题是定义和单位，页脚是来源；实体选择器 | 统一的图表结构（§4.5） | 所有图 |
| [Baymard：地图/列表分屏研究](https://baymard.com/blog/accommodations-split-view) | 列表和地图并排能马上回答"在哪"；两边悬停同步；点地图时列表滚到对应项 | 分屏 + 双向悬停 + 自动滚动；手机上改成切换 | Explore |
| [Apple HIG：Charting data](https://developer.apple.com/design/human-interface-guidelines/charting-data) | 同一数据的多张图保持一致；只为真正的差异变换样式；有明确的视觉层次；不需要分析时用表格 | 图表一致性 + 表格视图 | Compare 并排表格 |
| [IBM Carbon：数据可视化配色](https://carbondesignsystem.com/data-visualization/color-palettes/) | 图形元素对比度 3:1；分类色为色盲验证过；颜色总有非颜色线索配合 | 配色验证流程 + 编号/形状双重编码 | 身份色（§4.1） |
| [Segel & Heer, Narrative Visualization](https://homes.cs.washington.edu/~jheer/files/narrative.pdf)（martini glass 结构） | 先由作者带一小段（杯脚），再放读者自由探索（杯口） | 开场"本市速览"加三步引导，然后自由探索 | 开场（§3.1） |

---

## 3. 体验结构

按 martini glass 组织：**开场（作者带）→ Explore（找选项）→ Compare（看清楚）→ 带走（下一步）。**

### 3.1 开场："本市速览"
- 页首用一句由数据生成的话代替现在的静态副标题，跟着城市和年份更新，例如（数字仅为示意，实际由数据计算）：
  > *Toronto has 154 secondary schools offering Grade 9 in 2024–25. They range from under 50 to 2,190 students, and their Grade 9 math results range from 18% to 95%.*
- 句子只描述范围，不点名任何学校。旁边放三个小统计块：学校数、规模范围、有成绩的学校数。
- 现有的"How to use"三步条保留，改成更轻的样式，第一次访问时展开，之后可以收起。

### 3.2 Explore（Q1 哪些是现实选项，Q2 是什么样的学校）
- **布局（1366×768 一屏放下）**：
  - 左侧栏 300px，固定不动：筛选、比较托盘、Compare 按钮。
  - 主区域：地图约占 60%，列表约占 40%。
  - 学校详情做成停靠在地图右下角的卡片或抽屉，不再放在折叠线以下。
- **地图**：
  - 底图换成更浅、更安静的样式，学校标记成为主角。
  - **悬停卡片**：学校名、类型·语言、规模、最新数学和 OSSLT 成绩（注明年份）、设了"我家"时显示距离、SHSM 项目数。悬停只看不选，点击才查看详情。
  - **"我家"**：在地图上点一下放一个家的标记（不搜地址，不存储）。列表增加直线距离并可按距离排序，地图可显示 2/5/10 km 同心圆。
  - **教育局边界**：浅色描边，悬停显示局名，可开关，并说明录取规则以教育局为准。
  - **按属性着色**（默认关闭）：单一色相的顺序色阶，图例里写明 N/A 数量，缺失值画空心，旁边注明"not a rating"。
- **列表**：每行加一条迷你规模走势（历年 sparkline）和 SHSM 标签；悬停时与地图双向高亮，点地图时列表自动滚到对应项。
- **详情卡的教育局背景**：例如 "Toronto DSB: Grade 9 enrolment across all its schools" 配 2011–12 起的小走势。数据来自老师给的教育局注册文件，明确标注是全局总数，不是这所学校的数字。

### 3.3 Compare（Q2 学校画像，Q3 成绩的背景和稳定性）
从上到下：

1. **固定顶栏**：三所学校的身份色徽章、城市·年份、"复制链接"、"打印"。
2. **结论句**（mock 里有，当前版本丢了）：例如 *School 2 is about twice the size of School 1; their Grade 9 math results are 12 points apart, and both are within the middle half of Toronto schools.* 规则写在代码注释里，用词中性，不说 better/worse。
3. **标志性视图："学校画像矩阵"**（替代现在的 2b/2c/2d）：
   - 每行一个指标，分三组：**School**（规模、规模变化）、**Students**（学生群体若干列）、**Results**（G9 数学、OSSLT）。
   - 每行画全市所有学校的浅灰点（beeswarm），三所学校用身份色加编号标记，再加全市中位数刻度和全省参考刻度（Module A 提供），缺失时写"N/A — 原因"，每行有 ⓘ 定义。
   - 悬停某所学校时，所有行同时高亮它。可选：用一条细线把它在各行的位置串起来，形成这所学校的"指纹"（平行坐标的思路）。
   - 行标签里写这所学校在全市的位置，用"middle half / lower quarter of Toronto schools"这类分布语言，**不写名次**。
4. **背景镜头**（Should，需要组内决定）：成绩（y）对"低收入家庭学龄儿童比例"（x）的散点，全省学校画浅灰，三所学校高亮。说明文字：
   > *Across Ontario, schools in areas with more low-income households tend to report lower results. This shows where each school sits in that pattern; it does not measure school quality or explain the differences.*
   - **不画拟合线、不算"超出预期"**。那等于变相做增值排名。
   - 先由 Module A 核实这一列的 ministry 定义（是学校所在区域还是学生本身）。
5. **趋势小多图**：规模、数学、OSSLT 各一张，用身份色，加全省参考线，无数据的时段打阴影，断点不连线，并标出历年波动范围作为"稳定性"线索。
   - 数学趋势旁边放一张**"为什么从 2021–22 开始"**的小图：全省 G9 数学课程注册人数的堆叠条。2020–21 是 Academic 114,475 人加 Applied 35,300 人，2021–22 变成去分流的 MTH1W 一门课，154,360 人。数据来自老师给的课程注册文件，用中性灰色，不用身份色。
6. **并排表格**：一键切换成表格视图（Apple HIG 的建议，也是无障碍要求）。
7. **开放日要问的问题**：每所学校 3–5 条由数据触发的中性问题，配打印版。

### 3.4 带走
- **分享链接**：URL 里带城市、年份、已选学校，打开就复原同一个比较。
- **打印**：A4 一页，三所学校的画像加问题清单，黑白打印也能分清（靠编号和形状）。

---

## 4. 视觉系统

### 4.1 颜色（已用验证脚本测过）

**关键发现：现在的 teal `#0F8A7E` 不能再出现在数据图层上。**

验证脚本结果：
- teal 色度低于下限（0.098），读起来接近灰色。
- teal 和任何候选的蓝色在正常视力下都太近（ΔE 12.4，低于 15 的硬性下限）。
- teal 和粉、紫在红色盲模拟下也不够分开（ΔE 6.2）。

| 角色 | 颜色 | 规则 |
|---|---|---|
| 品牌 / UI 强调 | teal `#0F8A7E` | **只用于**按钮、链接、步骤导航、焦点环；不再用于地图标记、图表、"正在查看"状态 |
| 学校 1 / 2 / 3 身份色 | `#0072B2` 蓝 · `#E69F00` 橙 · `#CC79A7` 紫红（Okabe–Ito） | 三色两两组合全部通过：色盲模拟最差 ΔE 9.6，正常视力最差 ΔE 21.1。橙和紫红对白底对比度低于 3:1，所以**必须**：每个标记带编号，加 1.5px 深色描边，并提供表格视图 |
| 形状（第二编码） | 1 圆 · 2 方 · 3 菱形 | 黑白打印和色盲用户也能分清 |
| 其他学校（背景） | `#C3CBD0` 浅灰点 | 永远退在后面 |
| "正在查看" | 深色 `#1D2A30` 外圈 | 替代现在的 teal 外圈 |
| 顺序色阶（按属性着色） | 单一色相，从浅石板灰 `#E6EBEE` 到深石板 `#1D2A30` | 不和身份色冲突；缺失值画空心 |
| 中位数 / 全省参考 | 深灰虚线 / 深灰实线短刻度 | 在图例里写明 |

所有颜色进 `R/theme.R` 和 `www/base.css` 的 token，任何人不得硬编码新颜色。

### 4.2 字体
- **标题**：Source Serif 4（600），给页面新闻编辑式的气质。用 `bslib::font_google()` 加载，shinyapps.io 可用。
- **界面和数据**：Inter，数字一律用等宽数字（`font-variant-numeric: tabular-nums`）。
- **字号阶梯**：12 / 14 / 16 / 20 / 28 / 40px。正文 15–16px，图表标签不小于 12px。

### 4.3 版式
- 最大宽度 1440px，12 栏网格，间距按 8px 倍数取。
- 页面底色用暖白 `#FAFAF8`，卡片用白色、1px `#E6E8EA` 边框、12px 圆角；层次主要靠留白区分，不靠阴影。
- 必须在 **1366×768** 和 1440×900 两个尺寸检查，小于 900px 时改成单栏，地图和列表改为切换。

### 4.4 动效
- 悬停高亮：其他元素降到 20% 不透明度，150ms。面板切换 200–250ms ease-out。
- 尊重 `prefers-reduced-motion`。
- 加入或移除学校时，用 toast 告诉用户发生了什么（mock 里有）。

### 4.5 图表结构（所有图统一，借 OWID）
1. **标题** = 用平实语言写的问题，例如 "How big is each school?"
2. **副标题** = 定义 + 单位 + 年份，带 ⓘ。
3. **标注** = 一句数据驱动的要点（可选）。
4. **页脚** = "N of M schools shown"、缺失原因、来源链接。
5. 图例常驻；最多 3 条序列时直接在线上标名称。

---

## 5. 交互规范

### 5.1 每个交互对应一个任务

| 交互 | 用户任务 | 类型（课程分类） | 位置 |
|---|---|---|---|
| 城市 / 类型 / 语言 / 年份 / SHSM 筛选 | 缩小选项范围 | Filtering | Explore 左栏 |
| 放"我家"标记 + 按距离排序 | 找出离家近的现实选项 | Selection + Reconfigure | Explore 地图 |
| 悬停地图或列表 | 不离开当前视图就看到关键信息 | Details on demand + Linked views | Explore |
| 按属性着色 | 看某个特征在城市里的分布 | Change mapping | Explore 地图 |
| 教育局边界开关 | 知道学校属于哪个局，去哪查录取规则 | Navigation / Layering | Explore 地图 |
| 加入托盘 | 建立候选清单 | Selection | 列表、详情卡、地图卡 |
| 跨图悬停高亮 | 在每个指标上追踪同一所学校 | Linked views | Compare |
| 画像 / 表格切换 | 在看图和看精确数字之间切换 | Change mapping | Compare |
| 复制链接 / 打印 | 和家人分享，带去开放日 | Export | Compare 顶栏 |

### 5.2 规则
- 悬停永远只预览，点击才改变状态。
- 被高亮的项不在可视范围内时，自动滚到它。
- 所有可点击元素都能用键盘操作，有可见的焦点环和 aria-label。
- 空状态和缺失状态都要用一句话解释原因和下一步可以做什么，不能留白。

---

## 6. Demo 视频的高光时刻（按这个顺序录）

（2026-11-29 按 §00 的三个问题重排）
1. **问题与动机**：开始页的三个问题，说明家长的痛点。
2. **Q1**：选城市，速览句变化；放下"我家"，邻里探针列出附近学校和体系；"按属性着色"切到规模变化，播放年份。
3. **Q2·Q3**：选 2–3 所进入 Compare；画像矩阵里看它们在全市的位置；趋势图和"为什么从 2021–22 开始"的讲解。
4. **Next step**：相似学校入口，打印开放日问题清单。
5. **科学过程**：用实验室展示探索过又放弃的方向（3D 地形、时间机器、星图等）和取舍标准，以及数据决策 D1–D7。

---

## 7. 优先级与归属

> 2026-11-29 更新：按 §00，"背景镜头散点"不再做；新增 Must：开始页（集成）、邻里探针（B）、相似学校入口和"为什么从 2021–22 开始"讲解链接（C）。B 的"变化类着色 + 播放年份"已完成（PR 1b）。

| 级别 | 内容 | 归属 |
|---|---|---|
| **Must**（12/4 前） | 视觉系统 token + 字体 + 新版式 | Step 0 / 集成 |
| | 身份色和形状用在所有视图 | C（B 配合） |
| | 画像矩阵替代 2b/2c/2d，含全市分布、中位数、全省参考 | C + A |
| | 结论句，并排表格切换 | C |
| | 地图悬停卡片，"我家"距离 | B |
| | 开场速览句 | B |
| | 趋势小多图（身份色 + 全省参考线） | C + A |
| | SHSM 标签和筛选 | A + B |
| | 打印版问题清单 | C |
| | "为什么数学趋势从 2021–22 开始"小图（课程注册文件） | A + C |
| **Should** | 背景镜头散点（需组内决定） | C + A |
| | 教育局边界 | A + B |
| | 按属性着色 | B |
| | 详情卡的教育局背景走势（教育局注册文件） | A + B |
| | 分享链接 | 集成 |
| **Could** | 画像"指纹"连线 | C |
| | 列表 sparkline | B |
| | 首次访问引导 | 集成 |
| **Won't** | 人口普查数据、出行时间或地址搜索、任何排名或评分、AI 生成的文字 | — |

---

## 8. 技术可行性（R Shiny）

- **不换技术栈**：leaflet、plotly、bslib 都够用。
- **Beeswarm**：在 R 里预先算好点位（`charts.R` 已有 jitter/dodge 逻辑），交给 plotly 画。
- **Sparkline**：在 R 里直接生成内联 SVG，不加依赖。
- **分享链接**：读 `session$clientData$url_search` 解析参数，`updateQueryString()` 写回；复制用 `navigator.clipboard`，写在 `www/shared.js`。
- **打印**：`@media print` CSS 加一个 `window.print()` 按钮。
- **性能**：外部数据预处理成 `.rds`，shinyapps.io 上启动时间控制在 5 秒以内；边界 GeoJSON 简化到 2 MB 以内。
- **新增 R 包**：只加 shinyapps.io 能装的，并写进 README。

---

## 9. 红线

- 不排名，不评分，不推荐；不用 best/top/better/worse；位置一律用分布语言描述。
- 背景镜头不画拟合线，不算残差，不暗示因果。
- 学生群体数据只作为中性背景，引用 ministry 定义，并说明是四舍五入的值、小于 50 人时不公布。
- 缺失不等于 0；断点不连线；2021–22 之前和之后的成绩不画在同一条趋势线上。
- 每个外部数值都要有来源、获取日期和许可证。

## 10. 来源

- ProPublica, *Miseducation*: <https://projects.propublica.org/miseducation/>
- The Educational Opportunity Project at Stanford: <https://edopportunity.org/opportunity>；Hyperobjekt case study: <https://hyperobjekt-site.netlify.app/case-studies/educational-opportunity-project>
- Stanford CEPA, "Money, Race and Success: How Your School District Compares": <https://cepa.stanford.edu/news/money-race-and-success-how-your-school-district-compares>
- GOV.UK, Compare school and college performance: <https://www.gov.uk/school-performance-tables>
- Our World in Data, The Grapher: <https://ourworldindata.org/owid-grapher>
- Baymard Institute, split view for accommodations: <https://baymard.com/blog/accommodations-split-view>
- Apple Human Interface Guidelines, Charting data: <https://developer.apple.com/design/human-interface-guidelines/charting-data>
- IBM Carbon, Data visualization color palettes: <https://carbondesignsystem.com/data-visualization/color-palettes/>
- Segel & Heer (2010), *Narrative Visualization: Telling Stories with Data*: <https://homes.cs.washington.edu/~jheer/files/narrative.pdf>
- Ontario Data Catalogue, SHSM Program List: <https://data.ontario.ca/dataset/specialist-high-skills-major-shsm-program-list>
