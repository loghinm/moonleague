///|
fn make_completed_bo3(
  id : Int32,
  home : String,
  away : String,
  hs : Int32,
  as_ : Int32,
) -> @moonleague.Match {
  {
    id,
    round: 1,
    leg: 1,
    home,
    away,
    format: @moonleague.SeriesFormat::bo3(),
    status: @moonleague.MatchStatus::Completed(hs, as_),
  }
}

///|
test "compute_standings handles partial season (pending matches) and rejects invalid inputs" {
  let teams = match @moonleague.validate_teams(["Alpha", "Beta", "Gamma"]) {
    Ok(ts) => ts
    Err(_) => abort("valid teams")
  }
  // Reject unknown team in match
  let bad_team_match = make_completed_bo3(1, "Alpha", "Ghost", 2, 0)
  assert_eq(
    @moonleague.compute_standings(
      teams,
      [bad_team_match],
      @moonleague.StandingsConfig::default(),
    ),
    Err(@moonleague.LeagueError::UnknownTeamInMatch("Ghost")),
  )
  // Reject self match
  let self_match = make_completed_bo3(2, "Alpha", "Alpha", 2, 0)
  assert_eq(
    @moonleague.compute_standings(
      teams,
      [self_match],
      @moonleague.StandingsConfig::default(),
    ),
    Err(@moonleague.LeagueError::SelfMatchNotAllowed("Alpha")),
  )
  // Partial season: only Alpha vs Beta played, Gamma still pending
  let m1 = make_completed_bo3(1, "Alpha", "Beta", 2, 1)
  let m2 : @moonleague.Match = {
    id: 2,
    round: 2,
    leg: 1,
    home: "Beta",
    away: "Gamma",
    format: @moonleague.SeriesFormat::bo3(),
    status: @moonleague.MatchStatus::Pending,
  }
  let rows = match
    @moonleague.compute_standings(
      teams,
      [m1, m2],
      @moonleague.StandingsConfig::default(),
    ) {
    Ok(r) => r
    Err(_) => abort("expected valid partial-season standings")
  }
  assert_eq(rows.length(), 3)
  assert_eq(rows[0].team, "Alpha")
  assert_eq(rows[0].points, 3)
  assert_eq(rows[0].played, 1)
  assert_eq(rows[0].game_diff, 1)
  // Gamma (0 pts, GD 0) beats Beta (0 pts, GD -1) because H2H is incomplete
  assert_eq(rows[1].team, "Gamma")
  assert_eq(rows[1].played, 0)
  assert_eq(rows[2].team, "Beta")
  assert_eq(rows[2].game_diff, -1)
}

///|
test "compute_standings breaks 2-way tie by HeadToHead even when overall GameDiff is lower" {
  let teams4 = match
    @moonleague.validate_teams(["Alpha", "Beta", "Gamma", "Delta"]) {
    Ok(ts) => ts
    Err(_) => abort("valid 4 teams")
  }
  // Exact 2-way tie for 1st/2nd: Alpha (2W-1L, GD 0) vs Beta (2W-1L, GD +3).
  // Alpha beat Beta 2-1 H2H, so Alpha must rank 1st despite lower overall GD.
  let exact_two_way = [
    make_completed_bo3(1, "Alpha", "Beta", 2, 1),
    make_completed_bo3(2, "Alpha", "Gamma", 2, 1),
    make_completed_bo3(3, "Delta", "Alpha", 2, 0),
    make_completed_bo3(4, "Beta", "Gamma", 2, 0),
    make_completed_bo3(5, "Beta", "Delta", 2, 0),
    make_completed_bo3(6, "Gamma", "Delta", 2, 0),
  ]
  let rows = match
    @moonleague.compute_standings(
      teams4,
      exact_two_way,
      @moonleague.StandingsConfig::default(),
    ) {
    Ok(r) => r
    Err(_) => abort("expected valid 2-way tie standings")
  }
  // Alpha (GD 0) MUST rank above Beta (GD +3) due to Head-to-Head win!
  assert_eq(rows[0].team, "Alpha")
  assert_eq(rows[0].rank, 1)
  assert_eq(rows[0].points, 6)
  assert_eq(rows[0].game_diff, 0)
  assert_eq(rows[1].team, "Beta")
  assert_eq(rows[1].rank, 2)
  assert_eq(rows[1].points, 6)
  assert_eq(rows[1].game_diff, 3)
  // Gamma beat Delta H2H too
  assert_eq(rows[2].team, "Gamma")
  assert_eq(rows[3].team, "Delta")
}

