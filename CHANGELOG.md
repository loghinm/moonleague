# Changelog

All notable changes to `loghinm/moonleague` are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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
