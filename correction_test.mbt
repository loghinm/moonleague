///|
fn make_corr_teams(n : Int32) -> Array[String] {
  let out : Array[String] = []
  for i = 1; i <= n; i = i + 1 {
    out.push("T\{i}")
  }
  out
}

///|
test "score: reset_match_result, correct_match_result, correct_forfeit" {
  let pending : @moonleague.Match = {
    id: 42,
    round: 1,
    leg: 1,
    home: "Alpha",
    away: "Beta",
    format: @moonleague.SeriesFormat::bo3(),
    status: @moonleague.MatchStatus::Pending,
  }
  // Pending match cannot be reset or corrected.
  assert_eq(
    @moonleague.reset_match_result(pending),
    Err(@moonleague.LeagueError::MatchNotDecided(42)),
  )
  assert_eq(
    @moonleague.correct_match_result(pending, 2, 0),
    Err(@moonleague.LeagueError::MatchNotDecided(42)),
  )
  assert_eq(
    @moonleague.correct_forfeit(pending, "Alpha"),
    Err(@moonleague.LeagueError::MatchNotDecided(42)),
  )

  // Normal record -> reset returns exact original Pending match.
  let m1 = @moonleague.record_match_result(pending, 2, 1).unwrap()
  assert_eq(@moonleague.reset_match_result(m1), Ok(pending))

  // Atomic score correction: flip winner 2:1 -> 0:2.
  let m2 = @moonleague.correct_match_result(m1, 0, 2).unwrap()
  assert_eq(m2.status, @moonleague.MatchStatus::Completed(0, 2))
  assert_eq(m2.winner(), Some("Beta"))

  // Invalid correction fails cleanly without changing m1.
  assert_eq(
    @moonleague.correct_match_result(m1, 2, 2),
    Err(@moonleague.LeagueError::DrawNotAllowed(2)),
  )
  assert_eq(
    @moonleague.correct_match_result(m1, 3, 0),
    Err(@moonleague.LeagueError::ScoreExceedsTarget(3, 0, 2)),
  )

  // Correct normal completion to forfeit, then back to normal completion.
  let m3 = @moonleague.correct_forfeit(m2, "Alpha").unwrap()
  assert_eq(m3.status, @moonleague.MatchStatus::Forfeit("Alpha", 2, 0))
  assert_eq(
    @moonleague.correct_forfeit(m3, "Gamma"),
    Err(@moonleague.LeagueError::UnknownTeamInMatch("Gamma")),
  )
  let m4 = @moonleague.correct_match_result(m3, 1, 2).unwrap()
  assert_eq(m4.status, @moonleague.MatchStatus::Completed(1, 2))
  assert_eq(@moonleague.reset_match_result(m4), Ok(pending))
}

///|
test "round_robin: reset_match and atomic correction update standings cleanly" {
  let sched = @moonleague.generate_round_robin(
    ["Alpha", "Beta", "Gamma", "Delta"],
    @moonleague.SeriesFormat::bo3(),
    false,
  ).unwrap()
  let first = sched.all_matches()[0]

  // Pending match and unknown match fail cleanly.
  assert_eq(
    sched.reset_match(first.id),
    Err(@moonleague.LeagueError::MatchNotDecided(first.id)),
  )
  assert_eq(
    sched.reset_match(999),
    Err(@moonleague.LeagueError::UnknownMatchId(999)),
  )

  // Exact algebraic inverse: record -> reset == original schedule.
  let s1 = sched.record_result(first.id, 2, 0).unwrap()
  assert_eq(s1.reset_match(first.id), Ok(sched))

  // Forfeit -> reset == original schedule.
  let sf = sched.record_forfeit(first.id, first.away).unwrap()
  assert_eq(sf.reset_match(first.id), Ok(sched))

  // Correct score flips standings winner & game diff.
  let s2 = s1.correct_result(first.id, 1, 2).unwrap()
  let rows = s2.standings(@moonleague.StandingsConfig::default()).unwrap()
  assert_eq(rows[0].team, first.away)
  assert_eq(rows[0].points, 3)
  assert_eq(rows[0].game_diff, 1)

  // Correct to forfeit updates forfeit_losses counter.
  let s3 = s2.correct_forfeit(first.id, first.home).unwrap()
  let rows3 = s3.standings(@moonleague.StandingsConfig::default()).unwrap()
  assert_eq(rows3[0].team, first.home)
  let mut away_forfeits : Int32 = -1
  for i = 0; i < rows3.length(); i = i + 1 {
    if rows3[i].team == first.away {
      away_forfeits = rows3[i].forfeit_losses
    }
  }
  assert_eq(away_forfeits, 1)

  // Invalid replacement score preserves prior schedule.
  assert_eq(
    s3.correct_result(first.id, 1, 1),
    Err(@moonleague.LeagueError::DrawNotAllowed(1)),
  )
}

