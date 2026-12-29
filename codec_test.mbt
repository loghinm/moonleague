///|
test "StandingsConfig JSON round-trip (compact and indented) and boundary errors" {
  let cfg : @moonleague.StandingsConfig = {
    win_points: 3,
    loss_points: 0,
    forfeit_loss_points: -2,
    tiebreakers: [
      MatchPoints,
      HeadToHead,
      GameDiff,
      GamesWon,
      MatchWins,
      NameAsc,
    ],
  }
  let compact = cfg.to_json_string()
  let pretty = @moonleague.encode_standings_config_json(cfg, indent=2)
  assert_eq(pretty.contains("\n"), true)
  assert_eq(compact, @moonleague.encode_standings_config_json(cfg))

  match @moonleague.decode_standings_config_json(compact) {
    Ok(decoded) => assert_eq(decoded, cfg)
    Err(err) => abort("unexpected decode error: " + err.message())
  }
  match @moonleague.decode_standings_config_json(pretty) {
    Ok(decoded) => assert_eq(decoded, cfg)
    Err(err) => abort("unexpected pretty decode error: " + err.message())
  }

  // Malformed JSON
  assert_true(
    @moonleague.decode_standings_config_json("{not json") is Err(InvalidJson(_)),
  )
  // Duplicate keys rejected
  assert_true(
    @moonleague.decode_standings_config_json(
      "{\"schema_version\":1,\"schema_version\":1,\"kind\":\"standings_config\",\"win_points\":3,\"loss_points\":0,\"forfeit_loss_points\":-1,\"tiebreakers\":[]}",
    )
    is Err(InvalidJson(_)),
  )
  // Unsupported schema version
  assert_true(
    @moonleague.decode_standings_config_json(
      "{\"schema_version\":99,\"kind\":\"standings_config\",\"win_points\":3,\"loss_points\":0,\"forfeit_loss_points\":-1,\"tiebreakers\":[]}",
    )
    is Err(InvalidSchema("$.schema_version", _)),
  )
  // Wrong kind
  assert_true(
    @moonleague.decode_standings_config_json(
      "{\"schema_version\":1,\"kind\":\"standings\",\"win_points\":3,\"loss_points\":0,\"forfeit_loss_points\":-1,\"tiebreakers\":[]}",
    )
    is Err(InvalidSchema("$.kind", _)),
  )
  // Unknown tiebreaker
  assert_true(
    @moonleague.decode_standings_config_json(
      "{\"schema_version\":1,\"kind\":\"standings_config\",\"win_points\":3,\"loss_points\":0,\"forfeit_loss_points\":-1,\"tiebreakers\":[\"CoinFlip\"]}",
    )
    is Err(InvalidSchema("$.tiebreakers[0]", _)),
  )
  // Missing required field
  assert_true(
    @moonleague.decode_standings_config_json(
      "{\"schema_version\":1,\"kind\":\"standings_config\",\"win_points\":3,\"loss_points\":0,\"tiebreakers\":[]}",
    )
    is Err(InvalidSchema("$.forfeit_loss_points", _)),
  )
  // Non-integer float rejected for Int32 field
  assert_true(
    @moonleague.decode_standings_config_json(
      "{\"schema_version\":1,\"kind\":\"standings_config\",\"win_points\":3.5,\"loss_points\":0,\"forfeit_loss_points\":-1,\"tiebreakers\":[]}",
    )
    is Err(InvalidSchema("$.win_points", _)),
  )
}

