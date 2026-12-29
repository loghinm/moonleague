///|
fn unwrap_swiss(
  res : Result[@moonleague.SwissTournament, @moonleague.LeagueError],
) -> @moonleague.SwissTournament {
  match res {
    Ok(t) => t
    Err(err) => abort(err.message())
  }
}

///|
fn unwrap_swiss_rows(
  res : Result[Array[@moonleague.SwissStandingRow], @moonleague.LeagueError],
) -> Array[@moonleague.SwissStandingRow] {
  match res {
    Ok(rows) => rows
    Err(err) => abort(err.message())
  }
}

///|
fn pair_key(a : String, b : String) -> String {
  if a < b {
    a + "\u0000" + b
  } else {
    b + "\u0000" + a
  }
}

///|
fn lcg_next(state : Int32) -> Int32 {
  let next = state * 1103515245 + 12345
  if next < 0 {
    -(next + 1)
  } else {
    next
  }
}

///|
test "max_swiss_rounds and generate_swiss reject invalid inputs" {
  assert_eq(@moonleague.max_swiss_rounds(0), 0)
  assert_eq(@moonleague.max_swiss_rounds(1), 0)
  assert_eq(@moonleague.max_swiss_rounds(2), 1)
  assert_eq(@moonleague.max_swiss_rounds(5), 5)
  assert_eq(@moonleague.max_swiss_rounds(6), 5)
  assert_eq(@moonleague.max_swiss_rounds(8), 7)

  let cfg = @moonleague.SwissConfig::default()
  assert_eq(
    @moonleague.generate_swiss(
      ["A", "B"],
      1,
      @moonleague.SeriesFormat::{ best_of: 2, },
      cfg,
    ),
    Err(@moonleague.LeagueError::InvalidBestOf(2)),
  )
  assert_eq(
    @moonleague.generate_swiss(
      ["Solo"],
      1,
      @moonleague.SeriesFormat::bo3(),
      cfg,
    ),
    Err(@moonleague.LeagueError::NotEnoughTeams(1)),
  )
  assert_eq(
    @moonleague.generate_swiss(
      ["A", "  "],
      1,
      @moonleague.SeriesFormat::bo3(),
      cfg,
    ),
    Err(@moonleague.LeagueError::EmptyTeamName(1)),
  )
  assert_eq(
    @moonleague.generate_swiss(
      ["A", "B", " A "],
      1,
      @moonleague.SeriesFormat::bo3(),
      cfg,
    ),
    Err(@moonleague.LeagueError::DuplicateTeamName("A")),
  )
  assert_eq(
    @moonleague.generate_swiss(
      ["A", "B", "C", "D"],
      0,
      @moonleague.SeriesFormat::bo3(),
      cfg,
    ),
    Err(@moonleague.LeagueError::InvalidSwissRounds(0, 3)),
  )
  assert_eq(
    @moonleague.generate_swiss(
      ["A", "B", "C", "D"],
      4,
      @moonleague.SeriesFormat::bo3(),
      cfg,
    ),
    Err(@moonleague.LeagueError::InvalidSwissRounds(4, 3)),
  )
}

