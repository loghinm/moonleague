///|
/// Tiebreaker criterion used when ranking teams in league standings.
#derive(Eq, Debug)
pub(all) enum Tiebreaker {
  MatchPoints
  MatchWins
  GameDiff
  GamesWon
  HeadToHead
  NameAsc
}

///|
/// Scoring and tiebreaker configuration for league standings.
#derive(Eq, Debug)
pub(all) struct StandingsConfig {
  win_points : Int32
  loss_points : Int32
  forfeit_loss_points : Int32
  tiebreakers : Array[Tiebreaker]
}

///|
/// Default standings configuration:
/// 3 points per win, 0 per loss/forfeit, ranked by:
/// `MatchPoints -> HeadToHead -> GameDiff -> GamesWon -> NameAsc`.
pub fn StandingsConfig::default() -> StandingsConfig {
  {
    win_points: 3,
    loss_points: 0,
    forfeit_loss_points: 0,
    tiebreakers: [MatchPoints, HeadToHead, GameDiff, GamesWon, NameAsc],
  }
}

///|
/// A single ranked row in a computed standings table.
#derive(Eq, Debug)
pub(all) struct StandingRow {
  rank : Int32
  team : String
  played : Int32
  wins : Int32
  losses : Int32
  forfeit_losses : Int32
  points : Int32
  games_won : Int32
  games_lost : Int32
  game_diff : Int32
}

///|
priv struct TeamAccumulator {
  mut played : Int32
  mut wins : Int32
  mut losses : Int32
  mut forfeit_losses : Int32
  mut points : Int32
  mut games_won : Int32
  mut games_lost : Int32
}

///|
fn new_accumulator() -> TeamAccumulator {
  {
    played: 0,
    wins: 0,
    losses: 0,
    forfeit_losses: 0,
    points: 0,
    games_won: 0,
    games_lost: 0,
  }
}

///|
fn canonical_unordered_pair(a : String, b : String) -> String {
  if a <= b {
    "\{a}\u0000\{b}"
  } else {
    "\{b}\u0000\{a}"
  }
}

///|
fn sort_names_asc(names : Array[String]) -> Array[String] {
  let out : Array[String] = []
  for i = 0; i < names.length(); i = i + 1 {
    out.push(names[i])
  }
  for i = 1; i < out.length(); i = i + 1 {
    let key = out[i]
    let mut j = i - 1
    while j >= 0 && out[j] > key {
      out[j + 1] = out[j]
      j = j - 1
    }
    out[j + 1] = key
  }
  out
}

///|
fn bucket_by_metric_desc(
  group : Array[String],
  metric : Map[String, Int32],
) -> Array[Array[String]] {
  let ordered : Array[String] = []
  for i = 0; i < group.length(); i = i + 1 {
    ordered.push(group[i])
  }
  // Stable deterministic insertion sort: descending by metric, ascending by name.
  for i = 1; i < ordered.length(); i = i + 1 {
    let cur = ordered[i]
    let cur_val = match metric.get(cur) {
      Some(v) => v
      None => 0
    }
    let mut j = i - 1
    while j >= 0 {
      let prev = ordered[j]
      let prev_val = match metric.get(prev) {
        Some(v) => v
        None => 0
      }
      if prev_val < cur_val || (prev_val == cur_val && prev > cur) {
        ordered[j + 1] = prev
        j = j - 1
      } else {
        break
      }
    }
    ordered[j + 1] = cur
  }
  let buckets : Array[Array[String]] = []
  let mut idx = 0
  while idx < ordered.length() {
    let start_name = ordered[idx]
    let start_val = match metric.get(start_name) {
      Some(v) => v
      None => 0
    }
    let bucket : Array[String] = [start_name]
    idx = idx + 1
    while idx < ordered.length() {
      let next_name = ordered[idx]
      let next_val = match metric.get(next_name) {
        Some(v) => v
        None => 0
      }
      if next_val == start_val {
        bucket.push(next_name)
        idx = idx + 1
      } else {
        break
      }
    }
    buckets.push(bucket)
  }
  buckets
}