///|
test "compute_standings narrows 4-team tie recursively and handles nested 3-way cycle" {
  // 5 teams: T1, T2, T3, T4 all finish 2W-2L (6 pts), T5 finishes 2W-2L too?
  // Simpler: 4 teams (A, B, C, D) in a 5-team league where E beats A (2-0) and loses to B,C,D:
  // Wait: A beats B(2-1), C(2-1), D(2-1), loses to E(0-2) -> A: 3W-1L (9 pts)
  // B loses to A(1-2), beats C(2-1), loses to D(1-2), beats E(2-0) -> B: 2W-2L
  // Even cleaner: double-leg or 5 teams where A,B,C,D all finish 3W-1L? Not possible with 5 teams (total 10 wins).
  // With 6 teams (A,B,C,D,E,F):
  // Among {A,B,C,D}: A beats B,C,D (3-0 in subgroup); B>C>D>B (each 1-2 in subgroup, all 2-1 scores).
  // Outside matches vs E,F make A,B,C,D all tie at 3W-2L (9 pts):
  // A loses to E(0-2), loses to F(0-2) -> A: 3W-2L (overall GD -1)
  // B beats E(2-0), beats F(2-1) -> B: 3W-2L (overall GD +2)
  // C beats E(2-0), beats F(2-0) -> C: 3W-2L (overall GD +3)
  // D beats E(2-1), beats F(2-1) -> D: 3W-2L (overall GD +1)
  // E beats F(2-0) -> E: 2W-3L (6 pts), F: 1W-4L (3 pts)
  let teams = match @moonleague.validate_teams(["A", "B", "C", "D", "E", "F"]) {
    Ok(ts) => ts
    Err(_) => abort("valid 6 teams")
  }
  let matches = [
    // Subgroup {A,B,C,D}
    make_completed_bo3(1, "A", "B", 2, 1),
    make_completed_bo3(2, "A", "C", 2, 1),
    make_completed_bo3(3, "A", "D", 2, 1),
    make_completed_bo3(4, "B", "C", 2, 1),
    make_completed_bo3(5, "C", "D", 2, 1),
    make_completed_bo3(6, "D", "B", 2, 1),
    // Matches vs E and F
    make_completed_bo3(7, "E", "A", 2, 0),
    make_completed_bo3(8, "F", "A", 2, 0),
    make_completed_bo3(9, "B", "E", 2, 0),
    make_completed_bo3(10, "B", "F", 2, 1),
    make_completed_bo3(11, "C", "E", 2, 0),
    make_completed_bo3(12, "C", "F", 2, 0),
    make_completed_bo3(13, "D", "E", 2, 1),
    make_completed_bo3(14, "D", "F", 2, 1),
    make_completed_bo3(15, "E", "F", 2, 0),
  ]
  let rows = match
    @moonleague.compute_standings(
      teams,
      matches,
      @moonleague.StandingsConfig::default(),
    ) {
    Ok(r) => r
    Err(_) => abort("expected valid 4-way narrowed standings")
  }
  // Step 1: H2H on {A,B,C,D} splits A (9 mini pts) to #1 from {B,C,D} (3 mini pts each)
  // Step 2: Recursive H2H on {B,C,D} hits symmetric 3-way cycle -> drops to overall GameDiff: C (+3) > B (+2) > D (+1)
  assert_eq(rows[0].team, "A")
  assert_eq(rows[1].team, "C")
  assert_eq(rows[2].team, "B")
  assert_eq(rows[3].team, "D")
  assert_eq(rows[4].team, "E")
  assert_eq(rows[5].team, "F")
}