///|
test "Swiss Round 1 deterministic Dutch slide and state machine guards" {
  let cfg = @moonleague.SwissConfig::default()
  let t0 = unwrap_swiss(
    @moonleague.generate_swiss(
      ["T1", "GenG", "BLG", "G2", "TL", "FLY"],
      3,
      @moonleague.SeriesFormat::bo3(),
      cfg,
    ),
  )
  assert_eq(t0.current_round(), 1)
  assert_eq(t0.total_matches(), 3)
  assert_eq(t0.pending_matches().length(), 3)
  assert_eq(t0.is_complete(), false)
  assert_eq(t0.rounds[0].bye_team, None)

  // FIDE Dutch slide on 6 seeds: (1 vs 4), (2 vs 5), (3 vs 6)
  let r1 = t0.rounds[0].matches
  assert_eq((r1[0].home, r1[0].away), ("T1", "G2"))
  assert_eq((r1[1].home, r1[1].away), ("GenG", "TL"))
  assert_eq((r1[2].home, r1[2].away), ("BLG", "FLY"))

  // Cannot pair next round while Round 1 has pending matches
  assert_eq(
    t0.pair_next_round(),
    Err(@moonleague.LeagueError::SwissRoundIncomplete(1)),
  )
  assert_eq(
    t0.record_result(99, 2, 0),
    Err(@moonleague.LeagueError::UnknownMatchId(99)),
  )

  let t1 = unwrap_swiss(t0.record_result(1, 2, 0))
  assert_eq(
    t1.record_result(1, 2, 1),
    Err(@moonleague.LeagueError::MatchAlreadyDecided(1)),
  )
  let t1 = unwrap_swiss(t1.record_result(2, 2, 1))
  let t1 = unwrap_swiss(t1.record_result(3, 0, 2))
  assert_eq(t1.pending_matches().length(), 0)

  // Round 2: 3-point group is [T1, FLY, GenG], 0-point group is [BLG, TL, G2].
  // Same-score pairing first with single deterministic float across the two 3-team groups.
  let t2 = unwrap_swiss(t1.pair_next_round())
  assert_eq(t2.current_round(), 2)
  assert_eq(t2.rounds[1].matches.length(), 3)

  // Finish Round 2 & Round 3
  let mut cur = t2
  let r2 = cur.rounds[1].matches
  for i = 0; i < r2.length(); i = i + 1 {
    cur = unwrap_swiss(cur.record_result(r2[i].id, 2, 1))
  }
  cur = unwrap_swiss(cur.pair_next_round())
  let r3 = cur.rounds[2].matches
  for i = 0; i < r3.length(); i = i + 1 {
    cur = unwrap_swiss(cur.record_result(r3[i].id, 2, 0))
  }
  assert_eq(cur.is_complete(), true)
  assert_eq(
    cur.pair_next_round(),
    Err(@moonleague.LeagueError::SwissTournamentComplete(3)),
  )
}

///|
test "Swiss Buchholz, Median-Buchholz, forfeit penalty, and playoff seeding" {
  let cfg : @moonleague.SwissConfig = {
    win_points: 3,
    loss_points: 0,
    forfeit_loss_points: -1,
    bye_points: 3,
    tiebreakers: [
      MatchPoints,
      Buchholz,
      MedianBuchholz,
      GameDiff,
      GamesWon,
      HeadToHead,
      SeedAsc,
      NameAsc,
    ],
  }
  let mut t = unwrap_swiss(
    @moonleague.generate_swiss(
      ["A", "B", "C", "D", "E", "F"],
      3,
      @moonleague.SeriesFormat::bo3(),
      cfg,
    ),
  )
  // Round 1: A vs D, B vs E, C vs F
  t = unwrap_swiss(t.record_result(1, 2, 0)) // A beats D
  t = unwrap_swiss(t.record_result(2, 2, 0)) // B beats E
  t = unwrap_swiss(t.record_forfeit(3, "C")) // C wins by forfeit over F (-1 pt)

  t = unwrap_swiss(t.pair_next_round())
  let r2 = t.rounds[1].matches
  for i = 0; i < r2.length(); i = i + 1 {
    // Alternate winners to create interesting Buchholz differences
    if i % 2 == 0 {
      t = unwrap_swiss(t.record_result(r2[i].id, 2, 1))
    } else {
      t = unwrap_swiss(t.record_result(r2[i].id, 1, 2))
    }
  }
  t = unwrap_swiss(t.pair_next_round())
  let r3 = t.rounds[2].matches
  for i = 0; i < r3.length(); i = i + 1 {
    t = unwrap_swiss(t.record_result(r3[i].id, 2, 0))
  }

  let rows = unwrap_swiss_rows(t.standings())
  assert_eq(rows.length(), 6)

  // Verify F recorded 1 forfeit loss and exact Buchholz & Median-Buchholz for all teams
  let pts_by_team : Map[String, Int32] = Map([])
  for i = 0; i < rows.length(); i = i + 1 {
    pts_by_team[rows[i].team] = rows[i].points
  }
  let opps_by_team : Map[String, Array[String]] = Map([])
  for i = 0; i < t.teams.length(); i = i + 1 {
    opps_by_team[t.teams[i].name] = []
  }
  let all_m = t.all_matches()
  for i = 0; i < all_m.length(); i = i + 1 {
    let m = all_m[i]
    match opps_by_team.get(m.home) {
      Some(arr) => arr.push(m.away)
      None => ()
    }
    match opps_by_team.get(m.away) {
      Some(arr) => arr.push(m.home)
      None => ()
    }
  }
  for i = 0; i < rows.length(); i = i + 1 {
    let row = rows[i]
    if row.team == "F" {
      assert_eq(row.forfeit_losses, 1)
    }
    let opps = match opps_by_team.get(row.team) {
      Some(arr) => arr
      None => []
    }
    let mut sum : Int32 = 0
    let mut lo : Int32 = 0
    let mut hi : Int32 = 0
    for k = 0; k < opps.length(); k = k + 1 {
      let p = match pts_by_team.get(opps[k]) {
        Some(v) => v
        None => 0
      }
      sum = sum + p
      if k == 0 {
        lo = p
        hi = p
      } else {
        if p < lo {
          lo = p
        }
        if p > hi {
          hi = p
        }
      }
    }
    assert_eq(row.buchholz, sum)
    assert_eq(row.median_buchholz, sum - lo - hi)
  }

  // Feed top 4 into single-elimination playoffs
  let top4 = match @moonleague.top_seeds_from_swiss_standings(rows, 4) {
    Ok(s) => s
    Err(err) => abort(err.message())
  }
  assert_eq(top4.length(), 4)
  assert_eq(top4[0], rows[0].team)
  assert_eq(
    @moonleague.top_seeds_from_swiss_standings(rows, 1),
    Err(@moonleague.LeagueError::NotEnoughTeams(1)),
  )
  assert_eq(
    @moonleague.top_seeds_from_swiss_standings(rows, 7),
    Err(@moonleague.LeagueError::NotEnoughTeams(6)),
  )
  let bracket = match
    @moonleague.generate_single_elimination_with_finals(
      top4,
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  assert_eq(bracket.bracket_size, 4)
  assert_eq(bracket.playable_matches().length(), 2)
}

///|
test "Odd-team 5-round Swiss guarantees every team receives strictly one BYE and zero rematches" {
  let cfg = @moonleague.SwissConfig::default()
  let mut t = unwrap_swiss(
    @moonleague.generate_swiss(
      ["N1", "N2", "N3", "N4", "N5"],
      5,
      @moonleague.SeriesFormat::bo1(),
      cfg,
    ),
  )
  // Round 1 BYE goes to lowest seed N5
  assert_eq(t.rounds[0].bye_team, Some("N5"))
  let seen_byes : Map[String, Int32] = Map([])
  let seen_pairs : Map[String, Bool] = Map([])

  for r = 0; r < 5; r = r + 1 {
    let sr = t.rounds[r]
    match sr.bye_team {
      Some(b) => {
        let prev = match seen_byes.get(b) {
          Some(c) => c
          None => 0
        }
        seen_byes[b] = prev + 1
      }
      None => abort("Odd-team Swiss round must assign a BYE")
    }
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      let pk = pair_key(m.home, m.away)
      assert_eq(seen_pairs.contains(pk), false)
      seen_pairs[pk] = true
      t = unwrap_swiss(t.record_result(m.id, 1, 0))
    }
    if r < 4 {
      t = unwrap_swiss(t.pair_next_round())
    }
  }
  assert_eq(t.is_complete(), true)
  assert_eq(seen_byes.length(), 5)
  assert_eq(seen_pairs.length(), 10)
  let rows = unwrap_swiss_rows(t.standings())
  for i = 0; i < rows.length(); i = i + 1 {
    assert_eq(rows[i].byes, 1)
    assert_eq(rows[i].played, 4)
  }
}

