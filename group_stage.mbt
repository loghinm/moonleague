///|
/// Playoff stage format launched after the group stage completes.
#derive(Eq, Debug)
pub(all) enum PlayoffFormat {
  SingleElimination
  DoubleElimination(Bool)
}

///|
/// Active playoff bracket attached to a `GroupStageTournament` once
/// `advance_to_playoffs()` has been executed.
#derive(Eq, Debug)
pub(all) enum PlayoffBracket {
  Single(SingleEliminationBracket)
  Double(DoubleEliminationBracket)
}

///|
/// Configuration for a multi-stage tournament (Group Stage -> Playoffs).
#derive(Eq, Debug)
pub(all) struct GroupStageConfig {
  group_count : Int32
  advance_per_group : Int32
  group_format : SeriesFormat
  group_double_leg : Bool
  standings_config : StandingsConfig
  playoff_format : PlayoffFormat
  playoff_series_format : SeriesFormat
  playoff_finals_format : SeriesFormat
}

///|
/// One round-robin group within a multi-stage tournament.
#derive(Eq, Debug)
pub(all) struct TournamentGroup {
  index : Int32
  name : String
  schedule : RoundRobinSchedule
}

///|
/// Complete deterministic multi-stage tournament:
/// 1. Serpentine (snake) seeding into balanced round-robin groups
/// 2. Independent group match recording and tiebreak-resolved group standings
/// 3. Cross-group anti-same-group-clash playoff seeding into Single- or
///    Double-Elimination playoffs
#derive(Eq, Debug)
pub(all) struct GroupStageTournament {
  teams : Array[Team]
  config : GroupStageConfig
  groups : Array[TournamentGroup]
  playoff_seeds : Array[String]
  playoffs : PlayoffBracket?
}

///|
/// Construct and validate a `GroupStageConfig`.
///
/// Guarantees:
/// - `group_count >= 1`
/// - `advance_per_group >= 1`
/// - `group_count * advance_per_group >= 2` (so playoffs always have >= 2 teams)
/// - all series formats are valid positive odd `BO(2k-1)` values
pub fn GroupStageConfig::new(
  group_count : Int32,
  advance_per_group : Int32,
  group_format : SeriesFormat,
  group_double_leg : Bool,
  standings_config : StandingsConfig,
  playoff_format : PlayoffFormat,
  playoff_series_format : SeriesFormat,
  playoff_finals_format : SeriesFormat,
) -> Result[GroupStageConfig, LeagueError] {
  if group_count < 1 {
    return Err(
      InvalidGroupConfig("group_count must be at least 1, got \{group_count}"),
    )
  }
  if advance_per_group < 1 {
    return Err(
      InvalidGroupConfig(
        "advance_per_group must be at least 1, got \{advance_per_group}",
      ),
    )
  }
  if group_count * advance_per_group < 2 {
    return Err(
      InvalidGroupConfig(
        "total advancing teams (group_count * advance_per_group) must be at least 2",
      ),
    )
  }
  if group_format.best_of < 1 || group_format.best_of % 2 == 0 {
    return Err(InvalidBestOf(group_format.best_of))
  }
  if playoff_series_format.best_of < 1 || playoff_series_format.best_of % 2 == 0 {
    return Err(InvalidBestOf(playoff_series_format.best_of))
  }
  if playoff_finals_format.best_of < 1 || playoff_finals_format.best_of % 2 == 0 {
    return Err(InvalidBestOf(playoff_finals_format.best_of))
  }
  Ok({
    group_count,
    advance_per_group,
    group_format,
    group_double_leg,
    standings_config,
    playoff_format,
    playoff_series_format,
    playoff_finals_format,
  })
}

///|
/// Convenience constructor for a standard Groups -> Single-Elimination
/// tournament (`BO3` groups, single leg, default standings, `BO3`/`BO5` playoffs).
pub fn GroupStageConfig::default_single_elim(
  group_count : Int32,
  advance_per_group : Int32,
) -> Result[GroupStageConfig, LeagueError] {
  GroupStageConfig::new(
    group_count,
    advance_per_group,
    SeriesFormat::bo3(),
    false,
    StandingsConfig::default(),
    PlayoffFormat::SingleElimination,
    SeriesFormat::bo3(),
    SeriesFormat::bo5(),
  )
}

