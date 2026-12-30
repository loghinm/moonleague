///|
/// Validate a normal-play score pair `(home_score, away_score)` under a
/// generalized `BO(2k-1)` series format.
///
/// Enforced invariants:
/// - `format.best_of` must be a positive odd integer (`2k - 1`, `k >= 1`)
/// - neither score may be negative
/// - draws are rejected (`home_score != away_score`)
/// - neither side may exceed `k` wins (e.g., `3:0` in BO3 is rejected)
/// - exactly one side must reach `k` wins (`1:0` in BO3 is rejected as undecided)
/// - consequently, total games never exceed `2k - 1`
pub fn validate_score(
  format : SeriesFormat,
  home_score : Int32,
  away_score : Int32,
) -> Result[MatchStatus, LeagueError] {
  if format.best_of < 1 || format.best_of % 2 == 0 {
    return Err(InvalidBestOf(format.best_of))
  }
  if home_score < 0 || away_score < 0 {
    return Err(NegativeScore(home_score, away_score))
  }
  let wins_needed = format.wins_needed()
  let hi = if home_score >= away_score { home_score } else { away_score }
  if hi > wins_needed {
    return Err(ScoreExceedsTarget(home_score, away_score, wins_needed))
  }
  if home_score == away_score {
    return Err(DrawNotAllowed(home_score))
  }
  if hi < wins_needed {
    return Err(SeriesNotDecided(home_score, away_score, wins_needed))
  }
  Ok(Completed(home_score, away_score))
}

///|
/// Record a validated normal-play result onto a `Pending` match.
/// Returns a new `Match` without mutating the original.
/// Rejects overwriting an already-decided (`Completed` or `Forfeit`) match.
pub fn record_match_result(
  m : Match,
  home_score : Int32,
  away_score : Int32,
) -> Result[Match, LeagueError] {
  match m.status {
    Pending => ()
    Completed(_, _) | Forfeit(_, _, _) => return Err(MatchAlreadyDecided(m.id))
  }
  match validate_score(m.format, home_score, away_score) {
    Err(err) => Err(err)
    Ok(status) => Ok({ ..m, status, })
  }
}

///|
/// Record a forfeit (walkover) result on a `Pending` match.
/// Awards `k:0` (or `0:k`) to `winner_name`, while preserving the `Forfeit`
/// status distinct from normal `Completed` play.
pub fn record_forfeit(
  m : Match,
  winner_name : String,
) -> Result[Match, LeagueError] {
  match m.status {
    Pending => ()
    Completed(_, _) | Forfeit(_, _, _) => return Err(MatchAlreadyDecided(m.id))
  }
  if m.format.best_of < 1 || m.format.best_of % 2 == 0 {
    return Err(InvalidBestOf(m.format.best_of))
  }
  let trimmed = winner_name.trim().to_owned()
  let wins_needed = m.format.wins_needed()
  if trimmed == m.home {
    Ok({ ..m, status: Forfeit(m.home, wins_needed, 0), })
  } else if trimmed == m.away {
    Ok({ ..m, status: Forfeit(m.away, 0, wins_needed), })
  } else {
    Err(UnknownTeamInMatch(trimmed))
  }
}

///|
/// Revert a decided (`Completed` or `Forfeit`) match back to `Pending`.
/// Rejects already-`Pending` matches with `MatchNotDecided`.
pub fn reset_match_result(m : Match) -> Result[Match, LeagueError] {
  match m.status {
    Pending => Err(MatchNotDecided(m.id))
    Completed(_, _) | Forfeit(_, _, _) => Ok({ ..m, status: Pending, })
  }
}

///|
/// Atomically replace the score of an already-decided match with a validated
/// normal-play `BO(2k-1)` result. Rejects `Pending` matches (`MatchNotDecided`)
/// and invalid scores without mutating the original match.
pub fn correct_match_result(
  m : Match,
  home_score : Int32,
  away_score : Int32,
) -> Result[Match, LeagueError] {
  match reset_match_result(m) {
    Err(err) => Err(err)
    Ok(reset) => record_match_result(reset, home_score, away_score)
  }
}

///|
/// Atomically replace the result of an already-decided match with a validated
/// forfeit decision. Rejects `Pending` matches (`MatchNotDecided`) and unknown
/// winners without mutating the original match.
pub fn correct_forfeit(
  m : Match,
  winner_name : String,
) -> Result[Match, LeagueError] {
  match reset_match_result(m) {
    Err(err) => Err(err)
    Ok(reset) => record_forfeit(reset, winner_name)
  }
}

///|
/// Return the winning team name if the match is decided, or `None` if pending.
pub fn Match::winner(self : Match) -> String? {
  match self.status {
    Pending => None
    Completed(h, a) => if h > a { Some(self.home) } else { Some(self.away) }
    Forfeit(winner, _, _) => Some(winner)
  }
}

///|
/// Return true if the match has been decided (either normal completion or forfeit).
pub fn Match::is_decided(self : Match) -> Bool {
  match self.status {
    Pending => false
    Completed(_, _) | Forfeit(_, _, _) => true
  }
}

///|
/// Return true if the match was decided by forfeit.
pub fn Match::is_forfeit(self : Match) -> Bool {
  match self.status {
    Forfeit(_, _, _) => true
    Pending | Completed(_, _) => false
  }
}
