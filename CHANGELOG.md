# Changelog

All notable changes to `loghinm/moonleague` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.6.0] - 2026-12-29

### Added

- **RFC 4180 CSV Exporter with Spreadsheet Formula-Injection Guard (`csv.mbt`, `csv_test.mbt`)**:
  - Added `CsvOptions` (`default`, `rfc4180`, `raw`) supporting configurable delimiters (`,`, `;`, `\t`), header toggling, LF/CRLF line endings, and spreadsheet formula-injection sanitization (`=`, `+`, `-`, `@`, `\t`, `\r` prefixing on text cells while keeping negative numeric stats intact).
  - Export functions and `.to_csv()` convenience methods across every format: `export_standings_csv`, `export_swiss_standings_csv`, `export_round_robin_csv`, `export_swiss_csv`, `export_bracket_csv`, `export_double_elimination_csv`, `export_group_stage_csv`, and `export_group_stage_standings_csv`.
- **Zero-IO RFC 5545 iCalendar (`.ics`) Exporter (`ical.mbt`, `ical_test.mbt`, `types.mbt`)**:
  - Added `UtcDateTime` (`new`, `add_minutes`, `to_ical_string`) using exact Gregorian civil-date math (Howard Hinnant algorithm) with strict leap-year & 1970–9999 UTC validation (`LeagueError::InvalidCalendarConfig`).
  - Added `IcalOptions` (`default`, `broadcast`) with RFC 5545 text escaping, UTF-8-safe 75-octet CRLF line folding (`\r\n `), `CONFIRMED` / `TENTATIVE` event statuses, and optional completed/TBD filtering.
  - Export functions and `.to_ical(options)` convenience methods across all 5 tournament formats: `export_round_robin_ical`, `export_swiss_ical`, `export_bracket_ical`, `export_double_elimination_ical`, and `export_group_stage_ical`.
- **100+ Automated Test Suite Expansion (`*_test.mbt`, `web_bridge/bridge_test.mbt`, `README.mbt.md`)**:
  - Expanded test coverage from 65 to **117 automated tests on JS target** (**113 cross-target core + doc tests** across `wasm`, `wasm-gc`, `js`, `native`, plus 4 `web_bridge` JS tests), covering 32 new CSV/iCalendar tests and deep boundary regressions across `types`, `score`, `round_robin`, `standings`, `bracket`, `render`, `codec`, and `svg`.
- **Web Demo, CLI Pipeline & Bilingual Documentation (`web_bridge/`, `demo/`, `cmd/main/main.mbt`, `README.mbt.md`, `README_zh.md`)**:
  - Exposed live `csv`, `standings_csv`, and `ical` fields from `web_bridge` and added one-click `CSV` and `iCal (.ics)` preview/copy/download tabs to the static interactive web demo.
  - Added Stage 6 (CSV formula-guard & iCalendar broadcast export + leap-year boundary rejection) to `cmd/main/main.mbt` and compiler-verified `mbt check` Example #6 to `README.mbt.md`.

## [0.5.0] - 2026-12-29

### Added

- **Pure MoonBit -> ES Module JS Bridge (`web_bridge/`, `scripts/build_demo.sh`)**:
  - Added JS-target `foreign_library` package `loghinm/moonleague/web_bridge` (`supported_targets = "js"`, ESM output) exposing zero-panic JSON-enveloped APIs (`engine_version`, `schema_version`, `list_presets_json`, `load_preset_json`, `create_tournament_json`, `inspect_tournament_json`, `record_result_json`, `record_forfeit_json`, `advance_stage_json`) with blackbox tests in `web_bridge/bridge_test.mbt`.
  - Added reproducible build script `scripts/build_demo.sh` compiling `--target js --release` and syncing `demo/engine/moonleague_bridge.js` (~140 KiB gzip) + TypeScript declaration files.
- **Zero-Backend Static Interactive Web Demo (`demo/index.html`, `demo/styles.css`, `demo/app.js`)**:
  - 5 built-in showcase presets: 8-Team Group Stage -> Playoffs (Hungarian anti-clash seeding), 6-Team Double-Elimination (Grand Final Reset ready), 8-Team Single-Elimination, 6-Team Swiss-System (Buchholz + Top-4 SVG playoffs), and 5-Team Odd Round-Robin.
  - Reuses MoonBit's native SVG bracket renderer (`to_svg` / `to_playoff_svg`) with Light/Dark theme switching, one-click SVG download, zoom controls (`-` / Fit / `100%` / `+`), and mobile-first legibility floor + touch horizontal panning so wide brackets stay sharp on phone viewports.
  - Bilingual ZH/EN interface, interactive match desk (quick score buttons, manual score input to test `LeagueError` guards, forfeit `FF` controls, one-step / full simulation, stage transitions), sticky guard toast bar, Custom Tournament Builder (including one-click XSS escape test), and live Markdown / SVG / strict JSON v1 export & tamper-checked re-import.