///|
test "Swiss Markdown rendering and strict JSON round-trip with tamper rejection" {
  let cfg = @moonleague.SwissConfig::default()
  let mut t = unwrap_swiss(
    @moonleague.generate_swiss(
      ["T1", "GenG", "BLG", "G2", "TL"],
      3,
      @moonleague.SeriesFormat::bo3(),
      cfg,
    ),
  )
  for r = 0; r < 3; r = r + 1 {
    let ms = t.rounds[r].matches
    for j = 0; j < ms.length(); j = j + 1 {
      t = unwrap_swiss(t.record_result(ms[j].id, 2, j % 2))
    }
    if r < 2 {
      t = unwrap_swiss(t.pair_next_round())
    }
  }
  let rows = unwrap_swiss_rows(t.standings())
  let md_rows = @moonleague.render_swiss_standings_markdown(rows)
  let md_tour = t.to_markdown()
  assert_eq(
    md_rows.contains(
      "| Rank | Seed | Team | P | W | L | BYE | FF | Pts | BH | MBH | GW | GL | GD |",
    ),
    true,
  )
  assert_eq(
    md_tour.contains("## Swiss Tournament (5 teams, 3/3 rounds, BO3)"),
    true,
  )
  assert_eq(md_tour.contains("BYE:"), true)

  // Strict JSON round-trip for config, standings, and full tournament
  let cfg_json = cfg.to_json_string(indent=2)
  assert_eq(@moonleague.decode_swiss_config_json(cfg_json), Ok(cfg))
  let rows_json = @moonleague.encode_swiss_standings_json(rows, indent=2)
  assert_eq(@moonleague.decode_swiss_standings_json(rows_json), Ok(rows))
  let tour_json = t.to_json_string(indent=2)
  assert_eq(@moonleague.decode_swiss_tournament_json(tour_json), Ok(t))

  // Reject wrong kind & tampered standings arithmetic
  assert_eq(
    match @moonleague.decode_swiss_tournament_json(cfg_json) {
      Err(InvalidSchema("$.kind", _)) => true
      _ => false
    },
    true,
  )
  let bad_rows_json = rows_json.replace(old="\"rank\": 1", new="\"rank\": 9")
  assert_eq(
    match @moonleague.decode_swiss_standings_json(bad_rows_json) {
      Err(InvalidSchema(_, _)) => true
      _ => false
    },
    true,
  )

  // Reject tampered Swiss tournament JSON with a duplicate rematch
  let m1 = t.rounds[0].matches[0]
  let m2 = t.rounds[1].matches[0]
  let tampered_tour_json = tour_json.replace(
    old="\"home\": \"\{m2.home}\",\n          \"away\": \"\{m2.away}\"",
    new="\"home\": \"\{m1.home}\",\n          \"away\": \"\{m1.away}\"",
  )
  assert_eq(
    match @moonleague.decode_swiss_tournament_json(tampered_tour_json) {
      Err(InvalidSchema(_, _)) => true
      _ => false
    },
    true,
  )
}