///|
/// Convenience constructor for a standard Groups -> Double-Elimination
/// tournament (`BO3` groups, single leg, default standings, `BO3`/`BO5` playoffs
/// with configurable Grand Final Reset).
pub fn GroupStageConfig::default_double_elim(
  group_count : Int32,
  advance_per_group : Int32,
  allow_reset : Bool,
) -> Result[GroupStageConfig, LeagueError] {
  GroupStageConfig::new(
    group_count,
    advance_per_group,
    SeriesFormat::bo3(),
    false,
    StandingsConfig::default(),
    PlayoffFormat::DoubleElimination(allow_reset),
    SeriesFormat::bo3(),
    SeriesFormat::bo5(),
  )
}

///|
/// Return the champion of a `PlayoffBracket`, or `None` if undecided.
pub fn PlayoffBracket::champion(self : PlayoffBracket) -> String? {
  match self {
    Single(b) => b.champion()
    Double(b) => b.champion()
  }
}

///|
/// Return the runner-up of a `PlayoffBracket`, or `None` if undecided.
pub fn PlayoffBracket::runner_up(self : PlayoffBracket) -> String? {
  match self {
    Single(b) => b.runner_up()
    Double(b) => b.runner_up()
  }
}

///|
/// Return true if the `PlayoffBracket` has crowned a champion.
pub fn PlayoffBracket::is_complete(self : PlayoffBracket) -> Bool {
  match self {
    Single(b) => b.is_complete()
    Double(b) => b.is_complete()
  }
}

///|
fn group_display_name(index : Int32) -> String {
  if index >= 1 && index <= 26 {
    let letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
    let letter = letters[index - 1].to_int().unsafe_to_char()
    "Group \{letter}"
  } else {
    "Group \{index}"
  }
}

///|
/// Validate `config` and team count compatibility for `generate_group_stage`.
fn validate_group_config_for_teams(
  config : GroupStageConfig,
  team_count : Int32,
) -> Result[Unit, LeagueError] {
  match
    GroupStageConfig::new(
      config.group_count,
      config.advance_per_group,
      config.group_format,
      config.group_double_leg,
      config.standings_config,
      config.playoff_format,
      config.playoff_series_format,
      config.playoff_finals_format,
    ) {
    Err(err) => return Err(err)
    Ok(_) => ()
  }
  let min_group_size = team_count / config.group_count
  if min_group_size < 2 {
    return Err(
      InvalidGroupConfig(
        "each of the \{config.group_count} groups needs at least 2 teams (got \{team_count} teams total)",
      ),
    )
  }
  if config.advance_per_group > min_group_size {
    return Err(
      InvalidGroupConfig(
        "advance_per_group (\{config.advance_per_group}) exceeds smallest group size (\{min_group_size})",
      ),
    )
  }
  Ok(())
}

///|
/// Generate a deterministic multi-stage tournament from seeded `raw_seeded_names`
/// (ordered seed #1 .. seed #N).
///
/// Teams are distributed into `config.group_count` balanced groups using
/// serpentine (snake) seeding:
/// - Row 0 (seeds 1..G): Group 1 -> Group G
/// - Row 1 (seeds G+1..2G): Group G -> Group 1
/// - Alternating direction for each subsequent row.
///
/// Each group receives an independent Circle/Berger round-robin schedule.
pub fn generate_group_stage(
  raw_seeded_names : Array[String],
  config : GroupStageConfig,
) -> Result[GroupStageTournament, LeagueError] {
  let teams = match validate_teams(raw_seeded_names) {
    Err(err) => return Err(err)
    Ok(valid) => valid
  }
  match validate_group_config_for_teams(config, teams.length()) {
    Err(err) => return Err(err)
    Ok(_) => ()
  }
  let g_count = config.group_count
  let buckets : Array[Array[String]] = []
  for g = 0; g < g_count; g = g + 1 {
    buckets.push([])
  }
  // Serpentine (snake) seeding across rows of width `g_count`.
  for i = 0; i < teams.length(); i = i + 1 {
    let row = i / g_count
    let col = i % g_count
    let group_idx = if row % 2 == 0 { col } else { g_count - 1 - col }
    buckets[group_idx].push(teams[i].name)
  }

  let groups : Array[TournamentGroup] = []
  for g = 0; g < g_count; g = g + 1 {
    let sched = match
      generate_round_robin(
        buckets[g],
        config.group_format,
        config.group_double_leg,
      ) {
      Err(err) => return Err(err)
      Ok(s) => s
    }
    let idx = g + 1
    groups.push({ index: idx, name: group_display_name(idx), schedule: sched, })
  }

  Ok({ teams, config, groups, playoff_seeds: [], playoffs: None, })
}

