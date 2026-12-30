# MoonLeague (`loghinm/moonleague`)

> **Language / 语言**: English & Bilingual | [简体中文完整文档 (README_zh.md)](README_zh.md)
> **Live Interactive Demo / 在线交互演示**: **[https://loghinm.github.io/moonleague/](https://loghinm.github.io/moonleague/)** (GitHub Pages · Zero-Backend / 零后端纯前端)

Pure-logic, zero-dependency tournament & league engine written in **MoonBit**.
纯逻辑、零第三方依赖的 **MoonBit** 电竞与体育赛事联赛引擎（全平台支持 `wasm` / `wasm-gc` / `js` / `native`）。

## Overview / 项目简介

`MoonLeague` provides deterministic, boundary-safe core primitives for esports and sports tournament management—covering **multi-stage Group Stage -> Playoffs orchestration (serpentine seeding + optimal cross-group anti-same-group-clash seeding)**, **zero-dependency SVG bracket visualization (Light/Dark themes + strict XML 1.0 escaping)**, **RFC 4180 CSV (with spreadsheet formula-injection guard) & RFC 5545 iCalendar (`.ics`) schedule exports**, **double-elimination brackets with cascading BYEs & Grand Final Reset**, **Swiss-system pairing & Buchholz tiebreakers**, **round-robin scheduling**, **generalized `BO(2k-1)` match validation**, **league standings with cycle-safe Head-to-Head tiebreakers**, **single-elimination playoffs brackets**, **GFM Markdown reporting**, and **strict schema-versioned JSON import/export**.

`MoonLeague` 为赛事与联赛系统提供确定性、零异常崩溃的核心算法库，完整覆盖：**多阶段「小组赛→淘汰赛」编排引擎（蛇形分档、独立小组循环与匈牙利算法最优跨组交叉防同组早遇种子排布）**、**零依赖纯 MoonBit SVG 淘汰树可视化渲染器（亮/暗主题与严格 XML 1.0 防注入转义）**、**RFC 4180 CSV（含防公式注入转义）与 RFC 5545 iCalendar（`.ics`）日历赛程导出**、**双败淘汰赛制引擎（任意队数、BYE 级联、防早遇映射与总决赛 Reset 加赛）**、**瑞士轮（Swiss-system）确定性配对与 Buchholz 破同分引擎**、单/双循环赛程生成、泛化 `BO(2k-1)` 比分与弃权状态机、防死循环相互战绩积分榜、单败淘汰季后赛树、GFM Markdown 报表渲染以及严格 JSON 往返编解码。

- **100% pure core library / 纯核心库**：零第三方依赖、零核心层 I/O，可无缝编译运行于 `wasm`、`wasm-gc`、`js` 与 `native`。
- **Explicit error modeling / 显式边界错误处理**：所有公开 API 均返回 `Result[T, LeagueError]`（覆盖 25 种显式错误变体）并附带 `.message()` 可读诊断，拒绝非法输入时不 panic。
- **Judge-ready end-to-end pipeline / 端到端完整赛事管线**：`cmd/main` 演示「6 队 3 轮 BO3 瑞士轮 → Buchholz 排名与 JSON 往返校验 → 前 4 单败季后赛 → 5 队循环赛与边界拦截 → 6 队双败淘汰（含 Reset 加赛与暗色 SVG）→ 8 队多阶段小组赛→淘汰赛与亮色 SVG → RFC 4180 CSV 防公式注入导出与 RFC 5545 iCalendar 广播赛程导出」完整闭环。

## Interactive Zero-Backend Static Web Demo (`v0.5.0`) / 纯前端零后端静态交互式演示页

> **Live Demo / 在线试玩**: **[https://loghinm.github.io/moonleague/](https://loghinm.github.io/moonleague/)** — runs 100% in your browser via GitHub Pages (zero backend, no install required / 浏览器打开即玩).

MoonLeague ships a **zero-backend, pure-static interactive web demo** in [`demo/`](demo/) powered directly by the MoonBit core engine compiled to an ES Module JS bridge ([`web_bridge/`](web_bridge/) -> `demo/engine/moonleague_bridge.js`, ~140 KiB gzip):

- **5 Showcase Presets**: 8-Team Group Stage -> Playoffs (Hungarian anti-clash seeding), 6-Team Double-Elimination (Grand Final Reset ready), 8-Team Single-Elimination, 6-Team Swiss-System (Buchholz + Top-4 SVG playoffs), and 5-Team Odd Round-Robin.
- **Live MoonBit SVG Bracket & Mobile Legibility**: Reuses `to_svg()` / `to_playoff_svg()` with Light/Dark theme switching, one-click SVG download, zoom toolbar (`-` / Fit / `100%` / `+`), and a mobile legibility floor with smooth touch panning so wide Double-Elimination trees stay crisp on phone screens.
- **Interactive Match Desk & Zero-Panic Boundary Guards**: Quick BO1/BO3/BO5 score taps, forfeit (`FF`) buttons, custom score input (try `3:0` in BO3 to trigger live `LeagueError` guard banners), Custom Tournament Builder with one-click XSS injection escape verification, and live Markdown / CSV / iCalendar (`.ics`) / SVG / strict JSON v1 export & tamper-checked re-import.

```sh
# Rebuild the static MoonBit -> ESM JS bridge bundle (requires MoonBit toolchain)
./scripts/build_demo.sh

# Serve the static demo locally (no backend, no npm build step required)
python3 -m http.server -d demo 8080
# Open http://localhost:8080
```

### Demo Preview Screenshots (Desktop Light / Dark & 390px Mobile) / 演示页实测截图

| Desktop — Group Stage -> Playoffs (Light) | Desktop — Double-Elimination Reset (Dark) | Mobile 390px — Responsive Touch-Pan & Zoom |
| :---: | :---: | :---: |
| ![Desktop Group Stage Light](docs/assets/demo_desktop_group_stage.png) | ![Desktop Double-Elimination Dark](docs/assets/demo_desktop_double_elim_dark.png) | ![Mobile 390px Responsive](docs/assets/demo_mobile_390px.png) |

## SVG Bracket Visualization Preview / SVG 淘汰树可视化预览

Generated directly by `SingleEliminationBracket::to_svg()`, `DoubleEliminationBracket::to_svg()`, and `GroupStageTournament::to_playoff_svg()` with zero external dependencies and strict XML 1.0 escaping:

### Single-Elimination Playoffs (Light Theme)

![Single-Elimination Playoffs Light SVG](docs/assets/playoffs_single_elim.svg)

### Double-Elimination with Grand Final Reset (Dark Theme)

![Double-Elimination Dark SVG](docs/assets/playoffs_double_elim_dark.svg)

## Swiss-System Pairing & Tiebreaker Rules / 瑞士轮配对与破同分规则

1. **Deterministic Score-Group Pairing（同分优先 + FIDE Dutch Slide）**：每轮基于当前积分榜排序，优先在同分档内采用上半区对下半区（FIDE Dutch slide）配对；跨分档浮动时严格最小化积分差 `|pts(u) - pts(v)|`，同差值优先匹配更高排名对手。
2. **Strict Rematch Avoidance（严格避免重复对阵 + 剪枝回溯）**：任意两支队伍在整届瑞士轮中至多交手一次。搜索器内置度为 0 拦截、度为 1 强制邻居冲突检测以及 BFS 连通分量奇偶剪枝，在贪心陷入死局时自动确定性回溯寻找无重复对阵完美匹配。
3. **Fair Odd-Team BYE（奇数队公平轮空）**：奇数队参赛时，每轮仅产生 1 个 `BYE`，优先分配给**当前排名最低且尚未轮空**的队伍（若导致其余队伍无法无重配对则向上回溯）；每队整届至多轮空 1 次，轮空得分独立计入 `byes` 而不虚增 `played` 或伪造小局比分。
4. **Side Balance（主客场平衡）**：跨轮追踪各队主/客场差值，自动平衡先手/主场分配。
5. **Buchholz & Median-Buchholz（对手分与中位对手分破同分）**：
   - `Buchholz` = 已完赛实际对手的当前总积分之和（轮空轮不引入虚拟对手）；
   - `MedianBuchholz`（Cut-1）= 当实际完赛场次 `>= 3` 时去掉 1 个最高对手分与 1 个最低对手分后的总和，否则为 `0`；
   - 默认排序链：`MatchPoints -> Buchholz -> MedianBuchholz -> GameDiff -> GamesWon -> HeadToHead -> SeedAsc -> NameAsc`。

## Quick Start / 快速开始

```sh
moon check --deny-warn
moon test
moon run cmd/main
```

## Usage Examples (Compiler-Verified via `moon test`) / 编译器验证使用示例

All code blocks below are executed automatically by `moon test`.
以下代码示例均通过 `mbt check` 接入 `moon test`，每次构建自动验证。

### 1. Swiss-System Stage, Buchholz Standings & Playoff Progression / 瑞士轮、Buchholz 破同分与季后赛晋级

```mbt check
///|
test "readme swiss pairing buchholz playoffs and json" {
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

  assert_eq(t.is_complete(), true)
  let rows = match t.standings() {
    Ok(r) => r
    Err(err) => abort(err.message())
  }
  assert_eq(
    @moonleague.render_swiss_standings_markdown(rows).contains("| BH | MBH |"),
    true,
  )
  assert_eq(
    @moonleague.decode_swiss_tournament_json(t.to_json_string(indent=2)),
    Ok(t),
  )

  // Advance top 4 Swiss qualifiers directly into a BO3/BO5 playoff bracket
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
  assert_eq(bracket.playable_matches().length(), 2)
}
```

### 2. Round-Robin Schedule, Standings & Markdown Report / 循环赛、积分榜与 Markdown 报表

```mbt check
///|
test "readme round-robin standings and markdown" {
  let sched = match
    @moonleague.generate_round_robin(
      ["T1", "GenG", "BLG"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ) {
    Ok(s) => s
    Err(err) => abort(err.message())
  }
  assert_eq(sched.rounds.length(), 3)
  assert_eq(sched.total_matches(), 3)

  let m1 = sched.all_matches()[0]
  let m2 = sched.all_matches()[1]
  let sched = match sched.record_result(m1.id, 2, 1) {
    Ok(s) => s
    Err(err) => abort(err.message())
  }
  let sched = match sched.record_forfeit(m2.id, m2.home) {
    Ok(s) => s
    Err(err) => abort(err.message())
  }

  let rows = match sched.standings(@moonleague.StandingsConfig::default()) {
    Ok(r) => r
    Err(err) => abort(err.message())
  }
  assert_eq(rows.length(), 3)
  assert_eq(
    @moonleague.render_standings_markdown(rows).contains("| Rank | Team |"),
    true,
  )
  assert_eq(
    sched.to_markdown().contains("## Round-Robin Schedule (Single Leg, BO3)"),
    true,
  )
}
```

### 3. Top-Seeded Single-Elimination Playoffs & Strict JSON Round-Trip / 单败淘汰季后赛与严格 JSON 往返

```mbt check
///|
test "readme playoffs bracket and json round-trip" {
  let b0 = match
    @moonleague.generate_single_elimination_with_finals(
      ["T1", "GenG", "BLG"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  assert_eq(b0.playable_matches().length(), 1)

  let b1 = match b0.record_result(2, 2, 1) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  let b2 = match b1.record_result(3, 3, 2) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  assert_eq(b2.is_complete(), true)
  assert_eq(b2.champion(), Some("T1"))
  assert_eq(b2.runner_up(), Some("GenG"))

  let payload = b2.to_json_string(indent=2)
  assert_eq(@moonleague.decode_bracket_json(payload), Ok(b2))
}
```

### 4. Double-Elimination Bracket with BYE Cascade & Grand Final Reset / 双败淘汰、BYE 级联与总决赛 Reset

```mbt check
///|
test "readme double elimination reset and json" {
  let mut de = match
    @moonleague.generate_double_elimination_with_options(
      ["T1", "GenG", "BLG", "G2", "TL"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
      true,
    ) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  while !de.is_complete() {
    let m = de.playable_matches()[0]
    let (hs, as_) = match m.side {
      GrandFinal => (1, 3)
      GrandFinalReset => (2, 3)
      _ => (2, 0)
    }
    de = match de.record_result(m.id, hs, as_) {
      Ok(next) => next
      Err(err) => abort(err.message())
    }
  }
  assert_eq(de.is_reset_triggered(), true)
  assert_eq(de.to_markdown().contains("### Grand Final Reset"), true)
  assert_eq(
    @moonleague.decode_double_elimination_json(de.to_json_string(indent=2)),
    Ok(de),
  )
}
```

### 5. Multi-Stage Group Stage -> Playoffs & Zero-Dependency SVG Rendering / 多阶段小组赛→淘汰赛与 SVG 渲染

```mbt check
///|
test "readme group stage to playoffs and svg rendering" {
  let cfg = match @moonleague.GroupStageConfig::default_single_elim(2, 2) {
    Ok(c) => c
    Err(err) => abort(err.message())
  }
  let mut gs = match
    @moonleague.generate_group_stage(
      ["T1", "GenG", "BLG", "HLE", "G2", "TES", "TL", "FLY"],
      cfg,
    ) {
    Ok(t) => t
    Err(err) => abort(err.message())
  }
  for g = 1; g <= gs.group_count(); g = g + 1 {
    let ms = gs.get_group(g).unwrap().schedule.all_matches()
    for i = 0; i < ms.length(); i = i + 1 {
      gs = match gs.record_group_result(g, ms[i].id, 2, i % 2) {
        Ok(next) => next
        Err(err) => abort(err.message())
      }
    }
  }
  gs = match gs.advance_to_playoffs() {
    Ok(next) => next
    Err(err) => abort(err.message())
  }
  let svg = gs
    .to_playoff_svg(
      options=@moonleague.SvgOptions::dark(title="Worlds Playoffs <2026>"),
    )
    .unwrap()
  assert_eq(svg.has_prefix("<svg xmlns=\"http://www.w3.org/2000/svg\""), true)
  assert_eq(svg.contains("<title>Worlds Playoffs &lt;2026&gt;</title>"), true)
  assert_eq(
    @moonleague.decode_group_stage_json(gs.to_json_string(indent=2)),
    Ok(gs),
  )
}
```

### 6. RFC 4180 CSV (Formula-Safe) & RFC 5545 iCalendar (`.ics`) Export / CSV 与 iCalendar 日历导出

```mbt check
///|
test "readme csv formula guard and icalendar export" {
  let rr = match
    @moonleague.generate_round_robin(
      ["=SUM(A1:A2)", "Alpha, \"Pro\"", "T1"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ) {
    Ok(s) => s
    Err(err) => abort(err.message())
  }

  // RFC 4180 CRLF CSV with spreadsheet formula-injection sanitization
  let csv = rr.to_csv(options=@moonleague.CsvOptions::rfc4180())
  assert_eq(csv.contains("'=SUM(A1:A2)"), true)
  assert_eq(csv.contains("\"Alpha, \"\"Pro\"\"\""), true)
  assert_eq(csv.contains("\r\n"), true)

  // RFC 5545 iCalendar (.ics) with deterministic UTC timestamps & CRLF folding
  let kickoff = match @moonleague.UtcDateTime::new(2026, 12, 30, 12, 0, 0) {
    Ok(dt) => dt
    Err(err) => abort(err.message())
  }
  let ics = match
    rr.to_ical(
      @moonleague.IcalOptions::broadcast(
        kickoff,
        calendar_name="MoonLeague Worlds; 2026",
        location="Main Arena, Hall A",
      ),
    ) {
    Ok(v) => v
    Err(err) => abort(err.message())
  }
  assert_eq(ics.has_prefix("BEGIN:VCALENDAR\r\n"), true)
  assert_eq(ics.contains("X-WR-CALNAME:MoonLeague Worlds\\; 2026\r\n"), true)
  assert_eq(ics.has_suffix("END:VCALENDAR\r\n"), true)
}
```

### 7. Explicit Boundary Rejection Guarantees / 显式边界拦截保障

```mbt check
///|
test "readme boundary rejections" {
  assert_eq(
    @moonleague.SeriesFormat::new(2),
    Err(@moonleague.LeagueError::InvalidBestOf(2)),
  )
  assert_eq(
    @moonleague.validate_score(@moonleague.SeriesFormat::bo3(), 3, 0),
    Err(@moonleague.LeagueError::ScoreExceedsTarget(3, 0, 2)),
  )
  assert_eq(
    @moonleague.validate_score(@moonleague.SeriesFormat::bo3(), 1, 1),
    Err(@moonleague.LeagueError::DrawNotAllowed(1)),
  )

  let dup_json = "{\"schema_version\":1,\"schema_version\":1,\"kind\":\"standings_config\"}"
  assert_eq(
    match @moonleague.decode_standings_config_json(dup_json) {
      Err(InvalidJson(_)) => true
      _ => false
    },
    true,
  )
}
```

## Implemented Modules & Boundary Guarantees / 核心模块总览

| Module | File(s) | Status | Key Invariants & Edge Cases Covered |
| --- | --- | --- | --- |
| **CSV & iCalendar Exporters** | `csv.mbt`, `csv_test.mbt`, `ical.mbt`, `ical_test.mbt` | **Done (v0.6.0)** | RFC 4180 CSV for all 5 tournament formats & standings with custom delimiter/CRLF/spreadsheet formula-injection guard; zero-IO RFC 5545 `.ics` calendar export with validated Gregorian `UtcDateTime`, UTF-8-safe 75-octet CRLF folding, text escaping, and `default`/`broadcast` presets |
| **Static Web Demo & JS Bridge** | `web_bridge/bridge.mbt`, `web_bridge/bridge_test.mbt`, `demo/`, `scripts/build_demo.sh` | **Done (v0.6.0)** | Pure MoonBit -> ESM JS `foreign_library` (`supported_targets = "js"`), 5 interactive presets, live Light/Dark SVG viewer with mobile zoom & touch-pan legibility, bilingual ZH/EN UI, custom tournament builder with XSS escape test, live `LeagueError` score/JSON guards, and one-click Markdown / CSV / iCalendar / SVG / JSON v1 exports |
| Domain Model & Validation | `types.mbt`, `moonleague_test.mbt` | Done | Explicit 25-variant `LeagueError` with `.message()`, `SeriesFormat::new`, `validate_teams` |
| `BO(2k-1)` Score Engine | `score.mbt`, `score_test.mbt` | Done | Rejects negatives, draws, undecided series, `> k` scores, overwriting decided matches; separates `Completed` vs `Forfeit` |
| Round-Robin Scheduler | `round_robin.mbt`, `round_robin_test.mbt` | Done | Circle/Berger rotation for single & double leg; odd-team single `BYE` per leg; symmetric home/away flip |
| Standings & Tiebreakers | `standings.mbt`, `standings_test.mbt` | Done | Configurable scoring & tiebreakers, cycle-safe Head-to-Head mini-table, partial-season & forfeit-penalty support |
| **Multi-Stage Group -> Playoffs** | `group_stage.mbt`, `group_stage_test.mbt` | **Done (v0.4.0)** | Serpentine seeding, independent single/double-leg RR groups, Hungarian-algorithm optimal cross-group anti-same-group-clash seeding (opposite bracket halves for 4x2), Single- & Double-Elimination playoffs, strict lifecycle guards, randomized invariant fuzzing |
| **SVG Bracket Visualizer** | `svg.mbt`, `svg_test.mbt` | **Done (v0.4.0)** | Zero-dependency pure MoonBit SVG renderer for Single- & Double-Elimination (and `GroupStageTournament::to_playoff_svg`), Light/Dark themes, orthogonal connectors, BYE/Forfeit/Reset badges, strict XML 1.0 escaping (anti-XSS) |
| **Double-Elimination Bracket** | `double_elim.mbt`, `double_elim_test.mbt` | **Done (v0.3.0)** | Arbitrary `N >= 2`, cascading `Bye`/`DoubleBye`, cross-bracket anti-early-rematch drop-down, configurable Grand Final Reset (`NotNeeded` vs triggered), 30-scenario `N=2..16` randomized invariant fuzzing |
| **Swiss-System & Buchholz Engine** | `swiss.mbt`, `swiss_test.mbt` | **Done (v0.2.0)** | Deterministic FIDE Dutch slide same-score pairing, pruned backtracking rematch avoidance, fair single-BYE odd-team handling, home/away side balance, Buchholz & Median-Buchholz tiebreakers, randomized invariant fuzzing |
| Single-Elimination Bracket | `bracket.mbt`, `bracket_test.mbt` | Done | Non-power-of-2 seed-aware first-round byes (zero bye-vs-bye), automatic advancement, configurable finals format, direct seeding from Round-Robin or Swiss standings |
| Markdown Renderer | `render.mbt`, `render_test.mbt` | Done | Zero-dependency GFM Markdown tables for standings, round-robin schedules, Swiss rounds/standings, multi-stage group tournaments, and single/double-elimination brackets with safe cell escaping |
| JSON Import / Export | `codec.mbt`, `codec_test.mbt` | Done | Schema-versioned (`v1`) strict JSON codecs for configs, standings, schedules, Swiss tournaments, multi-stage group tournaments, and single/double-elimination brackets; rejects duplicate keys, malformed scores, rematches, and structural/seeding/Reset tampering |

## Project Layout / 项目目录结构

```text
moonleague/
├── moon.mod              # Module manifest (loghinm/moonleague v0.6.0) / 模块清单
├── README.md             # Bilingual homepage (symlink -> README.mbt.md) / 双语主页
├── README_zh.md          # Complete Simplified Chinese README / 简体中文完整文档
├── CHANGELOG.md          # Release changelog / 版本变更记录
├── moonleague.mbt        # Package entrypoint & version() / 包入口
├── types.mbt             # Domain types, SeriesFormat, validate_teams, LeagueError / 核心类型与错误
├── score.mbt             # BO(2k-1) score validation & forfeit recording / 比分与弃权状态机
├── round_robin.mbt       # Circle/Berger single & double round-robin scheduler / 循环赛程
├── standings.mbt         # Configurable standings & cycle-safe HeadToHead tiebreakers / 积分榜
├── swiss.mbt             # Deterministic Swiss-system pairing & Buchholz tiebreaker engine / 瑞士轮与 Buchholz
├── bracket.mbt           # Single-elimination bracket with seed-aware byes & advancement / 单败淘汰树
├── double_elim.mbt       # Double-elimination bracket with BYE cascades & Grand Final Reset / 双败淘汰树
├── group_stage.mbt       # Multi-stage Group Stage -> Playoffs orchestration engine / 多阶段小组赛→淘汰赛引擎
├── svg.mbt               # Zero-dependency SVG bracket renderer (Light/Dark + XML escaping) / SVG 淘汰树渲染器
├── csv.mbt               # RFC 4180 CSV exporter with spreadsheet formula-injection guard / RFC 4180 CSV 导出
├── ical.mbt              # Zero-IO RFC 5545 iCalendar (.ics) exporter with UTF-8 folding / RFC 5545 iCalendar 导出
├── render.mbt            # Zero-dependency GFM Markdown renderers / Markdown 报表渲染
├── codec.mbt             # Schema-versioned strict JSON import/export codecs / 严格 JSON 编解码
├── *_test.mbt            # 100+ blackbox boundary & randomized invariant tests / 百级黑盒与随机不变量测试
├── web_bridge/           # Pure MoonBit -> ESM JS bridge package & tests / 纯前端 ESM JS 桥接包
├── demo/                 # Zero-backend static interactive web demo (HTML/CSS/JS + compiled bridge + NOTICE/LICENSE) / 静态演示页
├── scripts/build_demo.sh # Reproducible script rebuilding demo/engine/moonleague_bridge.js & syncing NOTICE / 演示包构建脚本
├── LICENSE               # Apache License 2.0 / 开源协议
├── NOTICE                # Attribution notices including upstream moonbitlang/core NOTICE / 上游署名声明
├── docs/assets/          # Generated SVG bracket previews & desktop/mobile demo screenshots / SVG 样图与演示页截图
├── docs/releases/        # Versioned GitHub Release notes / 发布说明
└── cmd/main/main.mbt     # End-to-end runnable tournament pipeline demo / 端到端命令行演示
```

## License & Notices / 开源协议与署名声明

- Licensed under [Apache-2.0](LICENSE).
- The distributed static demo bundle (`demo/engine/moonleague_bridge.js`) includes compiled runtime and standard-library implementations from [`moonbitlang/core`](https://github.com/moonbitlang/core) (Apache-2.0), developed at **International Digital Economy Academy** (<https://www.idea.edu.cn/>).
- Full upstream attribution and third-party notices are preserved in [NOTICE](NOTICE) as well as alongside the demo distribution in [demo/NOTICE](demo/NOTICE) and [demo/engine/NOTICE](demo/engine/NOTICE).