///|
test "SwissPairingImpossible returned explicitly on C3+C3 dead-end graph" {
  // Construct a valid 3-round history on 6 teams whose unplayed edges form
  // two disjoint triangles ({A,B,C} and {D,E,F}), which admits no perfect
  // matching for Round 4.
  let fmt = @moonleague.SeriesFormat::bo1()
  let teams : Array[@moonleague.Team] = [
    { id: 1, name: "A", },
    { id: 2, name: "B", },
    { id: 3, name: "C", },
    { id: 4, name: "D", },
    { id: 5, name: "E", },
    { id: 6, name: "F", },
  ]
  let mk = fn(
    id : Int32,
    round : Int32,
    home : String,
    away : String,
  ) -> @moonleague.Match {
    { id, round, leg: 1, home, away, format: fmt, status: Completed(1, 0), }
  }
  let dead_end : @moonleague.SwissTournament = {
    teams,
    total_rounds: 5,
    format: fmt,
    config: @moonleague.SwissConfig::default(),
    rounds: [
      {
        round: 1,
        bye_team: None,
        matches: [mk(1, 1, "A", "D"), mk(2, 1, "B", "E"), mk(3, 1, "C", "F")],
      },
      {
        round: 2,
        bye_team: None,
        matches: [mk(4, 2, "A", "E"), mk(5, 2, "B", "F"), mk(6, 2, "C", "D")],
      },
      {
        round: 3,
        bye_team: None,
        matches: [mk(7, 3, "A", "F"), mk(8, 3, "B", "D"), mk(9, 3, "C", "E")],
      },
    ],
  }
  assert_eq(
    dead_end.pair_next_round(),
    Err(@moonleague.LeagueError::SwissPairingImpossible(4)),
  )
}