///|
/// Return the number of groups in this tournament.
pub fn GroupStageTournament::group_count(self : GroupStageTournament) -> Int32 {
  self.groups.length()
}

///|
/// Look up a group by its 1-based `group_index`.
pub fn GroupStageTournament::get_group(
  self : GroupStageTournament,
  group_index : Int32,
) -> TournamentGroup? {
  for i = 0; i < self.groups.length(); i = i + 1 {
    if self.groups[i].index == group_index {
      return Some(self.groups[i])
    }
  }
  None
}

///|
fn find_group_pos(
  groups : Array[TournamentGroup],
  group_index : Int32,
) -> Int32 {
  for i = 0; i < groups.length(); i = i + 1 {
    if groups[i].index == group_index {
      return i
    }
  }
  -1
}

///|
/// Return true if all matches in a single group have been decided.
pub fn TournamentGroup::is_complete(self : TournamentGroup) -> Bool {
  let ms = self.schedule.all_matches()
  for i = 0; i < ms.length(); i = i + 1 {
    if !ms[i].is_decided() {
      return false
    }
  }
  true
}

///|
/// Return true if every match across every group has been decided.
pub fn GroupStageTournament::is_group_stage_complete(
  self : GroupStageTournament,
) -> Bool {
  for i = 0; i < self.groups.length(); i = i + 1 {
    if !self.groups[i].is_complete() {
      return false
    }
  }
  true
}

///|
/// Record a validated normal-play `BO(2k-1)` result on `match_id` in group
/// `group_index` (1-based). Rejects modifications once playoffs have started.
pub fn GroupStageTournament::record_group_result(
  self : GroupStageTournament,
  group_index : Int32,
  match_id : Int32,
  home_score : Int32,
  away_score : Int32,
) -> Result[GroupStageTournament, LeagueError] {
  match self.playoffs {
    Some(_) => return Err(PlayoffsAlreadyStarted)
    None => ()
  }
  let pos = find_group_pos(self.groups, group_index)
  if pos < 0 {
    return Err(UnknownGroupIndex(group_index))
  }
  let target = self.groups[pos]
  let updated_sched = match
    target.schedule.record_result(match_id, home_score, away_score) {
    Err(err) => return Err(err)
    Ok(s) => s
  }
  let new_groups : Array[TournamentGroup] = []
  for i = 0; i < self.groups.length(); i = i + 1 {
    if i == pos {
      new_groups.push({ ..target, schedule: updated_sched, })
    } else {
      new_groups.push(self.groups[i])
    }
  }
  Ok({ ..self, groups: new_groups, })
}

