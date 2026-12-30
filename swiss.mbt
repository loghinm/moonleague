///|
/// Tiebreaker criterion used when ranking teams in a Swiss-system tournament.
#derive(Eq, Debug)
pub(all) enum SwissTiebreaker {
  MatchPoints
  Buchholz
  MedianBuchholz
  MatchWins
  GameDiff
  GamesWon
  HeadToHead
  SeedAsc
  NameAsc
}

///|
/// Scoring and tiebreaker configuration for Swiss-system tournaments.
///
/// Scoring rules:
/// - Normal match win: `+win_points`
/// - Normal match loss: `+loss_points`
/// - Forfeit loss: `+forfeit_loss_points`
/// - BYE round: `+bye_points` (recorded separately in `byes`, without inflating
///   `played` or fabricating game scores)
///
/// Buchholz rules:
/// - `Buchholz` is the exact sum of current match points of all actual
///   opponents faced in decided matches (BYE rounds add no virtual opponent).
/// - `MedianBuchholz` (Buchholz Cut-1) drops one highest and one lowest
///   opponent match-point total when at least 3 decided matches have been
///   played; otherwise it is `0`.
#derive(Eq, Debug)
pub(all) struct SwissConfig {
  win_points : Int32
  loss_points : Int32
  forfeit_loss_points : Int32
  bye_points : Int32
  tiebreakers : Array[SwissTiebreaker]
}

///|
/// Default Swiss configuration:
/// 3 points per win/BYE, 0 per loss/forfeit, ranked by:
/// `MatchPoints -> Buchholz -> MedianBuchholz -> GameDiff -> GamesWon -> HeadToHead -> SeedAsc -> NameAsc`.
pub fn SwissConfig::default() -> SwissConfig {
  {
    win_points: 3,
    loss_points: 0,
    forfeit_loss_points: 0,
    bye_points: 3,
    tiebreakers: [
      MatchPoints,
      Buchholz,
      MedianBuchholz,
      GameDiff,
      GamesWon,
      HeadToHead,
      SeedAsc,
      NameAsc,
    ],
  }
}

///|
/// A single ranked row in computed Swiss-system standings.
#derive(Eq, Debug)
pub(all) struct SwissStandingRow {
  rank : Int32
  seed : Int32
  team : String
  played : Int32
  wins : Int32
  losses : Int32
  byes : Int32
  forfeit_losses : Int32
  points : Int32
  buchholz : Int32
  median_buchholz : Int32
  games_won : Int32
  games_lost : Int32
  game_diff : Int32
}

///|
/// A single round of a Swiss-system tournament.
/// For odd team counts, `bye_team` holds the unique team receiving a BYE in
/// this round.
#derive(Eq, Debug)
pub(all) struct SwissRound {
  round : Int32
  matches : Array[Match]
  bye_team : String?
}

///|
/// Deterministic Swiss-system tournament state with rematch-free score-group
/// pairing, side-balance awareness, and Buchholz tiebreakers.
#derive(Eq, Debug)
pub(all) struct SwissTournament {
  teams : Array[Team]
  total_rounds : Int32
  format : SeriesFormat
  config : SwissConfig
  rounds : Array[SwissRound]
}

///|
priv struct SwissAccumulator {
  seed : Int32
  mut played : Int32
  mut wins : Int32
  mut losses : Int32
  mut byes : Int32
  mut forfeit_losses : Int32
  mut points : Int32
  mut games_won : Int32
  mut games_lost : Int32
  opponents : Array[String]
}

///|
fn new_swiss_accumulator(seed : Int32) -> SwissAccumulator {
  {
    seed,
    played: 0,
    wins: 0,
    losses: 0,
    byes: 0,
    forfeit_losses: 0,
    points: 0,
    games_won: 0,
    games_lost: 0,
    opponents: [],
  }
}

///|
/// Maximum theoretical rematch-free (and single-BYE) rounds for `team_count`
/// teams: `N - 1` when `N` is even, `N` when `N` is odd.
pub fn max_swiss_rounds(team_count : Int32) -> Int32 {
  if team_count < 2 {
    0
  } else if team_count % 2 == 0 {
    team_count - 1
  } else {
    team_count
  }
}

///|
fn abs_i32(x : Int32) -> Int32 {
  if x < 0 {
    -x
  } else {
    x
  }
}

///|
fn sort_by_seed_asc(
  group : Array[String],
  seed_map : Map[String, Int32],
) -> Array[String] {
  let out : Array[String] = []
  for i = 0; i < group.length(); i = i + 1 {
    out.push(group[i])
  }
  for i = 1; i < out.length(); i = i + 1 {
    let cur = out[i]
    let cur_seed = match seed_map.get(cur) {
      Some(s) => s
      None => 0
    }
    let mut j = i - 1
    while j >= 0 {
      let prev = out[j]
      let prev_seed = match seed_map.get(prev) {
        Some(s) => s
        None => 0
      }
      if prev_seed > cur_seed || (prev_seed == cur_seed && prev > cur) {
        out[j + 1] = prev
        j = j - 1
      } else {
        break
      }
    }
    out[j + 1] = cur
  }
  out
}

///|
fn swiss_config_to_standings_config(config : SwissConfig) -> StandingsConfig {
  {
    win_points: config.win_points,
    loss_points: config.loss_points,
    forfeit_loss_points: config.forfeit_loss_points,
    tiebreakers: [MatchPoints, GameDiff, GamesWon, NameAsc],
  }
}