- **SVG Typography Spacing, Favicon & Preview Assets (`svg.mbt`, `demo/index.html`, `docs/assets/`)**:
  - Refined vertical label clearance in `render_bracket_svg` and `render_double_elimination_svg` (including accounting for `3rd Place` subtitle height before `WINNERS BRACKET` header) so match metadata never overlaps section/round headers.
  - Added inline SVG data-URI favicon to `demo/index.html` (zero console 404s) and added verified desktop Light/Dark and 390px mobile preview screenshots in `docs/assets/demo_*.png` embedded into both READMEs.
- **Documentation (`README.mbt.md`, `README_zh.md`, `moon.mod`)**:
  - Documented the static interactive demo, preview screenshots, local serving command (`python3 -m http.server -d demo 8080`), rebuild script, and updated module/layout references.

## [0.4.0] - 2026-12-29

### Added

- **Multi-Stage Group Stage -> Playoffs Orchestration Engine** (`group_stage.mbt`, `group_stage_test.mbt`):
  - `GroupStageConfig` (`new`, `default_single_elim`, `default_double_elim`), `PlayoffFormat` (`SingleElimination` / `DoubleElimination(Bool)`), `PlayoffBracket` (`Single` / `Double`), `TournamentGroup`, `GroupStageTournament`, and `generate_group_stage`.
  - Serpentine (snake) seeding into balanced single- or double-leg round-robin groups, with independent `record_group_result`, `record_group_forfeit`, `group_standings`, `all_group_standings`, and strict lifecycle guards (`InvalidGroupConfig`, `UnknownGroupIndex`, `GroupStageIncomplete`, `PlayoffsAlreadyStarted`, `PlayoffsNotStarted`).
  - Optimal cross-group anti-same-group-clash playoff seeding (Hungarian algorithm minimizing same-group bracket distance within each placement tier), guaranteeing opposite-half separation for standard 4-group x top-2 brackets and zero Round 1 same-group clashes across `G >= 2, A = 2` topologies.
  - Seamless handoff into Single- or Double-Elimination playoffs via `advance_to_playoffs`, `record_playoff_result`, `record_playoff_forfeit`, `champion`, `runner_up`, and `is_complete`.
- **Zero-Dependency Pure MoonBit SVG Bracket Visualizer** (`svg.mbt`, `svg_test.mbt`, `docs/assets/`):
  - `SvgTheme` (`Light` / `Dark`), `SvgOptions` (`default`, `light`, `dark`), `render_bracket_svg`, `render_double_elimination_svg`, `SingleEliminationBracket::to_svg`, `DoubleEliminationBracket::to_svg`, and `GroupStageTournament::to_playoff_svg`.
  - Orthogonal bracket connectors, match cards with winner highlights, BYE / Forfeit (`FF`) / Grand Final Reset badges, automatic long-name truncation, and strict XML 1.0 escaping (`&`, `<`, `>`, `"`, `'`, and control-character sanitization) preventing XSS/XML injection.
  - Added generated visual preview assets `docs/assets/playoffs_single_elim.svg` and `docs/assets/playoffs_double_elim_dark.svg` embedded in both `README.mbt.md` and `README_zh.md`.
- **Markdown Renderer, Strict JSON v1 Codec, CLI Demo & Docs** (`render.mbt`, `codec.mbt`, `cmd/main/main.mbt`, `README.mbt.md`, `README_zh.md`):
  - `render_group_stage_markdown` and `GroupStageTournament::to_markdown()`.
  - Strict schema v1 `encode_group_stage_config_json`, `decode_group_stage_config_json`, `encode_group_stage_json`, `decode_group_stage_json`, and `.to_json_string(indent?)` validating group partitions, deterministic `playoff_seeds`, and playoff bracket consistency.
  - Added Stage 5 multi-stage tournament + SVG generation to `cmd/main/main.mbt` and compiler-verified `mbt check` example to `README.mbt.md`.

## [0.3.0] - 2026-12-29

### Added