///|
/// Record a forfeit result on `match_id` in group `group_index` (1-based).
/// Rejects modifications once playoffs have started.
pub fn GroupStageTournament::record_group_forfeit(
  self : GroupStageTournament,
  group_index : Int32,
  match_id : Int32,
  winner_name : String,
) -> Result[GroupStageTournament, LeagueError] {
  match self.playoffs {
    Some(_) => return Err(PlayoffsAlreadyStarted)
    None => ()
  }
  let pos = find_group_pos(self.groups, group_index)
  if pos < 0 {
    return Err(UnknownGroupIndex(group_index))
  }
  let target = self.groups[pos]
  let updated_sched = match
    target.schedule.record_forfeit(match_id, winner_name) {
    Err(err) => return Err(err)
    Ok(s) => s
  }
  let new_groups : Array[TournamentGroup] = []
  for i = 0; i < self.groups.length(); i = i + 1 {
    if i == pos {
      new_groups.push({ ..target, schedule: updated_sched, })
    } else {
      new_groups.push(self.groups[i])
    }
  }
  Ok({ ..self, groups: new_groups, })
}

///|
/// Revert a decided group-stage match `match_id` in `group_index` (1-based)
/// back to `Pending`. Rejects modifications once playoffs have started
/// (`PlayoffsAlreadyStarted`).
pub fn GroupStageTournament::reset_group_match(
  self : GroupStageTournament,
  group_index : Int32,
  match_id : Int32,
) -> Result[GroupStageTournament, LeagueError] {
  match self.playoffs {
    Some(_) => return Err(PlayoffsAlreadyStarted)
    None => ()
  }
  let pos = find_group_pos(self.groups, group_index)
  if pos < 0 {
    return Err(UnknownGroupIndex(group_index))
  }
  let target = self.groups[pos]
  let updated_sched = match target.schedule.reset_match(match_id) {
    Err(err) => return Err(err)
    Ok(s) => s
  }
  let new_groups : Array[TournamentGroup] = []
  for i = 0; i < self.groups.length(); i = i + 1 {
    if i == pos {
      new_groups.push({ ..target, schedule: updated_sched, })
    } else {
      new_groups.push(self.groups[i])
    }
  }
  Ok({ ..self, groups: new_groups, })
}

///|
/// Atomically replace the score of a decided group-stage match before playoffs
/// begin.
pub fn GroupStageTournament::correct_group_result(
  self : GroupStageTournament,
  group_index : Int32,
  match_id : Int32,
  home_score : Int32,
  away_score : Int32,
) -> Result[GroupStageTournament, LeagueError] {
  match self.reset_group_match(group_index, match_id) {
    Err(err) => Err(err)
    Ok(reset) =>
      reset.record_group_result(group_index, match_id, home_score, away_score)
  }
}

///|
/// Atomically replace the result of a decided group-stage match with a forfeit
/// before playoffs begin.
pub fn GroupStageTournament::correct_group_forfeit(
  self : GroupStageTournament,
  group_index : Int32,
  match_id : Int32,
  winner_name : String,
) -> Result[GroupStageTournament, LeagueError] {
  match self.reset_group_match(group_index, match_id) {
    Err(err) => Err(err)
    Ok(reset) => reset.record_group_forfeit(group_index, match_id, winner_name)
  }
}

///|
/// Compute standings for a single group `group_index` (1-based).
pub fn GroupStageTournament::group_standings(
  self : GroupStageTournament,
  group_index : Int32,
) -> Result[Array[StandingRow], LeagueError] {
  let pos = find_group_pos(self.groups, group_index)
  if pos < 0 {
    return Err(UnknownGroupIndex(group_index))
  }
  self.groups[pos].schedule.standings(self.config.standings_config)
}

///|
/// Compute standings for all groups in group order (`1..group_count`).
pub fn GroupStageTournament::all_group_standings(
  self : GroupStageTournament,
) -> Result[Array[Array[StandingRow]], LeagueError] {
  let out : Array[Array[StandingRow]] = []
  for i = 0; i < self.groups.length(); i = i + 1 {
    match self.groups[i].schedule.standings(self.config.standings_config) {
      Err(err) => return Err(err)
      Ok(rows) => out.push(rows)
    }
  }
  Ok(out)
}

///|
priv struct QualifiedEntry {
  group_idx : Int32
  row : StandingRow
}

