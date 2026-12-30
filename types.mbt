///|
/// Explicit domain error type for all MoonLeague operations.
/// Every public validation, scheduling, scoring, and bracket API returns
/// `Result[T, LeagueError]` instead of panicking on invalid inputs.
#derive(Eq, Debug)
pub(all) enum LeagueError {
  NotEnoughTeams(Int32)
  EmptyTeamName(Int32)
  DuplicateTeamName(String)
  InvalidBestOf(Int32)
  NegativeScore(Int32, Int32)
  DrawNotAllowed(Int32)
  SeriesNotDecided(Int32, Int32, Int32)
  ScoreExceedsTarget(Int32, Int32, Int32)
  MatchAlreadyDecided(Int32)
  MatchNotDecided(Int32)
  MatchNotResettable(Int32)
  DownstreamMatchDecided(Int32, Int32)
  UnknownTeamInMatch(String)
  SelfMatchNotAllowed(String)
  UnknownMatchId(Int32)
  BracketMatchNotReady(Int32)
  InvalidSwissRounds(Int32, Int32)
  SwissRoundIncomplete(Int32)
  SwissRoundLocked(Int32)
  SwissTournamentComplete(Int32)
  SwissPairingImpossible(Int32)
  InvalidGroupConfig(String)
  UnknownGroupIndex(Int32)
  GroupStageIncomplete(Int32)
  PlayoffsAlreadyStarted
  PlayoffsNotStarted
  InvalidCalendarConfig(String)
  InvalidJson(String)
  InvalidSchema(String, String)
}

///|
/// Format a human-readable message for a `LeagueError`.
pub fn LeagueError::message(self : LeagueError) -> String {
  match self {
    NotEnoughTeams(count) => "At least 2 teams are required, got \{count}"
    EmptyTeamName(index) =>
      "Team name at index \{index} must not be empty or whitespace"
    DuplicateTeamName(name) => "Duplicate team name: \"\{name}\""
    InvalidBestOf(best_of) =>
      "Best-of series length must be a positive odd integer, got \{best_of}"
    NegativeScore(home, away) =>
      "Scores must be non-negative, got \{home}:\{away}"
    DrawNotAllowed(score) =>
      "Draws are not allowed in BO(2k-1) series, got \{score}:\{score}"
    SeriesNotDecided(home, away, wins_needed) =>
      "Series not yet decided: score \{home}:\{away} has neither side reaching \{wins_needed} wins"
    ScoreExceedsTarget(home, away, wins_needed) =>
      "Invalid score \{home}:\{away}: exceeds target \{wins_needed} wins"
    MatchAlreadyDecided(match_id) =>
      "Match #\{match_id} is already decided and cannot be overwritten"
    MatchNotDecided(match_id) =>
      "Match #\{match_id} is still pending and has no result to reset"
    MatchNotResettable(match_id) =>
      "Match #\{match_id} is an automatic bracket node and cannot be reset"
    DownstreamMatchDecided(match_id, downstream_id) =>
      "Cannot reset match #\{match_id}: downstream match #\{downstream_id} is already decided"
    UnknownTeamInMatch(name) =>
      "Team \"\{name}\" is not a participant in this match"
    SelfMatchNotAllowed(name) => "Team \"\{name}\" cannot play against itself"
    UnknownMatchId(match_id) => "Match #\{match_id} was not found in schedule"
    BracketMatchNotReady(match_id) =>
      "Bracket match #\{match_id} is not ready: both participants must be determined first"
    InvalidSwissRounds(requested, max_allowed) =>
      if max_allowed > 0 {
        "Invalid Swiss round count \{requested}: must be between 1 and \{max_allowed}"
      } else {
        "Invalid Swiss round count \{requested}: must be at least 1"
      }
    SwissRoundIncomplete(round) =>
      "Swiss round #\{round} still has pending matches; complete all matches before pairing the next round"
    SwissRoundLocked(round) =>
      "Swiss round #\{round} is locked because subsequent rounds have already been paired"
    SwissTournamentComplete(total_rounds) =>
      "Swiss tournament has already reached its configured \{total_rounds} rounds"
    SwissPairingImpossible(round) =>
      "Unable to generate a rematch-free Swiss pairing for round #\{round}"
    InvalidGroupConfig(detail) => "Invalid group stage configuration: \{detail}"
    UnknownGroupIndex(index) => "Group #\{index} was not found in tournament"
    GroupStageIncomplete(index) =>
      "Group #\{index} still has pending matches; complete all group matches before advancing to playoffs"
    PlayoffsAlreadyStarted =>
      "Playoffs have already started; group stage results cannot be modified or re-seeded"
    PlayoffsNotStarted =>
      "Playoffs have not started yet; call advance_to_playoffs() first"
    InvalidCalendarConfig(detail) =>
      "Invalid iCalendar configuration: \{detail}"
    InvalidJson(detail) => "Invalid JSON: \{detail}"
    InvalidSchema(path, detail) => "Invalid schema at \{path}: \{detail}"
  }
}