///|
test "single_elim: reset_match inverse, downstream guard, and score correction across N=2..10" {
  // Exhaustive algebraic inverse on first playable match for N=2..10 (covers Byes & power-of-2).
  for n = 2; n <= 10; n = n + 1 {
    let b = @moonleague.generate_single_elimination(
      make_corr_teams(n),
      @moonleague.SeriesFormat::bo3(),
    ).unwrap()
    let playable = b.playable_matches()
    assert_true(playable.length() >= 1)
    let m = playable[0]
    let after_play = b.record_result(m.id, 2, 1).unwrap()
    assert_eq(after_play.reset_match(m.id), Ok(b))
    let after_ff = b.record_forfeit(m.id, m.away.unwrap()).unwrap()
    assert_eq(after_ff.reset_match(m.id), Ok(b))
  }

  // Detailed downstream lock + correction scenario with N=5 (includes Byes).
  let b5 = @moonleague.generate_single_elimination(
    ["S1", "S2", "S3", "S4", "S5"],
    @moonleague.SeriesFormat::bo3(),
  ).unwrap()
  // Match 1 is S1 vs BYE -> MatchNotResettable.
  assert_eq(
    b5.reset_match(1),
    Err(@moonleague.LeagueError::MatchNotResettable(1)),
  )
  // Playable R1 match is S4 vs S5 (match 2), feeding into QF match 5 (S1 vs winner).
  let r1 = b5.playable_matches()[0]
  assert_eq(r1.id, 2)
  assert_eq(b5.reset_match(2), Err(@moonleague.LeagueError::MatchNotDecided(2)))

  let b_r1 = b5.record_result(2, 2, 0).unwrap()
  assert_eq(b_r1.get_match(5).unwrap().away, Some("S4"))

  // Correct R1 from S4 winning (2:0) to S5 winning (1:2): QF slot flips to S5!
  let b_r1_corr = b_r1.correct_result(2, 1, 2).unwrap()
  assert_eq(b_r1_corr.get_match(5).unwrap().away, Some("S5"))

  // Once QF match 5 is decided, resetting R1 match 2 is blocked by DownstreamMatchDecided(2, 5).
  let b_qf = b_r1_corr.record_result(5, 2, 1).unwrap()
  assert_eq(
    b_qf.reset_match(2),
    Err(@moonleague.LeagueError::DownstreamMatchDecided(2, 5)),
  )

  // Reset QF match 5 first, then R1 match 2 can be reset cleanly back to original b5!
  let b_undo_qf = b_qf.reset_match(5).unwrap()
  assert_eq(b_undo_qf, b_r1_corr)
  let b_undo_r1 = b_undo_qf.reset_match(2).unwrap()
  assert_eq(b_undo_r1, b5)
}