///|
/// Compare two cross-group qualifiers from the same finish tier (e.g., two
/// group winners) deterministically using exact integer arithmetic:
/// 1. Higher points-per-match ratio (`points / played`, exact `Int64` cross-mul)
/// 2. Higher win ratio (`wins / played`)
/// 3. Higher game-diff per match (`game_diff / played`)
/// 4. Higher absolute points, wins, game_diff, games_won
/// 5. Lower `group_idx` (Group A before Group B), then team name ascending
fn compare_qualified_entries(a : QualifiedEntry, b : QualifiedEntry) -> Int32 {
  let pa = if a.row.played > 0 { a.row.played.to_int64() } else { 1L }
  let pb = if b.row.played > 0 { b.row.played.to_int64() } else { 1L }

  let pts_a = a.row.points.to_int64() * pb
  let pts_b = b.row.points.to_int64() * pa
  if pts_a != pts_b {
    return if pts_a > pts_b { -1 } else { 1 }
  }

  let win_a = a.row.wins.to_int64() * pb
  let win_b = b.row.wins.to_int64() * pa
  if win_a != win_b {
    return if win_a > win_b { -1 } else { 1 }
  }

  let gd_a = a.row.game_diff.to_int64() * pb
  let gd_b = b.row.game_diff.to_int64() * pa
  if gd_a != gd_b {
    return if gd_a > gd_b { -1 } else { 1 }
  }

  if a.row.points != b.row.points {
    return if a.row.points > b.row.points { -1 } else { 1 }
  }
  if a.row.wins != b.row.wins {
    return if a.row.wins > b.row.wins { -1 } else { 1 }
  }
  if a.row.game_diff != b.row.game_diff {
    return if a.row.game_diff > b.row.game_diff { -1 } else { 1 }
  }
  if a.row.games_won != b.row.games_won {
    return if a.row.games_won > b.row.games_won { -1 } else { 1 }
  }
  if a.group_idx != b.group_idx {
    return if a.group_idx < b.group_idx { -1 } else { 1 }
  }
  a.row.team.compare(b.row.team)
}

///|
fn sort_qualified_entries(entries : Array[QualifiedEntry]) -> Unit {
  // Deterministic insertion sort (G is small and preserves clarity)
  for i = 1; i < entries.length(); i = i + 1 {
    let key = entries[i]
    let mut j = i - 1
    while j >= 0 && compare_qualified_entries(entries[j], key) > 0 {
      entries[j + 1] = entries[j]
      j = j - 1
    }
    entries[j + 1] = key
  }
}

///|
/// Earliest bracket round (1-based, `1..log2(B)`) in which two 0-based leaf
/// slot positions `pos_a` and `pos_b` in a power-of-2 bracket can meet.
/// Higher value = further apart (`log2(B)` means opposite halves -> Final only).
fn bracket_meeting_round(pos_a : Int32, pos_b : Int32) -> Int32 {
  let mut a = pos_a
  let mut b = pos_b
  let mut round : Int32 = 0
  while a != b {
    a = a / 2
    b = b / 2
    round = round + 1
  }
  round
}

///|
/// Exact `O(N^3)` Hungarian (Kuhn-Munkres) algorithm for minimum-cost
/// bipartite assignment on an `n x n` `Int64` cost matrix.
/// Returns `assignment[row] = col` (0-based).
fn hungarian_min_assignment(cost : Array[Array[Int64]]) -> Array[Int32] {
  let n = cost.length()
  if n == 0 {
    return []
  }
  let inf : Int64 = 4_000_000_000_000_000_000L
  let u : Array[Int64] = Array::make(n + 1, 0L)
  let v : Array[Int64] = Array::make(n + 1, 0L)
  let p : Array[Int32] = Array::make(n + 1, 0)
  let way : Array[Int32] = Array::make(n + 1, 0)

  for i = 1; i <= n; i = i + 1 {
    p[0] = i
    let mut j0 : Int32 = 0
    let minv : Array[Int64] = Array::make(n + 1, inf)
    let used : Array[Bool] = Array::make(n + 1, false)
    while true {
      used[j0] = true
      let i0 = p[j0]
      let mut delta = inf
      let mut j1 : Int32 = 0
      for j = 1; j <= n; j = j + 1 {
        if !used[j] {
          let cur = cost[i0 - 1][j - 1] - u[i0] - v[j]
          if cur < minv[j] {
            minv[j] = cur
            way[j] = j0
          }
          if minv[j] < delta {
            delta = minv[j]
            j1 = j
          }
        }
      }
      for j = 0; j <= n; j = j + 1 {
        if used[j] {
          u[p[j]] = u[p[j]] + delta
          v[j] = v[j] - delta
        } else {
          minv[j] = minv[j] - delta
        }
      }
      j0 = j1
      if p[j0] == 0 {
        break
      }
    }
    while true {
      let j1 = way[j0]
      p[j0] = p[j1]
      j0 = j1
      if j0 == 0 {
        break
      }
    }
  }

  let assignment : Array[Int32] = Array::make(n, 0)
  for j = 1; j <= n; j = j + 1 {
    if p[j] > 0 {
      assignment[p[j] - 1] = j - 1
    }
  }
  assignment
}