///|
test "Standings JSON round-trip and invariant validation" {
  // Empty rows round-trip
  let empty_json = @moonleague.encode_standings_json([])
  match @moonleague.decode_standings_json(empty_json) {
    Ok(rows) => assert_eq(rows.length(), 0)
    Err(err) => abort("unexpected empty standings error: " + err.message())
  }

  let rows : Array[@moonleague.StandingRow] = [
    {
      rank: 1,
      team: "T1 \"Alpha\" \\ 战队",
      played: 2,
      wins: 2,
      losses: 0,
      forfeit_losses: 0,
      points: 6,
      games_won: 4,
      games_lost: 1,
      game_diff: 3,
    },
    {
      rank: 2,
      team: "GenG",
      played: 2,
      wins: 0,
      losses: 2,
      forfeit_losses: 1,
      points: -1,
      games_won: 1,
      games_lost: 4,
      game_diff: -3,
    },
  ]
  let encoded = @moonleague.encode_standings_json(rows, indent=2)
  match @moonleague.decode_standings_json(encoded) {
    Ok(decoded) => assert_eq(decoded, rows)
    Err(err) => abort("unexpected standings decode error: " + err.message())
  }

  // played != wins + losses
  assert_true(
    @moonleague.decode_standings_json(
      "{\"schema_version\":1,\"kind\":\"standings\",\"rows\":[{\"rank\":1,\"team\":\"A\",\"played\":3,\"wins\":1,\"losses\":1,\"forfeit_losses\":0,\"points\":3,\"games_won\":2,\"games_lost\":2,\"game_diff\":0}]}",
    )
    is Err(InvalidSchema("$.rows[0].played", _)),
  )
  // forfeit_losses > losses
  assert_true(
    @moonleague.decode_standings_json(
      "{\"schema_version\":1,\"kind\":\"standings\",\"rows\":[{\"rank\":1,\"team\":\"A\",\"played\":1,\"wins\":0,\"losses\":1,\"forfeit_losses\":2,\"points\":-2,\"games_won\":0,\"games_lost\":2,\"game_diff\":-2}]}",
    )
    is Err(InvalidSchema("$.rows[0].forfeit_losses", _)),
  )
  // game_diff != games_won - games_lost
  assert_true(
    @moonleague.decode_standings_json(
      "{\"schema_version\":1,\"kind\":\"standings\",\"rows\":[{\"rank\":1,\"team\":\"A\",\"played\":1,\"wins\":1,\"losses\":0,\"forfeit_losses\":0,\"points\":3,\"games_won\":2,\"games_lost\":0,\"game_diff\":1}]}",
    )
    is Err(InvalidSchema("$.rows[0].game_diff", _)),
  )
  // Duplicate team name
  assert_true(
    @moonleague.decode_standings_json(
      "{\"schema_version\":1,\"kind\":\"standings\",\"rows\":[{\"rank\":1,\"team\":\"A\",\"played\":0,\"wins\":0,\"losses\":0,\"forfeit_losses\":0,\"points\":0,\"games_won\":0,\"games_lost\":0,\"game_diff\":0},{\"rank\":2,\"team\":\"A\",\"played\":0,\"wins\":0,\"losses\":0,\"forfeit_losses\":0,\"points\":0,\"games_won\":0,\"games_lost\":0,\"game_diff\":0}]}",
    )
    is Err(DuplicateTeamName("A")),
  )
  // Leading/trailing whitespace rejected
  assert_true(
    @moonleague.decode_standings_json(
      "{\"schema_version\":1,\"kind\":\"standings\",\"rows\":[{\"rank\":1,\"team\":\" A \",\"played\":0,\"wins\":0,\"losses\":0,\"forfeit_losses\":0,\"points\":0,\"games_won\":0,\"games_lost\":0,\"game_diff\":0}]}",
    )
    is Err(InvalidSchema("$.rows[0].team", _)),
  )
}

///|
test "RoundRobinSchedule JSON round-trip preserves BYE, Completed, Forfeit, and Pending state" {
  let s0 = match
    @moonleague.generate_round_robin(
      ["T1", "GenG", "BLG"],
      @moonleague.SeriesFormat::bo3(),
      true,
    ) {
    Ok(s) => s
    Err(err) => abort("valid 3-team double-leg: " + err.message())
  }
  let m1 = s0.rounds[0].matches[0]
  let m2 = s0.rounds[1].matches[0]
  let s1 = match s0.record_result(m1.id, 2, 1) {
    Ok(s) => s
    Err(err) => abort("valid result: " + err.message())
  }
  let s2 = match s1.record_forfeit(m2.id, m2.away) {
    Ok(s) => s
    Err(err) => abort("valid forfeit: " + err.message())
  }

  let encoded = s2.to_json_string(indent=2)
  let decoded = match @moonleague.decode_round_robin_json(encoded) {
    Ok(s) => s
    Err(err) => abort("round-trip decode failed: " + err.message())
  }
  assert_eq(decoded, s2)
  // Re-encoding yields identical compact JSON
  assert_eq(decoded.to_json_string(), s2.to_json_string())

  // Decoded schedule remains fully functional for standings and further updates
  let st_orig = match s2.standings(@moonleague.StandingsConfig::default()) {
    Ok(r) => r
    Err(err) => abort(err.message())
  }
  let st_dec = match decoded.standings(@moonleague.StandingsConfig::default()) {
    Ok(r) => r
    Err(err) => abort(err.message())
  }
  assert_eq(st_dec, st_orig)
}

