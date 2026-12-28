///|
test "validate_score accepts all valid BO1, BO3, BO5, BO7 outcomes" {
  // BO1 (k = 1)
  assert_eq(
    @moonleague.validate_score(@moonleague.SeriesFormat::bo1(), 1, 0),
    Ok(@moonleague.MatchStatus::Completed(1, 0)),
  )
  assert_eq(
    @moonleague.validate_score(@moonleague.SeriesFormat::bo1(), 0, 1),
    Ok(@moonleague.MatchStatus::Completed(0, 1)),
  )
  // BO3 (k = 2)
  assert_eq(
    @moonleague.validate_score(@moonleague.SeriesFormat::bo3(), 2, 0),
    Ok(@moonleague.MatchStatus::Completed(2, 0)),
  )
  assert_eq(
    @moonleague.validate_score(@moonleague.SeriesFormat::bo3(), 2, 1),
    Ok(@moonleague.MatchStatus::Completed(2, 1)),
  )
  assert_eq(
    @moonleague.validate_score(@moonleague.SeriesFormat::bo3(), 1, 2),
    Ok(@moonleague.MatchStatus::Completed(1, 2)),
  )
  // BO5 (k = 3)
  assert_eq(
    @moonleague.validate_score(@moonleague.SeriesFormat::bo5(), 3, 2),
    Ok(@moonleague.MatchStatus::Completed(3, 2)),
  )
  // BO7 (k = 4)
  assert_eq(
    @moonleague.validate_score(@moonleague.SeriesFormat::{ best_of: 7, }, 3, 4),
    Ok(@moonleague.MatchStatus::Completed(3, 4)),
  )
}

///|
test "validate_score rejects invalid format, negatives, draws, undecided, and >k scores" {
  let bo3 = @moonleague.SeriesFormat::bo3()
  let bo5 = @moonleague.SeriesFormat::bo5()
  // Invalid even format constructed directly
  assert_eq(
    @moonleague.validate_score(@moonleague.SeriesFormat::{ best_of: 2, }, 2, 0),
    Err(@moonleague.LeagueError::InvalidBestOf(2)),
  )
  // Negatives
  assert_eq(
    @moonleague.validate_score(bo3, -1, 2),
    Err(@moonleague.LeagueError::NegativeScore(-1, 2)),
  )
  assert_eq(
    @moonleague.validate_score(bo3, 2, -1),
    Err(@moonleague.LeagueError::NegativeScore(2, -1)),
  )
  // Draws (both below k and at k)
  assert_eq(
    @moonleague.validate_score(bo3, 0, 0),
    Err(@moonleague.LeagueError::DrawNotAllowed(0)),
  )
  assert_eq(
    @moonleague.validate_score(bo3, 1, 1),
    Err(@moonleague.LeagueError::DrawNotAllowed(1)),
  )
  assert_eq(
    @moonleague.validate_score(bo3, 2, 2),
    Err(@moonleague.LeagueError::DrawNotAllowed(2)),
  )
  assert_eq(
    @moonleague.validate_score(bo5, 3, 3),
    Err(@moonleague.LeagueError::DrawNotAllowed(3)),
  )
  // Undecided (neither reaches k)
  assert_eq(
    @moonleague.validate_score(bo3, 1, 0),
    Err(@moonleague.LeagueError::SeriesNotDecided(1, 0, 2)),
  )
  assert_eq(
    @moonleague.validate_score(bo5, 2, 1),
    Err(@moonleague.LeagueError::SeriesNotDecided(2, 1, 3)),
  )
  // Exceeds target k (e.g. 3:0 in BO3, 4:1 in BO5)
  assert_eq(
    @moonleague.validate_score(bo3, 3, 0),
    Err(@moonleague.LeagueError::ScoreExceedsTarget(3, 0, 2)),
  )
  assert_eq(
    @moonleague.validate_score(bo3, 2, 3),
    Err(@moonleague.LeagueError::ScoreExceedsTarget(2, 3, 2)),
  )
  assert_eq(
    @moonleague.validate_score(bo5, 4, 1),
    Err(@moonleague.LeagueError::ScoreExceedsTarget(4, 1, 3)),
  )
}

///|
test "record_match_result and record_forfeit distinguish status and block overwrites" {
  let pending_match : @moonleague.Match = {
    id: 10,
    round: 1,
    leg: 1,
    home: "Alpha",
    away: "Beta",
    format: @moonleague.SeriesFormat::bo3(),
    status: @moonleague.MatchStatus::Pending,
  }
  assert_eq(pending_match.is_decided(), false)
  assert_eq(pending_match.is_forfeit(), false)
  assert_eq(pending_match.winner(), None)
  // Normal completion
  let completed = match @moonleague.record_match_result(pending_match, 2, 1) {
    Ok(m) => m
    Err(_) => abort("expected valid BO3 result")
  }
  assert_eq(completed.is_decided(), true)
  assert_eq(completed.is_forfeit(), false)
  assert_eq(completed.winner(), Some("Alpha"))
  // Overwrite rejected for both normal result and forfeit
  assert_eq(
    @moonleague.record_match_result(completed, 0, 2),
    Err(@moonleague.LeagueError::MatchAlreadyDecided(10)),
  )
  assert_eq(
    @moonleague.record_forfeit(completed, "Beta"),
    Err(@moonleague.LeagueError::MatchAlreadyDecided(10)),
  )
  // Forfeit path
  assert_eq(
    @moonleague.record_forfeit(pending_match, "Gamma"),
    Err(@moonleague.LeagueError::UnknownTeamInMatch("Gamma")),
  )
  let forfeited = match @moonleague.record_forfeit(pending_match, " Beta ") {
    Ok(m) => m
    Err(_) => abort("expected valid forfeit")
  }
  assert_eq(forfeited.is_decided(), true)
  assert_eq(forfeited.is_forfeit(), true)
  assert_eq(forfeited.winner(), Some("Beta"))
  assert_eq(forfeited.status, @moonleague.MatchStatus::Forfeit("Beta", 0, 2))
  assert_eq(
    @moonleague.record_match_result(forfeited, 2, 0),
    Err(@moonleague.LeagueError::MatchAlreadyDecided(10)),
  )
}