///|
/// Compute deterministic cross-group playoff seeds (`1..G*A`) that:
/// 1. Enforce strict finish-tier monotonicity: all group 1st-place teams occupy
///    seeds `1..G`, all 2nd-place teams occupy `G+1..2G`, etc. (so group winners
///    always earn top seeds and any first-round BYEs).
/// 2. Maximize bracket separation between teams from the same group via exact
///    minimum-cost bipartite assignment (`O(G^3)` Hungarian algorithm):
///    - For standard `A = 2` (top 2 per group, `G >= 2`), every group's 1st and
///      2nd place teams are placed in **opposite bracket halves** so no two teams
///      from the same group can meet before the Final (and zero Round 1
///      same-group clashes).
///    - For `A >= 3` or non-power-of-2 qualifier totals, avoids Round 1 and
///      early-round same-group rematches wherever combinatorially possible.
fn compute_cross_group_playoff_seeds(
  all_standings : Array[Array[StandingRow]],
  advance_per_group : Int32,
) -> Array[String] {
  let g_count = all_standings.length()
  let total_qualifiers = g_count * advance_per_group
  let bracket_size = next_power_of_two(total_qualifiers)
  let total_rounds = log2_power_of_two(bracket_size)
  let seed_order = build_seed_order(bracket_size)

  // Map 1-based seed -> 0-based leaf slot position in the bracket.
  let seed_to_pos : Array[Int32] = Array::make(bracket_size + 1, 0)
  for pos = 0; pos < seed_order.length(); pos = pos + 1 {
    seed_to_pos[seed_order[pos]] = pos
  }

  let seeds : Array[String] = Array::make(total_qualifiers, "")
  // Track already-placed leaf positions per group index (0..g_count-1).
  let placed_by_group : Array[Array[Int32]] = []
  for g = 0; g < g_count; g = g + 1 {
    placed_by_group.push([])
  }

  // Tier 0 (group winners) occupy seeds 1..G in deterministic cross-group rank order.
  let tier0 : Array[QualifiedEntry] = []
  for g = 0; g < g_count; g = g + 1 {
    tier0.push({ group_idx: g, row: all_standings[g][0], })
  }
  sort_qualified_entries(tier0)
  for i = 0; i < g_count; i = i + 1 {
    let seed_num = i + 1
    seeds[i] = tier0[i].row.team
    placed_by_group[tier0[i].group_idx].push(seed_to_pos[seed_num])
  }

  // Subsequent tiers (2nd place, 3rd place, ...): match tier teams to tier seed
  // slots to maximize separation from earlier groupmates.
  for tier = 1; tier < advance_per_group; tier = tier + 1 {
    let entries : Array[QualifiedEntry] = []
    for g = 0; g < g_count; g = g + 1 {
      entries.push({ group_idx: g, row: all_standings[g][tier], })
    }
    sort_qualified_entries(entries)

    let base_seed = tier * g_count + 1
    let cost : Array[Array[Int64]] = []
    for i = 0; i < g_count; i = i + 1 {
      let row_costs : Array[Int64] = []
      let prev_positions = placed_by_group[entries[i].group_idx]
      for j = 0; j < g_count; j = j + 1 {
        let slot_pos = seed_to_pos[base_seed + j]
        let mut min_dist = total_rounds + 1
        let mut sum_dist : Int32 = 0
        for k = 0; k < prev_positions.length(); k = k + 1 {
          let d = bracket_meeting_round(slot_pos, prev_positions[k])
          if d < min_dist {
            min_dist = d
          }
          sum_dist = sum_dist + d
        }
        // Strongly hierarchical penalty:
        // R1 same-group clash >> R2 clash >> R3 clash >> deeper clashes.
        let dist_penalty : Int64 = if min_dist <= 1 {
          10_000_000_000_000L
        } else if min_dist == 2 {
          10_000_000_000L
        } else if min_dist == 3 {
          10_000_000L
        } else {
          let rem = if total_rounds > min_dist {
            total_rounds - min_dist
          } else {
            0
          }
          rem.to_int64() * 100_000L
        }
        let rank_delta = if i >= j { i - j } else { j - i }
        let c = dist_penalty -
          sum_dist.to_int64() * 1_000L +
          rank_delta.to_int64()
        row_costs.push(c)
      }
      cost.push(row_costs)
    }

    let assign = hungarian_min_assignment(cost)
    for i = 0; i < g_count; i = i + 1 {
      let slot_j = assign[i]
      let seed_idx = tier * g_count + slot_j
      let seed_num = base_seed + slot_j
      seeds[seed_idx] = entries[i].row.team
      placed_by_group[entries[i].group_idx].push(seed_to_pos[seed_num])
    }
  }

  seeds
}

