///|
fn gs_lcg_next(state : Int32) -> Int32 {
  let next = (state * 1103515245 + 12345) & 0x7fffffff
  if next == 0 {
    1
  } else {
    next
  }
}

///|
fn gs_make_teams(n : Int32) -> Array[String] {
  let out : Array[String] = []
  for i = 1; i <= n; i = i + 1 {
    out.push("Seed\{i}")
  }
  out
}

///|
fn[T] gs_unwrap(res : Result[T, @moonleague.LeagueError]) -> T {
  match res {
    Ok(v) => v
    Err(err) => abort("Unexpected LeagueError: " + err.message())
  }
}

///|
fn gs_team_group_map(
  t : @moonleague.GroupStageTournament,
) -> Map[String, Int32] {
  let m : Map[String, Int32] = Map([])
  for g = 0; g < t.groups.length(); g = g + 1 {
    let grp = t.groups[g]
    for i = 0; i < grp.schedule.teams.length(); i = i + 1 {
      m[grp.schedule.teams[i].name] = grp.index
    }
  }
  m
}

///|
test "GroupStageConfig validates counts and series formats" {
  match @moonleague.GroupStageConfig::default_single_elim(0, 2) {
    Err(@moonleague.LeagueError::InvalidGroupConfig(_)) => ()
    _ => abort("Expected InvalidGroupConfig for group_count=0")
  }
  match @moonleague.GroupStageConfig::default_single_elim(2, 0) {
    Err(@moonleague.LeagueError::InvalidGroupConfig(_)) => ()
    _ => abort("Expected InvalidGroupConfig for advance_per_group=0")
  }
  match @moonleague.GroupStageConfig::default_single_elim(1, 1) {
    Err(@moonleague.LeagueError::InvalidGroupConfig(_)) => ()
    _ => abort("Expected InvalidGroupConfig for 1*1 < 2 qualifiers")
  }
  assert_eq(
    @moonleague.GroupStageConfig::new(
      2,
      2,
      @moonleague.SeriesFormat::{ best_of: 2, },
      false,
      @moonleague.StandingsConfig::default(),
      @moonleague.PlayoffFormat::SingleElimination,
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ),
    Err(@moonleague.LeagueError::InvalidBestOf(2)),
  )
  assert_eq(
    @moonleague.GroupStageConfig::new(
      2,
      2,
      @moonleague.SeriesFormat::bo3(),
      false,
      @moonleague.StandingsConfig::default(),
      @moonleague.PlayoffFormat::SingleElimination,
      @moonleague.SeriesFormat::{ best_of: 4, },
      @moonleague.SeriesFormat::bo5(),
    ),
    Err(@moonleague.LeagueError::InvalidBestOf(4)),
  )
  assert_eq(
    @moonleague.GroupStageConfig::new(
      2,
      2,
      @moonleague.SeriesFormat::bo3(),
      false,
      @moonleague.StandingsConfig::default(),
      @moonleague.PlayoffFormat::DoubleElimination(true),
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::{ best_of: 0, },
    ),
    Err(@moonleague.LeagueError::InvalidBestOf(0)),
  )
}