///|
fn apply_swiss_match(
  stats : Map[String, SwissAccumulator],
  m : Match,
  config : SwissConfig,
) -> Result[Unit, LeagueError] {
  if m.home == m.away {
    return Err(SelfMatchNotAllowed(m.home))
  }
  let home_acc = match stats.get(m.home) {
    Some(a) => a
    None => return Err(UnknownTeamInMatch(m.home))
  }
  let away_acc = match stats.get(m.away) {
    Some(a) => a
    None => return Err(UnknownTeamInMatch(m.away))
  }
  match m.status {
    Pending => Ok(())
    Completed(h, a) => {
      match validate_score(m.format, h, a) {
        Err(err) => return Err(err)
        Ok(_) => ()
      }
      home_acc.played = home_acc.played + 1
      away_acc.played = away_acc.played + 1
      home_acc.games_won = home_acc.games_won + h
      home_acc.games_lost = home_acc.games_lost + a
      away_acc.games_won = away_acc.games_won + a
      away_acc.games_lost = away_acc.games_lost + h
      home_acc.opponents.push(m.away)
      away_acc.opponents.push(m.home)
      if h > a {
        home_acc.wins = home_acc.wins + 1
        home_acc.points = home_acc.points + config.win_points
        away_acc.losses = away_acc.losses + 1
        away_acc.points = away_acc.points + config.loss_points
      } else {
        away_acc.wins = away_acc.wins + 1
        away_acc.points = away_acc.points + config.win_points
        home_acc.losses = home_acc.losses + 1
        home_acc.points = home_acc.points + config.loss_points
      }
      Ok(())
    }
    Forfeit(winner, h, a) => {
      if m.format.best_of < 1 || m.format.best_of % 2 == 0 {
        return Err(InvalidBestOf(m.format.best_of))
      }
      if winner != m.home && winner != m.away {
        return Err(UnknownTeamInMatch(winner))
      }
      if h < 0 || a < 0 {
        return Err(NegativeScore(h, a))
      }
      let wins_needed = m.format.wins_needed()
      if h > wins_needed || a > wins_needed {
        return Err(ScoreExceedsTarget(h, a, wins_needed))
      }
      home_acc.played = home_acc.played + 1
      away_acc.played = away_acc.played + 1
      home_acc.games_won = home_acc.games_won + h
      home_acc.games_lost = home_acc.games_lost + a
      away_acc.games_won = away_acc.games_won + a
      away_acc.games_lost = away_acc.games_lost + h
      home_acc.opponents.push(m.away)
      away_acc.opponents.push(m.home)
      if winner == m.home {
        home_acc.wins = home_acc.wins + 1
        home_acc.points = home_acc.points + config.win_points
        away_acc.losses = away_acc.losses + 1
        away_acc.forfeit_losses = away_acc.forfeit_losses + 1
        away_acc.points = away_acc.points + config.forfeit_loss_points
      } else {
        away_acc.wins = away_acc.wins + 1
        away_acc.points = away_acc.points + config.win_points
        home_acc.losses = home_acc.losses + 1
        home_acc.forfeit_losses = home_acc.forfeit_losses + 1
        home_acc.points = home_acc.points + config.forfeit_loss_points
      }
      Ok(())
    }
  }
}

///|
fn compute_buchholz_metrics(
  opponents : Array[String],
  stats : Map[String, SwissAccumulator],
) -> (Int32, Int32) {
  let count = opponents.length()
  if count == 0 {
    return (0, 0)
  }
  let mut sum : Int32 = 0
  let mut min_pts : Int32 = 0
  let mut max_pts : Int32 = 0
  for i = 0; i < count; i = i + 1 {
    let opp_pts = match stats.get(opponents[i]) {
      Some(a) => a.points
      None => 0
    }
    sum = sum + opp_pts
    if i == 0 {
      min_pts = opp_pts
      max_pts = opp_pts
    } else {
      if opp_pts < min_pts {
        min_pts = opp_pts
      }
      if opp_pts > max_pts {
        max_pts = opp_pts
      }
    }
  }
  let median = if count >= 3 { sum - min_pts - max_pts } else { 0 }
  (sum, median)
}

