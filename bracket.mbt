///|
/// Lifecycle status of a single-elimination bracket node.
/// Separates automatic first-round `Bye` advancement from played `Completed`
/// results and `Forfeit` walkovers.
#derive(Eq, Debug)
pub(all) enum BracketStatus {
  Pending
  Bye(String)
  Completed(Int32, Int32)
  Forfeit(String, Int32, Int32)
}

///|
/// A node in a single-elimination tournament bracket.
#derive(Eq, Debug)
pub(all) struct BracketMatch {
  id : Int32
  round : Int32
  position : Int32
  home : String?
  away : String?
  format : SeriesFormat
  status : BracketStatus
  next_match_id : Int32?
  next_is_home : Bool
}

///|
/// Deterministic single-elimination tournament bracket supporting arbitrary
/// team counts (`N >= 2`) with standard high-seed first-round byes.
#derive(Eq, Debug)
pub(all) struct SingleEliminationBracket {
  teams : Array[Team]
  bracket_size : Int32
  total_rounds : Int32
  format : SeriesFormat
  finals_format : SeriesFormat
  matches : Array[BracketMatch]
}

///|
/// Return the advancing winner of this bracket match, or `None` if pending.
pub fn BracketMatch::winner(self : BracketMatch) -> String? {
  match self.status {
    Pending => None
    Bye(w) => Some(w)
    Completed(h, a) => if h > a { self.home } else { self.away }
    Forfeit(w, _, _) => Some(w)
  }
}

///|
/// Return the eliminated loser of a played or forfeited bracket match.
/// Returns `None` for `Pending` or `Bye` nodes.
pub fn BracketMatch::loser(self : BracketMatch) -> String? {
  match self.status {
    Pending | Bye(_) => None
    Completed(h, a) => if h > a { self.away } else { self.home }
    Forfeit(w, _, _) =>
      match (self.home, self.away) {
        (Some(h), Some(a)) => if w == h { Some(a) } else { Some(h) }
        _ => None
      }
  }
}

///|
/// Return true if this bracket match has been decided (`Bye`, `Completed`, or `Forfeit`).
pub fn BracketMatch::is_decided(self : BracketMatch) -> Bool {
  match self.status {
    Pending => false
    Bye(_) | Completed(_, _) | Forfeit(_, _, _) => true
  }
}

///|
/// Return true if this bracket node is an automatic first-round `Bye`.
pub fn BracketMatch::is_bye(self : BracketMatch) -> Bool {
  match self.status {
    Bye(_) => true
    Pending | Completed(_, _) | Forfeit(_, _, _) => false
  }
}

///|
/// Return true if this bracket match is `Pending` and both participants are known.
pub fn BracketMatch::is_playable(self : BracketMatch) -> Bool {
  match (self.status, self.home, self.away) {
    (Pending, Some(_), Some(_)) => true
    _ => false
  }
}

///|
fn next_power_of_two(n : Int32) -> Int32 {
  let mut size : Int32 = 2
  while size < n {
    size = size * 2
  }
  size
}

///|
fn log2_power_of_two(size : Int32) -> Int32 {
  let mut rounds : Int32 = 0
  let mut cur = size
  while cur > 1 {
    cur = cur / 2
    rounds = rounds + 1
  }
  rounds
}

///|
/// Standard recursive tournament seeding order for a power-of-2 bracket.
/// Examples:
/// - size 2: `[1, 2]`
/// - size 4: `[1, 4, 2, 3]`
/// - size 8: `[1, 8, 4, 5, 2, 7, 3, 6]`
/// Every round-1 pair `(x, B + 1 - x)` places seed `x <= B/2` against
/// `B + 1 - x > B/2`, ensuring:
/// 1. The top `B - N` seeds receive first-round byes.
/// 2. No bye-vs-bye match can ever occur because `N > B / 2`.
fn build_seed_order(bracket_size : Int32) -> Array[Int32] {
  let mut order : Array[Int32] = [1, 2]
  let mut size : Int32 = 2
  while size < bracket_size {
    let next_size = size * 2
    let next : Array[Int32] = []
    for i = 0; i < order.length(); i = i + 1 {
      let s = order[i]
      next.push(s)
      next.push(next_size + 1 - s)
    }
    order = next
    size = next_size
  }
  order
}