///|
test "RoundRobinSchedule JSON decode rejects malformed scores, conflicts, and schema tampering" {
  // Invalid BO format (even BO2)
  assert_true(
    @moonleague.decode_round_robin_json(
      "{\"schema_version\":1,\"kind\":\"round_robin_schedule\",\"teams\":[{\"id\":1,\"name\":\"A\"},{\"id\":2,\"name\":\"B\"}],\"format\":{\"best_of\":2},\"double_leg\":false,\"rounds\":[]}",
    )
    is Err(InvalidBestOf(2)),
  )

  // Invalid score (3:0 in BO3)
  assert_true(
    @moonleague.decode_round_robin_json(
      "{\"schema_version\":1,\"kind\":\"round_robin_schedule\",\"teams\":[{\"id\":1,\"name\":\"A\"},{\"id\":2,\"name\":\"B\"}],\"format\":{\"best_of\":3},\"double_leg\":false,\"rounds\":[{\"round\":1,\"leg\":1,\"bye_team\":null,\"matches\":[{\"id\":1,\"round\":1,\"leg\":1,\"home\":\"A\",\"away\":\"B\",\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Completed\",\"home_score\":3,\"away_score\":0}}]}]}",
    )
    is Err(ScoreExceedsTarget(3, 0, 2)),
  )

  // Self match
  assert_true(
    @moonleague.decode_round_robin_json(
      "{\"schema_version\":1,\"kind\":\"round_robin_schedule\",\"teams\":[{\"id\":1,\"name\":\"A\"},{\"id\":2,\"name\":\"B\"}],\"format\":{\"best_of\":3},\"double_leg\":false,\"rounds\":[{\"round\":1,\"leg\":1,\"bye_team\":null,\"matches\":[{\"id\":1,\"round\":1,\"leg\":1,\"home\":\"A\",\"away\":\"A\",\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Pending\"}}]}]}",
    )
    is Err(SelfMatchNotAllowed("A")),
  )

  // Team plays while also assigned BYE in same round
  assert_true(
    @moonleague.decode_round_robin_json(
      "{\"schema_version\":1,\"kind\":\"round_robin_schedule\",\"teams\":[{\"id\":1,\"name\":\"A\"},{\"id\":2,\"name\":\"B\"},{\"id\":3,\"name\":\"C\"}],\"format\":{\"best_of\":3},\"double_leg\":false,\"rounds\":[{\"round\":1,\"leg\":1,\"bye_team\":\"A\",\"matches\":[{\"id\":1,\"round\":1,\"leg\":1,\"home\":\"A\",\"away\":\"B\",\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Pending\"}}]}]}",
    )
    is Err(InvalidSchema("$.rounds[0].matches[0].home", _)),
  )

  // Unknown team in match
  assert_true(
    @moonleague.decode_round_robin_json(
      "{\"schema_version\":1,\"kind\":\"round_robin_schedule\",\"teams\":[{\"id\":1,\"name\":\"A\"},{\"id\":2,\"name\":\"B\"}],\"format\":{\"best_of\":3},\"double_leg\":false,\"rounds\":[{\"round\":1,\"leg\":1,\"bye_team\":null,\"matches\":[{\"id\":1,\"round\":1,\"leg\":1,\"home\":\"A\",\"away\":\"Ghost\",\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Pending\"}}]}]}",
    )
    is Err(UnknownTeamInMatch("Ghost")),
  )

  // Leg 2 disallowed when double_leg == false
  assert_true(
    @moonleague.decode_round_robin_json(
      "{\"schema_version\":1,\"kind\":\"round_robin_schedule\",\"teams\":[{\"id\":1,\"name\":\"A\"},{\"id\":2,\"name\":\"B\"}],\"format\":{\"best_of\":3},\"double_leg\":false,\"rounds\":[{\"round\":1,\"leg\":2,\"bye_team\":null,\"matches\":[]}]}",
    )
    is Err(InvalidSchema("$.rounds[0].leg", _)),
  )
}