///|
test "generate_group_stage validates team compatibility and serpentine seeding" {
  let cfg2 = gs_unwrap(@moonleague.GroupStageConfig::default_single_elim(2, 2))
  // 3 teams into 2 groups -> smallest group has 1 team < 2
  match @moonleague.generate_group_stage(["A", "B", "C"], cfg2) {
    Err(@moonleague.LeagueError::InvalidGroupConfig(_)) => ()
    _ => abort("Expected InvalidGroupConfig for 3 teams in 2 groups")
  }
  // 5 teams into 2 groups, advance 3 -> smallest group has 2 < 3
  let cfg_adv3 = gs_unwrap(
    @moonleague.GroupStageConfig::default_single_elim(2, 3),
  )
  match @moonleague.generate_group_stage(["A", "B", "C", "D", "E"], cfg_adv3) {
    Err(@moonleague.LeagueError::InvalidGroupConfig(_)) => ()
    _ => abort("Expected InvalidGroupConfig when advance > min_group_size")
  }
  // Duplicate team rejected
  assert_eq(
    @moonleague.generate_group_stage(["A", "B", "C", "A"], cfg2),
    Err(@moonleague.LeagueError::DuplicateTeamName("A")),
  )

  // 8 teams into 2 groups: snake seeding -> A: [S1, S4, S5, S8], B: [S2, S3, S6, S7]
  let t8 = gs_unwrap(@moonleague.generate_group_stage(gs_make_teams(8), cfg2))
  assert_eq(t8.group_count(), 2)
  let ga = t8.get_group(1).unwrap()
  let gb = t8.get_group(2).unwrap()
  assert_eq(ga.name, "Group A")
  assert_eq(gb.name, "Group B")
  assert_eq(t8.get_group(3), None)
  let ga_names = ga.schedule.teams.map(fn(x) { x.name })
  let gb_names = gb.schedule.teams.map(fn(x) { x.name })
  assert_eq(ga_names, ["Seed1", "Seed4", "Seed5", "Seed8"])
  assert_eq(gb_names, ["Seed2", "Seed3", "Seed6", "Seed7"])

  // 12 teams into 4 groups: snake seeding across 3 rows
  let cfg4 = gs_unwrap(@moonleague.GroupStageConfig::default_single_elim(4, 2))
  let t12 = gs_unwrap(@moonleague.generate_group_stage(gs_make_teams(12), cfg4))
  assert_eq(t12.group_count(), 4)
  assert_eq(t12.get_group(1).unwrap().schedule.teams.map(fn(x) { x.name }), [
    "Seed1", "Seed8", "Seed9",
  ])
  assert_eq(t12.get_group(2).unwrap().schedule.teams.map(fn(x) { x.name }), [
    "Seed2", "Seed7", "Seed10",
  ])
  assert_eq(t12.get_group(3).unwrap().schedule.teams.map(fn(x) { x.name }), [
    "Seed3", "Seed6", "Seed11",
  ])
  assert_eq(t12.get_group(4).unwrap().schedule.teams.map(fn(x) { x.name }), [
    "Seed4", "Seed5", "Seed12",
  ])
}

///|
test "group stage lifecycle error guards and forfeit handling" {
  let cfg = gs_unwrap(@moonleague.GroupStageConfig::default_single_elim(2, 2))
  let mut t = gs_unwrap(
    @moonleague.generate_group_stage(
      ["T1", "GenG", "BLG", "G2", "TL", "FLY"],
      cfg,
    ),
  )

  // Unknown group index rejected
  assert_eq(
    t.record_group_result(0, 1, 2, 0),
    Err(@moonleague.LeagueError::UnknownGroupIndex(0)),
  )
  assert_eq(
    t.record_group_forfeit(3, 1, "T1"),
    Err(@moonleague.LeagueError::UnknownGroupIndex(3)),
  )
  assert_eq(
    t.group_standings(99),
    Err(@moonleague.LeagueError::UnknownGroupIndex(99)),
  )

  // Playoffs not started yet
  assert_eq(
    t.record_playoff_result(1, 2, 0),
    Err(@moonleague.LeagueError::PlayoffsNotStarted),
  )
  assert_eq(
    t.record_playoff_forfeit(1, "T1"),
    Err(@moonleague.LeagueError::PlayoffsNotStarted),
  )
  assert_eq(t.champion(), None)
  assert_eq(t.runner_up(), None)
  assert_eq(t.is_complete(), false)
  assert_eq(t.is_group_stage_complete(), false)
  assert_eq(t.to_playoff_svg(), None)

  // Cannot advance before groups complete
  assert_eq(
    t.advance_to_playoffs(),
    Err(@moonleague.LeagueError::GroupStageIncomplete(1)),
  )

  // Complete Group 1 (with 1 forfeit + 2 normal results)
  let g1_ms = t.get_group(1).unwrap().schedule.all_matches()
  t = gs_unwrap(t.record_group_forfeit(1, g1_ms[0].id, g1_ms[0].home))
  for i = 1; i < g1_ms.length(); i = i + 1 {
    t = gs_unwrap(t.record_group_result(1, g1_ms[i].id, 2, 0))
  }
  assert_eq(t.get_group(1).unwrap().is_complete(), true)
  // Group 2 still incomplete -> GroupStageIncomplete(2)
  assert_eq(
    t.advance_to_playoffs(),
    Err(@moonleague.LeagueError::GroupStageIncomplete(2)),
  )

  // Complete Group 2
  let g2_ms = t.get_group(2).unwrap().schedule.all_matches()
  for i = 0; i < g2_ms.length(); i = i + 1 {
    t = gs_unwrap(t.record_group_result(2, g2_ms[i].id, 2, 1))
  }
  assert_eq(t.is_group_stage_complete(), true)

  // Advance to playoffs
  t = gs_unwrap(t.advance_to_playoffs())
  assert_eq(t.playoff_seeds.length(), 4)

  // Group mutations and double advance are now rejected
  assert_eq(
    t.record_group_result(1, g1_ms[0].id, 2, 0),
    Err(@moonleague.LeagueError::PlayoffsAlreadyStarted),
  )
  assert_eq(
    t.record_group_forfeit(1, g1_ms[0].id, g1_ms[0].home),
    Err(@moonleague.LeagueError::PlayoffsAlreadyStarted),
  )
  assert_eq(
    t.advance_to_playoffs(),
    Err(@moonleague.LeagueError::PlayoffsAlreadyStarted),
  )

  // Finish playoffs using a forfeit in SF1, normal win in SF2 and BO5 Final
  let b = match t.playoffs {
    Some(@moonleague.PlayoffBracket::Single(sb)) => sb
    _ => abort("Expected Single playoff bracket")
  }
  let sf1 = b.get_match(1).unwrap()
  t = gs_unwrap(t.record_playoff_forfeit(1, sf1.home.unwrap()))
  t = gs_unwrap(t.record_playoff_result(2, 2, 1))
  t = gs_unwrap(t.record_playoff_result(3, 3, 1))
  assert_eq(t.is_complete(), true)
  assert_eq(t.champion() != None, true)
  assert_eq(t.runner_up() != None, true)
  assert_eq(t.champion() != t.runner_up(), true)
}