///|
test "double_elim: reset_match handles LB Bye cascades, Grand Final Reset transitions, and N=2..8" {
  // 1. Exhaustive algebraic inverse on N=2..8 (specifically exercises N=3,5,6,7 LB Bye cascades!).
  for n = 2; n <= 8; n = n + 1 {
    let de = @moonleague.generate_double_elimination(
      make_corr_teams(n),
      @moonleague.SeriesFormat::bo3(),
    ).unwrap()
    let playable = de.playable_matches()
    assert_true(playable.length() >= 1)
    let m = playable[0]
    let after_play = de.record_result(m.id, 2, 1).unwrap()
    assert_eq(after_play.reset_match(m.id), Ok(de))
    let after_ff = de.record_forfeit(m.id, m.away.team_name().unwrap()).unwrap()
    assert_eq(after_ff.reset_match(m.id), Ok(de))
  }

  // 2. Explicit N=5 LB Bye-cascade + downstream lock test:
  // In N=5, WB R1 match 2 (T4 vs T5) drops its loser into LB R1 against a structural Bye,
  // auto-advancing the loser into LB R2. Resetting match 2 must revert LB R1 back to Pending
  // AND clear LB R2's away slot, unless LB R2 has already been played!
  let de5 = @moonleague.generate_double_elimination(
    make_corr_teams(5),
    @moonleague.SeriesFormat::bo3(),
  ).unwrap()
  // WB R1 match 1 is T1 vs Bye -> MatchNotResettable.
  assert_eq(
    de5.reset_match(1),
    Err(@moonleague.LeagueError::MatchNotResettable(1)),
  )
  let wb_r1 = de5.playable_matches()[0]
  let de5_m2 = de5.record_result(wb_r1.id, 2, 0).unwrap()
  // Verify LB R1 auto-resolved to Bye(T5).
  let lb_r1_id = wb_r1.loser_next_match_id.unwrap()
  let lb_r1_after = de5_m2.get_match(lb_r1_id).unwrap()
  assert_eq(lb_r1_after.status, @moonleague.DoubleElimStatus::Bye("T5"))
  // Verify LB R2 received T5.
  let lb_r2_id = lb_r1_after.winner_next_match_id.unwrap()
  assert_eq(
    de5_m2.get_match(lb_r2_id).unwrap().away,
    @moonleague.BracketSlot::Team("T5"),
  )

  // Correcting WB R1 match 2 from T4 winning to T5 winning must atomically flip WB R2 AND LB R1/R2!
  let de5_corr = de5_m2.correct_result(wb_r1.id, 1, 2).unwrap()
  assert_eq(
    de5_corr.get_match(lb_r1_id).unwrap().status,
    @moonleague.DoubleElimStatus::Bye("T4"),
  )
  assert_eq(
    de5_corr.get_match(lb_r2_id).unwrap().away,
    @moonleague.BracketSlot::Team("T4"),
  )

  // Now play WB R2 match feeding LB R2's home slot, then play LB R2 itself:
  // resetting WB R1 match 2 must now be blocked across the LB R1 Bye node by DownstreamMatchDecided!
  let mut cur = de5_corr
  let mut lb_r2_played = false
  while !lb_r2_played {
    let ps = cur.playable_matches()
    let mut picked : Int32 = -1
    for i = 0; i < ps.length(); i = i + 1 {
      if ps[i].id == lb_r2_id {
        picked = ps[i].id
        break
      }
    }
    if picked > 0 {
      cur = cur.record_result(picked, 2, 0).unwrap()
      lb_r2_played = true
    } else {
      // Only play WB R2 match that drops into LB R2 home (avoid WB R2 match that depends on wb_r1 winner if possible).
      let mut alt : Int32 = -1
      for i = 0; i < ps.length(); i = i + 1 {
        if ps[i].id != wb_r1.winner_next_match_id.unwrap() {
          alt = ps[i].id
          break
        }
      }
      if alt < 0 {
        alt = ps[0].id
      }
      cur = cur.record_result(alt, 2, 0).unwrap()
    }
  }
  assert_eq(
    cur.reset_match(wb_r1.id),
    Err(@moonleague.LeagueError::DownstreamMatchDecided(wb_r1.id, lb_r2_id)),
  )

  // 3. Full Grand Final & Grand Final Reset rollback lifecycle on N=4.
  let mut de4 = @moonleague.generate_double_elimination(
    ["A", "B", "C", "D"],
    @moonleague.SeriesFormat::bo3(),
  ).unwrap()
  let gf_id = de4.grand_final().unwrap().id
  let reset_id = de4.grand_final_reset().unwrap().id
  // Play all WB & LB matches until Grand Final is playable.
  while !de4.get_match(gf_id).unwrap().is_playable() {
    let p = de4.playable_matches()[0]
    de4 = de4.record_result(p.id, 2, 0).unwrap()
  }
  let pre_gf = de4

  // Case A: WB Champion wins GF -> Reset becomes NotNeeded -> cannot reset Reset node directly.
  let wb_wins_gf = pre_gf.record_result(gf_id, 2, 1).unwrap()
  assert_eq(
    wb_wins_gf.get_match(reset_id).unwrap().status,
    @moonleague.DoubleElimStatus::NotNeeded,
  )
  assert_eq(
    wb_wins_gf.reset_match(reset_id),
    Err(@moonleague.LeagueError::MatchNotResettable(reset_id)),
  )
  // Resetting GF restores Reset node from NotNeeded back to Pending (exact equality to pre_gf!).
  assert_eq(wb_wins_gf.reset_match(gf_id), Ok(pre_gf))

  // Case B: Correct GF from WB win (2:1) directly to LB win (1:2) -> triggers Bracket Reset!
  let lb_wins_gf = wb_wins_gf.correct_result(gf_id, 1, 2).unwrap()
  assert_true(lb_wins_gf.is_reset_triggered())
  assert_true(lb_wins_gf.get_match(reset_id).unwrap().is_playable())
  assert_eq(lb_wins_gf.champion(), None)

  // Play Reset match -> now GF cannot be reset until Reset match is undone!
  let finished = lb_wins_gf.record_result(reset_id, 0, 2).unwrap()
  assert_true(finished.is_complete())
  assert_eq(
    finished.reset_match(gf_id),
    Err(@moonleague.LeagueError::DownstreamMatchDecided(gf_id, reset_id)),
  )

  // Undo Reset -> correct Reset winner -> undo Reset -> undo GF == pre_gf!
  let flipped_champ = finished.correct_result(reset_id, 2, 0).unwrap()
  assert_eq(flipped_champ.champion(), finished.runner_up())
  let undo_reset = flipped_champ.reset_match(reset_id).unwrap()
  assert_eq(undo_reset, lb_wins_gf)
  assert_eq(undo_reset.reset_match(gf_id), Ok(pre_gf))
}