///|
test "SingleEliminationBracket JSON round-trip preserves BYEs, finals format, Forfeit, and continuation" {
  let b0 = match
    @moonleague.generate_single_elimination_with_finals(
      ["T1", "GenG", "BLG", "G2", "TL"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ) {
    Ok(b) => b
    Err(err) => abort("valid 5-team bracket: " + err.message())
  }
  // Standard 8-slot seed order [1,8, 4,5, 2,7, 3,6]: Match #2 is Seeds #4 vs #5 (G2 vs TL)
  let b1 = match b0.record_forfeit(2, "G2") {
    Ok(b) => b
    Err(err) => abort("valid R1 forfeit: " + err.message())
  }
  // Semifinal #5 (T1 vs G2)
  let b2 = match b1.record_result(5, 2, 1) {
    Ok(b) => b
    Err(err) => abort("valid SF1 result: " + err.message())
  }

  let encoded = b2.to_json_string(indent=2)
  let decoded = match @moonleague.decode_bracket_json(encoded) {
    Ok(b) => b
    Err(err) => abort("bracket decode failed: " + err.message())
  }
  assert_eq(decoded, b2)
  assert_eq(decoded.to_markdown(), b2.to_markdown())

  // Continue playing remaining matches on decoded bracket
  let b3 = match decoded.record_result(6, 0, 2) {
    Ok(b) => b
    Err(err) => abort("valid SF2 result: " + err.message())
  }
  let b4 = match b3.record_result(7, 3, 2) {
    Ok(b) => b
    Err(err) => abort("valid BO5 final: " + err.message())
  }
  assert_eq(b4.champion(), Some("T1"))
  assert_eq(b4.runner_up(), Some("BLG"))
}

///|
test "SingleEliminationBracket JSON decode rejects corrupted tree links, byes, and advancement mismatches" {
  // Valid 3-team bracket baseline (T1 BYE -> #3 home; #2 GenG vs BLG -> #3 away)
  let b0 = match
    @moonleague.generate_single_elimination(
      ["T1", "GenG", "BLG"],
      @moonleague.SeriesFormat::bo3(),
    ) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  let valid_json = b0.to_json_string()
  assert_true(@moonleague.decode_bracket_json(valid_json) is Ok(_))

  // 1. Wrong bracket_size for 3 teams (should be 4, not 8)
  assert_true(
    @moonleague.decode_bracket_json(
      "{\"schema_version\":1,\"kind\":\"single_elimination_bracket\",\"teams\":[{\"id\":1,\"name\":\"T1\"},{\"id\":2,\"name\":\"GenG\"},{\"id\":3,\"name\":\"BLG\"}],\"bracket_size\":8,\"total_rounds\":3,\"format\":{\"best_of\":3},\"finals_format\":{\"best_of\":3},\"matches\":[]}",
    )
    is Err(InvalidSchema("$.bracket_size", _)),
  )

  // 2. Round 1 Pending node with null away (unapplied BYE)
  assert_true(
    @moonleague.decode_bracket_json(
      "{\"schema_version\":1,\"kind\":\"single_elimination_bracket\",\"teams\":[{\"id\":1,\"name\":\"T1\"},{\"id\":2,\"name\":\"GenG\"},{\"id\":3,\"name\":\"BLG\"}],\"bracket_size\":4,\"total_rounds\":2,\"format\":{\"best_of\":3},\"finals_format\":{\"best_of\":3},\"matches\":[{\"id\":1,\"round\":1,\"position\":1,\"home\":\"T1\",\"away\":null,\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Pending\"},\"next_match_id\":3,\"next_is_home\":true},{\"id\":2,\"round\":1,\"position\":2,\"home\":\"GenG\",\"away\":\"BLG\",\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Pending\"},\"next_match_id\":3,\"next_is_home\":false},{\"id\":3,\"round\":2,\"position\":1,\"home\":null,\"away\":null,\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Pending\"},\"next_match_id\":null,\"next_is_home\":false}]}",
    )
    is Err(InvalidSchema("$.matches[0].status", _)),
  )

  // 3. Advancement mismatch: BYE winner T1 missing from downstream match #3 home slot
  assert_true(
    @moonleague.decode_bracket_json(
      "{\"schema_version\":1,\"kind\":\"single_elimination_bracket\",\"teams\":[{\"id\":1,\"name\":\"T1\"},{\"id\":2,\"name\":\"GenG\"},{\"id\":3,\"name\":\"BLG\"}],\"bracket_size\":4,\"total_rounds\":2,\"format\":{\"best_of\":3},\"finals_format\":{\"best_of\":3},\"matches\":[{\"id\":1,\"round\":1,\"position\":1,\"home\":\"T1\",\"away\":null,\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Bye\",\"winner\":\"T1\"},\"next_match_id\":3,\"next_is_home\":true},{\"id\":2,\"round\":1,\"position\":2,\"home\":\"GenG\",\"away\":\"BLG\",\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Pending\"},\"next_match_id\":3,\"next_is_home\":false},{\"id\":3,\"round\":2,\"position\":1,\"home\":null,\"away\":null,\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Pending\"},\"next_match_id\":null,\"next_is_home\":false}]}",
    )
    is Err(InvalidSchema("$.matches[0]", _)),
  )

  // 4. Advancement mismatch: Pending match #2 already populated downstream away slot
  assert_true(
    @moonleague.decode_bracket_json(
      "{\"schema_version\":1,\"kind\":\"single_elimination_bracket\",\"teams\":[{\"id\":1,\"name\":\"T1\"},{\"id\":2,\"name\":\"GenG\"},{\"id\":3,\"name\":\"BLG\"}],\"bracket_size\":4,\"total_rounds\":2,\"format\":{\"best_of\":3},\"finals_format\":{\"best_of\":3},\"matches\":[{\"id\":1,\"round\":1,\"position\":1,\"home\":\"T1\",\"away\":null,\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Bye\",\"winner\":\"T1\"},\"next_match_id\":3,\"next_is_home\":true},{\"id\":2,\"round\":1,\"position\":2,\"home\":\"GenG\",\"away\":\"BLG\",\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Pending\"},\"next_match_id\":3,\"next_is_home\":false},{\"id\":3,\"round\":2,\"position\":1,\"home\":\"T1\",\"away\":\"GenG\",\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Pending\"},\"next_match_id\":null,\"next_is_home\":false}]}",
    )
    is Err(InvalidSchema("$.matches[1]", _)),
  )

  // 5. Duplicate feeder into same target slot (both next_is_home: true)
  assert_true(
    @moonleague.decode_bracket_json(
      "{\"schema_version\":1,\"kind\":\"single_elimination_bracket\",\"teams\":[{\"id\":1,\"name\":\"T1\"},{\"id\":2,\"name\":\"GenG\"},{\"id\":3,\"name\":\"BLG\"}],\"bracket_size\":4,\"total_rounds\":2,\"format\":{\"best_of\":3},\"finals_format\":{\"best_of\":3},\"matches\":[{\"id\":1,\"round\":1,\"position\":1,\"home\":\"T1\",\"away\":null,\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Bye\",\"winner\":\"T1\"},\"next_match_id\":3,\"next_is_home\":true},{\"id\":2,\"round\":1,\"position\":2,\"home\":\"GenG\",\"away\":\"BLG\",\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Pending\"},\"next_match_id\":3,\"next_is_home\":true},{\"id\":3,\"round\":2,\"position\":1,\"home\":\"T1\",\"away\":null,\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Pending\"},\"next_match_id\":null,\"next_is_home\":false}]}",
    )
    is Err(InvalidSchema("$.matches[1].next_match_id", _)),
  )

  // 6. Bye status disallowed in round > 1
  assert_true(
    @moonleague.decode_bracket_json(
      "{\"schema_version\":1,\"kind\":\"single_elimination_bracket\",\"teams\":[{\"id\":1,\"name\":\"T1\"},{\"id\":2,\"name\":\"GenG\"},{\"id\":3,\"name\":\"BLG\"}],\"bracket_size\":4,\"total_rounds\":2,\"format\":{\"best_of\":3},\"finals_format\":{\"best_of\":3},\"matches\":[{\"id\":1,\"round\":1,\"position\":1,\"home\":\"T1\",\"away\":null,\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Bye\",\"winner\":\"T1\"},\"next_match_id\":3,\"next_is_home\":true},{\"id\":2,\"round\":1,\"position\":2,\"home\":\"GenG\",\"away\":\"BLG\",\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Pending\"},\"next_match_id\":3,\"next_is_home\":false},{\"id\":3,\"round\":2,\"position\":1,\"home\":\"T1\",\"away\":null,\"format\":{\"best_of\":3},\"status\":{\"kind\":\"Bye\",\"winner\":\"T1\"},\"next_match_id\":null,\"next_is_home\":false}]}",
    )
    is Err(InvalidSchema("$.matches[2].status", _)),
  )
}

///|
test "JSON codecs reject kind mismatch across all tournament decoders" {
  let rr = match
    @moonleague.generate_round_robin(
      ["A", "B"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ) {
    Ok(s) => s
    Err(err) => abort(err.message())
  }
  let rr_json = rr.to_json_string()
  assert_true(
    @moonleague.decode_bracket_json(rr_json) is Err(InvalidSchema("$.kind", _)),
  )
  assert_true(
    @moonleague.decode_double_elimination_json(rr_json)
    is Err(InvalidSchema("$.kind", _)),
  )
  assert_true(
    @moonleague.decode_swiss_tournament_json(rr_json)
    is Err(InvalidSchema("$.kind", _)),
  )
  assert_true(
    @moonleague.decode_group_stage_json(rr_json)
    is Err(InvalidSchema("$.kind", _)),
  )
}

///|
test "Swiss and GroupStage JSON round-trip preserve CJK, quotes, and special characters" {
  let teams = ["星辰 \"Alpha\"", "极光\\Pro", "Team, Semi;1", "Delta 🏆"]
  let sw = match
    @moonleague.generate_swiss(
      teams,
      2,
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SwissConfig::default(),
    ) {
    Ok(s) => s
    Err(err) => abort(err.message())
  }
  let sw_json = sw.to_json_string(indent=2)
  assert_eq(@moonleague.decode_swiss_tournament_json(sw_json), Ok(sw))

  let cfg = match @moonleague.GroupStageConfig::default_single_elim(2, 1) {
    Ok(c) => c
    Err(err) => abort(err.message())
  }
  let gs = match @moonleague.generate_group_stage(teams, cfg) {
    Ok(t) => t
    Err(err) => abort(err.message())
  }
  let gs_json = gs.to_json_string(indent=2)
  assert_eq(@moonleague.decode_group_stage_json(gs_json), Ok(gs))
}

///|
test "DoubleElimination JSON decode rejects non-integer scores and duplicate keys" {
  let de = match
    @moonleague.generate_double_elimination(
      ["A", "B", "C", "D"],
      @moonleague.SeriesFormat::bo3(),
    ) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  assert_eq(
    @moonleague.decode_double_elimination_json(de.to_json_string()),
    Ok(de),
  )
  assert_true(
    @moonleague.decode_double_elimination_json(
      "{\"schema_version\":1,\"schema_version\":1,\"kind\":\"double_elimination_bracket\"}",
    )
    is Err(InvalidJson(_)),
  )
  assert_true(
    @moonleague.decode_double_elimination_json(
      "{\"schema_version\":1.5,\"kind\":\"double_elimination_bracket\"}",
    )
    is Err(InvalidSchema("$.schema_version", _)),
  )
}