///|
test "4 groups x 4 teams cross-group seeding places every group's top 2 in opposite bracket halves" {
  let cfg = gs_unwrap(@moonleague.GroupStageConfig::default_single_elim(4, 2))
  let mut t = gs_unwrap(
    @moonleague.generate_group_stage(gs_make_teams(16), cfg),
  )

  // Complete all 4 groups deterministically (higher team index wins 2-0 or 2-1)
  for g = 1; g <= 4; g = g + 1 {
    let ms = t.get_group(g).unwrap().schedule.all_matches()
    for i = 0; i < ms.length(); i = i + 1 {
      let score_away : Int32 = if (g + i) % 2 == 0 { 0 } else { 1 }
      t = gs_unwrap(t.record_group_result(g, ms[i].id, 2, score_away))
    }
  }

  let standings = gs_unwrap(t.all_group_standings())
  t = gs_unwrap(t.advance_to_playoffs())
  assert_eq(t.playoff_seeds.length(), 8)

  // Verify tier monotonicity: seeds 0..3 are all group 1st-place teams,
  // seeds 4..7 are all group 2nd-place teams.
  let winners_set : Map[String, Bool] = Map([])
  let runners_set : Map[String, Bool] = Map([])
  for g = 0; g < 4; g = g + 1 {
    winners_set[standings[g][0].team] = true
    runners_set[standings[g][1].team] = true
  }
  for i = 0; i < 4; i = i + 1 {
    assert_eq(winners_set.contains(t.playoff_seeds[i]), true)
    assert_eq(runners_set.contains(t.playoff_seeds[4 + i]), true)
  }

  // Inspect Single-Elimination R1 matches (4 QF matches):
  // Top half = QF1 (M1) & QF2 (M2); Bottom half = QF3 (M3) & QF4 (M4).
  // Every group's 1st and 2nd place teams MUST be in opposite halves!
  let group_of = gs_team_group_map(t)
  let bracket = match t.playoffs {
    Some(@moonleague.PlayoffBracket::Single(b)) => b
    _ => abort("Expected Single-Elimination playoffs")
  }
  let r1 = bracket.matches_in_round(1)
  assert_eq(r1.length(), 4)
  let top_half_groups : Map[Int32, Int32] = Map([])
  let bot_half_groups : Map[Int32, Int32] = Map([])
  for i = 0; i < 4; i = i + 1 {
    let h = r1[i].home.unwrap()
    let a = r1[i].away.unwrap()
    let gh = group_of[h]
    let ga = group_of[a]
    // Zero Round 1 same-group matchups
    assert_eq(gh != ga, true)
    if i < 2 {
      top_half_groups[gh] = top_half_groups.get(gh).unwrap_or(0) + 1
      top_half_groups[ga] = top_half_groups.get(ga).unwrap_or(0) + 1
    } else {
      bot_half_groups[gh] = bot_half_groups.get(gh).unwrap_or(0) + 1
      bot_half_groups[ga] = bot_half_groups.get(ga).unwrap_or(0) + 1
    }
  }
  // Each of groups 1..4 has exactly 1 team in top half and 1 team in bottom half!
  for g = 1; g <= 4; g = g + 1 {
    assert_eq(top_half_groups[g], 1)
    assert_eq(bot_half_groups[g], 1)
  }

  // Play playoffs to completion and verify Markdown + JSON round-trip
  let mut cur = t
  while !cur.is_complete() {
    let playable = match cur.playoffs {
      Some(@moonleague.PlayoffBracket::Single(b)) => b.playable_matches()
      _ => abort("Expected Single playoffs")
    }
    let m = playable[0]
    let wins_needed = m.format.wins_needed()
    cur = gs_unwrap(cur.record_playoff_result(m.id, wins_needed, 1))
  }
  assert_eq(cur.is_complete(), true)

  let md = cur.to_markdown()
  assert_eq(md.contains("Group A"), true)
  assert_eq(md.contains("Group D"), true)
  assert_eq(md.contains("Playoff Seeding"), true)
  assert_eq(md.contains(cur.champion().unwrap()), true)

  let encoded = cur.to_json_string(indent=2)
  let decoded = gs_unwrap(@moonleague.decode_group_stage_json(encoded))
  assert_eq(decoded, cur)
}

