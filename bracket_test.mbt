///|
test "generate_single_elimination rejects invalid teams and formats" {
  let bo3 = @moonleague.SeriesFormat::bo3()
  assert_eq(
    @moonleague.generate_single_elimination(["Solo"], bo3),
    Err(@moonleague.LeagueError::NotEnoughTeams(1)),
  )
  assert_eq(
    @moonleague.generate_single_elimination(["A", "   "], bo3),
    Err(@moonleague.LeagueError::EmptyTeamName(1)),
  )
  assert_eq(
    @moonleague.generate_single_elimination(["A", "B", "A"], bo3),
    Err(@moonleague.LeagueError::DuplicateTeamName("A")),
  )
  assert_eq(
    @moonleague.generate_single_elimination(["A", "B"], @moonleague.SeriesFormat::{
      best_of: 2,
    }),
    Err(@moonleague.LeagueError::InvalidBestOf(2)),
  )
  assert_eq(
    @moonleague.generate_single_elimination_with_finals(["A", "B"], bo3, @moonleague.SeriesFormat::{
      best_of: 4,
    }),
    Err(@moonleague.LeagueError::InvalidBestOf(4)),
  )
}

///|
test "generate_single_elimination 5 teams assigns top-3 high-seed byes with zero bye-vs-bye" {
  // 5 teams -> bracket size 8, 3 rounds, 7 total nodes.
  // Seed pairs in R1: (1 vs 8=BYE), (4 vs 5), (2 vs 7=BYE), (3 vs 6=BYE).
  // Top 3 seeds (T1, GenG, BLG) get automatic R1 byes; G2 vs TL plays in R1.
  // Semifinal #6 (GenG vs BLG) becomes immediately playable!
  let b = match
    @moonleague.generate_single_elimination_with_finals(
      ["T1", "GenG", "BLG", "G2", "TL"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ) {
    Ok(br) => br
    Err(_) => abort("expected valid 5-team bracket")
  }
  assert_eq(b.bracket_size, 8)
  assert_eq(b.total_rounds, 3)
  assert_eq(b.matches.length(), 7)
  assert_eq(b.round_name(1), "Quarterfinals")
  assert_eq(b.round_name(2), "Semifinals")
  assert_eq(b.round_name(3), "Final")
  assert_eq(b.is_complete(), false)
  assert_eq(b.champion(), None)

  // Verify zero bye-vs-bye and exact R1 bye assignments
  let r1 = b.matches_in_round(1)
  assert_eq(r1.length(), 4)
  assert_eq(r1[0].home, Some("T1"))
  assert_eq(r1[0].away, None)
  assert_eq(r1[0].status, @moonleague.BracketStatus::Bye("T1"))
  assert_eq(r1[0].is_bye(), true)

  assert_eq(r1[1].home, Some("G2"))
  assert_eq(r1[1].away, Some("TL"))
  assert_eq(r1[1].status, @moonleague.BracketStatus::Pending)
  assert_eq(r1[1].is_playable(), true)

  assert_eq(r1[2].home, Some("GenG"))
  assert_eq(r1[2].away, None)
  assert_eq(r1[2].status, @moonleague.BracketStatus::Bye("GenG"))

  assert_eq(r1[3].home, Some("BLG"))
  assert_eq(r1[3].away, None)
  assert_eq(r1[3].status, @moonleague.BracketStatus::Bye("BLG"))

  // Verify Round 2 pre-populated by R1 byes
  let r2 = b.matches_in_round(2)
  assert_eq(r2.length(), 2)
  assert_eq(r2[0].id, 5)
  assert_eq(r2[0].home, Some("T1"))
  assert_eq(r2[0].away, None)
  assert_eq(r2[0].is_playable(), false)

  assert_eq(r2[1].id, 6)
  assert_eq(r2[1].home, Some("GenG"))
  assert_eq(r2[1].away, Some("BLG"))
  assert_eq(r2[1].is_playable(), true)

  // Playable matches right after generation: #2 (G2 vs TL) and #6 (GenG vs BLG)
  let playable = b.playable_matches()
  assert_eq(playable.length(), 2)
  assert_eq(playable[0].id, 2)
  assert_eq(playable[1].id, 6)

  // Final uses BO5 while earlier rounds use BO3
  let r3 = b.matches_in_round(3)
  assert_eq(r3.length(), 1)
  assert_eq(r3[0].id, 7)
  assert_eq(r3[0].format, @moonleague.SeriesFormat::bo5())
  assert_eq(r3[0].next_match_id, None)
}

///|
test "SingleEliminationBracket enforces boundaries and advances to champion" {
  let b0 = match
    @moonleague.generate_single_elimination_with_finals(
      ["T1", "GenG", "BLG", "G2", "TL"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ) {
    Ok(br) => br
    Err(_) => abort("valid 5-team bracket")
  }
  // Cannot overwrite automatic BYE node (#1)
  assert_eq(
    b0.record_result(1, 2, 0),
    Err(@moonleague.LeagueError::MatchAlreadyDecided(1)),
  )
  assert_eq(
    b0.record_forfeit(1, "T1"),
    Err(@moonleague.LeagueError::MatchAlreadyDecided(1)),
  )
  // Cannot record result on not-ready node (#5 is waiting on #2, #7 waiting on #5 & #6)
  assert_eq(
    b0.record_result(5, 2, 0),
    Err(@moonleague.LeagueError::BracketMatchNotReady(5)),
  )
  assert_eq(
    b0.record_forfeit(7, "T1"),
    Err(@moonleague.LeagueError::BracketMatchNotReady(7)),
  )
  // Unknown match ID rejected
  assert_eq(
    b0.record_result(99, 2, 0),
    Err(@moonleague.LeagueError::UnknownMatchId(99)),
  )
  // Invalid BO3 score on playable match #2 rejected
  assert_eq(
    b0.record_result(2, 1, 0),
    Err(@moonleague.LeagueError::SeriesNotDecided(1, 0, 2)),
  )

  // Play #2: G2 2-1 TL -> G2 advances to #5 away
  let b1 = match b0.record_result(2, 2, 1) {
    Ok(br) => br
    Err(_) => abort("expected valid #2 result")
  }
  // Immutability: original b0 still has #2 Pending
  assert_eq(b0.matches[1].status, @moonleague.BracketStatus::Pending)
  // Overwrite on #2 blocked
  assert_eq(
    b1.record_result(2, 0, 2),
    Err(@moonleague.LeagueError::MatchAlreadyDecided(2)),
  )
  assert_eq(b1.matches[4].home, Some("T1"))
  assert_eq(b1.matches[4].away, Some("G2"))
  assert_eq(b1.matches[4].is_playable(), true)

  // Play #6 via forfeit: GenG wins over BLG -> GenG advances to Final #7 away
  assert_eq(
    b1.record_forfeit(6, "Ghost"),
    Err(@moonleague.LeagueError::UnknownTeamInMatch("Ghost")),
  )
  let b2 = match b1.record_forfeit(6, " GenG ") {
    Ok(br) => br
    Err(_) => abort("expected valid forfeit on #6")
  }
  assert_eq(
    b2.matches[5].status,
    @moonleague.BracketStatus::Forfeit("GenG", 2, 0),
  )
  assert_eq(b2.matches[5].loser(), Some("BLG"))
  assert_eq(b2.matches[6].away, Some("GenG"))

  // Play #5: T1 2-0 G2 -> T1 advances to Final #7 home
  let b3 = match b2.record_result(5, 2, 0) {
    Ok(br) => br
    Err(_) => abort("expected valid #5 result")
  }
  assert_eq(b3.matches[6].home, Some("T1"))
  assert_eq(b3.matches[6].away, Some("GenG"))
  assert_eq(b3.matches[6].is_playable(), true)

  // Final #7 is BO5: 2-1 must be rejected as undecided!
  assert_eq(
    b3.record_result(7, 2, 1),
    Err(@moonleague.LeagueError::SeriesNotDecided(2, 1, 3)),
  )
  let b4 = match b3.record_result(7, 3, 2) {
    Ok(br) => br
    Err(_) => abort("expected valid BO5 final result")
  }
  assert_eq(b4.is_complete(), true)
  assert_eq(b4.champion(), Some("T1"))
  assert_eq(b4.runner_up(), Some("GenG"))
  // Overwriting finished final is rejected
  assert_eq(
    b4.record_result(7, 0, 3),
    Err(@moonleague.LeagueError::MatchAlreadyDecided(7)),
  )
}

///|
test "generate_single_elimination invariants hold across N=2..9 (no bye-vs-bye, exact bye count)" {
  let bo1 = @moonleague.SeriesFormat::bo1()
  for n = 2; n <= 9; n = n + 1 {
    let names : Array[String] = []
    for i = 1; i <= n; i = i + 1 {
      names.push("Seed\{i}")
    }
    let br = match @moonleague.generate_single_elimination(names, bo1) {
      Ok(b) => b
      Err(_) => abort("valid bracket for N=\{n}")
    }
    let expected_byes = br.bracket_size - n
    let r1 = br.matches_in_round(1)
    let mut bye_count = 0
    for i = 0; i < r1.length(); i = i + 1 {
      let m = r1[i]
      // Never bye vs bye
      assert_eq(m.home == None && m.away == None, false)
      if m.is_bye() {
        bye_count = bye_count + 1
      }
    }
    assert_eq(bye_count, expected_byes)
    // Verify total node count = bracket_size - 1
    assert_eq(br.matches.length(), br.bracket_size - 1)
  }
  // Check 3-team bracket specifically: Seed1 gets bye to final, Seed2 vs Seed3 in SF
  let b3 = match
    @moonleague.generate_single_elimination(["S1", "S2", "S3"], bo1) {
    Ok(b) => b
    Err(_) => abort("valid 3-team bracket")
  }
  assert_eq(b3.bracket_size, 4)
  assert_eq(b3.total_rounds, 2)
  assert_eq(b3.matches[0].status, @moonleague.BracketStatus::Bye("S1"))
  assert_eq(b3.matches[2].home, Some("S1"))
  assert_eq(b3.matches[2].away, None)
}

///|
test "top_seeds_from_standings extracts ranked seeds and rejects invalid counts" {
  let sched = match
    @moonleague.generate_round_robin(
      ["A", "B", "C", "D"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ) {
    Ok(s) => s
    Err(_) => abort("valid schedule")
  }
  let rows = match sched.standings(@moonleague.StandingsConfig::default()) {
    Ok(r) => r
    Err(_) => abort("valid standings")
  }
  assert_eq(
    @moonleague.top_seeds_from_standings(rows, 1),
    Err(@moonleague.LeagueError::NotEnoughTeams(1)),
  )
  assert_eq(
    @moonleague.top_seeds_from_standings(rows, 5),
    Err(@moonleague.LeagueError::NotEnoughTeams(4)),
  )
  let top3 = match @moonleague.top_seeds_from_standings(rows, 3) {
    Ok(seeds) => seeds
    Err(_) => abort("valid top 3")
  }
  assert_eq(top3, ["A", "B", "C"])
}

///|
test "SingleEliminationBracket 16-team round names and standard seed matchups" {
  let teams : Array[String] = []
  for i = 1; i <= 16; i = i + 1 {
    teams.push("Seed\{i}")
  }
  let b = match
    @moonleague.generate_single_elimination_with_finals(
      teams,
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ) {
    Ok(br) => br
    Err(err) => abort(err.message())
  }
  assert_eq(b.bracket_size, 16)
  assert_eq(b.total_rounds, 4)
  assert_eq(b.matches.length(), 15)
  assert_eq(b.round_name(1), "Round of 16")
  assert_eq(b.round_name(2), "Quarterfinals")
  assert_eq(b.round_name(3), "Semifinals")
  assert_eq(b.round_name(4), "Final")
  // Seed 1 faces Seed 16 in Match #1, Seed 2 faces Seed 15 in lower half
  let r1 = b.matches_in_round(1)
  assert_eq(r1.length(), 8)
  assert_eq(r1[0].home, Some("Seed1"))
  assert_eq(r1[0].away, Some("Seed16"))
  assert_eq(r1[4].home, Some("Seed2"))
  assert_eq(r1[4].away, Some("Seed15"))
}

///|
test "SingleEliminationBracket N=2 minimal finals and BracketMatch::loser edge cases" {
  let b0 = match
    @moonleague.generate_single_elimination_with_finals(
      ["Alpha", "Beta"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ) {
    Ok(br) => br
    Err(err) => abort(err.message())
  }
  assert_eq(b0.matches.length(), 1)
  assert_eq(b0.matches[0].format, @moonleague.SeriesFormat::bo5())
  assert_eq(b0.matches[0].loser(), None)
  let b1 = match b0.record_result(1, 2, 3) {
    Ok(br) => br
    Err(err) => abort(err.message())
  }
  assert_eq(b1.champion(), Some("Beta"))
  assert_eq(b1.runner_up(), Some("Alpha"))
  assert_eq(b1.matches[0].loser(), Some("Alpha"))
}