///|
test "compute_standings resolves 3-way HeadToHead cycle without infinite loop" {
  // 4 teams: A, B, C form a perfect 3-way H2H cycle (A>B 2-1, B>C 2-1, C>A 2-1)
  // and all three beat D, with different margins against D so global GameDiff breaks the cycle!
  let teams = match @moonleague.validate_teams(["A", "B", "C", "D"]) {
    Ok(ts) => ts
    Err(_) => abort("valid 4 teams")
  }
  let matches = [
    // Perfect symmetric cycle among A, B, C: each 1-1, mini GD 0, mini GW 3
    make_completed_bo3(1, "A", "B", 2, 1),
    make_completed_bo3(2, "B", "C", 2, 1),
    make_completed_bo3(3, "C", "A", 2, 1),
    // Matches vs D differentiate global GameDiff:
    // C beats D 2-0 (global GD +2), A beats D 2-1 (global GD +1), B beats D 2-1 (global GD +1)
    make_completed_bo3(4, "C", "D", 2, 0),
    make_completed_bo3(5, "A", "D", 2, 1),
    make_completed_bo3(6, "B", "D", 2, 1),
  ]
  let rows = match
    @moonleague.compute_standings(
      teams,
      matches,
      @moonleague.StandingsConfig::default(),
    ) {
    Ok(r) => r
    Err(_) => abort("expected cycle-safe standings")
  }
  // C has global GD +2 -> 1st; A and B both have global GD +1 and GW 5 -> NameAsc puts A before B
  assert_eq(rows[0].team, "C")
  assert_eq(rows[0].game_diff, 2)
  assert_eq(rows[1].team, "A")
  assert_eq(rows[1].game_diff, 1)
  assert_eq(rows[2].team, "B")
  assert_eq(rows[2].game_diff, 1)
  assert_eq(rows[3].team, "D")
  assert_eq(rows[3].points, 0)
}