///|
fn resolve_swiss_group(
  group : Array[String],
  stats : Map[String, SwissAccumulator],
  buchholz_map : Map[String, Int32],
  median_map : Map[String, Int32],
  seed_map : Map[String, Int32],
  decided_matches : Array[Match],
  config : SwissConfig,
  rule_idx : Int32,
) -> Array[String] {
  if group.length() <= 1 {
    return group
  }
  if rule_idx >= config.tiebreakers.length() {
    return sort_by_seed_asc(group, seed_map)
  }
  let rule = config.tiebreakers[rule_idx]
  match rule {
    NameAsc => sort_names_asc(group)
    SeedAsc => sort_by_seed_asc(group, seed_map)
    MatchPoints | Buchholz | MedianBuchholz | MatchWins | GameDiff | GamesWon => {
      let metric : Map[String, Int32] = Map([])
      for i = 0; i < group.length(); i = i + 1 {
        let name = group[i]
        let acc = match stats.get(name) {
          Some(a) => a
          None => new_swiss_accumulator(0)
        }
        let val = match rule {
          MatchPoints => acc.points
          Buchholz =>
            match buchholz_map.get(name) {
              Some(v) => v
              None => 0
            }
          MedianBuchholz =>
            match median_map.get(name) {
              Some(v) => v
              None => 0
            }
          MatchWins => acc.wins
          GameDiff => acc.games_won - acc.games_lost
          GamesWon => acc.games_won
          HeadToHead | SeedAsc | NameAsc => 0
        }
        metric[name] = val
      }
      let buckets = bucket_by_metric_desc(group, metric)
      let out : Array[String] = []
      for b = 0; b < buckets.length(); b = b + 1 {
        let resolved = resolve_swiss_group(
          buckets[b],
          stats,
          buchholz_map,
          median_map,
          seed_map,
          decided_matches,
          config,
          rule_idx + 1,
        )
        for k = 0; k < resolved.length(); k = k + 1 {
          out.push(resolved[k])
        }
      }
      out
    }
    HeadToHead => {
      let in_group : Map[String, Bool] = Map([])
      for i = 0; i < group.length(); i = i + 1 {
        in_group[group[i]] = true
      }
      let mutual : Array[Match] = []
      let seen_pairs : Map[String, Bool] = Map([])
      for i = 0; i < decided_matches.length(); i = i + 1 {
        let m = decided_matches[i]
        if in_group.contains(m.home) && in_group.contains(m.away) {
          mutual.push(m)
          seen_pairs[canonical_unordered_pair(m.home, m.away)] = true
        }
      }
      let expected_pairs = group.length() * (group.length() - 1) / 2
      if seen_pairs.length() < expected_pairs {
        return resolve_swiss_group(
          group,
          stats,
          buchholz_map,
          median_map,
          seed_map,
          decided_matches,
          config,
          rule_idx + 1,
        )
      }
      let mini_stats : Map[String, TeamAccumulator] = Map([])
      for i = 0; i < group.length(); i = i + 1 {
        mini_stats[group[i]] = new_accumulator()
      }
      let h2h_cfg = swiss_config_to_standings_config(config)
      for i = 0; i < mutual.length(); i = i + 1 {
        let _ = apply_match_to_acc(mini_stats, mutual[i], h2h_cfg)
      }
      let mini_pts : Map[String, Int32] = Map([])
      let mini_gd : Map[String, Int32] = Map([])
      let mini_gw : Map[String, Int32] = Map([])
      for i = 0; i < group.length(); i = i + 1 {
        let name = group[i]
        let acc = match mini_stats.get(name) {
          Some(a) => a
          None => new_accumulator()
        }
        mini_pts[name] = acc.points
        mini_gd[name] = acc.games_won - acc.games_lost
        mini_gw[name] = acc.games_won
      }
      let pts_buckets = bucket_by_metric_desc(group, mini_pts)
      let chosen_buckets = if pts_buckets.length() > 1 {
        pts_buckets
      } else {
        let gd_buckets = bucket_by_metric_desc(group, mini_gd)
        if gd_buckets.length() > 1 {
          gd_buckets
        } else {
          bucket_by_metric_desc(group, mini_gw)
        }
      }
      if chosen_buckets.length() <= 1 {
        return resolve_swiss_group(
          group,
          stats,
          buchholz_map,
          median_map,
          seed_map,
          decided_matches,
          config,
          rule_idx + 1,
        )
      }
      let out : Array[String] = []
      for b = 0; b < chosen_buckets.length(); b = b + 1 {
        let resolved = resolve_swiss_group(
          chosen_buckets[b],
          stats,
          buchholz_map,
          median_map,
          seed_map,
          decided_matches,
          config,
          rule_idx,
        )
        for k = 0; k < resolved.length(); k = k + 1 {
          out.push(resolved[k])
        }
      }
      out
    }
  }
}

///|
/// Compute deterministic Swiss-system standings with Buchholz and
/// Median-Buchholz tiebreakers from a team roster and played rounds.
pub fn compute_swiss_standings(
  teams : Array[Team],
  rounds : Array[SwissRound],
  config : SwissConfig,
) -> Result[Array[SwissStandingRow], LeagueError] {
  let raw_names : Array[String] = []
  for i = 0; i < teams.length(); i = i + 1 {
    raw_names.push(teams[i].name)
  }
  let valid_teams = match validate_teams(raw_names) {
    Err(err) => return Err(err)
    Ok(valid) => valid
  }
  let stats : Map[String, SwissAccumulator] = Map([])
  let seed_map : Map[String, Int32] = Map([])
  let team_names : Array[String] = []
  for i = 0; i < valid_teams.length(); i = i + 1 {
    let name = valid_teams[i].name
    let seed = if teams[i].id > 0 { teams[i].id } else { valid_teams[i].id }
    stats[name] = new_swiss_accumulator(seed)
    seed_map[name] = seed
    team_names.push(name)
  }
  let decided : Array[Match] = []
  for r = 0; r < rounds.length(); r = r + 1 {
    let sr = rounds[r]
    match sr.bye_team {
      Some(bye_name) =>
        match stats.get(bye_name) {
          Some(acc) => {
            acc.byes = acc.byes + 1
            acc.points = acc.points + config.bye_points
          }
          None => return Err(UnknownTeamInMatch(bye_name))
        }
      None => ()
    }
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      match apply_swiss_match(stats, m, config) {
        Err(err) => return Err(err)
        Ok(_) => ()
      }
      if m.is_decided() {
        decided.push(m)
      }
    }
  }
  let buchholz_map : Map[String, Int32] = Map([])
  let median_map : Map[String, Int32] = Map([])
  for i = 0; i < team_names.length(); i = i + 1 {
    let name = team_names[i]
    let acc = match stats.get(name) {
      Some(a) => a
      None => new_swiss_accumulator(0)
    }
    let (bh, med) = compute_buchholz_metrics(acc.opponents, stats)
    buchholz_map[name] = bh
    median_map[name] = med
  }
  let ordered_names = resolve_swiss_group(
    team_names, stats, buchholz_map, median_map, seed_map, decided, config, 0,
  )
  let rows : Array[SwissStandingRow] = []
  for i = 0; i < ordered_names.length(); i = i + 1 {
    let name = ordered_names[i]
    let acc = match stats.get(name) {
      Some(a) => a
      None => new_swiss_accumulator(0)
    }
    let bh = match buchholz_map.get(name) {
      Some(v) => v
      None => 0
    }
    let med = match median_map.get(name) {
      Some(v) => v
      None => 0
    }
    rows.push({
      rank: i + 1,
      seed: acc.seed,
      team: name,
      played: acc.played,
      wins: acc.wins,
      losses: acc.losses,
      byes: acc.byes,
      forfeit_losses: acc.forfeit_losses,
      points: acc.points,
      buchholz: bh,
      median_buchholz: med,
      games_won: acc.games_won,
      games_lost: acc.games_lost,
      game_diff: acc.games_won - acc.games_lost,
    })
  }
  Ok(rows)
}

