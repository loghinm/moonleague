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