///|
test "swiss: reset/correct current round allowed, prior rounds locked after pairing" {
  let sw = @moonleague.generate_swiss(
    ["A", "B", "C", "D", "E", "F"],
    3,
    @moonleague.SeriesFormat::bo3(),
    @moonleague.SwissConfig::default(),
  ).unwrap()
  let r1_m1 = sw.rounds[0].matches[0]
  assert_eq(
    sw.reset_match(r1_m1.id),
    Err(@moonleague.LeagueError::MatchNotDecided(r1_m1.id)),
  )

  // Play all R1 matches.
  let mut r1_done = sw
  let r1_ms = sw.rounds[0].matches
  for i = 0; i < r1_ms.length(); i = i + 1 {
    r1_done = r1_done.record_result(r1_ms[i].id, 2, 0).unwrap()
  }

  // Current round (R1) can be reset & corrected cleanly.
  let r1_flipped = r1_done.correct_result(r1_m1.id, 0, 2).unwrap()
  let r1_reverted = r1_flipped.correct_result(r1_m1.id, 2, 0).unwrap()
  assert_eq(r1_reverted, r1_done)

  // Pair R2 -> R1 is now locked!
  let r2 = r1_done.pair_next_round().unwrap()
  assert_eq(
    r2.reset_match(r1_m1.id),
    Err(@moonleague.LeagueError::SwissRoundLocked(1)),
  )
  assert_eq(
    r2.correct_result(r1_m1.id, 0, 2),
    Err(@moonleague.LeagueError::SwissRoundLocked(1)),
  )
  assert_eq(
    r2.correct_forfeit(r1_m1.id, r1_m1.away),
    Err(@moonleague.LeagueError::SwissRoundLocked(1)),
  )

  // Current round (R2) match can still be recorded, corrected, and reset back to exact r2.
  let r2_m1 = r2.rounds[1].matches[0]
  let r2_played = r2.record_result(r2_m1.id, 2, 1).unwrap()
  let r2_corr = r2_played.correct_forfeit(r2_m1.id, r2_m1.away).unwrap()
  assert_eq(r2_corr.reset_match(r2_m1.id), Ok(r2))
}