///|
/// Fast feasibility pruning for rematch-free perfect matching on the remaining
/// unused vertices:
/// 1. Every unused vertex must have at least one valid unused opponent.
/// 2. No two distinct degree-1 vertices may require the same unique neighbor.
/// 3. Every connected component of the remaining unplayed graph must have even
///    cardinality (an odd component can never admit a perfect matching).
fn swiss_remaining_feasible(
  used : Array[Bool],
  can_play : Array[Array[Bool]],
) -> Bool {
  let n = used.length()
  let forced_target : Array[Bool] = Array::make(n, false)
  for i = 0; i < n; i = i + 1 {
    if used[i] {
      continue
    }
    let mut deg = 0
    let mut only_neighbor = -1
    for j = 0; j < n; j = j + 1 {
      if !used[j] && can_play[i][j] {
        deg = deg + 1
        only_neighbor = j
      }
    }
    if deg == 0 {
      return false
    }
    if deg == 1 {
      if forced_target[only_neighbor] {
        return false
      }
      forced_target[only_neighbor] = true
    }
  }
  // Connected-component parity check via BFS.
  let visited : Array[Bool] = Array::make(n, false)
  let queue : Array[Int32] = []
  for start = 0; start < n; start = start + 1 {
    if used[start] || visited[start] {
      continue
    }
    visited[start] = true
    queue.clear()
    queue.push(start)
    let mut head = 0
    let mut comp_size = 0
    while head < queue.length() {
      let cur = queue[head]
      head = head + 1
      comp_size = comp_size + 1
      for nxt = 0; nxt < n; nxt = nxt + 1 {
        if !used[nxt] && !visited[nxt] && can_play[cur][nxt] {
          visited[nxt] = true
          queue.push(nxt)
        }
      }
    }
    if comp_size % 2 != 0 {
      return false
    }
  }
  true
}

///|
/// Build deterministic candidate opponent indices for vertex `u`:
/// 1. Same-score opponents first, ordered by FIDE Dutch slide pairing
///    (top-half vs bottom-half within the remaining score bracket, then
///    remaining same-score teams in rank order).
/// 2. Cross-score (floated) opponents next, ordered strictly by smallest
///    absolute match-point difference `|pts(u) - pts(v)|`, breaking ties by
///    highest-ranked opponent (`v` ascending).
fn build_swiss_candidates(
  u : Int32,
  used : Array[Bool],
  points : Array[Int32],
  can_play : Array[Array[Bool]],
) -> Array[Int32] {
  let n = used.length()
  let u_pts = points[u]
  let same_group : Array[Int32] = [u]
  let diff_group : Array[Int32] = []
  for v = u + 1; v < n; v = v + 1 {
    if used[v] {
      continue
    }
    if points[v] == u_pts {
      same_group.push(v)
    } else if can_play[u][v] {
      diff_group.push(v)
    }
  }
  let candidates : Array[Int32] = []
  if same_group.length() >= 2 {
    let half = same_group.length() / 2
    for idx = half; idx < same_group.length(); idx = idx + 1 {
      let v = same_group[idx]
      if can_play[u][v] {
        candidates.push(v)
      }
    }
    for idx = 1; idx < half; idx = idx + 1 {
      let v = same_group[idx]
      if can_play[u][v] {
        candidates.push(v)
      }
    }
  }
  // Stable insertion sort on cross-score candidates: smallest point gap first,
  // then highest-ranked opponent (`v` ascending).
  for i = 1; i < diff_group.length(); i = i + 1 {
    let key = diff_group[i]
    let key_gap = abs_i32(u_pts - points[key])
    let mut j = i - 1
    while j >= 0 {
      let prev = diff_group[j]
      let prev_gap = abs_i32(u_pts - points[prev])
      if prev_gap > key_gap || (prev_gap == key_gap && prev > key) {
        diff_group[j + 1] = prev
        j = j - 1
      } else {
        break
      }
    }
    diff_group[j + 1] = key
  }
  for i = 0; i < diff_group.length(); i = i + 1 {
    candidates.push(diff_group[i])
  }
  candidates
}