///|
/// Transition from completed group stage into the configured playoff bracket
/// (Single-Elimination or Double-Elimination), using cross-group anti-clash
/// seeding.
///
/// Rejects:
/// - `PlayoffsAlreadyStarted` if playoffs are already active
/// - `GroupStageIncomplete(group_index)` if any group still has pending matches
pub fn GroupStageTournament::advance_to_playoffs(
  self : GroupStageTournament,
) -> Result[GroupStageTournament, LeagueError] {
  match self.playoffs {
    Some(_) => return Err(PlayoffsAlreadyStarted)
    None => ()
  }
  for i = 0; i < self.groups.length(); i = i + 1 {
    if !self.groups[i].is_complete() {
      return Err(GroupStageIncomplete(self.groups[i].index))
    }
  }
  let all_rows = match self.all_group_standings() {
    Err(err) => return Err(err)
    Ok(rows) => rows
  }
  let seeds = compute_cross_group_playoff_seeds(
    all_rows,
    self.config.advance_per_group,
  )
  let bracket = match self.config.playoff_format {
    SingleElimination =>
      match
        generate_single_elimination_with_finals(
          seeds,
          self.config.playoff_series_format,
          self.config.playoff_finals_format,
        ) {
        Err(err) => return Err(err)
        Ok(b) => PlayoffBracket::Single(b)
      }
    DoubleElimination(allow_reset) =>
      match
        generate_double_elimination_with_options(
          seeds,
          self.config.playoff_series_format,
          self.config.playoff_finals_format,
          allow_reset,
        ) {
        Err(err) => return Err(err)
        Ok(b) => PlayoffBracket::Double(b)
      }
  }
  Ok({ ..self, playoff_seeds: seeds, playoffs: Some(bracket), })
}

///|
/// Record a validated normal-play `BO(2k-1)` result on playoff match `match_id`.
/// Returns `Err(PlayoffsNotStarted)` if `advance_to_playoffs()` has not been called.
pub fn GroupStageTournament::record_playoff_result(
  self : GroupStageTournament,
  match_id : Int32,
  home_score : Int32,
  away_score : Int32,
) -> Result[GroupStageTournament, LeagueError] {
  let current = match self.playoffs {
    None => return Err(PlayoffsNotStarted)
    Some(p) => p
  }
  let next_playoffs = match current {
    Single(b) =>
      match b.record_result(match_id, home_score, away_score) {
        Err(err) => return Err(err)
        Ok(nb) => PlayoffBracket::Single(nb)
      }
    Double(b) =>
      match b.record_result(match_id, home_score, away_score) {
        Err(err) => return Err(err)
        Ok(nb) => PlayoffBracket::Double(nb)
      }
  }
  Ok({ ..self, playoffs: Some(next_playoffs), })
}