///|
test "compute_standings breaks asymmetric 3-way cycle via mini-table GameDiff and applies forfeit penalty" {
  let teams = match @moonleague.validate_teams(["A", "B", "C"]) {
    Ok(ts) => ts
    Err(_) => abort("valid 3 teams")
  }
  // A>B 2-0 (A +2, B -2), B>C 2-1 (B +1, C -1), C>A 2-1 (C +1, A -1)
  // All 1W 1L (3pts), mini GD: A +1, C 0, B -1 -> A > C > B
  let matches = [
    make_completed_bo3(1, "A", "B", 2, 0),
    make_completed_bo3(2, "B", "C", 2, 1),
    make_completed_bo3(3, "C", "A", 2, 1),
  ]
  let rows = match
    @moonleague.compute_standings(
      teams,
      matches,
      @moonleague.StandingsConfig::default(),
    ) {
    Ok(r) => r
    Err(_) => abort("expected mini-GD tiebreak")
  }
  assert_eq(rows[0].team, "A")
  assert_eq(rows[1].team, "C")
  assert_eq(rows[2].team, "B")

  // Forfeit penalty via RoundRobinSchedule helper
  let sched = match
    @moonleague.generate_round_robin(
      ["A", "B", "C"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ) {
    Ok(s) => s
    Err(_) => abort("valid schedule")
  }
  let m1 = sched.all_matches()[0]
  let sched2 = match sched.record_forfeit(m1.id, m1.home) {
    Ok(s) => s
    Err(_) => abort("valid forfeit")
  }
  let penalty_cfg : @moonleague.StandingsConfig = {
    win_points: 3,
    loss_points: 0,
    forfeit_loss_points: -1,
    tiebreakers: [MatchPoints, GameDiff, NameAsc],
  }
  let p_rows = match sched2.standings(penalty_cfg) {
    Ok(r) => r
    Err(_) => abort("valid standings with forfeit penalty")
  }
  assert_eq(p_rows[0].team, m1.home)
  assert_eq(p_rows[0].points, 3)
  assert_eq(p_rows[2].team, m1.away)
  assert_eq(p_rows[2].points, -1)
  assert_eq(p_rows[2].forfeit_losses, 1)
}

///|
test "compute_standings rejects malformed forfeit matches (invalid format, bounds, unknown winner)" {
  let teams = match @moonleague.validate_teams(["Alpha", "Beta"]) {
    Ok(ts) => ts
    Err(_) => abort("valid teams")
  }
  let cfg = @moonleague.StandingsConfig::default()
  let bad_fmt : @moonleague.Match = {
    id: 1,
    round: 1,
    leg: 1,
    home: "Alpha",
    away: "Beta",
    format: { best_of: 2, },
    status: Forfeit("Alpha", 1, 0),
  }
  assert_eq(
    @moonleague.compute_standings(teams, [bad_fmt], cfg),
    Err(@moonleague.LeagueError::InvalidBestOf(2)),
  )
  let bad_winner : @moonleague.Match = {
    id: 2,
    round: 1,
    leg: 1,
    home: "Alpha",
    away: "Beta",
    format: @moonleague.SeriesFormat::bo3(),
    status: Forfeit("Ghost", 2, 0),
  }
  assert_eq(
    @moonleague.compute_standings(teams, [bad_winner], cfg),
    Err(@moonleague.LeagueError::UnknownTeamInMatch("Ghost")),
  )
  let neg_score : @moonleague.Match = {
    id: 3,
    round: 1,
    leg: 1,
    home: "Alpha",
    away: "Beta",
    format: @moonleague.SeriesFormat::bo3(),
    status: Forfeit("Alpha", 2, -1),
  }
  assert_eq(
    @moonleague.compute_standings(teams, [neg_score], cfg),
    Err(@moonleague.LeagueError::NegativeScore(2, -1)),
  )
  let over_target : @moonleague.Match = {
    id: 4,
    round: 1,
    leg: 1,
    home: "Alpha",
    away: "Beta",
    format: @moonleague.SeriesFormat::bo3(),
    status: Forfeit("Alpha", 3, 0),
  }
  assert_eq(
    @moonleague.compute_standings(teams, [over_target], cfg),
    Err(@moonleague.LeagueError::ScoreExceedsTarget(3, 0, 2)),
  )
}

///|
test "compute_standings respects custom tiebreaker chain (GamesWon before GameDiff)" {
  let teams = match @moonleague.validate_teams(["Alpha", "Beta", "Gamma"]) {
    Ok(ts) => ts
    Err(_) => abort("valid 3 teams")
  }
  // Alpha beats Gamma 2-1 (GD +1, GW 2), Beta beats Gamma 2-0 (GD +2, GW 2)?
  // To give Alpha higher GW with lower GD:
  // Alpha beats Gamma 2-1, loses to Beta 1-2 -> Alpha: 1W-1L, GW 3, GL 3, GD 0
  // Beta beats Alpha 2-1, loses to Gamma 0-2 -> Beta: 1W-1L, GW 2, GL 3, GD -1
  // Gamma beats Beta 2-0, loses to Alpha 1-2 -> Gamma: 1W-1L, GW 3, GL 2, GD +1
  // Compare Alpha vs Gamma with tiebreakers [MatchPoints, GamesWon, GameDiff, NameAsc]:
  // Wait: Alpha GW=3, Gamma GW=3. Let's use BO5 vs BO3 or 4 teams so Alpha has higher GW but lower GD!
  // 4 teams: Alpha, Beta, Gamma, Delta
  let teams4 = match
    @moonleague.validate_teams(["Alpha", "Beta", "Gamma", "Delta"]) {
    Ok(ts) => ts
    Err(_) => abort("valid 4 teams")
  }
  // Alpha: beats Gamma 2-1, loses to Delta 1-2 -> 1W-1L (3 pts, GW 3, GL 3, GD 0)
  // Beta:  beats Delta 2-0, loses to Gamma 0-2 -> 1W-1L (3 pts, GW 2, GL 2, GD 0)
  // Wait: even better, make Beta beat Delta 2-0 and Gamma beat Delta 2-0, etc.
  // Actually: Alpha (2-1, 1-2 => GW=3, GD=0) vs Beta (2-0, 0-2 => GW=2, GD=0)
  // Even stronger: Alpha (1W-1L: beat Gamma 2-1, lost to Delta 1-2 => GW=3, GD=0)
  // vs Beta (1W-0L? No, same points = 3 pts): Beta beat Delta 2-0, lost to Gamma 0-2 => GW=2, GD=0.
  let matches = [
    make_completed_bo3(1, "Alpha", "Gamma", 2, 1),
    make_completed_bo3(2, "Delta", "Alpha", 2, 1),
    make_completed_bo3(3, "Beta", "Delta", 2, 0),
    make_completed_bo3(4, "Gamma", "Beta", 2, 0),
  ]
  let gw_first : @moonleague.StandingsConfig = {
    win_points: 3,
    loss_points: 0,
    forfeit_loss_points: 0,
    tiebreakers: [MatchPoints, GamesWon, GameDiff, NameAsc],
  }
  let rows = match @moonleague.compute_standings(teams4, matches, gw_first) {
    Ok(r) => r
    Err(err) => abort(err.message())
  }
  // All 4 teams are 1W-1L (3 pts).
  // Alpha: GW=3, GD=0; Gamma: GW=3, GD=+1; Delta: GW=2, GD=-1; Beta: GW=2, GD=0.
  // With GamesWon before GameDiff: Gamma (GW 3, GD +1), Alpha (GW 3, GD 0), Beta (GW 2, GD 0), Delta (GW 2, GD -1).
  assert_eq(rows[0].team, "Gamma")
  assert_eq(rows[1].team, "Alpha")
  assert_eq(rows[2].team, "Beta")
  assert_eq(rows[3].team, "Delta")
  // Silence unused warning
  assert_eq(teams.length(), 3)
}

///|
test "compute_standings resolves pure 4-way symmetric HeadToHead cycle deterministically" {
  let teams = match @moonleague.validate_teams(["A", "B", "C", "D"]) {
    Ok(ts) => ts
    Err(_) => abort("valid 4 teams")
  }
  // Double-leg or directed symmetric 4-cycle where every team goes 1W-1L in mutual 2-1 games?
  // Full 4-team complete graph has 6 matches (total 6 wins), so a symmetric 4-way tie at 1.5 wins isn't possible in 1 leg,
  // but in a double leg (12 matches) every team can finish 3W-3L with identical 2-1 wins & 1-2 losses!
  let matches = [
    make_completed_bo3(1, "A", "B", 2, 1),
    make_completed_bo3(2, "B", "A", 2, 1),
    make_completed_bo3(3, "A", "C", 2, 1),
    make_completed_bo3(4, "C", "A", 2, 1),
    make_completed_bo3(5, "A", "D", 2, 1),
    make_completed_bo3(6, "D", "A", 2, 1),
    make_completed_bo3(7, "B", "C", 2, 1),
    make_completed_bo3(8, "C", "B", 2, 1),
    make_completed_bo3(9, "B", "D", 2, 1),
    make_completed_bo3(10, "D", "B", 2, 1),
    make_completed_bo3(11, "C", "D", 2, 1),
    make_completed_bo3(12, "D", "C", 2, 1),
  ]
  let rows = match
    @moonleague.compute_standings(
      teams,
      matches,
      @moonleague.StandingsConfig::default(),
    ) {
    Ok(r) => r
    Err(err) => abort(err.message())
  }
  assert_eq(rows.length(), 4)
  // Every stat is identical; falls through H2H without infinite recursion to NameAsc: A, B, C, D
  assert_eq(rows[0].team, "A")
  assert_eq(rows[1].team, "B")
  assert_eq(rows[2].team, "C")
  assert_eq(rows[3].team, "D")
  assert_eq(rows[0].points, 9)
  assert_eq(rows[0].game_diff, 0)
}