///|
/// Extract the top `count` seeded team names from computed league standings.
/// Rejects `count < 2` or `count > rows.length()`.
pub fn top_seeds_from_standings(
  rows : Array[StandingRow],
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

///|
/// Generate a deterministic single-elimination bracket using `format` for all
/// rounds, with `raw_seeded_names` ordered from seed #1 to seed #N.
pub fn generate_single_elimination(
  raw_seeded_names : Array[String],
  format : SeriesFormat,
) -> Result[SingleEliminationBracket, LeagueError] {
  generate_single_elimination_with_finals(raw_seeded_names, format, format)
}

///|
/// Generate a deterministic single-elimination bracket with `format` for
/// earlier rounds and `finals_format` for the championship match.
///
/// Guarantees:
/// - Rejects `< 2` teams, blank names, duplicate names, and invalid `BO(2k-1)`
///   series formats.
/// - For non-power-of-2 team counts `N`, rounds up to bracket size `B = 2^k`
///   and assigns all `B - N` first-round byes to the highest seeds (`1..B-N`).
/// - Guarantees zero bye-vs-bye matches; every first-round bye automatically
///   advances its team into the corresponding Round 2 slot immediately.
pub fn generate_single_elimination_with_finals(
  raw_seeded_names : Array[String],
  format : SeriesFormat,
  finals_format : SeriesFormat,
) -> Result[SingleEliminationBracket, LeagueError] {
  if format.best_of < 1 || format.best_of % 2 == 0 {
    return Err(InvalidBestOf(format.best_of))
  }
  if finals_format.best_of < 1 || finals_format.best_of % 2 == 0 {
    return Err(InvalidBestOf(finals_format.best_of))
  }
  let teams = match validate_teams(raw_seeded_names) {
    Err(err) => return Err(err)
    Ok(valid) => valid
  }
  let n = teams.length()
  let bracket_size = next_power_of_two(n)
  let total_rounds = log2_power_of_two(bracket_size)

  // Precompute starting 0-based index of each round in `matches`.
  let round_offsets : Array[Int32] = []
  let round_counts : Array[Int32] = []
  let mut offset : Int32 = 0
  let mut count = bracket_size / 2
  for r = 0; r < total_rounds; r = r + 1 {
    round_offsets.push(offset)
    round_counts.push(count)
    offset = offset + count
    count = count / 2
  }

  let matches : Array[BracketMatch] = []
  let seed_order = build_seed_order(bracket_size)
  let r1_count = round_counts[0]
  for p = 0; p < r1_count; p = p + 1 {
    let home_seed = seed_order[p * 2]
    let away_seed = seed_order[p * 2 + 1]
    let home : String? = if home_seed <= n {
      Some(teams[home_seed - 1].name)
    } else {
      None
    }
    let away : String? = if away_seed <= n {
      Some(teams[away_seed - 1].name)
    } else {
      None
    }
    let status = match (home, away) {
      (Some(h), None) => BracketStatus::Bye(h)
      (None, Some(a)) => BracketStatus::Bye(a)
      _ => BracketStatus::Pending
    }
    let next_match_id : Int32? = if total_rounds > 1 {
      Some(round_offsets[1] + p / 2 + 1)
    } else {
      None
    }
    let next_is_home = p % 2 == 0
    let match_format = if total_rounds == 1 { finals_format } else { format }
    matches.push({
      id: p + 1,
      round: 1,
      position: p + 1,
      home,
      away,
      format: match_format,
      status,
      next_match_id,
      next_is_home,
    })
  }

  // Construct Round 2 .. Final empty nodes.
  for r = 1; r < total_rounds; r = r + 1 {
    let r_count = round_counts[r]
    let r_offset = round_offsets[r]
    let is_final = r == total_rounds - 1
    let match_format = if is_final { finals_format } else { format }
    for p = 0; p < r_count; p = p + 1 {
      let next_match_id : Int32? = if !is_final {
        Some(round_offsets[r + 1] + p / 2 + 1)
      } else {
        None
      }
      let next_is_home = if !is_final { p % 2 == 0 } else { false }
      matches.push({
        id: r_offset + p + 1,
        round: r + 1,
        position: p + 1,
        home: None,
        away: None,
        format: match_format,
        status: BracketStatus::Pending,
        next_match_id,
        next_is_home,
      })
    }
  }

  // Propagate automatic first-round BYE winners into Round 2 slots.
  for p = 0; p < r1_count; p = p + 1 {
    let m = matches[p]
    match (m.status, m.next_match_id) {
      (Bye(winner), Some(next_id)) => {
        let next_idx = next_id - 1
        let target = matches[next_idx]
        matches[next_idx] = if m.next_is_home {
          { ..target, home: Some(winner), }
        } else {
          { ..target, away: Some(winner), }
        }
      }
      _ => ()
    }
  }

  Ok({ teams, bracket_size, total_rounds, format, finals_format, matches, })
}

///|
/// Return a human-readable round label (e.g. `Quarterfinals`, `Semifinals`, `Final`).
pub fn SingleEliminationBracket::round_name(
  self : SingleEliminationBracket,
  round : Int32,
) -> String {
  if round < 1 || round > self.total_rounds {
    return "Round \{round}"
  }
  let remaining = self.total_rounds - round
  if remaining == 0 {
    "Final"
  } else if remaining == 1 {
    "Semifinals"
  } else if remaining == 2 {
    "Quarterfinals"
  } else {
    let mut participants : Int32 = 2
    for i = 0; i < remaining; i = i + 1 {
      participants = participants * 2
    }
    "Round of \{participants}"
  }
}

///|
/// Look up a bracket match by its 1-based `match_id`.
pub fn SingleEliminationBracket::get_match(
  self : SingleEliminationBracket,
  match_id : Int32,
) -> BracketMatch? {
  for i = 0; i < self.matches.length(); i = i + 1 {
    if self.matches[i].id == match_id {
      return Some(self.matches[i])
    }
  }
  None
}

///|
/// Return all matches in the given 1-based `round`, ordered by `position`.
pub fn SingleEliminationBracket::matches_in_round(
  self : SingleEliminationBracket,
  round : Int32,
) -> Array[BracketMatch] {
  let out : Array[BracketMatch] = []
  for i = 0; i < self.matches.length(); i = i + 1 {
    if self.matches[i].round == round {
      out.push(self.matches[i])
    }
  }
  out
}

///|
/// Return all currently playable matches (`Pending` with both participants determined).
pub fn SingleEliminationBracket::playable_matches(
  self : SingleEliminationBracket,
) -> Array[BracketMatch] {
  let out : Array[BracketMatch] = []
  for i = 0; i < self.matches.length(); i = i + 1 {
    if self.matches[i].is_playable() {
      out.push(self.matches[i])
    }
  }
  out
}

///|
/// Return the tournament champion once the final match is decided, or `None`.
pub fn SingleEliminationBracket::champion(
  self : SingleEliminationBracket,
) -> String? {
  if self.matches.is_empty() {
    return None
  }
  self.matches[self.matches.length() - 1].winner()
}

///|
/// Return the tournament runner-up once the final match is decided, or `None`.
pub fn SingleEliminationBracket::runner_up(
  self : SingleEliminationBracket,
) -> String? {
  if self.matches.is_empty() {
    return None
  }
  self.matches[self.matches.length() - 1].loser()
}

///|
/// Return true if the tournament final has been decided.
pub fn SingleEliminationBracket::is_complete(
  self : SingleEliminationBracket,
) -> Bool {
  match self.champion() {
    Some(_) => true
    None => false
  }
}

///|
fn find_bracket_match_index(
  matches : Array[BracketMatch],
  match_id : Int32,
) -> Int32 {
  for i = 0; i < matches.length(); i = i + 1 {
    if matches[i].id == match_id {
      return i
    }
  }
  -1
}

///|
fn advance_bracket_winner(
  self : SingleEliminationBracket,
  idx : Int32,
  updated_match : BracketMatch,
  winner : String,
) -> Result[SingleEliminationBracket, LeagueError] {
  let next_idx : Int32 = match updated_match.next_match_id {
    None => -1
    Some(next_id) => {
      let found = find_bracket_match_index(self.matches, next_id)
      if found < 0 {
        return Err(UnknownMatchId(next_id))
      }
      if self.matches[found].is_decided() {
        return Err(MatchAlreadyDecided(next_id))
      }
      found
    }
  }
  let new_matches : Array[BracketMatch] = []
  for i = 0; i < self.matches.length(); i = i + 1 {
    if i == idx {
      new_matches.push(updated_match)
    } else if i == next_idx {
      let target = self.matches[i]
      let advanced = if updated_match.next_is_home {
        { ..target, home: Some(winner), }
      } else {
        { ..target, away: Some(winner), }
      }
      new_matches.push(advanced)
    } else {
      new_matches.push(self.matches[i])
    }
  }
  Ok({ ..self, matches: new_matches, })
}

///|
/// Record a validated normal-play BO(2k-1) result on bracket match `match_id`,
/// advancing the winner into the next round immutably.
///
/// Rejects:
/// - unknown `match_id`
/// - overwriting an already-decided (`Bye`, `Completed`, or `Forfeit`) match
/// - recording a result before both participants have advanced (`BracketMatchNotReady`)
/// - invalid BO(2k-1) scores
pub fn SingleEliminationBracket::record_result(
  self : SingleEliminationBracket,
  match_id : Int32,
  home_score : Int32,
  away_score : Int32,
) -> Result[SingleEliminationBracket, LeagueError] {
  let idx = find_bracket_match_index(self.matches, match_id)
  if idx < 0 {
    return Err(UnknownMatchId(match_id))
  }
  let m = self.matches[idx]
  if m.is_decided() {
    return Err(MatchAlreadyDecided(match_id))
  }
  let (home, away) = match (m.home, m.away) {
    (Some(h), Some(a)) => (h, a)
    _ => return Err(BracketMatchNotReady(match_id))
  }
  match validate_score(m.format, home_score, away_score) {
    Err(err) => Err(err)
    Ok(_) => {
      let winner = if home_score > away_score { home } else { away }
      let updated = {
        ..m,
        status: BracketStatus::Completed(home_score, away_score),
      }
      advance_bracket_winner(self, idx, updated, winner)
    }
  }
}

///|
/// Record a forfeit (walkover) on bracket match `match_id`, advancing
/// `winner_name` into the next round immutably while preserving `Forfeit` status.
pub fn SingleEliminationBracket::record_forfeit(
  self : SingleEliminationBracket,
  match_id : Int32,
  winner_name : String,
) -> Result[SingleEliminationBracket, LeagueError] {
  let idx = find_bracket_match_index(self.matches, match_id)
  if idx < 0 {
    return Err(UnknownMatchId(match_id))
  }
  let m = self.matches[idx]
  if m.is_decided() {
    return Err(MatchAlreadyDecided(match_id))
  }
  let (home, away) = match (m.home, m.away) {
    (Some(h), Some(a)) => (h, a)
    _ => return Err(BracketMatchNotReady(match_id))
  }
  if m.format.best_of < 1 || m.format.best_of % 2 == 0 {
    return Err(InvalidBestOf(m.format.best_of))
  }
  let trimmed = winner_name.trim().to_owned()
  let wins_needed = m.format.wins_needed()
  let updated_status = if trimmed == home {
    BracketStatus::Forfeit(home, wins_needed, 0)
  } else if trimmed == away {
    BracketStatus::Forfeit(away, 0, wins_needed)
  } else {
    return Err(UnknownTeamInMatch(trimmed))
  }
  let updated = { ..m, status: updated_status, }
  advance_bracket_winner(self, idx, updated, trimmed)
}

///|
/// Safely revert a decided (`Completed` or `Forfeit`) bracket match `match_id`
/// back to `Pending` and clear its propagated slot in the next round.
///
/// Safety guarantees:
/// - Rejects unknown `match_id` (`UnknownMatchId`)
/// - Rejects `Pending` matches (`MatchNotDecided`)
/// - Rejects automatic `Bye` nodes (`MatchNotResettable`)
/// - Rejects resetting if the downstream match is already decided
///   (`DownstreamMatchDecided`), preventing silent corruption of later rounds
pub fn SingleEliminationBracket::reset_match(
  self : SingleEliminationBracket,
  match_id : Int32,
) -> Result[SingleEliminationBracket, LeagueError] {
  let idx = find_bracket_match_index(self.matches, match_id)
  if idx < 0 {
    return Err(UnknownMatchId(match_id))
  }
  let m = self.matches[idx]
  match m.status {
    Pending => return Err(MatchNotDecided(match_id))
    Bye(_) => return Err(MatchNotResettable(match_id))
    Completed(_, _) | Forfeit(_, _, _) => ()
  }
  let next_idx : Int32 = match m.next_match_id {
    None => -1
    Some(next_id) => {
      let found = find_bracket_match_index(self.matches, next_id)
      if found < 0 {
        return Err(UnknownMatchId(next_id))
      }
      if self.matches[found].is_decided() {
        return Err(DownstreamMatchDecided(match_id, next_id))
      }
      found
    }
  }
  let new_matches : Array[BracketMatch] = []
  for i = 0; i < self.matches.length(); i = i + 1 {
    if i == idx {
      new_matches.push({ ..m, status: BracketStatus::Pending, })
    } else if i == next_idx {
      let target = self.matches[i]
      let cleared = if m.next_is_home {
        { ..target, home: None, }
      } else {
        { ..target, away: None, }
      }
      new_matches.push(cleared)
    } else {
      new_matches.push(self.matches[i])
    }
  }
  Ok({ ..self, matches: new_matches, })
}

///|
/// Atomically replace the score of decided bracket match `match_id` and
/// re-propagate its winner into the next round. Fails cleanly without mutating
/// the bracket if the match cannot be reset or the replacement score is invalid.
pub fn SingleEliminationBracket::correct_result(
  self : SingleEliminationBracket,
  match_id : Int32,
  home_score : Int32,
  away_score : Int32,
) -> Result[SingleEliminationBracket, LeagueError] {
  match self.reset_match(match_id) {
    Err(err) => Err(err)
    Ok(reset) => reset.record_result(match_id, home_score, away_score)
  }
}

///|
/// Atomically replace the result of decided bracket match `match_id` with a
/// forfeit and re-propagate the winner into the next round.
pub fn SingleEliminationBracket::correct_forfeit(
  self : SingleEliminationBracket,
  match_id : Int32,
  winner_name : String,
) -> Result[SingleEliminationBracket, LeagueError] {
  match self.reset_match(match_id) {
    Err(err) => Err(err)
    Ok(reset) => reset.record_forfeit(match_id, winner_name)
  }
}