///|
/// Fast MRV feasibility check: returns `true` iff the remaining unused vertices
/// admit at least one rematch-free perfect matching under `can_play`.
fn has_any_perfect_matching_masked(
  used : Array[Bool],
  remaining : Int32,
  can_play : Array[Array[Bool]],
) -> Bool {
  if remaining == 0 {
    return true
  }
  if !swiss_remaining_feasible(used, can_play) {
    return false
  }
  let n = used.length()
  let mut best_u = -1
  let mut best_deg = n + 1
  for i = 0; i < n; i = i + 1 {
    if used[i] {
      continue
    }
    let mut deg = 0
    for j = 0; j < n; j = j + 1 {
      if !used[j] && can_play[i][j] {
        deg = deg + 1
      }
    }
    if deg < best_deg {
      best_deg = deg
      best_u = i
      if best_deg == 1 {
        break
      }
    }
  }
  if best_u < 0 || best_deg == 0 {
    return false
  }
  for v = 0; v < n; v = v + 1 {
    if !used[v] && can_play[best_u][v] {
      used[best_u] = true
      used[v] = true
      if has_any_perfect_matching_masked(used, remaining - 2, can_play) {
        used[best_u] = false
        used[v] = false
        return true
      }
      used[best_u] = false
      used[v] = false
    }
  }
  false
}

///|
/// Check whether at least one valid rematch-free next round remains possible
/// after committing `out_pairs` (and optional `bye_idx` for odd-team Swiss).
/// Prevents tight-round dead ends such as leaving `C3 + C3` in K6 or `K2 + C3`
/// in K5 when more rounds are still scheduled.
fn next_round_remains_feasible(
  active_to_full : Array[Int32],
  out_pairs : Array[(Int32, Int32)],
  full_can_play : Array[Array[Bool]],
  next_bye_used : Array[Bool],
) -> Bool {
  let full_n = full_can_play.length()
  // Temporarily remove edges chosen for the current round.
  for i = 0; i < out_pairs.length(); i = i + 1 {
    let (u, v) = out_pairs[i]
    let fu = active_to_full[u]
    let fv = active_to_full[v]
    full_can_play[fu][fv] = false
    full_can_play[fv][fu] = false
  }
  let mut ok = false
  if full_n % 2 == 0 {
    let used : Array[Bool] = Array::make(full_n, false)
    ok = has_any_perfect_matching_masked(used, full_n, full_can_play)
  } else {
    for b = 0; b < full_n; b = b + 1 {
      if next_bye_used[b] {
        continue
      }
      let used : Array[Bool] = Array::make(full_n, false)
      used[b] = true
      if has_any_perfect_matching_masked(used, full_n - 1, full_can_play) {
        ok = true
        break
      }
    }
  }
  // Restore removed edges.
  for i = 0; i < out_pairs.length(); i = i + 1 {
    let (u, v) = out_pairs[i]
    let fu = active_to_full[u]
    let fv = active_to_full[v]
    full_can_play[fu][fv] = true
    full_can_play[fv][fu] = true
  }
  ok
}

///|
fn search_swiss_matching(
  used : Array[Bool],
  remaining : Int32,
  points : Array[Int32],
  can_play : Array[Array[Bool]],
  out_pairs : Array[(Int32, Int32)],
  check_next_round : Bool,
  active_to_full : Array[Int32],
  full_can_play : Array[Array[Bool]],
  next_bye_used : Array[Bool],
) -> Bool {
  if remaining == 0 {
    if check_next_round {
      return next_round_remains_feasible(
        active_to_full, out_pairs, full_can_play, next_bye_used,
      )
    }
    return true
  }
  if !swiss_remaining_feasible(used, can_play) {
    return false
  }
  let n = used.length()
  let mut u = -1
  for i = 0; i < n; i = i + 1 {
    if !used[i] {
      u = i
      break
    }
  }
  if u < 0 {
    return false
  }
  let candidates = build_swiss_candidates(u, used, points, can_play)
  for i = 0; i < candidates.length(); i = i + 1 {
    let v = candidates[i]
    used[u] = true
    used[v] = true
    out_pairs.push((u, v))
    if search_swiss_matching(
        used,
        remaining - 2,
        points,
        can_play,
        out_pairs,
        check_next_round,
        active_to_full,
        full_can_play,
        next_bye_used,
      ) {
      return true
    }
    let _ = out_pairs.pop()
    used[u] = false
    used[v] = false
  }
  false
}

///|
fn find_swiss_pairing(
  ranked_names : Array[String],
  points_map : Map[String, Int32],
  played_pairs : Map[String, Bool],
  check_next_round : Bool,
  active_to_full : Array[Int32],
  full_can_play : Array[Array[Bool]],
  next_bye_used : Array[Bool],
) -> Array[(String, String)]? {
  let n = ranked_names.length()
  if n % 2 != 0 {
    return None
  }
  let points : Array[Int32] = []
  for i = 0; i < n; i = i + 1 {
    let p = match points_map.get(ranked_names[i]) {
      Some(v) => v
      None => 0
    }
    points.push(p)
  }
  let can_play : Array[Array[Bool]] = []
  for i = 0; i < n; i = i + 1 {
    let row : Array[Bool] = Array::make(n, false)
    for j = 0; j < n; j = j + 1 {
      if i != j &&
        !played_pairs.contains(
          canonical_unordered_pair(ranked_names[i], ranked_names[j]),
        ) {
        row[j] = true
      }
    }
    can_play.push(row)
  }
  let used : Array[Bool] = Array::make(n, false)
  let pair_indices : Array[(Int32, Int32)] = []
  if !search_swiss_matching(
      used, n, points, can_play, pair_indices, check_next_round, active_to_full,
      full_can_play, next_bye_used,
    ) {
    return None
  }
  let pairs : Array[(String, String)] = []
  for i = 0; i < pair_indices.length(); i = i + 1 {
    let (u, v) = pair_indices[i]
    pairs.push((ranked_names[u], ranked_names[v]))
  }
  Some(pairs)
}