///|
/// A registered participant in a league or tournament.
#derive(Eq, Debug)
pub(all) struct Team {
  id : Int32
  name : String
}

///|
/// Generalized Best-of-(2k-1) series format (e.g. BO1, BO3, BO5, BO7).
/// `best_of` is guaranteed to be a positive odd integer when constructed
/// through `SeriesFormat::new`.
#derive(Eq, Debug)
pub(all) struct SeriesFormat {
  best_of : Int32
}

///|
/// Lifecycle state of a scheduled match.
#derive(Eq, Debug)
pub(all) enum MatchStatus {
  Pending
  Completed(Int32, Int32)
  Forfeit(String, Int32, Int32)
}

///|
/// A single scheduled match between `home` (first-listed / side A) and
/// `away` (second-listed / side B).
#derive(Eq, Debug)
pub(all) struct Match {
  id : Int32
  round : Int32
  leg : Int32
  home : String
  away : String
  format : SeriesFormat
  status : MatchStatus
}

///|
/// A single round of a round-robin schedule.
/// For odd team counts, `bye_team` holds the unique team resting in this round.
#derive(Eq, Debug)
pub(all) struct ScheduleRound {
  round : Int32
  leg : Int32
  matches : Array[Match]
  bye_team : String?
}

///|
/// Complete round-robin schedule produced by `generate_round_robin`.
#derive(Eq, Debug)
pub(all) struct RoundRobinSchedule {
  teams : Array[Team]
  format : SeriesFormat
  double_leg : Bool
  rounds : Array[ScheduleRound]
}

///|
/// Construct a validated `SeriesFormat` for BO(2k-1).
/// Rejects non-positive and even numbers.
pub fn SeriesFormat::new(best_of : Int32) -> Result[SeriesFormat, LeagueError] {
  if best_of < 1 || best_of % 2 == 0 {
    Err(InvalidBestOf(best_of))
  } else {
    Ok({ best_of, })
  }
}

///|
/// Convenience constructor for Best-of-1.
pub fn SeriesFormat::bo1() -> SeriesFormat {
  { best_of: 1, }
}

///|
/// Convenience constructor for Best-of-3.
pub fn SeriesFormat::bo3() -> SeriesFormat {
  { best_of: 3, }
}

///|
/// Convenience constructor for Best-of-5.
pub fn SeriesFormat::bo5() -> SeriesFormat {
  { best_of: 5, }
}

///|
/// Number of game wins (`k`) required to win a BO(2k-1) series.
pub fn SeriesFormat::wins_needed(self : SeriesFormat) -> Int32 {
  self.best_of / 2 + 1
}

///|
/// Maximum total games (`2k-1`) possible in this series format.
pub fn SeriesFormat::max_games(self : SeriesFormat) -> Int32 {
  self.best_of
}

///|
/// Validate a list of raw team names:
/// - requires at least 2 teams
/// - trims leading/trailing whitespace and rejects blank names
/// - rejects duplicate names (exact match after trimming)
pub fn validate_teams(
  raw_names : Array[String],
) -> Result[Array[Team], LeagueError] {
  if raw_names.length() < 2 {
    return Err(NotEnoughTeams(raw_names.length()))
  }
  let seen : Map[String, Bool] = Map([])
  let teams : Array[Team] = []
  for i = 0; i < raw_names.length(); i = i + 1 {
    let trimmed = raw_names[i].trim().to_owned()
    if trimmed.is_empty() {
      return Err(EmptyTeamName(i))
    }
    if seen.contains(trimmed) {
      return Err(DuplicateTeamName(trimmed))
    }
    seen[trimmed] = true
    teams.push({ id: i + 1, name: trimmed, })
  }
  Ok(teams)
}
