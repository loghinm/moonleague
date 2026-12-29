# MoonLeague (`loghinm/moonleague`)

Pure-logic, zero-dependency tournament & league engine written in **MoonBit**.

## Overview

`MoonLeague` provides deterministic, boundary-safe core primitives for esports and sports tournament management—covering round-robin scheduling, generalized `BO(2k-1)` match validation, league standings with cycle-safe tiebreakers, single-elimination brackets, Markdown reporting, and strict JSON import/export.

- **100% pure core library**: zero external dependencies, zero I/O in `loghinm/moonleague`, portable across `wasm`, `wasm-gc`, `js`, and `native` targets.
- **Explicit error modeling**: every public API returns `Result[T, LeagueError]` instead of panicking on malformed user inputs.
- **Thin CLI shell**: `cmd/main` isolates console output from the pure domain engine.

## Quick Start

```sh
moon check
moon test
moon run cmd/main
```

## Implemented Modules & Boundary Guarantees

| Module | File(s) | Status | Key Invariants & Edge Cases Covered |
| --- | --- | --- | --- |
| Domain Model & Validation | `types.mbt`, `moonleague_test.mbt` | Done | Explicit `LeagueError`, `SeriesFormat::new` rejects non-positive/even `BO`, `validate_teams` rejects `< 2` teams, blank/whitespace names, and duplicates |
| `BO(2k-1)` Score Engine | `score.mbt`, `score_test.mbt` | Done | Rejects negatives, draws, undecided series (`1:0` in BO3), `> k` scores (`3:0` in BO3), and overwriting decided matches; separates `Completed` vs `Forfeit` |
| Round-Robin Scheduler | `round_robin.mbt`, `round_robin_test.mbt` | Done | Circle/Berger rotation for single & double leg; odd-team `BYE` guarantees every team rests strictly once per leg; double-leg flips `(home, away)` symmetrically |
| Standings & Tiebreakers | `standings.mbt`, `standings_test.mbt` | Done | Configurable scoring & tiebreakers, cycle-safe Head-to-Head mini-table (breaks `A > B > C > A` cycles deterministically without infinite recursion), partial-season & forfeit-penalty support |
| Single-Elimination Bracket | `bracket.mbt`, `bracket_test.mbt` | Done | Non-power-of-2 seed-aware first-round byes (zero bye-vs-bye), automatic advancement, distinct `Bye` / `Completed` / `Forfeit` states, immutable decided nodes, configurable finals format |
| Markdown Renderer | `render.mbt`, `render_test.mbt` | Done | Zero-dependency GFM Markdown tables for standings, schedules, and brackets with cell escaping (`\|`, `\\`, newlines) |
| JSON Import / Export | `codec.mbt`, `codec_test.mbt` | Done | Schema-versioned JSON serialization for configs, standings, schedules, and brackets; rejects duplicate keys, malformed scores, round conflicts, unapplied byes, and advancement mismatches |

## Project Layout

```text
moonleague/
├── moon.mod              # Module manifest (loghinm/moonleague)
├── moonleague.mbt        # Package entrypoint & version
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