///|
fn build_swiss_round(
  round_num : Int32,
  total_rounds : Int32,
  ranked_rows : Array[SwissStandingRow],
  played_pairs : Map[String, Bool],
  bye_received : Map[String, Bool],
  home_balance : Map[String, Int32],
  format : SeriesFormat,
  start_match_id : Int32,
) -> Result[SwissRound, LeagueError] {
  let n = ranked_rows.length()
  let points_map : Map[String, Int32] = Map([])
  let ranked_names : Array[String] = []
  for i = 0; i < n; i = i + 1 {
    let row = ranked_rows[i]
    ranked_names.push(row.team)
    points_map[row.team] = row.points
  }
  // Enable 1-round lookahead feasibility checking when another round remains
  // and the unplayed graph enters the tight regime (below Dirac's threshold).
  let check_next_round = round_num < total_rounds &&
    n <= 24 &&
    round_num >= (n - 1) / 2
  let full_can_play : Array[Array[Bool]] = []
  let base_bye_used : Array[Bool] = Array::make(n, false)
  for i = 0; i < n; i = i + 1 {
    base_bye_used[i] = bye_received.contains(ranked_names[i])
    let row : Array[Bool] = Array::make(n, false)
    for j = 0; j < n; j = j + 1 {
      if i != j &&
        !played_pairs.contains(
          canonical_unordered_pair(ranked_names[i], ranked_names[j]),
        ) {
        row[j] = true
      }
    }
    full_can_play.push(row)
  }
  let mut chosen_bye : String? = None
  let mut chosen_pairs : Array[(String, String)]? = None
  if n % 2 == 0 {
    let active_to_full : Array[Int32] = []
    for i = 0; i < n; i = i + 1 {
      active_to_full.push(i)
    }
    chosen_pairs = find_swiss_pairing(
      ranked_names, points_map, played_pairs, check_next_round, active_to_full, full_can_play,
      base_bye_used,
    )
  } else {
    // Lowest-ranked team that has not yet received a BYE gets priority;
    // deterministically backtrack to higher-ranked eligible teams if needed.
    for idx = n - 1; idx >= 0; idx = idx - 1 {
      let candidate_bye = ranked_names[idx]
      if bye_received.contains(candidate_bye) {
        continue
      }
      let active : Array[String] = []
      let active_to_full : Array[Int32] = []
      for k = 0; k < n; k = k + 1 {
        if k != idx {
          active.push(ranked_names[k])
          active_to_full.push(k)
        }
      }
      let next_bye_used : Array[Bool] = Array::make(n, false)
      for k = 0; k < n; k = k + 1 {
        next_bye_used[k] = base_bye_used[k] || k == idx
      }
      match
        find_swiss_pairing(
          active, points_map, played_pairs, check_next_round, active_to_full, full_can_play,
          next_bye_used,
        ) {
        Some(pairs) => {
          chosen_bye = Some(candidate_bye)
          chosen_pairs = Some(pairs)
          break
        }
        None => ()
      }
    }
  }
  let pairs = match chosen_pairs {
    Some(p) => p
    None => return Err(SwissPairingImpossible(round_num))
  }
  let matches : Array[Match] = []
  let mut next_id = start_match_id
  for i = 0; i < pairs.length(); i = i + 1 {
    let (a, b) = pairs[i]
    let bal_a = match home_balance.get(a) {
      Some(v) => v
      None => 0
    }
    let bal_b = match home_balance.get(b) {
      Some(v) => v
      None => 0
    }
    // Balance home/away sides across rounds; break ties in favor of the
    // higher-ranked team (`a`) receiving Home.
    let (home, away) = if bal_a > bal_b { (b, a) } else { (a, b) }
    matches.push({
      id: next_id,
      round: round_num,
      leg: 1,
      home,
      away,
      format,
      status: Pending,
    })
    next_id = next_id + 1
  }
  Ok({ round: round_num, matches, bye_team: chosen_bye, })
}