///|
test "group_stage: group & playoff reset/correction and phase boundary guards" {
  let cfg = @moonleague.GroupStageConfig::default_double_elim(2, 2, true).unwrap()
  let gs = @moonleague.generate_group_stage(make_corr_teams(6), cfg).unwrap()

  // Before playoffs start, playoff reset/correction fails with PlayoffsNotStarted.
  assert_eq(
    gs.reset_playoff_match(1),
    Err(@moonleague.LeagueError::PlayoffsNotStarted),
  )
  assert_eq(
    gs.correct_playoff_result(1, 2, 0),
    Err(@moonleague.LeagueError::PlayoffsNotStarted),
  )
  assert_eq(
    gs.correct_group_result(9, 1, 2, 0),
    Err(@moonleague.LeagueError::UnknownGroupIndex(9)),
  )

  // Record a group match -> reset returns exact original gs -> correct flips winner.
  let g1_m1 = gs.get_group(1).unwrap().schedule.all_matches()[0]
  let gs1 = gs.record_group_result(1, g1_m1.id, 2, 0).unwrap()
  assert_eq(gs1.reset_group_match(1, g1_m1.id), Ok(gs))
  let gs1_corr = gs1.correct_group_forfeit(1, g1_m1.id, g1_m1.away).unwrap()
  assert_eq(gs1_corr.reset_group_match(1, g1_m1.id), Ok(gs))

  // Complete all group matches and advance to Double-Elimination playoffs.
  let mut cur = gs
  for g = 1; g <= cur.group_count(); g = g + 1 {
    let ms = cur.get_group(g).unwrap().schedule.all_matches()
    for j = 0; j < ms.length(); j = j + 1 {
      cur = cur.record_group_result(g, ms[j].id, 2, 0).unwrap()
    }
  }
  let playoffs = cur.advance_to_playoffs().unwrap()

  // Group stage is now locked against reset/correction!
  assert_eq(
    playoffs.reset_group_match(1, g1_m1.id),
    Err(@moonleague.LeagueError::PlayoffsAlreadyStarted),
  )
  assert_eq(
    playoffs.correct_group_result(1, g1_m1.id, 0, 2),
    Err(@moonleague.LeagueError::PlayoffsAlreadyStarted),
  )

  // Playoff match record -> correct -> reset returns exact playoffs state.
  let p1 = playoffs.record_playoff_result(1, 2, 0).unwrap()
  let p1_corr = p1.correct_playoff_result(1, 0, 2).unwrap()
  let p1_ff = p1_corr
    .correct_playoff_forfeit(1, playoffs.playoff_seeds[0])
    .unwrap()
  assert_eq(p1_ff.reset_playoff_match(1), Ok(playoffs))
}

///|
test "league_error: new correction error messages are descriptive" {
  let e1 = @moonleague.LeagueError::MatchNotDecided(7).message()
  let e2 = @moonleague.LeagueError::MatchNotResettable(3).message()
  let e3 = @moonleague.LeagueError::DownstreamMatchDecided(2, 5).message()
  let e4 = @moonleague.LeagueError::SwissRoundLocked(1).message()
  assert_true(e1.contains("#7"))
  assert_true(e2.contains("#3"))
  assert_true(e3.contains("#2") && e3.contains("#5"))
  assert_true(e4.contains("#1"))
}
