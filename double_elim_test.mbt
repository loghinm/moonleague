///|
fn de_lcg_next(state : Int32) -> Int32 {
  let next = (state * 1103515245 + 12345) & 0x7fffffff
  if next == 0 {
    1
  } else {
    next
  }
}

///|
fn de_make_teams(n : Int32) -> Array[String] {
  let out : Array[String] = []
  for i = 1; i <= n; i = i + 1 {
    out.push("Seed\{i}")
  }
  out
}

///|
test "double elimination validates inputs and boundary errors" {
  assert_eq(
    @moonleague.generate_double_elimination(
      ["Solo"],
      @moonleague.SeriesFormat::bo3(),
    ),
    Err(@moonleague.LeagueError::NotEnoughTeams(1)),
  )
  assert_eq(
    @moonleague.generate_double_elimination(
      ["T1", "T1"],
      @moonleague.SeriesFormat::bo3(),
    ),
    Err(@moonleague.LeagueError::DuplicateTeamName("T1")),
  )
  assert_eq(
    @moonleague.generate_double_elimination(["T1", "GenG"], @moonleague.SeriesFormat::{
      best_of: 2,
    }),
    Err(@moonleague.LeagueError::InvalidBestOf(2)),
  )
  assert_eq(
    @moonleague.generate_double_elimination_with_options(
      ["T1", "GenG"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::{ best_of: 4, },
      true,
    ),
    Err(@moonleague.LeagueError::InvalidBestOf(4)),
  )

  let b0 = match
    @moonleague.generate_double_elimination(
      ["T1", "GenG", "BLG", "G2"],
      @moonleague.SeriesFormat::bo3(),
    ) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  assert_eq(
    b0.record_result(999, 2, 0),
    Err(@moonleague.LeagueError::UnknownMatchId(999)),
  )
  // WB Final (#3) is not ready yet
  assert_eq(
    b0.record_result(3, 2, 0),
    Err(@moonleague.LeagueError::BracketMatchNotReady(3)),
  )
  // Invalid BO3 score
  assert_eq(
    b0.record_result(1, 3, 0),
    Err(@moonleague.LeagueError::ScoreExceedsTarget(3, 0, 2)),
  )
  // Unknown forfeit winner
  assert_eq(
    b0.record_forfeit(1, "Ghost"),
    Err(@moonleague.LeagueError::UnknownTeamInMatch("Ghost")),
  )

  // Immutability and double-record rejection
  let b1 = match b0.record_result(1, 2, 1) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  assert_eq(b0.get_match(1).unwrap().is_decided(), false)
  assert_eq(b1.get_match(1).unwrap().is_decided(), true)
  assert_eq(
    b1.record_result(1, 2, 0),
    Err(@moonleague.LeagueError::MatchAlreadyDecided(1)),
  )
}

///|
test "double elimination N=2 handles GF win without reset, reset triggered, and no-reset mode" {
  // 1) allow_reset = true, WB champ wins GF -> Reset becomes NotNeeded
  let b0 = match
    @moonleague.generate_double_elimination_with_options(
      ["Alpha", "Beta"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
      true,
    ) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  assert_eq(b0.wb_rounds, 1)
  assert_eq(b0.lb_rounds, 0)
  assert_eq(b0.matches.length(), 3)
  assert_eq(b0.third_place(), None)

  // Match #1: Alpha beats Beta -> both enter GF (#2) with Alpha as home (WB), Beta as away (LB)
  let b1 = match b0.record_result(1, 2, 0) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  let gf1 = b1.grand_final().unwrap()
  assert_eq(gf1.home, @moonleague.BracketSlot::Team("Alpha"))
  assert_eq(gf1.away, @moonleague.BracketSlot::Team("Beta"))
  assert_eq(gf1.is_playable(), true)

  // Alpha wins GF -> tournament complete, Reset marked NotNeeded
  let b2_wb = match b1.record_result(gf1.id, 3, 1) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  assert_eq(b2_wb.is_complete(), true)
  assert_eq(b2_wb.is_reset_triggered(), false)
  assert_eq(b2_wb.champion(), Some("Alpha"))
  assert_eq(b2_wb.runner_up(), Some("Beta"))
  assert_eq(
    b2_wb.grand_final_reset().unwrap().status,
    @moonleague.DoubleElimStatus::NotNeeded,
  )
  assert_eq(
    b2_wb.record_result(b2_wb.grand_final_reset().unwrap().id, 3, 0),
    Err(
      @moonleague.LeagueError::MatchAlreadyDecided(
        b2_wb.grand_final_reset().unwrap().id,
      ),
    ),
  )

  // 2) allow_reset = true, LB side (Beta) wins GF -> Reset triggered!
  let b2_lb = match b1.record_result(gf1.id, 1, 3) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  assert_eq(b2_lb.is_complete(), false)
  assert_eq(b2_lb.is_reset_triggered(), true)
  let reset_node = b2_lb.grand_final_reset().unwrap()
  assert_eq(reset_node.is_playable(), true)
  assert_eq(reset_node.home, @moonleague.BracketSlot::Team("Alpha"))
  assert_eq(reset_node.away, @moonleague.BracketSlot::Team("Beta"))

  let b3_lb = match b2_lb.record_result(reset_node.id, 2, 3) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  assert_eq(b3_lb.is_complete(), true)
  assert_eq(b3_lb.champion(), Some("Beta"))
  assert_eq(b3_lb.runner_up(), Some("Alpha"))
  assert_eq(
    @moonleague.decode_double_elimination_json(b3_lb.to_json_string()),
    Ok(b3_lb),
  )

  // 3) allow_reset = false: LB side wins GF immediately
  let nr0 = match
    @moonleague.generate_double_elimination_with_options(
      ["Alpha", "Beta"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
      false,
    ) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  assert_eq(nr0.grand_final_reset(), None)
  let nr1 = nr0.record_result(1, 2, 0).unwrap()
  let nr2 = nr1.record_result(2, 0, 3).unwrap()
  assert_eq(nr2.is_complete(), true)
  assert_eq(nr2.is_reset_triggered(), false)
  assert_eq(nr2.champion(), Some("Beta"))
  assert_eq(nr2.runner_up(), Some("Alpha"))
}

///|
test "double elimination non-power-of-2 BYE and DoubleBye cascade (N=3, 5, 6)" {
  // N = 5 (bracket_size = 8): 3 first-round BYEs -> WB R1 has 1 real match + 3 BYEs,
  // and LB R1 gets DoubleBye + Bye cascades automatically.
  let b5 = match
    @moonleague.generate_double_elimination(
      ["S1", "S2", "S3", "S4", "S5"],
      @moonleague.SeriesFormat::bo3(),
    ) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  assert_eq(b5.bracket_size, 8)
  assert_eq(b5.wb_rounds, 3)
  assert_eq(b5.lb_rounds, 4)

  // Top 3 seeds (S1, S2, S3) must receive WB R1 BYEs and advance to WB R2 immediately.
  let wb_r1 = b5.matches_in_round(@moonleague.BracketSide::Winners, 1)
  let mut bye_count : Int32 = 0
  let mut playable_r1 : Int32 = 0
  for i = 0; i < wb_r1.length(); i = i + 1 {
    if wb_r1[i].is_bye() {
      bye_count = bye_count + 1
    }
    if wb_r1[i].is_playable() {
      playable_r1 = playable_r1 + 1
    }
  }
  assert_eq(bye_count, 3)
  assert_eq(playable_r1, 1)

  // LB R1 must have at least one DoubleBye resolved at generation time.
  let lb_r1 = b5.matches_in_round(@moonleague.BracketSide::Losers, 1)
  let mut double_byes : Int32 = 0
  for i = 0; i < lb_r1.length(); i = i + 1 {
    if lb_r1[i].status == @moonleague.DoubleElimStatus::DoubleBye {
      double_byes = double_byes + 1
    }
  }
  assert_eq(double_byes >= 1, true)

  // N = 3: 1 playable WB R1 match + top seed BYE; check forfeit drops WB loser into LB
  let b3 = match
    @moonleague.generate_double_elimination(
      ["S1", "S2", "S3"],
      @moonleague.SeriesFormat::bo3(),
    ) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  let p0 = b3.playable_matches()
  assert_eq(p0.length(), 1)
  // S2 wins by forfeit over S3 -> S3 drops to LB, S2 meets S1 in WB Final
  let b3_1 = b3.record_forfeit(p0[0].id, "S2").unwrap()
  assert_eq(
    b3_1.get_match(p0[0].id).unwrap().status,
    @moonleague.DoubleElimStatus::Forfeit("S2", 2, 0),
  )
  // WB Final (S1 vs S2): S1 wins -> S2 drops to LB Final vs S3
  let wb_final = b3_1.matches_in_round(@moonleague.BracketSide::Winners, 2)[0]
  assert_eq(wb_final.is_playable(), true)
  let b3_2 = b3_1.record_result(wb_final.id, 2, 1).unwrap()
  let lb_final = b3_2.matches_in_round(@moonleague.BracketSide::Losers, 2)[0]
  assert_eq(lb_final.is_playable(), true)
  // S2 beats S3 in LB Final -> S3 is 3rd place!
  let b3_3 = b3_2.record_result(lb_final.id, 2, 0).unwrap()
  assert_eq(b3_3.third_place(), Some("S3"))
  // S1 wins Grand Final -> S1 champion, S2 runner-up, S3 3rd place
  let gf = b3_3.grand_final().unwrap()
  let b3_4 = b3_3.record_result(gf.id, 2, 0).unwrap()
  assert_eq(b3_4.is_complete(), true)
  assert_eq(b3_4.champion(), Some("S1"))
  assert_eq(b3_4.runner_up(), Some("S2"))
  assert_eq(b3_4.third_place(), Some("S3"))
}

///|
test "double elimination anti-early-rematch cross-bracket mapping for N=8 and N=16" {
  // N = 8: WB R2 (2 matches) losers must reverse into LB R2 (pos 0 -> LB R2 pos 1, pos 1 -> LB R2 pos 0)
  // so WB R1 losers from top half (LB R1 pos 0 -> LB R2 pos 0) do NOT immediately rematch WB R2 top-half loser!
  let b8 = @moonleague.generate_double_elimination(
    de_make_teams(8),
    @moonleague.SeriesFormat::bo3(),
  ).unwrap()
  let wb_r2_8 = b8.matches_in_round(@moonleague.BracketSide::Winners, 2)
  let lb_r2_8 = b8.matches_in_round(@moonleague.BracketSide::Losers, 2)
  assert_eq(wb_r2_8[0].loser_next_match_id, Some(lb_r2_8[1].id))
  assert_eq(wb_r2_8[1].loser_next_match_id, Some(lb_r2_8[0].id))

  // N = 16:
  // - WB R2 (4 matches, even): full reversal (3, 2, 1, 0)
  // - WB R3 (2 matches, odd, count == 2): straight (0, 1) to avoid WB R2 immediate rematch in LB R4
  let b16 = @moonleague.generate_double_elimination(
    de_make_teams(16),
    @moonleague.SeriesFormat::bo3(),
  ).unwrap()
  let wb_r2_16 = b16.matches_in_round(@moonleague.BracketSide::Winners, 2)
  let lb_r2_16 = b16.matches_in_round(@moonleague.BracketSide::Losers, 2)
  for p = 0; p < 4; p = p + 1 {
    assert_eq(wb_r2_16[p].loser_next_match_id, Some(lb_r2_16[3 - p].id))
  }
  let wb_r3_16 = b16.matches_in_round(@moonleague.BracketSide::Winners, 3)
  let lb_r4_16 = b16.matches_in_round(@moonleague.BracketSide::Losers, 4)
  assert_eq(wb_r3_16[0].loser_next_match_id, Some(lb_r4_16[0].id))
  assert_eq(wb_r3_16[1].loser_next_match_id, Some(lb_r4_16[1].id))
}

///|
test "double elimination markdown renderer and strict JSON codec tampering rejection" {
  let b0 = @moonleague.generate_double_elimination_with_options(
    ["A|B", "C\\D", "E", "F"],
    @moonleague.SeriesFormat::bo3(),
    @moonleague.SeriesFormat::bo5(),
    true,
  ).unwrap()
  // Play out a quick 4-team bracket where LB champ forces and wins Reset
  let mut b = b0
  // WB R1: #1 (A|B vs F) -> A|B wins; #2 (C\D vs E) -> C\D wins
  b = b.record_result(1, 2, 0).unwrap()
  b = b.record_result(2, 2, 1).unwrap()
  // WB Final (#3): A|B beats C\D -> C\D drops to LB Final
  b = b.record_result(3, 2, 0).unwrap()
  // LB R1 (#4): F beats E
  b = b.record_result(4, 2, 1).unwrap()
  // LB Final (#5): C\D beats F -> F is 3rd place
  b = b.record_result(5, 2, 0).unwrap()
  // Grand Final (#6): C\D beats A|B -> triggers Reset (#7)
  b = b.record_result(6, 1, 3).unwrap()
  // Grand Final Reset (#7): C\D wins by forfeit
  b = b.record_forfeit(7, "C\\D").unwrap()

  let md = b.to_markdown()
  assert_eq(
    md.contains(
      "## Double-Elimination Bracket (4 teams, BO3 / Finals BO5, Reset Enabled)",
    ),
    true,
  )
  assert_eq(md.contains("**Champion:** C\\\\D"), true)
  assert_eq(md.contains("**Runner-Up:** A\\|B"), true)
  assert_eq(md.contains("**3rd Place:** F"), true)
  assert_eq(md.contains("Forfeit (Winner: C\\\\D)"), true)
  assert_eq(md.contains("### Grand Final Reset"), true)

  // Strict JSON round-trip (both compact and pretty)
  let compact = b.to_json_string()
  let pretty = b.to_json_string(indent=2)
  assert_eq(@moonleague.decode_double_elimination_json(compact), Ok(b))
  assert_eq(@moonleague.decode_double_elimination_json(pretty), Ok(b))

  // Tampering rejection 1: duplicate key
  let dup = "{\"schema_version\":1,\"schema_version\":1,\"kind\":\"double_elimination_bracket\"}"
  assert_eq(
    match @moonleague.decode_double_elimination_json(dup) {
      Err(InvalidJson(_)) => true
      _ => false
    },
    true,
  )

  // Tampering rejection 2: wrong kind
  let wrong_kind = compact.replace(
    old="\"double_elimination_bracket\"",
    new="\"single_elimination_bracket\"",
  )
  assert_eq(
    match @moonleague.decode_double_elimination_json(wrong_kind) {
      Err(InvalidSchema("$.kind", _)) => true
      _ => false
    },
    true,
  )

  // Tampering rejection 3: corrupt Reset status after WB won GF
  let mut wb_win = b0
  wb_win = wb_win.record_result(1, 2, 0).unwrap()
  wb_win = wb_win.record_result(2, 2, 0).unwrap()
  wb_win = wb_win.record_result(3, 2, 0).unwrap()
  wb_win = wb_win.record_result(4, 2, 0).unwrap()
  wb_win = wb_win.record_result(5, 2, 0).unwrap()
  wb_win = wb_win.record_result(6, 3, 0).unwrap()
  let wb_json = wb_win.to_json_string()
  assert_eq(@moonleague.decode_double_elimination_json(wb_json), Ok(wb_win))
  let bad_reset = wb_json.replace(old="\"NotNeeded\"", new="\"Pending\"")
  assert_eq(
    match @moonleague.decode_double_elimination_json(bad_reset) {
      Err(InvalidSchema(_, _)) => true
      _ => false
    },
    true,
  )
}

///|
test "double elimination randomized invariant fuzz across N=2..16 (reset and no-reset)" {
  let mut rng : Int32 = 20261229
  for n = 2; n <= 16; n = n + 1 {
    let team_names = de_make_teams(n)
    // Run 2 randomized scenarios per N: allow_reset = true & allow_reset = false
    for mode = 0; mode < 2; mode = mode + 1 {
      let allow_reset = mode == 0
      let mut bracket = match
        @moonleague.generate_double_elimination_with_options(
          team_names,
          @moonleague.SeriesFormat::bo3(),
          @moonleague.SeriesFormat::bo5(),
          allow_reset,
        ) {
        Ok(b) => b
        Err(err) => abort(err.message())
      }

      // Check initial JSON round-trip
      assert_eq(
        @moonleague.decode_double_elimination_json(bracket.to_json_string()),
        Ok(bracket),
      )

      // Record replay sequence to verify deterministic replay
      let replay_ids : Array[Int32] = []
      let replay_home : Array[Int32] = []
      let replay_away : Array[Int32] = []
      let replay_forfeit : Array[String?] = []

      let mut steps : Int32 = 0
      while !bracket.is_complete() {
        steps = steps + 1
        assert_eq(steps <= 4 * n + 8, true)
        let playable = bracket.playable_matches()
        assert_eq(playable.is_empty(), false)

        rng = de_lcg_next(rng)
        let pick_idx = rng % playable.length()
        let m = playable[pick_idx]

        rng = de_lcg_next(rng)
        let home_wins = rng % 2 == 0
        let wins_needed = m.format.wins_needed()
        rng = de_lcg_next(rng)
        let loser_score = rng % wins_needed
        rng = de_lcg_next(rng)
        let is_forfeit = rng % 13 == 0

        if is_forfeit {
          let wname = if home_wins {
            m.home.team_name().unwrap()
          } else {
            m.away.team_name().unwrap()
          }
          bracket = match bracket.record_forfeit(m.id, wname) {
            Ok(next) => next
            Err(err) => abort(err.message())
          }
          replay_ids.push(m.id)
          replay_home.push(0)
          replay_away.push(0)
          replay_forfeit.push(Some(wname))
        } else {
          let (hs, as_) = if home_wins {
            (wins_needed, loser_score)
          } else {
            (loser_score, wins_needed)
          }
          bracket = match bracket.record_result(m.id, hs, as_) {
            Ok(next) => next
            Err(err) => abort(err.message())
          }
          replay_ids.push(m.id)
          replay_home.push(hs)
          replay_away.push(as_)
          replay_forfeit.push(None)
        }
      }

      // No playable matches remain after completion
      assert_eq(bracket.playable_matches().is_empty(), true)

      // Exact played match count invariant: 2N - 1 if reset triggered, else 2N - 2
      let mut real_played : Int32 = 0
      let losses : Map[String, Int32] = Map([])
      for i = 0; i < team_names.length(); i = i + 1 {
        losses[team_names[i]] = 0
      }
      for i = 0; i < bracket.matches.length(); i = i + 1 {
        let m = bracket.matches[i]
        match m.status {
          Completed(_, _) | Forfeit(_, _, _) => {
            real_played = real_played + 1
            let loser = m.loser().unwrap()
            losses[loser] = losses.get(loser).unwrap() + 1
          }
          Pending => abort("unexpected Pending match in completed bracket")
          Bye(_) | DoubleBye | NotNeeded => ()
        }
      }
      let expected_played = if allow_reset && bracket.is_reset_triggered() {
        2 * n - 1
      } else {
        2 * n - 2
      }
      assert_eq(real_played, expected_played)

      // Exact podium & loss-count invariants
      let champ = bracket.champion().unwrap()
      let runner = bracket.runner_up().unwrap()
      assert_eq(champ != runner, true)
      if n >= 3 {
        let third = bracket.third_place().unwrap()
        assert_eq(third != champ, true)
        assert_eq(third != runner, true)
      } else {
        assert_eq(bracket.third_place(), None)
      }

      for i = 0; i < team_names.length(); i = i + 1 {
        let name = team_names[i]
        let l = losses.get(name).unwrap()
        if allow_reset {
          if name == champ {
            let expected_champ_losses : Int32 = if bracket.is_reset_triggered() {
              1
            } else {
              0
            }
            assert_eq(l, expected_champ_losses)
          } else {
            assert_eq(l, 2)
          }
        } else if name == champ {
          assert_eq(l == 0 || l == 1, true)
        } else {
          assert_eq(l == 1 || l == 2, true)
        }
      }

      // Deterministic replay & strict JSON round-trip equality
      let mut replayed = @moonleague.generate_double_elimination_with_options(
        team_names,
        @moonleague.SeriesFormat::bo3(),
        @moonleague.SeriesFormat::bo5(),
        allow_reset,
      ).unwrap()
      for k = 0; k < replay_ids.length(); k = k + 1 {
        replayed = match replay_forfeit[k] {
          Some(wname) => replayed.record_forfeit(replay_ids[k], wname).unwrap()
          None =>
            replayed
            .record_result(replay_ids[k], replay_home[k], replay_away[k])
            .unwrap()
        }
      }
      assert_eq(replayed, bracket)
      assert_eq(
        @moonleague.decode_double_elimination_json(bracket.to_json_string()),
        Ok(bracket),
      )
    }
  }
}
