///|
/// Generate a deterministic single- or double-leg round-robin schedule using the
/// Circle (Berger) rotation method.
///
/// Guarantees:
/// - Rejects invalid `SeriesFormat`, fewer than 2 teams, blank names, and
///   duplicate team names via `Result[RoundRobinSchedule, LeagueError]`.
/// - For even team counts `N`, produces `N - 1` rounds per leg and
///   `N * (N - 1) / 2` matches per leg, with `bye_team == None`.
/// - For odd team counts `N`, introduces a virtual `BYE` slot, producing `N`
///   rounds per leg and `N * (N - 1) / 2` matches per leg; each team rests in
///   strictly one round per leg.
/// - For double-leg schedules (`double_leg = true`), leg 2 mirrors leg 1 with
///   every `(home, away)` pairing symmetrically flipped to `(away, home)`.
pub fn generate_round_robin(
  raw_names : Array[String],
  format : SeriesFormat,
  double_leg : Bool,
) -> Result[RoundRobinSchedule, LeagueError] {
  if format.best_of < 1 || format.best_of % 2 == 0 {
    return Err(InvalidBestOf(format.best_of))
  }
  let teams = match validate_teams(raw_names) {
    Err(err) => return Err(err)
    Ok(valid) => valid
  }
  let slots : Array[String?] = []
  for i = 0; i < teams.length(); i = i + 1 {
    slots.push(Some(teams[i].name))
  }
  if teams.length() % 2 == 1 {
    slots.push(None)
  }
  let n = slots.length()
  let rounds_per_leg = n - 1
  let half = n / 2
  let rounds : Array[ScheduleRound] = []
  let mut next_match_id = 1
  for r = 0; r < rounds_per_leg; r = r + 1 {
    let round_matches : Array[Match] = []
    let mut bye_team : String? = None
    for i = 0; i < half; i = i + 1 {
      let left = slots[i]
      let right = slots[n - 1 - i]
      let flip = if i == 0 { r % 2 == 1 } else { i % 2 == 1 }
      let home_slot = if flip { right } else { left }
      let away_slot = if flip { left } else { right }
      match (home_slot, away_slot) {
        (Some(home), Some(away)) => {
          round_matches.push({
            id: next_match_id,
            round: r + 1,
            leg: 1,
            home,
            away,
            format,
            status: Pending,
          })
          next_match_id = next_match_id + 1
        }
        (Some(resting), None) | (None, Some(resting)) =>
          bye_team = Some(resting)
        (None, None) => ()
      }
    }
    rounds.push({ round: r + 1, leg: 1, matches: round_matches, bye_team, })
    if n > 2 {
      let last = slots[n - 1]
      for k = n - 1; k >= 2; k = k - 1 {
        slots[k] = slots[k - 1]
      }
      slots[1] = last
    }
  }
  if double_leg {
    for r = 0; r < rounds_per_leg; r = r + 1 {
      let first_leg = rounds[r]
      let leg2_matches : Array[Match] = []
      let leg2_round_num = rounds_per_leg + first_leg.round
      for j = 0; j < first_leg.matches.length(); j = j + 1 {
        let m = first_leg.matches[j]
        leg2_matches.push({
          id: next_match_id,
          round: leg2_round_num,
          leg: 2,
          home: m.away,
          away: m.home,
          format: m.format,
          status: Pending,
        })
        next_match_id = next_match_id + 1
      }
      rounds.push({
        round: leg2_round_num,
        leg: 2,
        matches: leg2_matches,
        bye_team: first_leg.bye_team,
      })
    }
  }
  Ok({ teams, format, double_leg, rounds, })
}

///|
/// Return the total number of scheduled matches across all rounds.
pub fn RoundRobinSchedule::total_matches(self : RoundRobinSchedule) -> Int32 {
  let mut count = 0
  for i = 0; i < self.rounds.length(); i = i + 1 {
    count = count + self.rounds[i].matches.length()
  }
  count
}

///|
/// Flatten all scheduled matches in round order.
pub fn RoundRobinSchedule::all_matches(
  self : RoundRobinSchedule,
) -> Array[Match] {
  let all : Array[Match] = []
  for i = 0; i < self.rounds.length(); i = i + 1 {
    let ms = self.rounds[i].matches
    for j = 0; j < ms.length(); j = j + 1 {
      all.push(ms[j])
    }
  }
  all
}