///|
/// Create a new deterministic Swiss-system tournament and immediately pair
/// Round 1.
///
/// Pairing rules:
/// - Rejects invalid `SeriesFormat`, `< 2` teams, blank/duplicate names, and
///   round counts outside `1 .. max_swiss_rounds(N)` (`N - 1` for even `N`,
///   `N` for odd `N`).
/// - Round 1 uses initial seed order (`1..N`): for odd `N`, the lowest seed
///   receives the Round 1 BYE; remaining teams are paired top-half vs
///   bottom-half (FIDE Dutch slide).
/// - Every subsequent round via `pair_next_round()` prioritizes same-score
///   matchups, minimizes score-group float distance, forbids rematches,
///   assigns at most one BYE per team (lowest-ranked eligible team first), and
///   balances Home/Away assignments across rounds.
pub fn generate_swiss(
  raw_names : Array[String],
  total_rounds : Int32,
  format : SeriesFormat,
  config : SwissConfig,
) -> Result[SwissTournament, LeagueError] {
  if format.best_of < 1 || format.best_of % 2 == 0 {
    return Err(InvalidBestOf(format.best_of))
  }
  let teams = match validate_teams(raw_names) {
    Err(err) => return Err(err)
    Ok(valid) => valid
  }
  let max_allowed = max_swiss_rounds(teams.length())
  if total_rounds < 1 || total_rounds > max_allowed {
    return Err(InvalidSwissRounds(total_rounds, max_allowed))
  }
  let initial_rows : Array[SwissStandingRow] = []
  for i = 0; i < teams.length(); i = i + 1 {
    initial_rows.push({
      rank: i + 1,
      seed: teams[i].id,
      team: teams[i].name,
      played: 0,
      wins: 0,
      losses: 0,
      byes: 0,
      forfeit_losses: 0,
      points: 0,
      buchholz: 0,
      median_buchholz: 0,
      games_won: 0,
      games_lost: 0,
      game_diff: 0,
    })
  }
  let empty_pairs : Map[String, Bool] = Map([])
  let empty_byes : Map[String, Bool] = Map([])
  let empty_balance : Map[String, Int32] = Map([])
  let round1 = match
    build_swiss_round(
      1, total_rounds, initial_rows, empty_pairs, empty_byes, empty_balance, format,
      1,
    ) {
    Err(err) => return Err(err)
    Ok(r) => r
  }
  Ok({ teams, total_rounds, format, config, rounds: [round1], })
}

///|
/// Return the latest paired round number (`1 .. total_rounds`).
pub fn SwissTournament::current_round(self : SwissTournament) -> Int32 {
  self.rounds.length()
}

///|
/// Return true when all configured rounds have been paired and every match in
/// the tournament has been decided.
pub fn SwissTournament::is_complete(self : SwissTournament) -> Bool {
  if self.rounds.length() < self.total_rounds {
    return false
  }
  for r = 0; r < self.rounds.length(); r = r + 1 {
    let ms = self.rounds[r].matches
    for j = 0; j < ms.length(); j = j + 1 {
      if !ms[j].is_decided() {
        return false
      }
    }
  }
  true
}

///|
/// Return the total number of scheduled matches across all currently paired
/// rounds.
pub fn SwissTournament::total_matches(self : SwissTournament) -> Int32 {
  let mut count = 0
  for r = 0; r < self.rounds.length(); r = r + 1 {
    count = count + self.rounds[r].matches.length()
  }
  count
}

///|
/// Flatten all matches across all currently paired rounds in round order.
pub fn SwissTournament::all_matches(self : SwissTournament) -> Array[Match] {
  let all : Array[Match] = []
  for r = 0; r < self.rounds.length(); r = r + 1 {
    let ms = self.rounds[r].matches
    for j = 0; j < ms.length(); j = j + 1 {
      all.push(ms[j])
    }
  }
  all
}

///|
/// Return all currently `Pending` matches in the tournament.
pub fn SwissTournament::pending_matches(self : SwissTournament) -> Array[Match] {
  let pending : Array[Match] = []
  for r = 0; r < self.rounds.length(); r = r + 1 {
    let ms = self.rounds[r].matches
    for j = 0; j < ms.length(); j = j + 1 {
      if !ms[j].is_decided() {
        pending.push(ms[j])
      }
    }
  }
  pending
}

///|
/// Compute current Swiss-system standings (with Buchholz & Median-Buchholz)
/// for this tournament using its configured `SwissConfig`.
pub fn SwissTournament::standings(
  self : SwissTournament,
) -> Result[Array[SwissStandingRow], LeagueError] {
  compute_swiss_standings(self.teams, self.rounds, self.config)
}

///|
/// Record a validated normal-play BO(2k-1) result on match `match_id`,
/// returning a new immutable `SwissTournament`.
pub fn SwissTournament::record_result(
  self : SwissTournament,
  match_id : Int32,
  home_score : Int32,
  away_score : Int32,
) -> Result[SwissTournament, LeagueError] {
  let new_rounds : Array[SwissRound] = []
  let mut found = false
  for r = 0; r < self.rounds.length(); r = r + 1 {
    let sr = self.rounds[r]
    let new_matches : Array[Match] = []
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      if m.id == match_id {
        found = true
        match record_match_result(m, home_score, away_score) {
          Err(err) => return Err(err)
          Ok(updated) => new_matches.push(updated)
        }
      } else {
        new_matches.push(m)
      }
    }
    new_rounds.push({ ..sr, matches: new_matches, })
  }
  if !found {
    return Err(UnknownMatchId(match_id))
  }
  Ok({ ..self, rounds: new_rounds, })
}

///|
/// Record a forfeit (walkover) on match `match_id`, returning a new immutable
/// `SwissTournament`.
pub fn SwissTournament::record_forfeit(
  self : SwissTournament,
  match_id : Int32,
  winner_name : String,
) -> Result[SwissTournament, LeagueError] {
  let new_rounds : Array[SwissRound] = []
  let mut found = false
  for r = 0; r < self.rounds.length(); r = r + 1 {
    let sr = self.rounds[r]
    let new_matches : Array[Match] = []
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      if m.id == match_id {
        found = true
        match record_forfeit(m, winner_name) {
          Err(err) => return Err(err)
          Ok(updated) => new_matches.push(updated)
        }
      } else {
        new_matches.push(m)
      }
    }
    new_rounds.push({ ..sr, matches: new_matches, })
  }
  if !found {
    return Err(UnknownMatchId(match_id))
  }
  Ok({ ..self, rounds: new_rounds, })
}