///|
/// Record a forfeit (walkover) on playoff match `match_id`.
/// Returns `Err(PlayoffsNotStarted)` if `advance_to_playoffs()` has not been called.
pub fn GroupStageTournament::record_playoff_forfeit(
  self : GroupStageTournament,
  match_id : Int32,
  winner_name : String,
) -> Result[GroupStageTournament, LeagueError] {
  let current = match self.playoffs {
    None => return Err(PlayoffsNotStarted)
    Some(p) => p
  }
  let next_playoffs = match current {
    Single(b) =>
      match b.record_forfeit(match_id, winner_name) {
        Err(err) => return Err(err)
        Ok(nb) => PlayoffBracket::Single(nb)
      }
    Double(b) =>
      match b.record_forfeit(match_id, winner_name) {
        Err(err) => return Err(err)
        Ok(nb) => PlayoffBracket::Double(nb)
      }
  }
  Ok({ ..self, playoffs: Some(next_playoffs), })
}

///|
/// Safely revert a decided playoff match `match_id` back to `Pending` and clear
/// its downstream advancement. Returns `Err(PlayoffsNotStarted)` if playoffs
/// have not started.
pub fn GroupStageTournament::reset_playoff_match(
  self : GroupStageTournament,
  match_id : Int32,
) -> Result[GroupStageTournament, LeagueError] {
  let current = match self.playoffs {
    None => return Err(PlayoffsNotStarted)
    Some(p) => p
  }
  let next_playoffs = match current {
    Single(b) =>
      match b.reset_match(match_id) {
        Err(err) => return Err(err)
        Ok(nb) => PlayoffBracket::Single(nb)
      }
    Double(b) =>
      match b.reset_match(match_id) {
        Err(err) => return Err(err)
        Ok(nb) => PlayoffBracket::Double(nb)
      }
  }
  Ok({ ..self, playoffs: Some(next_playoffs), })
}

///|
/// Atomically replace the score of a decided playoff match `match_id`.
pub fn GroupStageTournament::correct_playoff_result(
  self : GroupStageTournament,
  match_id : Int32,
  home_score : Int32,
  away_score : Int32,
) -> Result[GroupStageTournament, LeagueError] {
  match self.reset_playoff_match(match_id) {
    Err(err) => Err(err)
    Ok(reset) => reset.record_playoff_result(match_id, home_score, away_score)
  }
}

///|
/// Atomically replace the result of a decided playoff match `match_id` with a
/// forfeit.
pub fn GroupStageTournament::correct_playoff_forfeit(
  self : GroupStageTournament,
  match_id : Int32,
  winner_name : String,
) -> Result[GroupStageTournament, LeagueError] {
  match self.reset_playoff_match(match_id) {
    Err(err) => Err(err)
    Ok(reset) => reset.record_playoff_forfeit(match_id, winner_name)
  }
}

///|
/// Return the tournament champion once playoffs have finished, or `None`.
pub fn GroupStageTournament::champion(self : GroupStageTournament) -> String? {
  match self.playoffs {
    None => None
    Some(p) => p.champion()
  }
}

///|
/// Return the tournament runner-up once playoffs have finished, or `None`.
pub fn GroupStageTournament::runner_up(self : GroupStageTournament) -> String? {
  match self.playoffs {
    None => None
    Some(p) => p.runner_up()
  }
}

///|
/// Return true if playoffs have started and crowned a champion.
pub fn GroupStageTournament::is_complete(self : GroupStageTournament) -> Bool {
  match self.playoffs {
    None => false
    Some(p) => p.is_complete()
  }
}