- **Deterministic Double-Elimination Bracket Engine** (`double_elim.mbt`, `double_elim_test.mbt`):
  - `generate_double_elimination`, `generate_double_elimination_with_options`, `BracketSide`, `BracketSlot` (`Waiting` / `Bye` / `Team`), `DoubleElimStatus` (`Pending` / `Bye` / `DoubleBye` / `NotNeeded` / `Completed` / `Forfeit`), `DoubleElimMatch`, and `DoubleEliminationBracket`.
  - Supports arbitrary team counts (`N >= 2`, including `N = 2` and non-powers of 2) with top-seed Winners Round 1 BYE placement and automatic fixpoint `Bye` / `DoubleBye` cascade across Winners and Losers Brackets.
  - Cross-bracket anti-early-rematch drop-down mapping (`wb_loser_drop_position`) sending Winners Bracket losers into opposite Losers Bracket halves to prevent immediate rematches.
  - Configurable Grand Finals Bracket Reset (`allow_reset: Bool`) and independent `finals_format`: marks Reset `NotNeeded` when the undefeated Winners Champion wins Grand Final, triggers playable Reset when the Losers Champion wins Grand Final, or crowns the Grand Final winner immediately when `allow_reset = false`.
  - Immutable `record_result`, `record_forfeit`, `playable_matches`, `matches_in_side`, `matches_in_round`, `grand_final`, `grand_final_reset`, `is_reset_triggered`, `champion`, `runner_up`, `third_place`, `is_complete`, and human-readable `round_name`.
- **Double-Elimination Markdown Renderer & Strict JSON v1 Codec** (`render.mbt`, `codec.mbt`):
  - `render_double_elimination_markdown` and `DoubleEliminationBracket::to_markdown()` with safe cell escaping and Champion / Runner-Up / 3rd Place headers.
  - `encode_double_elimination_json`, `decode_double_elimination_json`, and `.to_json_string(indent?)` validating full DAG topology, feeder uniqueness, BYE cascades, winner/loser advancement slots, and Grand Final Reset invariants.
- **Randomized Invariant Fuzzing, CLI Demo & Docs** (`double_elim_test.mbt`, `cmd/main/main.mbt`, `README.mbt.md`, `README_zh.md`):
  - Deterministic PRNG invariant fuzz suite across all `N = 2..16` (30 full scenarios covering reset & no-reset modes, normal play & forfeits), proving exact `2N - 2` / `2N - 1` played-match counts, exact elimination loss counts, replay determinism, and strict JSON round-trip equality.
  - Added Stage 4 double-elimination comeback-reset demonstration to `cmd/main/main.mbt` and compiler-verified `mbt check` example to `README.mbt.md`.

## [0.2.0] - 2026-12-29

### Added

- **Deterministic Swiss-System & Buchholz Engine** (`swiss.mbt`, `swiss_test.mbt`):
  - `generate_swiss`, `max_swiss_rounds`, `compute_swiss_standings`, `top_seeds_from_swiss_standings`, and immutable `SwissTournament` methods (`record_result`, `record_forfeit`, `pair_next_round`, `standings`, `current_round`, `is_complete`, `pending_matches`, `all_matches`, `total_matches`).
  - Deterministic same-score priority pairing using FIDE Dutch slide ordering, minimal cross-score float distance, and pruned backtracking search (degree-0, duplicate degree-1 forced neighbor, and BFS connected-component parity checks) to guarantee strictly zero rematches.
  - Fair odd-team `BYE` rotation prioritizing the lowest-ranked team without a prior BYE (with deterministic backtracking), enforcing at most one BYE per team without inflating `played` or fabricating virtual opponents.
  - Home/away side-balance tracking across rounds.
  - Configurable `SwissConfig` and `SwissTiebreaker` chain featuring exact `Buchholz`, `MedianBuchholz` (Cut-1), `GameDiff`, `GamesWon`, cycle-safe `HeadToHead`, `SeedAsc`, and `NameAsc`.
  - Four explicit Swiss `LeagueError` variants (`InvalidSwissRounds`, `SwissRoundIncomplete`, `SwissTournamentComplete`, `SwissPairingImpossible`).
- **Swiss Markdown Renderers & Strict JSON Codecs** (`render.mbt`, `codec.mbt`):
  - `render_swiss_standings_markdown`, `render_swiss_tournament_markdown`, and `.to_markdown()`.
  - Schema-versioned (`v1`) round-trip JSON encode/decode for `SwissConfig`, `Array[SwissStandingRow]`, and `SwissTournament`, validating rematch-freedom, BYE uniqueness, and Buchholz consistency.
