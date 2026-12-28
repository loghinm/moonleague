///|
/// MoonLeague — pure-logic, zero-dependency tournament & league engine in MoonBit.
///
/// Design principles:
/// 1. Core library (`loghinm/moonleague`) is 100% pure logic with zero IO and zero
///    third-party dependencies, ensuring portability across `wasm`, `wasm-gc`, `js`,
///    and `native` targets.
/// 2. Every boundary error is represented explicitly via `Result[T, LeagueError]`
///    with no silent panics on user data.
pub fn version() -> String {
  "0.1.0-dev"
}
