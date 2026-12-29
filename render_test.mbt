///|
test "render_standings_markdown formats signed GD, empty input, and escapes special characters" {
  let empty_md = @moonleague.render_standings_markdown([])
  assert_eq(
    empty_md, "| Rank | Team | P | W | L | FF | Pts | GW | GL | GD |\n| ---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
  )

  let rows : Array[@moonleague.StandingRow] = [
    {
      rank: 1,
      team: "A|B\\C",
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
      team: "Line\r\nBreak",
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
  let expected = "| Rank | Team | P | W | L | FF | Pts | GW | GL | GD |\n| ---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |\n| 1 | A\\|B\\\\C | 2 | 2 | 0 | 0 | 6 | 4 | 1 | +3 |\n| 2 | Line Break | 2 | 0 | 2 | 1 | -1 | 1 | 4 | -3 |"
  let md = @moonleague.render_standings_markdown(rows)
  assert_eq(md, expected)
}

///|
test "render_schedule_markdown renders BYE rounds, Completed, Forfeit, and Pending rows" {
  let s0 = match
    @moonleague.generate_round_robin(
      ["A", "B", "C"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ) {
    Ok(s) => s
    Err(_) => abort("valid 3-team schedule")
  }
  let m1 = s0.rounds[0].matches[0]
  let m2 = s0.rounds[1].matches[0]
  let s1 = match s0.record_result(m1.id, 2, 1) {
    Ok(s) => s
    Err(_) => abort("valid result")
  }
  let s2 = match s1.record_forfeit(m2.id, m2.away) {
    Ok(s) => s
    Err(_) => abort("valid forfeit")
  }
  let md = s2.to_markdown()
  assert_eq(md, @moonleague.render_schedule_markdown(s2))
  assert_eq(md.contains("## Round-Robin Schedule (Single Leg, BO3)"), true)
  assert_eq(md.contains("— BYE:"), true)
  assert_eq(md.contains("| 2 - 1 |"), true)
  assert_eq(md.contains("| Completed |"), true)
  assert_eq(md.contains("| 0 - 2 |"), true)
  assert_eq(md.contains("Forfeit (Winner: \{m2.away})"), true)
  assert_eq(md.contains("| vs |"), true)
  assert_eq(md.contains("| Pending |"), true)
}

///|
test "render_bracket_markdown renders BYEs, Waiting slots, BO5 finals, and Champion header" {
  let b0 = match
    @moonleague.generate_single_elimination_with_finals(
      ["T1", "GenG", "BLG"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ) {
    Ok(b) => b
    Err(_) => abort("valid 3-team bracket")
  }
  let md0 = b0.to_markdown()
  assert_eq(
    md0.contains("## Single-Elimination Bracket (3 teams, BO3 / Final BO5)"),
    true,
  )
  assert_eq(md0.contains("### Semifinals"), true)
  assert_eq(md0.contains("### Final"), true)
  assert_eq(
    md0.contains("| #1 | T1 | BYE | *BYE* | BYE -> T1 | #3 (Home) |"),
    true,
  )
  assert_eq(
    md0.contains("| #2 | GenG | vs | BLG | Pending | #3 (Away) |"),
    true,
  )
  assert_eq(md0.contains("| #3 | T1 | vs | *TBD* | Waiting | Champion |"), true)
  assert_eq(md0.contains("**Champion:**"), false)

  // Finish bracket and verify Champion + Runner-Up banner
  let b1 = match b0.record_result(2, 2, 0) {
    Ok(b) => b
    Err(_) => abort("valid SF")
  }
  let b2 = match b1.record_result(3, 3, 1) {
    Ok(b) => b
    Err(_) => abort("valid Final")
  }
  let md2 = b2.to_markdown()
  assert_eq(md2.contains("**Champion:** T1 | **Runner-Up:** GenG"), true)
  assert_eq(
    md2.contains("| #3 | T1 | 3 - 1 | GenG | Completed | Champion |"),
    true,
  )
}

///|
test "render_schedule_markdown and render_bracket_markdown handle double-leg, forfeits, and escaped team names" {
  let s0 = match
    @moonleague.generate_round_robin(
      ["A|1", "B\\2"],
      @moonleague.SeriesFormat::bo1(),
      true,
    ) {
    Ok(s) => s
    Err(_) => abort("valid 2-team double-leg schedule")
  }
  let md_sched = s0.to_markdown()
  assert_eq(
    md_sched.contains("## Round-Robin Schedule (Double Leg, BO1)"),
    true,
  )
  assert_eq(md_sched.contains("### Round 1 (Leg 1)"), true)
  assert_eq(md_sched.contains("### Round 2 (Leg 2)"), true)
  assert_eq(md_sched.contains("| A\\|1 | vs | B\\\\2 |"), true)

  let b0 = match
    @moonleague.generate_single_elimination(
      ["A|1", "B\\2"],
      @moonleague.SeriesFormat::bo3(),
    ) {
    Ok(b) => b
    Err(_) => abort("valid 2-team bracket")
  }
  let b1 = match b0.record_forfeit(1, "B\\2") {
    Ok(b) => b
    Err(_) => abort("valid bracket forfeit")
  }
  let md_bracket = b1.to_markdown()
  assert_eq(
    md_bracket.contains("## Single-Elimination Bracket (2 teams, BO3)"),
    true,
  )
  assert_eq(
    md_bracket.contains("**Champion:** B\\\\2 | **Runner-Up:** A\\|1"),
    true,
  )
  assert_eq(
    md_bracket.contains(
      "| #1 | A\\|1 | 0 - 2 | B\\\\2 | Forfeit (Winner: B\\\\2) | Champion |",
    ),
    true,
  )
}

///|
test "render_swiss_tournament_markdown and render_swiss_standings_markdown escape pipe and backslash" {
  let sw = match
    @moonleague.generate_swiss(
      ["A|One", "B\\Two", "C\nThree", "Delta"],
      2,
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SwissConfig::default(),
    ) {
    Ok(s) => s
    Err(err) => abort(err.message())
  }
  let md = sw.to_markdown()
  assert_eq(md.contains("A\\|One"), true)
  assert_eq(md.contains("B\\\\Two"), true)
  assert_eq(md.contains("C Three"), true)
  let rows = match sw.standings() {
    Ok(r) => r
    Err(err) => abort(err.message())
  }
  let st_md = @moonleague.render_swiss_standings_markdown(rows)
  assert_eq(st_md.contains("| BH | MBH |"), true)
  assert_eq(st_md.contains("A\\|One"), true)
}

///|
test "render_double_elimination_markdown distinguishes NotNeeded vs triggered GrandFinalReset" {
  let mut de = match
    @moonleague.generate_double_elimination_with_options(
      ["T1", "GenG", "BLG", "G2"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
      true,
    ) {
    Ok(b) => b
    Err(err) => abort(err.message())
  }
  while !de.is_complete() {
    let m = de.playable_matches()[0]
    de = match de.record_result(m.id, m.format.wins_needed(), 0) {
      Ok(next) => next
      Err(err) => abort(err.message())
    }
  }
  let md = de.to_markdown()
  assert_eq(md.contains("Not Needed"), true)
  assert_eq(md.contains("**Champion:**"), true)
  assert_eq(md.contains("**3rd Place:**"), true)
}
