///|
test "SeriesFormat::new accepts positive odd values and rejects even/non-positive" {
  assert_eq(
    @moonleague.SeriesFormat::new(1),
    Ok(@moonleague.SeriesFormat::bo1()),
  )
  assert_eq(
    @moonleague.SeriesFormat::new(3),
    Ok(@moonleague.SeriesFormat::bo3()),
  )
  assert_eq(
    @moonleague.SeriesFormat::new(5),
    Ok(@moonleague.SeriesFormat::bo5()),
  )
  assert_eq(
    @moonleague.SeriesFormat::new(7),
    Ok(@moonleague.SeriesFormat::{ best_of: 7, }),
  )
  assert_eq(@moonleague.SeriesFormat::bo1().wins_needed(), 1)
  assert_eq(@moonleague.SeriesFormat::bo3().wins_needed(), 2)
  assert_eq(@moonleague.SeriesFormat::bo5().wins_needed(), 3)
  assert_eq(@moonleague.SeriesFormat::bo5().max_games(), 5)
  assert_eq(
    @moonleague.SeriesFormat::new(0),
    Err(@moonleague.LeagueError::InvalidBestOf(0)),
  )
  assert_eq(
    @moonleague.SeriesFormat::new(-3),
    Err(@moonleague.LeagueError::InvalidBestOf(-3)),
  )
  assert_eq(
    @moonleague.SeriesFormat::new(2),
    Err(@moonleague.LeagueError::InvalidBestOf(2)),
  )
  assert_eq(
    @moonleague.SeriesFormat::new(4),
    Err(@moonleague.LeagueError::InvalidBestOf(4)),
  )
}

///|
test "validate_teams rejects < 2 teams, blank names, and duplicates" {
  assert_eq(
    @moonleague.validate_teams([]),
    Err(@moonleague.LeagueError::NotEnoughTeams(0)),
  )
  assert_eq(
    @moonleague.validate_teams(["Solo"]),
    Err(@moonleague.LeagueError::NotEnoughTeams(1)),
  )
  assert_eq(
    @moonleague.validate_teams(["Alpha", "   "]),
    Err(@moonleague.LeagueError::EmptyTeamName(1)),
  )
  assert_eq(
    @moonleague.validate_teams(["Alpha", "Beta", " Alpha "]),
    Err(@moonleague.LeagueError::DuplicateTeamName("Alpha")),
  )
  assert_eq(
    @moonleague.validate_teams([" Alpha ", "Beta"]),
    Ok([
      @moonleague.Team::{ id: 1, name: "Alpha", },
      @moonleague.Team::{ id: 2, name: "Beta", },
    ]),
  )
}

///|
test "LeagueError::message formats non-empty diagnostics for every variant" {
  let errors : Array[@moonleague.LeagueError] = [
    NotEnoughTeams(1),
    EmptyTeamName(0),
    DuplicateTeamName("T1"),
    InvalidBestOf(2),
    NegativeScore(-1, 0),
    DrawNotAllowed(1),
    SeriesNotDecided(1, 0, 2),
    ScoreExceedsTarget(3, 0, 2),
    MatchAlreadyDecided(4),
    UnknownTeamInMatch("Ghost"),
    SelfMatchNotAllowed("T1"),
    UnknownMatchId(99),
    BracketMatchNotReady(3),
    InvalidSwissRounds(0, 5),
    SwissRoundIncomplete(1),
    SwissTournamentComplete(3),
    SwissPairingImpossible(4),
    InvalidGroupConfig("group_count must be at least 1"),
    UnknownGroupIndex(9),
    GroupStageIncomplete(1),
    PlayoffsAlreadyStarted,
    PlayoffsNotStarted,
    InvalidCalendarConfig("invalid date"),
    InvalidJson("unexpected EOF"),
    InvalidSchema("$.kind", "unexpected kind"),
  ]
  for i = 0; i < errors.length(); i = i + 1 {
    assert_eq(errors[i].message().is_empty(), false)
  }
  assert_eq(@moonleague.version(), "0.6.0")
  assert_eq(@moonleague.codec_schema_version(), 1)
}

///|
test "validate_teams preserves CJK/Unicode names and trims tabs and newlines before duplicate check" {
  let teams = match
    @moonleague.validate_teams([
      "\t星辰战队 ", " 极光俱乐部\n", "Team 🏆",
    ]) {
    Ok(ts) => ts
    Err(err) => abort(err.message())
  }
  assert_eq(teams.length(), 3)
  assert_eq(teams[0].id, 1)
  assert_eq(teams[0].name, "星辰战队")
  assert_eq(teams[1].name, "极光俱乐部")
  assert_eq(teams[2].name, "Team 🏆")
  assert_eq(
    @moonleague.validate_teams(["星辰战队", "  星辰战队\t"]),
    Err(@moonleague.LeagueError::DuplicateTeamName("星辰战队")),
  )
}

///|
test "SeriesFormat::new handles larger odd series (BO9, BO11) and negative even inputs" {
  let bo9 = match @moonleague.SeriesFormat::new(9) {
    Ok(f) => f
    Err(err) => abort(err.message())
  }
  assert_eq(bo9.wins_needed(), 5)
  assert_eq(bo9.max_games(), 9)
  let bo11 = match @moonleague.SeriesFormat::new(11) {
    Ok(f) => f
    Err(err) => abort(err.message())
  }
  assert_eq(bo11.wins_needed(), 6)
  assert_eq(
    @moonleague.SeriesFormat::new(-2),
    Err(@moonleague.LeagueError::InvalidBestOf(-2)),
  )
  assert_eq(
    @moonleague.SeriesFormat::new(10),
    Err(@moonleague.LeagueError::InvalidBestOf(10)),
  )
}