///|
/// Safely revert a decided (`Completed` or `Forfeit`) match `match_id` in the
/// current (latest) Swiss round back to `Pending`.
///
/// Safety guarantees:
/// - Rejects unknown `match_id` (`UnknownMatchId`)
/// - Rejects matches in earlier rounds once a subsequent round has been paired
///   (`SwissRoundLocked`), preserving rematch-free and Buchholz pairing integrity
/// - Rejects already-`Pending` matches (`MatchNotDecided`)
pub fn SwissTournament::reset_match(
  self : SwissTournament,
  match_id : Int32,
) -> Result[SwissTournament, LeagueError] {
  let latest_idx = self.rounds.length() - 1
  let new_rounds : Array[SwissRound] = []
  let mut found = false
  for r = 0; r < self.rounds.length(); r = r + 1 {
    let sr = self.rounds[r]
    let new_matches : Array[Match] = []
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      if m.id == match_id {
        if r < latest_idx {
          return Err(SwissRoundLocked(sr.round))
        }
        found = true
        match reset_match_result(m) {
          Err(err) => return Err(err)
          Ok(updated) => new_matches.push(updated)
        }
      } else {
        new_matches.push(m)
      }
    }
    new_rounds.push({ ..sr, matches: new_matches, })
  }
  if !found {
    return Err(UnknownMatchId(match_id))
  }
  Ok({ ..self, rounds: new_rounds, })
}

///|
/// Atomically replace the score of a decided match `match_id` in the current
/// Swiss round with a validated normal-play result.
pub fn SwissTournament::correct_result(
  self : SwissTournament,
  match_id : Int32,
  home_score : Int32,
  away_score : Int32,
) -> Result[SwissTournament, LeagueError] {
  match self.reset_match(match_id) {
    Err(err) => Err(err)
    Ok(reset) => reset.record_result(match_id, home_score, away_score)
  }
}

///|
/// Atomically replace the result of a decided match `match_id` in the current
/// Swiss round with a forfeit.
pub fn SwissTournament::correct_forfeit(
  self : SwissTournament,
  match_id : Int32,
  winner_name : String,
) -> Result[SwissTournament, LeagueError] {
  match self.reset_match(match_id) {
    Err(err) => Err(err)
    Ok(reset) => reset.record_forfeit(match_id, winner_name)
  }
}

///|
/// Deterministically pair and append the next Swiss round once all matches in
/// existing rounds have been decided.
pub fn SwissTournament::pair_next_round(
  self : SwissTournament,
) -> Result[SwissTournament, LeagueError] {
  if self.rounds.length() >= self.total_rounds {
    return Err(SwissTournamentComplete(self.total_rounds))
  }
  // Ensure every existing match is decided before pairing the next round.
  let played_pairs : Map[String, Bool] = Map([])
  let bye_received : Map[String, Bool] = Map([])
  let home_balance : Map[String, Int32] = Map([])
  let mut max_match_id : Int32 = 0
  for r = 0; r < self.rounds.length(); r = r + 1 {
    let sr = self.rounds[r]
    match sr.bye_team {
      Some(b) => bye_received[b] = true
      None => ()
    }
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      if !m.is_decided() {
        return Err(SwissRoundIncomplete(sr.round))
      }
      if m.id > max_match_id {
        max_match_id = m.id
      }
      played_pairs[canonical_unordered_pair(m.home, m.away)] = true
      let hb = match home_balance.get(m.home) {
        Some(v) => v
        None => 0
      }
      let ab = match home_balance.get(m.away) {
        Some(v) => v
        None => 0
      }
      home_balance[m.home] = hb + 1
      home_balance[m.away] = ab - 1
    }
  }
  let rows = match self.standings() {
    Err(err) => return Err(err)
    Ok(r) => r
  }
  let next_round_num = self.rounds.length() + 1
  let next_round = match
    build_swiss_round(
      next_round_num,
      self.total_rounds,
      rows,
      played_pairs,
      bye_received,
      home_balance,
      self.format,
      max_match_id + 1,
    ) {
    Err(err) => return Err(err)
    Ok(sr) => sr
  }
  let new_rounds : Array[SwissRound] = []
  for r = 0; r < self.rounds.length(); r = r + 1 {
    new_rounds.push(self.rounds[r])
  }
  new_rounds.push(next_round)
  Ok({ ..self, rounds: new_rounds, })
}

///|
/// Extract the top `count` seeded team names from computed Swiss standings,
/// enabling direct progression into a single-elimination playoff bracket.
pub fn top_seeds_from_swiss_standings(
  rows : Array[SwissStandingRow],
  count : Int32,
) -> Result[Array[String], LeagueError] {
  if count < 2 {
    return Err(NotEnoughTeams(count))
  }
  if count > rows.length() {
    return Err(NotEnoughTeams(rows.length()))
  }
  let seeds : Array[String] = []
  for i = 0; i < count; i = i + 1 {
    seeds.push(rows[i].team)
  }
  Ok(seeds)
}