- **Randomized Invariant Tests, End-to-End Pipeline Demo & Bilingual/Chinese Docs** (`swiss_test.mbt`, `cmd/main/main.mbt`, `README.mbt.md`, `README_zh.md`):
  - Deterministic PRNG invariant fuzz suite across 21 simulated even/odd tournaments (`N = 4..10`), verifying zero rematches, single-BYE fairness, exact standings/Buchholz arithmetic, replay determinism, and strict JSON round-trip equality.
  - Updated `cmd/main/main.mbt` to run a complete Swiss-to-Playoffs tournament pipeline, added a complete Simplified Chinese README (`README_zh.md`), and expanded `README.mbt.md` with bilingual documentation and verified Swiss `mbt check` doc tests.
- **Automated GitHub Release Workflow** (`.github/workflows/release.yml`, `docs/releases/v0.1.0.md`):
  - Published official GitHub Release `v0.1.0` (`MoonLeague v0.1.0`).

## [0.1.0] - 2026-12-29

> Verified across all MoonBit targets (`wasm`, `wasm-gc`, `js`, `native`, debug & `--release`) on `ubuntu-latest` and `windows-latest` blocking CI gates; macOS verification is decoupled into an optional non-blocking workflow (`macos_check.yml`) due to GitHub-hosted macOS arm64 runner capacity constraints.

### Added

- **Core Domain & Validation** (`types.mbt`, `moonleague.mbt`):
  - Pure-logic, zero-third-party-dependency core package (`loghinm/moonleague`) portable across `wasm`, `wasm-gc`, `js`, and `native`.
  - Explicit `LeagueError` enum with human-readable `.message()` diagnostics across all 15 error variants.
  - `SeriesFormat` (`BO(2k-1)` with `bo1`, `bo3`, `bo5`, `new`, `wins_needed`, `max_games`) and `validate_teams` (enforcing `>= 2` teams, trimming, rejecting blank and duplicate names).
- **Generalized `BO(2k-1)` Score Engine** (`score.mbt`):
  - `validate_score`, `record_match_result`, and `record_forfeit` enforcing non-negative scores, no draws, exact target-win completion, no over-target scores, immutability once decided, and distinct `Completed` vs `Forfeit` statuses.
- **Round-Robin Scheduler** (`round_robin.mbt`):
  - Deterministic Circle/Berger rotation via `generate_round_robin` supporting single- and double-leg schedules.
  - Odd-team `BYE` rotation guaranteeing every team rests strictly once per leg; double-leg symmetrically flips `(home, away)`.
  - Immutable `RoundRobinSchedule::record_result`, `record_forfeit`, `all_matches`, `total_matches`, and `standings`.
- **Standings & Cycle-Safe Tiebreakers** (`standings.mbt`):
  - Configurable `StandingsConfig` (custom win/loss/forfeit-loss points and tiebreaker chains).
  - Cycle-safe recursive `HeadToHead` mini-table that deterministically resolves 3-way+ cycles (`A > B > C > A`) without infinite recursion and safely skips incomplete partial-season mutual comparisons.
  - Strict validation on both `Completed` and `Forfeit` match records (including format and score-bound checks).
- **Single-Elimination Bracket** (`bracket.mbt`):
  - `generate_single_elimination`, `generate_single_elimination_with_finals`, and `top_seeds_from_standings`.
  - Standard recursive seeding for arbitrary team counts (`N >= 2`), assigning first-round byes to top seeds with zero bye-vs-bye matches and immediate Round 2 advancement.
  - Distinct `Pending` / `Bye` / `Completed` / `Forfeit` states, immutable decided nodes, and playable-match inspection.
- **Zero-Dependency Markdown Renderer** (`render.mbt`):
  - GFM Markdown output for standings (`render_standings_markdown`), schedules (`render_schedule_markdown` / `.to_markdown()`), and brackets (`render_bracket_markdown` / `.to_markdown()`), with safe cell escaping for `|`, `\`, `\r`, and `\n`.
- **Schema-Versioned Strict JSON Codecs** (`codec.mbt`):
  - Round-trip JSON encode/decode (`schema_version = 1`, compact & `indent` pretty-print) for `StandingsConfig`, `Array[StandingRow]`, `RoundRobinSchedule`, and `SingleEliminationBracket`, using only standard library `moonbitlang/core/json`.
  - Rejects malformed JSON, duplicate object keys, unsupported schema versions, mismatched `kind`, non-integer floats, arithmetic contradictions in standings, same-round schedule conflicts, unapplied byes, and bracket feeder/advancement tampering.
- **Runnable CLI Demo & Verified Docs** (`cmd/main/main.mbt`, `README.mbt.md`):
  - End-to-end runnable CLI demonstration and compiler-verified README doc tests.