///|
test "3 groups x 3 teams double-leg into 6-team Double-Elimination with Grand Final Reset" {
  let cfg = gs_unwrap(
    @moonleague.GroupStageConfig::new(
      3,
      2,
      @moonleague.SeriesFormat::bo1(),
      true,
      @moonleague.StandingsConfig::default(),
      @moonleague.PlayoffFormat::DoubleElimination(true),
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ),
  )
  let mut t = gs_unwrap(@moonleague.generate_group_stage(gs_make_teams(9), cfg))
  // Verify double-leg groups each have 6 matches (3 teams * 2 legs)
  for g = 1; g <= 3; g = g + 1 {
    assert_eq(t.get_group(g).unwrap().schedule.total_matches(), 6)
  }
  // Pre-playoff JSON round-trip
  let pre_json = t.to_json_string()
  assert_eq(gs_unwrap(@moonleague.decode_group_stage_json(pre_json)), t)

  // Play all group matches
  for g = 1; g <= 3; g = g + 1 {
    let ms = t.get_group(g).unwrap().schedule.all_matches()
    for i = 0; i < ms.length(); i = i + 1 {
      let (hs, as_) : (Int32, Int32) = if i % 3 == 0 { (0, 1) } else { (1, 0) }
      t = gs_unwrap(t.record_group_result(g, ms[i].id, hs, as_))
    }
  }
  t = gs_unwrap(t.advance_to_playoffs())
  assert_eq(t.playoff_seeds.length(), 6)

  // Verify WB R1 has zero same-group matchups among non-BYE real matches
  let group_of = gs_team_group_map(t)
  match t.playoffs {
    Some(@moonleague.PlayoffBracket::Double(de)) => {
      let wb_r1 = de.matches_in_round(@moonleague.BracketSide::Winners, 1)
      for i = 0; i < wb_r1.length(); i = i + 1 {
        match (wb_r1[i].home, wb_r1[i].away) {
          (@moonleague.BracketSlot::Team(h), @moonleague.BracketSlot::Team(a)) =>
            assert_eq(group_of[h] != group_of[a], true)
          _ => ()
        }
      }
    }
    _ => abort("Expected Double-Elimination playoffs")
  }

  // Play out Double-Elimination and force a Grand Final Reset!
  while !t.is_complete() {
    let de = match t.playoffs {
      Some(@moonleague.PlayoffBracket::Double(b)) => b
      _ => abort("Expected Double playoffs")
    }
    let m = de.playable_matches()[0]
    let (hs, as_) : (Int32, Int32) = match m.side {
      @moonleague.BracketSide::GrandFinal => (1, 3)
      @moonleague.BracketSide::GrandFinalReset => (2, 3)
      _ => (2, 1)
    }
    t = gs_unwrap(t.record_playoff_result(m.id, hs, as_))
  }

  let final_de = match t.playoffs {
    Some(@moonleague.PlayoffBracket::Double(b)) => b
    _ => abort("Expected Double playoffs")
  }
  assert_eq(final_de.is_reset_triggered(), true)
  assert_eq(t.champion(), final_de.champion())
  assert_eq(t.runner_up(), final_de.runner_up())

  // Full JSON round-trip & Markdown render check
  let json = t.to_json_string()
  assert_eq(gs_unwrap(@moonleague.decode_group_stage_json(json)), t)
  let md = t.to_markdown()
  assert_eq(md.contains("Double-Elimination"), true)
  assert_eq(md.contains("Double Round-Robin"), true)
}