///|
test "Randomized invariant fuzzing across even and odd Swiss tournaments" {
  let team_counts : Array[Int32] = [4, 5, 6, 7, 8, 9, 10]
  let cfg = @moonleague.SwissConfig::default()
  let mut rng : Int32 = 20261229

  for tc_idx = 0; tc_idx < team_counts.length(); tc_idx = tc_idx + 1 {
    let n = team_counts[tc_idx]
    let rounds_to_play = if n <= 6 {
      @moonleague.max_swiss_rounds(n)
    } else {
      5
    }
    let team_names : Array[String] = []
    for i = 0; i < n; i = i + 1 {
      team_names.push("Team_\{i + 1}")
    }

    // Run 3 distinct deterministic PRNG seeds per team count (21 full tournaments)
    for trial = 0; trial < 3; trial = trial + 1 {
      let mut t = unwrap_swiss(
        @moonleague.generate_swiss(
          team_names,
          rounds_to_play,
          @moonleague.SeriesFormat::bo3(),
          cfg,
        ),
      )
      // Record scripted outcomes so we can verify exact determinism on replay
      let scripted_outcomes : Array[(Int32, Int32, Int32)] = []
      let seen_pairs : Map[String, Bool] = Map([])
      let seen_byes : Map[String, Bool] = Map([])

      for r = 0; r < rounds_to_play; r = r + 1 {
        let sr = t.rounds[r]
        assert_eq(sr.round, r + 1)
        let round_teams : Map[String, Bool] = Map([])

        match sr.bye_team {
          Some(b) => {
            assert_eq(n % 2 == 1, true)
            assert_eq(seen_byes.contains(b), false)
            seen_byes[b] = true
            round_teams[b] = true
          }
          None => assert_eq(n % 2 == 0, true)
        }

        assert_eq(sr.matches.length(), n / 2)
        for j = 0; j < sr.matches.length(); j = j + 1 {
          let m = sr.matches[j]
          assert_eq(m.home == m.away, false)
          assert_eq(round_teams.contains(m.home), false)
          assert_eq(round_teams.contains(m.away), false)
          round_teams[m.home] = true
          round_teams[m.away] = true

          // Invariant 1: strictly zero rematches across all rounds
          let pk = pair_key(m.home, m.away)
          assert_eq(seen_pairs.contains(pk), false)
          seen_pairs[pk] = true

          rng = lcg_next(rng)
          let home_wins = rng % 2 == 0
          rng = lcg_next(rng)
          let loser_games = rng % 2
          let (hs, as_) = if home_wins {
            (2, loser_games)
          } else {
            (loser_games, 2)
          }
          scripted_outcomes.push((m.id, hs, as_))
          t = unwrap_swiss(t.record_result(m.id, hs, as_))
        }
        // Invariant 2: every team is accounted for exactly once per round
        assert_eq(round_teams.length(), n)

        if r + 1 < rounds_to_play {
          t = unwrap_swiss(t.pair_next_round())
        }
      }

      assert_eq(t.is_complete(), true)
      let rows = unwrap_swiss_rows(t.standings())
      assert_eq(rows.length(), n)

      // Invariant 3: exact points, game diff, played+byes == rounds, and Buchholz sum
      let pts_map : Map[String, Int32] = Map([])
      for i = 0; i < rows.length(); i = i + 1 {
        let row = rows[i]
        assert_eq(row.rank, i + 1)
        assert_eq(row.wins + row.losses, row.played)
        assert_eq(row.played + row.byes, rounds_to_play)
        assert_eq(
          row.points,
          row.wins * cfg.win_points +
          row.losses * cfg.loss_points +
          row.byes * cfg.bye_points,
        )
        assert_eq(row.game_diff, row.games_won - row.games_lost)
        pts_map[row.team] = row.points
      }

      let opps_map : Map[String, Array[String]] = Map([])
      for i = 0; i < n; i = i + 1 {
        opps_map[team_names[i]] = []
      }
      let all_m = t.all_matches()
      for i = 0; i < all_m.length(); i = i + 1 {
        let m = all_m[i]
        match opps_map.get(m.home) {
          Some(a) => a.push(m.away)
          None => ()
        }
        match opps_map.get(m.away) {
          Some(a) => a.push(m.home)
          None => ()
        }
      }
      for i = 0; i < rows.length(); i = i + 1 {
        let row = rows[i]
        let opps = match opps_map.get(row.team) {
          Some(a) => a
          None => []
        }
        assert_eq(opps.length(), row.played)
        let mut expected_bh : Int32 = 0
        for k = 0; k < opps.length(); k = k + 1 {
          expected_bh = expected_bh +
            (match pts_map.get(opps[k]) {
              Some(v) => v
              None => 0
            })
        }
        assert_eq(row.buchholz, expected_bh)
      }

      // Invariant 4: deterministic replay produces bit-for-bit identical tournament
      let mut replay = unwrap_swiss(
        @moonleague.generate_swiss(
          team_names,
          rounds_to_play,
          @moonleague.SeriesFormat::bo3(),
          cfg,
        ),
      )
      let mut cursor = 0
      for r = 0; r < rounds_to_play; r = r + 1 {
        let count = replay.rounds[r].matches.length()
        for m_idx = 0; m_idx < count; m_idx = m_idx + 1 {
          let (mid, hs, as_) = scripted_outcomes[cursor]
          cursor = cursor + 1
          replay = unwrap_swiss(replay.record_result(mid, hs, as_))
        }
        if r + 1 < rounds_to_play {
          replay = unwrap_swiss(replay.pair_next_round())
        }
      }
      assert_eq(replay, t)

      // Invariant 5: strict JSON encode -> decode round-trip equality
      let json_str = t.to_json_string()
      assert_eq(@moonleague.decode_swiss_tournament_json(json_str), Ok(t))
    }
  }
}
