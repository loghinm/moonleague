# MoonLeague (`loghinm/moonleague`)

> 简体中文 | [English / 双语主页 (README.md)](README.md)
> **在线交互演示（GitHub Pages）**：**[https://loghinm.github.io/moonleague/](https://loghinm.github.io/moonleague/)**（零后端纯前端，浏览器打开即玩）

纯逻辑、零第三方依赖的 **MoonBit** 电竞与体育赛事联赛引擎，原生支持编译运行于 `wasm`、`wasm-gc`、`js` 与 `native` 全平台目标。

---

## 项目简介

`MoonLeague` 为电竞与体育赛事管理系统提供**确定性、边界安全、零隐式崩溃**的核心算法原语，完整覆盖从小组赛/瑞士轮到淘汰赛总决赛、报表渲染与快照持久化的端到端闭环：

- **RFC 4180 CSV 与 RFC 5545 iCalendar (`.ics`) 赛程导出**（`v0.6.0` 新增：覆盖全部 5 种赛制与积分榜的 RFC 4180 CSV 导出，内置防电子表格公式注入转义与可配置分隔符/CRLF；零 I/O RFC 5545 `.ics` 日历导出，内置格里高利历校验 `UtcDateTime`、UTF-8 安全 75 字节折行、`default`/`broadcast` 预设与 `TENTATIVE`/`CONFIRMED` 状态区分）
- **纯前端零后端静态交互式演示页**（`v0.5.0` 新增、`v0.6.0` 增强：`web_bridge/` 将 MoonBit 核心引擎编译为静态 ESM JS 桥接包 `demo/engine/moonleague_bridge.js`，内置 5 套示例赛程、实时 Light/Dark SVG 对阵树与手机端可读缩放/滑动适配、快捷比分/弃权录入、自定义建赛、XSS/非法比分/篡改 JSON 实时边界拦截，以及 Markdown / CSV / iCalendar / JSON / SVG 一键导出）
- **多阶段「小组赛→淘汰赛」编排引擎**（`v0.4.0` 新增：蛇形分档入组、独立单/双循环小组赛、匈牙利算法最优跨组交叉防同组早遇种子排布、无缝衔接单败或双败季后赛）
- **零依赖纯 MoonBit SVG 淘汰树可视化渲染器**（`v0.4.0` 新增：支持单败/双败/多阶段淘汰树导出、Light/Dark 双主题、正交连线、BYE/弃权/Reset 状态标识与严格 XML 1.0 防 XSS 转义）
- **双败淘汰赛制引擎（Double-Elimination）**（`v0.3.0` 新增：任意队数 `N >= 2`、`Bye`/`DoubleBye` 级联推导、胜者组落败跨半区防早遇映射、可配置总决赛 Reset 加赛）
- **瑞士轮（Swiss-System）确定性配对与 Buchholz 破同分引擎**（`v0.2.0` 新增）
- **单/双循环赛程生成器**（Circle/Berger 轮转，奇数队公平轮空）
- **泛化 `BO(2k-1)` 比分校验与弃权状态机**（支持 `BO1` / `BO3` / `BO5` 及任意奇数局制）
- **可配置积分榜与防死循环相互战绩（Head-to-Head）破同分**
- **单败淘汰季后赛树**（任意队数、高顺位轮空、零 bye-vs-bye、自动晋级、独立决赛赛制）
- **零依赖 GFM Markdown 报表渲染器**（带单元格安全转义）
- **带 Schema 版本控制（`v1`）的严格 JSON 往返编解码**（仅依赖标准库 `moonbitlang/core/json`）

### 核心设计原则

1. **100% 纯核心库**：核心包零第三方依赖、零 I/O 副作用，任意运行环境与前后端均可直接嵌入。
2. **显式边界错误建模**：所有公开 API 均返回 `Result[T, LeagueError]`（覆盖 25 种具体错误变体），并附带 `.message()` 人类可读诊断，面对非法输入绝不 panic。
3. **不可变状态推进**：所有赛果录入、弃权登记、轮次配对、小组晋级与淘汰赛推进均返回新状态，天然支持回放审计与确定性复现。
4. **端到端评审演示**：`cmd/main` 开箱即可运行「6 队 3 轮 BO3 瑞士轮 → Buchholz 排名与 JSON 往返校验 → 前 4 单败季后赛 → 5 队循环赛与边界拦截 → 6 队双败淘汰（含 Reset 加赛与暗色 SVG）→ 8 队多阶段小组赛→淘汰赛与亮色 SVG → RFC 4180 CSV 防公式注入导出与 RFC 5545 iCalendar 广播赛程导出」完整闭环。

---

## 纯前端静态交互式演示页（`v0.5.0`）

> **在线演示链接**：**[https://loghinm.github.io/moonleague/](https://loghinm.github.io/moonleague/)**（部署于 GitHub Pages，零后端、无需安装，浏览器打开即可体验）

仓库内置开箱即用的零后端纯静态交互演示页（[`demo/`](demo/)），由纯 MoonBit 引擎通过 [`web_bridge/`](web_bridge/) 编译为单文件 ES Module（`demo/engine/moonleague_bridge.js`，gzip 约 140 KiB）在浏览器本地直接驱动：

- **5 套精选示例赛程**：8 队小组赛→季后赛（匈牙利算法跨组防同组早遇）、6 队双败淘汰（总决赛就位、一键触发 Reset 加赛）、8 队单败季后赛、6 队瑞士轮（Buchholz 破同分 + 一键晋级 4 强 SVG 季后赛）、5 队奇数循环赛。
- **实时 SVG 渲染与手机端适配**：直接复用 MoonBit `to_svg()` / `to_playoff_svg()`，支持亮/暗主题切换、一键下载 SVG、缩放工具栏（`−` / 适配 / `100%` / `+`），并在小屏手机下保留可读缩放下限与横向触控滑动，确保宽幅双败对阵树清晰可读。
- **零 panic 边界守卫现场可测**：支持快捷比分点选、弃权（`FF`）登记、手动输入非法比分（如 BO3 填 `3:0`）触发置顶 `LeagueError` 提示条、自定义创建赛事（内置一键 XSS 注入队名转义测试），以及 Markdown / CSV / iCalendar (`.ics`) / SVG / 严格 JSON v1 导出与篡改校验回导。

```sh
# 重新编译 MoonBit -> ESM JS 桥接产物（需安装 MoonBit 工具链）
./scripts/build_demo.sh

# 启动任意本地静态 HTTP 服务即可体验（无需后端、无需 npm 打包）
python3 -m http.server -d demo 8080
# 浏览器访问 http://localhost:8080
```

### 演示页实测截图（桌面端亮/暗主题 + 390px 手机端）

| 桌面端 — 8 队小组赛→季后赛（浅色） | 桌面端 — 6 队双败淘汰含 Reset（暗色） | 手机端 390px — 响应式触控滑动与缩放 |
| :---: | :---: | :---: |
| ![桌面端小组赛浅色](docs/assets/demo_desktop_group_stage.png) | ![桌面端双败暗色](docs/assets/demo_desktop_double_elim_dark.png) | ![手机端 390px 适配](docs/assets/demo_mobile_390px.png) |

---

## SVG 淘汰树可视化效果预览

以下 SVG 图形均由纯 MoonBit 渲染器（`to_svg()` / `to_playoff_svg()`）零依赖直接生成：

### 单败淘汰季后赛（浅色主题 Light）

![单败淘汰季后赛 SVG](docs/assets/playoffs_single_elim.svg)

### 双败淘汰与总决赛 Reset 加赛（暗色主题 Dark）

![双败淘汰暗色 SVG](docs/assets/playoffs_double_elim_dark.svg)

---

## 瑞士轮配对与破同分规则详解

`MoonLeague` 的瑞士轮引擎（`swiss.mbt`）在保持完全确定性的前提下，严格落实以下规则与边界不变量：

1. **同分优先 + FIDE Dutch Slide 配对**：
   - 第 1 轮按初始种子序（`1..N`）执行上半区对下半区配对（如 6 队为 `1v4, 2v5, 3v6`）。
   - 后续轮次按当前积分榜排序，优先在同分档内执行 FIDE Dutch Slide 配对；跨分档浮动时严格最小化积分差 `|pts(u) - pts(v)|`，差值相同时优先匹配更高排名对手。
2. **严格禁止重复对阵 + 剪枝回溯与前瞻可行性检查**：
   - 整届瑞士轮内任意两支队伍至多交手一次。
   - 搜索器内置三层剪枝（度为 0 拦截、重复度为 1 强制邻居冲突检测、BFS 连通分量奇偶性校验），并在紧缩轮次自动启用 1 轮前瞻（避免在还剩轮次时留出 `C3 + C3` 等不可匹配死局）；当构造图确实无解时显式返回 `Err(SwissPairingImpossible(round))`。
3. **奇数队公平轮空（Single-BYE）**：
   - 奇数队参赛时每轮产生且仅产生 1 个 `BYE`，优先分配给**当前排名最低且尚未轮空**的队伍（若导致其余队伍无法无重配对，则确定性向上回溯）。
   - 每支队伍整届至多轮空 1 次；轮空得分按 `bye_points` 计入并单独记录于 `byes`，不会虚增实际完赛场次 `played`，也不伪造小局比分或虚拟对手。
4. **主客场 / 先后手平衡**：
   - 跨轮追踪各队主/客场净差值，自动平衡先手/主场分配；差值相同时优先给予更高排名队伍主场。
5. **Buchholz 与 Median-Buchholz（Cut-1）破同分**：
   - **`Buchholz`（对手分）**：该队所有已完赛实际对手的当前总积分之和（轮空轮不引入虚拟对手）。
   - **`MedianBuchholz`（中位对手分 / Cut-1）**：当实际完赛场次 `>= 3` 时，去掉 1 个最高对手分与 1 个最低对手分后的总和；不足 3 场时为 `0`。
   - **默认排序链**：`MatchPoints -> Buchholz -> MedianBuchholz -> GameDiff -> GamesWon -> HeadToHead -> SeedAsc -> NameAsc`（均可通过 `SwissConfig` 自定义）。

---

## 快速开始

确保已安装 MoonBit 工具链（`moon`），在仓库根目录执行：

```sh
# 零警告静态检查
moon check --deny-warn

# 运行全部单元测试、随机不变量压测与 README 文档测试
moon test

# 运行端到端赛事管线命令行演示
moon run cmd/main
```

也可以指定具体编译目标运行测试（如 `wasm`、`wasm-gc`、`js`、`native`）：

```sh
moon test --target wasm
moon test --target wasm-gc
moon test --target js
moon test --target wasm-gc --release
```

`moon run cmd/main` 将依次输出：
1. **Stage 1**：6 队 3 轮 BO3 瑞士轮逐轮对阵表、含 `BH / MBH` 的最终 Markdown 积分榜，以及严格 JSON 往返一致性验证；
2. **Stage 2**：瑞士轮前 4 名直接晋级单败淘汰季后赛（半决赛 BO3、总决赛 BO5），输出完整对阵树、冠军/亚军与 JSON 往返校验；
3. **Stage 3**：5 队奇数循环赛快照与非法比分（如 BO3 录入 `3:0`）显式边界拦截演示；
4. **Stage 4**：6 队双败淘汰树（常规 BO3 / 总决赛 BO5，启用 Reset 加赛），完整展示 `BYE` 级联、胜者组落败跨半区映射、败者组冠军逆袭触发 Reset 加赛并夺冠、严格 JSON 往返校验与暗色 SVG 生成；
5. **Stage 5**：8 队多阶段赛事（2 组 × 4 队蛇形分档单循环 → 跨组交叉避同组碰面前 4 单败季后赛），完整输出 Markdown 报表、严格 JSON 往返校验与浅色 SVG 生成；
6. **Stage 6**：RFC 4180 CSV（含瑞士轮/小组赛积分榜、多阶段总赛程 CRLF 导出与 `=CMD` 防公式注入校验）及 RFC 5545 iCalendar (`.ics`) 广播赛程导出与非法闰年日期（`2026-02-29`）边界拦截演示。

---

## 核心代码示例

以下核心用法已在 [README.mbt.md](README.mbt.md) 中以 `mbt check` 形式接入 `moon test`，每次构建均由编译器自动验证：

### 1. 瑞士轮配对、Buchholz 积分榜与季后赛无缝衔接

```moonbit
let mut t = match
  @moonleague.generate_swiss(
    ["T1", "GenG", "BLG", "G2", "TL", "FLY"],
    3,
    @moonleague.SeriesFormat::bo3(),
    @moonleague.SwissConfig::default(),
  ) {
  Ok(s) => s
  Err(err) => abort(err.message())
}

for r = 0; r < 3; r = r + 1 {
  let ms = t.rounds[r].matches
  for j = 0; j < ms.length(); j = j + 1 {
    t = match t.record_result(ms[j].id, 2, j % 2) {
      Ok(next) => next
      Err(err) => abort(err.message())
    }
  }
  if r < 2 {
    t = match t.pair_next_round() {
      Ok(next) => next
      Err(err) => abort(err.message())
    }
  }
}

let rows = match t.standings() {
  Ok(r) => r
  Err(err) => abort(err.message())
}
// 渲染 GFM Markdown 积分榜（含 BH / MBH）与 JSON 往返持久化
let md = @moonleague.render_swiss_standings_markdown(rows)
let json_snapshot = t.to_json_string(indent=2)

// 直接取瑞士轮前 4 种子进入半决赛 BO3 / 决赛 BO5 的单败淘汰季后赛
let seeds = match @moonleague.top_seeds_from_swiss_standings(rows, 4) {
  Ok(s) => s
  Err(err) => abort(err.message())
}
let bracket = match
  @moonleague.generate_single_elimination_with_finals(
    seeds,
    @moonleague.SeriesFormat::bo3(),
    @moonleague.SeriesFormat::bo5(),
  ) {
  Ok(b) => b
  Err(err) => abort(err.message())
}
```

### 2. 边界异常拦截（零 panic）

```moonbit
// 拒绝偶数局制（BO2）
@moonleague.SeriesFormat::new(2) // => Err(InvalidBestOf(2))

// 拒绝超目标胜场比分（BO3 录入 3:0）
@moonleague.validate_score(@moonleague.SeriesFormat::bo3(), 3, 0)
// => Err(ScoreExceedsTarget(3, 0, 2))

// 拒绝平局（BO3 录入 1:1）
@moonleague.validate_score(@moonleague.SeriesFormat::bo3(), 1, 1)
// => Err(DrawNotAllowed(1))

// 拒绝含重复键的畸形 JSON
@moonleague.decode_standings_config_json(
  "{\"schema_version\":1,\"schema_version\":1,\"kind\":\"standings_config\"}",
) // => Err(InvalidJson(...))
```

---

## 核心模块与边界保障总览

| 模块 | 文件 | 状态 | 覆盖的核心不变量与边界条件 |
| --- | --- | --- | --- |
| **CSV 与 iCalendar 导出器** | `csv.mbt`, `csv_test.mbt`, `ical.mbt`, `ical_test.mbt` | **已完成 (`v0.6.0`)** | 全部 5 种赛制与积分榜 RFC 4180 CSV 导出（自定义分隔符/CRLF/防公式注入转义）；零 I/O RFC 5545 `.ics` 日历导出（格里高利历校验 `UtcDateTime`、UTF-8 安全 75 字节 CRLF 折行、文本转义与 `default`/`broadcast` 预设） |
| **纯前端静态交互演示页** | `web_bridge/bridge.mbt`, `web_bridge/bridge_test.mbt`, `demo/`, `scripts/build_demo.sh` | **已完成 (`v0.6.0`)** | 纯 MoonBit → ESM JS 桥接包（`supported_targets = "js"`）、5 套交互式示例赛程、复用 MoonBit SVG 渲染（亮/暗主题 + 手机端可读缩放与触控滑动）、中英切换、自定义建赛、XSS/非法比分/篡改 JSON 实时守卫与 Markdown / CSV / iCalendar / JSON / SVG 导出 |
| 领域模型与基础校验 | `types.mbt`, `moonleague_test.mbt` | 已完成 | 25 种显式 `LeagueError`（均含 `.message()`）、`SeriesFormat::new` 奇数局制校验、`validate_teams` 去空白与判重 |
| `BO(2k-1)` 比分状态机 | `score.mbt`, `score_test.mbt` | 已完成 | 拦截负分、平局、未分胜负、超胜场上限及重复覆写；严格区分 `Completed` 与 `Forfeit` |
| 单/双循环赛程生成器 | `round_robin.mbt`, `round_robin_test.mbt` | 已完成 | Circle/Berger 确定性轮转；奇数队每半程恰好轮空 1 次；双循环主客场对称翻转 |
| 可配置积分榜与破同分 | `standings.mbt`, `standings_test.mbt` | 已完成 | 可定制胜/负/弃权罚分与排序链；防死循环递归 `HeadToHead` 小表（支持 3 队及以上连环套与半程未交手跳过） |
| **多阶段小组赛→淘汰赛引擎** | `group_stage.mbt`, `group_stage_test.mbt` | **已完成 (`v0.4.0`)** | 蛇形分档入组、独立单/双循环小组赛、匈牙利算法最优跨组防同组早遇种子排布（4 组×前 2 严格分置上下半区）、无缝衔接单败/双败季后赛、严格阶段门禁与多拓扑随机不变量压测 |
| **SVG 淘汰树可视化渲染器** | `svg.mbt`, `svg_test.mbt` | **已完成 (`v0.4.0`)** | 零依赖纯 MoonBit 输出单败/双败/多阶段 SVG，支持 Light/Dark 双主题、正交连线、BYE/FF/Reset 标识、长名省略与严格 XML 1.0 防 XSS 转义 |
| **双败淘汰赛制引擎** | `double_elim.mbt`, `double_elim_test.mbt` | **已完成 (`v0.3.0`)** | 任意队数 `N >= 2`、`Bye`/`DoubleBye` 级联自动推导、胜者组落败跨半区防早遇映射、可配置总决赛 Reset 加赛（`NotNeeded` / 触发加赛 / 关闭 Reset）、覆盖 `N=2..16` 30 组随机不变量压测 |
| **瑞士轮与 Buchholz 引擎** | `swiss.mbt`, `swiss_test.mbt` | **已完成 (`v0.2.0`)** | 同分优先 + FIDE Dutch Slide、剪枝回溯 + 前瞻防死局、零重复对阵、奇数队单次轮空公平分配、主客场平衡、`Buchholz` / `MedianBuchholz` 破同分、21 场随机不变量压测 |
| 单败淘汰季后赛树 | `bracket.mbt`, `bracket_test.mbt` | 已完成 | 任意队数（含非 2 的幂次）高顺位首轮轮空（零 bye-vs-bye）、自动晋级、独立决赛赛制、支持从循环赛或瑞士轮榜单直接建树 |
| GFM Markdown 渲染器 | `render.mbt`, `render_test.mbt` | 已完成 | 零依赖渲染循环赛/瑞士轮/多阶段小组赛积分榜与赛程及单败/双败淘汰赛树；安全转义 `\|`、`\`、`\r`、`\n` |
| 严格 JSON 编解码器 | `codec.mbt`, `codec_test.mbt` | 已完成 | `schema_version = 1` 往返编解码（支持配置、积分榜、循环赛、瑞士轮、多阶段小组赛、单败与双败淘汰赛树）；拦截重复键、浮点伪装整数、重赛篡改、积分/胜负算术矛盾与种子/晋级树/Reset 状态错位 |

---

## 测试覆盖与 CI 质量门禁

- **百级黑盒边界测试 + 文档测试 + 随机不变量压测**：
  - 覆盖 **113 项**跨全平台核心自动化测试 + **4 项** `web_bridge` JS 桥接测试（JS 目标共 **117 项**，含 7 段由 `moon test` 直接编译运行的 `README.mbt.md` 文档测试、32 项 CSV/iCalendar RFC 合规与安全测试、覆盖 4–10 队偶/奇数共 21 场瑞士轮、`N = 2..16` 共 30 场双败淘汰与 6 组多阶段跨组淘汰拓扑的确定性 PRNG 随机不变量压测，以及 SVG XML/XSS 转义安全测试）。
- **跨平台持续集成（GitHub Actions）**：
  - `stable_check.yml`（阻塞门禁）：在 `ubuntu-latest` 与 `windows-latest` 上校验 `moon check --deny-warn`、`moon info && moon fmt` 零漂移、全目标 `moon test --target all`（debug + `--release`）与 `moon run cmd/main`。
  - `macos_check.yml`（可选非阻塞）：支持手动触发 `macos-15` / `macos-15-intel` / `macos-latest` 验证。
  - `release.yml`：按版本标签自动校验并发布对应 GitHub Release。

---

## 项目目录结构

```text
moonleague/
├── moon.mod              # MoonBit 模块清单（loghinm/moonleague v0.6.0）
├── README.md             # 双语主页（软链至 README.mbt.md，含 mbt check 文档测试）
├── README_zh.md          # 简体中文完整文档（本文件）
├── CHANGELOG.md          # 版本变更记录
├── moonleague.mbt        # 包入口与 version()
├── types.mbt             # 核心领域类型、SeriesFormat、validate_teams、LeagueError
├── score.mbt             # BO(2k-1) 比分校验与弃权状态机
├── round_robin.mbt       # 单/双循环赛程生成器（Circle/Berger）
├── standings.mbt         # 可配置积分榜与防死循环 HeadToHead 破同分
├── swiss.mbt             # 确定性瑞士轮配对与 Buchholz 破同分引擎
├── bracket.mbt           # 单败淘汰树与自动晋级
├── double_elim.mbt       # 双败淘汰树（BYE 级联、防早遇映射与总决赛 Reset 加赛）
├── group_stage.mbt       # 多阶段小组赛→淘汰赛编排引擎（蛇形分档 + 最优跨组交叉）
├── svg.mbt               # 零依赖纯 MoonBit SVG 淘汰树渲染器（Light/Dark + XML 转义）
├── csv.mbt               # RFC 4180 CSV 导出器（含防电子表格公式注入转义）
├── ical.mbt              # 零 I/O RFC 5545 iCalendar (.ics) 日历导出器（UTF-8 安全折行）
├── render.mbt            # 零依赖 GFM Markdown 报表渲染器
├── codec.mbt             # 带 Schema 版本控制的严格 JSON 往返编解码
├── *_test.mbt            # 百级黑盒边界测试与瑞士轮/双败/多阶段/SVG/CSV/iCal 自动化测试
├── web_bridge/           # 纯 MoonBit -> ESM JS 桥接包与单元测试
├── demo/                 # 零后端静态交互式演示页（HTML/CSS/JS + 编译后的静态引擎 + NOTICE/LICENSE）
├── scripts/build_demo.sh # 可复现的一键编译同步演示引擎及 NOTICE 脚本
├── LICENSE               # Apache-2.0 开源协议
├── NOTICE                # 归属与第三方署名声明（含完整上游 moonbitlang/core NOTICE）
├── docs/assets/          # 生成的 Light/Dark SVG 样图与演示页桌面/手机实测截图
├── docs/releases/        # 各版本 GitHub Release 发布说明
└── cmd/main/main.mbt     # 端到端完整赛事管线可运行示例
```

## 开源协议与署名声明

- 本项目采用 [Apache-2.0](LICENSE) 协议开源。
- 随仓及演示包分发的编译产物 `demo/engine/moonleague_bridge.js` 包含来自 [`moonbitlang/core`](https://github.com/moonbitlang/core)（Apache-2.0，由 **International Digital Economy Academy** / <https://www.idea.edu.cn/> 开发）的编译后标准库实现。
- 完整上游 `NOTICE` 开发者署名与第三方开源声明已按 Apache-2.0 第 4(d) 条随仓库与演示包保留在 [NOTICE](NOTICE)、[demo/NOTICE](demo/NOTICE) 及 [demo/engine/NOTICE](demo/engine/NOTICE) 中。