///|
test "deterministic randomized invariant stress across multi-stage topologies" {
  let configs : Array[(Int32, Int32, Int32, Bool)] = [
    (8, 2, 2, false),
    (12, 4, 2, false),
    (16, 4, 2, false),
    (7, 2, 2, true),
    (10, 3, 2, true),
    (12, 3, 2, true),
  ]
  let mut rng : Int32 = 20260401
  for c = 0; c < configs.length(); c = c + 1 {
    let (n_teams, g_count, adv, use_de) = configs[c]
    let cfg = if use_de {
      gs_unwrap(
        @moonleague.GroupStageConfig::default_double_elim(g_count, adv, true),
      )
    } else {
      gs_unwrap(@moonleague.GroupStageConfig::default_single_elim(g_count, adv))
    }
    let mut t = gs_unwrap(
      @moonleague.generate_group_stage(gs_make_teams(n_teams), cfg),
    )

    // Randomly play all group matches
    for g = 1; g <= g_count; g = g + 1 {
      let ms = t.get_group(g).unwrap().schedule.all_matches()
      for i = 0; i < ms.length(); i = i + 1 {
        rng = gs_lcg_next(rng)
        let home_wins = rng % 2 == 0
        rng = gs_lcg_next(rng)
        let loser_games : Int32 = rng % 2
        let (hs, as_) = if home_wins {
          (2, loser_games)
        } else {
          (loser_games, 2)
        }
        t = gs_unwrap(t.record_group_result(g, ms[i].id, hs, as_))
      }
    }

    let standings = gs_unwrap(t.all_group_standings())
    t = gs_unwrap(t.advance_to_playoffs())
    assert_eq(t.playoff_seeds.length(), g_count * adv)

    // Invariant 1: all group winners occupy top G seeds
    let g1_winners : Map[String, Bool] = Map([])
    for g = 0; g < g_count; g = g + 1 {
      g1_winners[standings[g][0].team] = true
    }
    for i = 0; i < g_count; i = i + 1 {
      assert_eq(g1_winners.contains(t.playoff_seeds[i]), true)
    }

    // Invariant 2: zero Round 1 same-group clashes for A=2, G>=2
    let group_of = gs_team_group_map(t)
    match t.playoffs {
      Some(@moonleague.PlayoffBracket::Single(b)) => {
        let r1 = b.matches_in_round(1)
        for i = 0; i < r1.length(); i = i + 1 {
          match (r1[i].home, r1[i].away) {
            (Some(h), Some(a)) => assert_eq(group_of[h] != group_of[a], true)
            _ => ()
          }
        }
      }
      Some(@moonleague.PlayoffBracket::Double(b)) => {
        let r1 = b.matches_in_round(@moonleague.BracketSide::Winners, 1)
        for i = 0; i < r1.length(); i = i + 1 {
          match (r1[i].home, r1[i].away) {
            (@moonleague.BracketSlot::Team(h), @moonleague.BracketSlot::Team(a)) =>
              assert_eq(group_of[h] != group_of[a], true)
            _ => ()
          }
        }
      }
      None => abort("Expected playoffs after advance_to_playoffs")
    }

    // Play playoffs to completion
    while !t.is_complete() {
      rng = gs_lcg_next(rng)
      let home_wins = rng % 2 == 0
      match t.playoffs {
        Some(@moonleague.PlayoffBracket::Single(b)) => {
          let m = b.playable_matches()[0]
          let w = m.format.wins_needed()
          let (hs, as_) = if home_wins { (w, 0) } else { (0, w) }
          t = gs_unwrap(t.record_playoff_result(m.id, hs, as_))
        }
        Some(@moonleague.PlayoffBracket::Double(b)) => {
          let m = b.playable_matches()[0]
          let w = m.format.wins_needed()
          let (hs, as_) = if home_wins { (w, 1) } else { (1, w) }
          t = gs_unwrap(t.record_playoff_result(m.id, hs, as_))
        }
        None => abort("Unreachable")
      }
    }

    // Invariant 3: champion & runner-up are distinct qualified teams
    let champ = t.champion().unwrap()
    let ru = t.runner_up().unwrap()
    assert_eq(champ != ru, true)
    assert_eq(t.playoff_seeds.contains(champ), true)
    assert_eq(t.playoff_seeds.contains(ru), true)

    // Invariant 4: JSON round-trip preserves exact equality
    let j = t.to_json_string()
    assert_eq(gs_unwrap(@moonleague.decode_group_stage_json(j)), t)
  }
}