///|
fn apply_match_to_acc(
  stats : Map[String, TeamAccumulator],
  m : Match,
  config : StandingsConfig,
) -> Result[Unit, LeagueError] {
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
fn resolve_group(
  group : Array[String],
  global_stats : Map[String, TeamAccumulator],
  decided_matches : Array[Match],
  config : StandingsConfig,
  rule_idx : Int32,
) -> Array[String] {
  if group.length() <= 1 {
    return group
  }
  if rule_idx >= config.tiebreakers.length() {
    return sort_names_asc(group)
  }
  let rule = config.tiebreakers[rule_idx]
  match rule {
    NameAsc => sort_names_asc(group)
    MatchPoints | MatchWins | GameDiff | GamesWon => {
      let metric : Map[String, Int32] = Map([])
      for i = 0; i < group.length(); i = i + 1 {
        let name = group[i]
        let acc = match global_stats.get(name) {
          Some(a) => a
          None => new_accumulator()
        }
        let val = match rule {
          MatchPoints => acc.points
          MatchWins => acc.wins
          GameDiff => acc.games_won - acc.games_lost
          GamesWon => acc.games_won
          HeadToHead | NameAsc => 0
        }
        metric[name] = val
      }
      let buckets = bucket_by_metric_desc(group, metric)
      let out : Array[String] = []
      for b = 0; b < buckets.length(); b = b + 1 {
        let resolved = resolve_group(
          buckets[b],
          global_stats,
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
      // Only apply Head-to-Head mini-table when every unordered pair in the
      // tied subgroup has played at least one decided match. This guarantees
      // fairness during partial seasons where some fixtures are still pending.
      if seen_pairs.length() < expected_pairs {
        return resolve_group(
          group,
          global_stats,
          decided_matches,
          config,
          rule_idx + 1,
        )
      }
      let mini_stats : Map[String, TeamAccumulator] = Map([])
      for i = 0; i < group.length(); i = i + 1 {
        mini_stats[group[i]] = new_accumulator()
      }
      for i = 0; i < mutual.length(); i = i + 1 {
        let _ = apply_match_to_acc(mini_stats, mutual[i], config)
      }
      // Try splitting by mini-table points -> mini game diff -> mini games won.
      // Recursion re-enters `rule_idx` ONLY when `buckets.length() > 1`, so
      // every recursive subgroup is strictly smaller (`< group.length()`).
      // Symmetric cycles (e.g., A > B > C > A with equal game diffs) produce a
      // single bucket and immediately fall through to `rule_idx + 1`.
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
        return resolve_group(
          group,
          global_stats,
          decided_matches,
          config,
          rule_idx + 1,
        )
      }
      let out : Array[String] = []
      for b = 0; b < chosen_buckets.length(); b = b + 1 {
        let resolved = resolve_group(
          chosen_buckets[b],
          global_stats,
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
/// Compute deterministic league standings from a team roster and list of
/// matches (including pending matches for partial-season snapshots).
///
/// Guarantees:
/// - Rejects `< 2` teams, blank names, duplicate names, unknown teams in
///   matches, self-matches, and invalid completed scores.
/// - `Pending` matches are safely skipped for mid-season standings.
/// - `HeadToHead` applies only when all mutual pairs in a tied group have at
///   least one decided match, and is mathematically guaranteed to terminate
///   even under 3-way+ cycles (`A > B > C > A`) by falling through to the next
///   configured tiebreaker and deterministic `NameAsc` ordering.
pub fn compute_standings(
  teams : Array[Team],
  matches : Array[Match],
  config : StandingsConfig,
) -> Result[Array[StandingRow], LeagueError] {
  let raw_names : Array[String] = []
  for i = 0; i < teams.length(); i = i + 1 {
    raw_names.push(teams[i].name)
  }
  let valid_teams = match validate_teams(raw_names) {
    Err(err) => return Err(err)
    Ok(valid) => valid
  }
  let stats : Map[String, TeamAccumulator] = Map([])
  let team_names : Array[String] = []
  for i = 0; i < valid_teams.length(); i = i + 1 {
    let name = valid_teams[i].name
    stats[name] = new_accumulator()
    team_names.push(name)
  }
  let decided : Array[Match] = []
  for i = 0; i < matches.length(); i = i + 1 {
    let m = matches[i]
    if !stats.contains(m.home) {
      return Err(UnknownTeamInMatch(m.home))
    }
    if !stats.contains(m.away) {
      return Err(UnknownTeamInMatch(m.away))
    }
    if m.home == m.away {
      return Err(SelfMatchNotAllowed(m.home))
    }
    match apply_match_to_acc(stats, m, config) {
      Err(err) => return Err(err)
      Ok(_) => ()
    }
    if m.is_decided() {
      decided.push(m)
    }
  }
  let ordered_names = resolve_group(team_names, stats, decided, config, 0)
  let rows : Array[StandingRow] = []
  for i = 0; i < ordered_names.length(); i = i + 1 {
    let name = ordered_names[i]
    let acc = match stats.get(name) {
      Some(a) => a
      None => new_accumulator()
    }
    rows.push({
      rank: i + 1,
      team: name,
      played: acc.played,
      wins: acc.wins,
      losses: acc.losses,
      forfeit_losses: acc.forfeit_losses,
      points: acc.points,
      games_won: acc.games_won,
      games_lost: acc.games_lost,
      game_diff: acc.games_won - acc.games_lost,
    })
  }
  Ok(rows)
}

///|
/// Convenience method to compute standings directly from a `RoundRobinSchedule`.
pub fn RoundRobinSchedule::standings(
  self : RoundRobinSchedule,
  config : StandingsConfig,
) -> Result[Array[StandingRow], LeagueError] {
  compute_standings(self.teams, self.all_matches(), config)
}
