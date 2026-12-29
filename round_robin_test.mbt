///|
fn canonical_pair(a : String, b : String) -> String {
  if a <= b {
    "\{a}|\{b}"
  } else {
    "\{b}|\{a}"
  }
}

///|
test "generate_round_robin rejects invalid team lists and series formats" {
  assert_eq(
    @moonleague.generate_round_robin(
      ["OnlyOne"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ),
    Err(@moonleague.LeagueError::NotEnoughTeams(1)),
  )
  assert_eq(
    @moonleague.generate_round_robin(
      ["Alpha", "Beta", "Alpha"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ),
    Err(@moonleague.LeagueError::DuplicateTeamName("Alpha")),
  )
  assert_eq(
    @moonleague.generate_round_robin(
      ["Alpha", "Beta"],
      @moonleague.SeriesFormat::{ best_of: 4, },
      false,
    ),
    Err(@moonleague.LeagueError::InvalidBestOf(4)),
  )
}

///|
test "generate_round_robin even team count (4 teams, single leg) satisfies invariants" {
  let sched = match
    @moonleague.generate_round_robin(
      ["T1", "T2", "T3", "T4"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ) {
    Ok(s) => s
    Err(_) => abort("expected valid 4-team single-leg schedule")
  }
  assert_eq(sched.rounds.length(), 3)
  assert_eq(sched.total_matches(), 6)
  let seen_pairs : Map[String, Bool] = Map([])
  for r = 0; r < sched.rounds.length(); r = r + 1 {
    let sr = sched.rounds[r]
    assert_eq(sr.round, r + 1)
    assert_eq(sr.leg, 1)
    assert_eq(sr.bye_team, None)
    assert_eq(sr.matches.length(), 2)
    let played_in_round : Map[String, Bool] = Map([])
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      assert_eq(m.home == m.away, false)
      assert_eq(played_in_round.contains(m.home), false)
      assert_eq(played_in_round.contains(m.away), false)
      played_in_round[m.home] = true
      played_in_round[m.away] = true
      let key = canonical_pair(m.home, m.away)
      assert_eq(seen_pairs.contains(key), false)
      seen_pairs[key] = true
    }
  }
  assert_eq(seen_pairs.length(), 6)
}

///|
test "generate_round_robin odd team count (5 teams, single & double leg) enforces BYE and home/away symmetry" {
  let teams = ["A", "B", "C", "D", "E"]
  // Single leg: 5 rounds, 10 matches, every team has exactly 1 bye
  let single = match
    @moonleague.generate_round_robin(
      teams,
      @moonleague.SeriesFormat::bo3(),
      false,
    ) {
    Ok(s) => s
    Err(_) => abort("expected valid 5-team single-leg schedule")
  }
  assert_eq(single.rounds.length(), 5)
  assert_eq(single.total_matches(), 10)
  let bye_counts : Map[String, Int32] = Map([])
  let single_pairs : Map[String, Bool] = Map([])
  for r = 0; r < single.rounds.length(); r = r + 1 {
    let sr = single.rounds[r]
    assert_eq(sr.matches.length(), 2)
    let resting = match sr.bye_team {
      Some(t) => t
      None => abort("odd team count must assign exactly one bye per round")
    }
    let prev = match bye_counts.get(resting) {
      Some(c) => c
      None => 0
    }
    bye_counts[resting] = prev + 1
    let played : Map[String, Bool] = Map([])
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      assert_eq(m.home == resting, false)
      assert_eq(m.away == resting, false)
      assert_eq(played.contains(m.home), false)
      assert_eq(played.contains(m.away), false)
      played[m.home] = true
      played[m.away] = true
      let key = canonical_pair(m.home, m.away)
      assert_eq(single_pairs.contains(key), false)
      single_pairs[key] = true
    }
  }
  assert_eq(bye_counts.length(), 5)
  for i = 0; i < teams.length(); i = i + 1 {
    assert_eq(bye_counts.get(teams[i]), Some(1))
  }
  assert_eq(single_pairs.length(), 10)

  // Double leg: 10 rounds, 20 matches, every ordered (home, away) pair appears once
  let dbl = match
    @moonleague.generate_round_robin(
      teams,
      @moonleague.SeriesFormat::bo1(),
      true,
    ) {
    Ok(s) => s
    Err(_) => abort("expected valid 5-team double-leg schedule")
  }
  assert_eq(dbl.rounds.length(), 10)
  assert_eq(dbl.total_matches(), 20)
  let directed_pairs : Map[String, Bool] = Map([])
  for r = 0; r < 5; r = r + 1 {
    let leg1 = dbl.rounds[r]
    let leg2 = dbl.rounds[r + 5]
    assert_eq(leg1.leg, 1)
    assert_eq(leg2.leg, 2)
    assert_eq(leg1.bye_team, leg2.bye_team)
    assert_eq(leg1.matches.length(), leg2.matches.length())
    for j = 0; j < leg1.matches.length(); j = j + 1 {
      let m1 = leg1.matches[j]
      let m2 = leg2.matches[j]
      assert_eq(m1.home, m2.away)
      assert_eq(m1.away, m2.home)
      let k1 = "\{m1.home}->\{m1.away}"
      let k2 = "\{m2.home}->\{m2.away}"
      assert_eq(directed_pairs.contains(k1), false)
      assert_eq(directed_pairs.contains(k2), false)
      directed_pairs[k1] = true
      directed_pairs[k2] = true
    }
  }
  assert_eq(directed_pairs.length(), 20)
}

///|
test "generate_round_robin minimal 2-team double leg swaps home and away" {
  let dbl = match
    @moonleague.generate_round_robin(
      ["Alpha", "Beta"],
      @moonleague.SeriesFormat::bo5(),
      true,
    ) {
    Ok(s) => s
    Err(_) => abort("expected valid 2-team double-leg schedule")
  }
  assert_eq(dbl.rounds.length(), 2)
  assert_eq(dbl.total_matches(), 2)
  let all = dbl.all_matches()
  assert_eq(all[0].home, "Alpha")
  assert_eq(all[0].away, "Beta")
  assert_eq(all[1].home, "Beta")
  assert_eq(all[1].away, "Alpha")
}

///|
test "RoundRobinSchedule::record_result and record_forfeit reject unknown IDs, bad inputs, and overwrites" {
  let sched = match
    @moonleague.generate_round_robin(
      ["Alpha", "Beta", "Gamma"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ) {
    Ok(s) => s
    Err(_) => abort("valid 3-team schedule")
  }
  let m1 = sched.all_matches()[0]
  assert_eq(
    sched.record_result(999, 2, 0),
    Err(@moonleague.LeagueError::UnknownMatchId(999)),
  )
  assert_eq(
    sched.record_forfeit(999, "Alpha"),
    Err(@moonleague.LeagueError::UnknownMatchId(999)),
  )
  assert_eq(
    sched.record_result(m1.id, 3, 0),
    Err(@moonleague.LeagueError::ScoreExceedsTarget(3, 0, 2)),
  )
  assert_eq(
    sched.record_forfeit(m1.id, "Ghost"),
    Err(@moonleague.LeagueError::UnknownTeamInMatch("Ghost")),
  )
  let updated = match sched.record_result(m1.id, 2, 1) {
    Ok(s) => s
    Err(_) => abort("valid result")
  }
  assert_eq(
    updated.record_result(m1.id, 2, 0),
    Err(@moonleague.LeagueError::MatchAlreadyDecided(m1.id)),
  )
  assert_eq(
    updated.record_forfeit(m1.id, m1.home),
    Err(@moonleague.LeagueError::MatchAlreadyDecided(m1.id)),
  )
}