///|
test "group stage JSON codec round-trips config and rejects tampered payloads" {
  let cfg_single = gs_unwrap(
    @moonleague.GroupStageConfig::default_single_elim(4, 2),
  )
  let cfg_double = gs_unwrap(
    @moonleague.GroupStageConfig::default_double_elim(2, 2, false),
  )
  assert_eq(
    @moonleague.decode_group_stage_config_json(cfg_single.to_json_string()),
    Ok(cfg_single),
  )
  assert_eq(
    @moonleague.decode_group_stage_config_json(
      cfg_double.to_json_string(indent=2),
    ),
    Ok(cfg_double),
  )

  // Reject wrong kind
  match
    @moonleague.decode_group_stage_config_json(
      "{\"schema_version\":1,\"kind\":\"wrong\"}",
    ) {
    Err(@moonleague.LeagueError::InvalidSchema(_, _)) => ()
    _ => abort("Expected InvalidSchema for wrong kind")
  }

  // Build a completed 2x3 tournament and test tampered variants
  let cfg = gs_unwrap(@moonleague.GroupStageConfig::default_single_elim(2, 2))
  let mut t = gs_unwrap(
    @moonleague.generate_group_stage(["A", "B", "C", "D", "E", "F"], cfg),
  )
  let pre_json = t.to_json_string()

  // Tamper 1: non-empty playoff_seeds while playoffs is null
  let tampered_seeds_null = pre_json.replace(
    old="\"playoff_seeds\":[]",
    new="\"playoff_seeds\":[\"A\",\"B\"]",
  )
  match @moonleague.decode_group_stage_json(tampered_seeds_null) {
    Err(@moonleague.LeagueError::InvalidSchema(path, _)) =>
      assert_eq(path, "$.playoff_seeds")
    _ => abort("Expected InvalidSchema for seeds with null playoffs")
  }

  // Tamper 2: wrong group index (0 instead of 1)
  let tampered_idx = pre_json.replace(
    old="\"index\":1,\"name\":\"Group A\"",
    new="\"index\":0,\"name\":\"Group A\"",
  )
  match @moonleague.decode_group_stage_json(tampered_idx) {
    Err(@moonleague.LeagueError::InvalidSchema(path, _)) =>
      assert_eq(path, "$.groups[0].index")
    _ => abort("Expected InvalidSchema for 0-based group index")
  }

  // Finish groups & advance to playoffs
  for g = 1; g <= 2; g = g + 1 {
    let ms = t.get_group(g).unwrap().schedule.all_matches()
    for i = 0; i < ms.length(); i = i + 1 {
      t = gs_unwrap(t.record_group_result(g, ms[i].id, 2, 0))
    }
  }
  t = gs_unwrap(t.advance_to_playoffs())
  let post_json = t.to_json_string()
  assert_eq(@moonleague.decode_group_stage_json(post_json), Ok(t))

  // Tamper 3: swap playoff_seeds order so it mismatches deterministic seeding
  let s0 = t.playoff_seeds[0]
  let s1 = t.playoff_seeds[1]
  let tampered_order = post_json.replace(
    old="\"playoff_seeds\":[\"\{s0}\",\"\{s1}\"",
    new="\"playoff_seeds\":[\"\{s1}\",\"\{s0}\"",
  )
  match @moonleague.decode_group_stage_json(tampered_order) {
    Err(@moonleague.LeagueError::InvalidSchema(path, _)) =>
      assert_eq(path, "$.playoff_seeds")
    _ => abort("Expected InvalidSchema for tampered playoff_seeds")
  }

  // Tamper 4: mismatch playoffs.type vs config.playoff_format
  let tampered_ptype = post_json.replace(
    old="\"playoffs\":{\"type\":\"Single\"",
    new="\"playoffs\":{\"type\":\"Double\"",
  )
  match @moonleague.decode_group_stage_json(tampered_ptype) {
    Err(@moonleague.LeagueError::InvalidSchema(path, _)) =>
      assert_eq(path, "$.playoffs.type")
    _ => abort("Expected InvalidSchema for mismatched playoff type")
  }
}
