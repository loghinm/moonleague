# MoonLeague (`loghinm/moonleague`)

Pure-logic, zero-dependency tournament & league engine written in **MoonBit**.

## Overview

`MoonLeague` provides deterministic, boundary-safe core primitives for esports and sports tournament management—covering round-robin scheduling, generalized `BO(2k-1)` match validation, league standings with cycle-safe tiebreakers, single-elimination brackets, Markdown reporting, and strict JSON import/export.

- **100% pure core library**: zero external dependencies, zero I/O in `loghinm/moonleague`, portable across `wasm`, `wasm-gc`, `js`, and `native` targets.
- **Explicit error modeling**: every public API returns `Result[T, LeagueError]` instead of panicking on malformed user inputs.
- **Thin CLI shell**: `cmd/main` isolates console output from the pure domain engine.

## Quick Start

```sh
moon check --deny-warn
moon test
moon run cmd/main
```

## Usage Examples

All code blocks below are verified by `moon test`.

### 1. Round-Robin Schedule, Standings & Markdown Report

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

  // Record a normal BO3 result and a walkover forfeit immutably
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

  // Compute partial-season standings and render GFM Markdown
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

### 2. Top-Seeded Single-Elimination Playoffs & Strict JSON Round-Trip

```mbt check
///|
test "readme playoffs bracket and json round-trip" {
  // 3-team playoffs: seed #1 receives an automatic Round 1 BYE,
  // semifinals are BO3, and the championship final is BO5.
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

  // Schema-versioned JSON serialization and strict round-trip validation
  let payload = b2.to_json_string(indent=2)
  assert_eq(@moonleague.decode_bracket_json(payload), Ok(b2))
}
```

### 3. Explicit Boundary Rejection Guarantees

```mbt check
///|
test "readme boundary rejections" {
  // Even BO formats and impossible BO3 scores are rejected explicitly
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

  // Duplicate JSON keys are rejected strictly during decode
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

## Implemented Modules & Boundary Guarantees

| Module | File(s) | Status | Key Invariants & Edge Cases Covered |
| --- | --- | --- | --- |
| Domain Model & Validation | `types.mbt`, `moonleague_test.mbt` | Done | Explicit `LeagueError` with `.message()`, `SeriesFormat::new` rejects non-positive/even `BO`, `validate_teams` rejects `< 2` teams, blank/whitespace names, and duplicates |
| `BO(2k-1)` Score Engine | `score.mbt`, `score_test.mbt` | Done | Rejects negatives, draws, undecided series (`1:0` in BO3), `> k` scores (`3:0` in BO3), and overwriting decided matches; separates `Completed` vs `Forfeit` |
| Round-Robin Scheduler | `round_robin.mbt`, `round_robin_test.mbt` | Done | Circle/Berger rotation for single & double leg; odd-team `BYE` guarantees every team rests strictly once per leg; double-leg flips `(home, away)` symmetrically |
| Standings & Tiebreakers | `standings.mbt`, `standings_test.mbt` | Done | Configurable scoring & tiebreakers, cycle-safe Head-to-Head mini-table (breaks `A > B > C > A` cycles deterministically without infinite recursion), partial-season & forfeit-penalty support |
| Single-Elimination Bracket | `bracket.mbt`, `bracket_test.mbt` | Done | Non-power-of-2 seed-aware first-round byes (zero bye-vs-bye), automatic advancement, distinct `Bye` / `Completed` / `Forfeit` states, immutable decided nodes, configurable finals format |
| Markdown Renderer | `render.mbt`, `render_test.mbt` | Done | Zero-dependency GFM Markdown tables for standings, schedules, and brackets with cell escaping (`\|`, `\\`, `\r`, `\n`) |
| JSON Import / Export | `codec.mbt`, `codec_test.mbt` | Done | Schema-versioned (`v1`) JSON serialization for configs, standings, schedules, and brackets; rejects duplicate keys, malformed scores, round conflicts, unapplied byes, and advancement mismatches |

## Project Layout

```text
moonleague/
├── moon.mod              # Module manifest (loghinm/moonleague v0.1.0)
├── CHANGELOG.md          # Release changelog
├── moonleague.mbt        # Package entrypoint & version()
├── types.mbt             # Domain types, SeriesFormat, validate_teams, LeagueError
├── score.mbt             # BO(2k-1) score validation & forfeit recording
├── round_robin.mbt       # Circle/Berger single & double round-robin scheduler + match updates
├── standings.mbt         # Configurable standings & cycle-safe HeadToHead tiebreakers
├── bracket.mbt           # Single-elimination bracket with seed-aware byes & advancement
├── render.mbt            # Zero-dependency GFM Markdown renderers
├── codec.mbt             # Schema-versioned strict JSON import/export codecs
├── *_test.mbt            # Blackbox boundary & invariant unit tests
└── cmd/main/main.mbt     # Runnable CLI demo
```

## License

Apache-2.0
