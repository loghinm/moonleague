///|
fn[T] svg_unwrap(res : Result[T, @moonleague.LeagueError]) -> T {
  match res {
    Ok(v) => v
    Err(err) => abort("Unexpected LeagueError: " + err.message())
  }
}

///|
test "render_bracket_svg produces valid Light and Dark SVG with cards and connectors" {
  let mut b = svg_unwrap(
    @moonleague.generate_single_elimination_with_finals(
      ["T1", "GenG", "BLG", "G2", "TL"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ),
  )

  // Pre-completion light SVG (contains BYEs, Pending, connectors, all match IDs)
  let svg_light = b.to_svg()
  assert_eq(
    svg_light.has_prefix("<svg xmlns=\"http://www.w3.org/2000/svg\""),
    true,
  )
  assert_eq(svg_light.has_suffix("</svg>\n"), true)
  assert_eq(svg_light.contains("#f8fafc"), true)
  assert_eq(svg_light.contains("BYE"), true)
  assert_eq(svg_light.contains("TBD"), true)
  assert_eq(svg_light.contains("<path d=\"M "), true)
  for i = 0; i < b.matches.length(); i = i + 1 {
    assert_eq(svg_light.contains("data-match-id=\"\{b.matches[i].id}\""), true)
  }

  // Play to completion including one forfeit
  let p0 = b.playable_matches()[0]
  b = svg_unwrap(b.record_forfeit(p0.id, p0.home.unwrap()))
  while !b.is_complete() {
    let m = b.playable_matches()[0]
    let w = m.format.wins_needed()
    b = svg_unwrap(b.record_result(m.id, w, 1))
  }

  // Dark theme with custom title, scores & match IDs toggled
  let svg_dark = b.to_svg(
    options=@moonleague.SvgOptions::dark(title="Worlds Playoffs"),
  )
  assert_eq(svg_dark.contains("#0f172a"), true)
  assert_eq(svg_dark.contains("<title>Worlds Playoffs</title>"), true)
  assert_eq(svg_dark.contains("Champion: " + b.champion().unwrap()), true)
  assert_eq(svg_dark.contains("Runner-Up: " + b.runner_up().unwrap()), true)
  assert_eq(svg_dark.contains("FF"), true)

  // Compact / clamped options with scores and match IDs disabled
  let custom_opts : @moonleague.SvgOptions = {
    theme: @moonleague.SvgTheme::Light,
    title: Some("Minimal"),
    show_match_ids: false,
    show_scores: false,
    box_width: 10,
    box_height: 10,
    column_gap: 1,
    row_gap: 1,
    padding: 1,
  }
  let svg_min = @moonleague.render_bracket_svg(b, options=custom_opts)
  assert_eq(svg_min.has_prefix("<svg "), true)
  assert_eq(svg_min.has_suffix("</svg>\n"), true)
  assert_eq(svg_min.contains("M1 ·"), false)
}

///|
test "render_double_elimination_svg handles N=2, N=6 with Reset, and allow_reset=false" {
  // N = 2 (no Losers Bracket)
  let de2 = svg_unwrap(
    @moonleague.generate_double_elimination(
      ["Alpha", "Beta"],
      @moonleague.SeriesFormat::bo3(),
    ),
  )
  let svg2 = de2.to_svg()
  assert_eq(svg2.contains("WINNERS BRACKET"), true)
  assert_eq(svg2.contains("LOSERS BRACKET"), false)
  assert_eq(svg2.contains("FINALS"), true)
  assert_eq(svg2.has_suffix("</svg>\n"), true)

  // N = 6 with Grand Final Reset triggered
  let mut de6 = svg_unwrap(
    @moonleague.generate_double_elimination_with_options(
      ["T1", "GenG", "BLG", "G2", "TL", "FLY"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
      true,
    ),
  )
  while !de6.is_complete() {
    let m = de6.playable_matches()[0]
    let (hs, as_) : (Int32, Int32) = match m.side {
      @moonleague.BracketSide::GrandFinal => (1, 3)
      @moonleague.BracketSide::GrandFinalReset => (2, 3)
      _ => (2, 1)
    }
    de6 = svg_unwrap(de6.record_result(m.id, hs, as_))
  }
  let svg6 = de6.to_svg(
    options=@moonleague.SvgOptions::dark(title="MSI Double-Elim"),
  )
  assert_eq(svg6.contains("WINNERS BRACKET"), true)
  assert_eq(svg6.contains("LOSERS BRACKET"), true)
  assert_eq(svg6.contains("FINALS"), true)
  assert_eq(svg6.contains("Grand Final Reset"), true)
  assert_eq(svg6.contains("Champion: " + de6.champion().unwrap()), true)
  assert_eq(svg6.contains("3rd: " + de6.third_place().unwrap()), true)
  // Drop-down tag `L->M...` must be XML-escaped as `L-&gt;M`
  assert_eq(svg6.contains("L-&gt;M"), true)
  assert_eq(svg6.contains("L->M"), false)
  for i = 0; i < de6.matches.length(); i = i + 1 {
    assert_eq(svg6.contains("data-match-id=\"\{de6.matches[i].id}\""), true)
  }

  // allow_reset = false omits Grand Final Reset
  let de4_no_reset = svg_unwrap(
    @moonleague.generate_double_elimination_with_options(
      ["A", "B", "C", "D"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
      false,
    ),
  )
  let svg4 = de4_no_reset.to_svg()
  assert_eq(svg4.contains("Grand Final Reset"), false)
  assert_eq(svg4.contains("Grand Final"), true)
}

///|
test "GroupStageTournament::to_playoff_svg integrates with both playoff formats" {
  // Single-Elimination playoffs
  let cfg_s = svg_unwrap(
    @moonleague.GroupStageConfig::default_single_elim(2, 2),
  )
  let mut ts = svg_unwrap(
    @moonleague.generate_group_stage(["A", "B", "C", "D", "E", "F"], cfg_s),
  )
  assert_eq(ts.to_playoff_svg(), None)
  for g = 1; g <= 2; g = g + 1 {
    let ms = ts.get_group(g).unwrap().schedule.all_matches()
    for i = 0; i < ms.length(); i = i + 1 {
      ts = svg_unwrap(ts.record_group_result(g, ms[i].id, 2, 0))
    }
  }
  ts = svg_unwrap(ts.advance_to_playoffs())
  let svg_s = ts
    .to_playoff_svg(options=@moonleague.SvgOptions::light(title="Group -> SE"))
    .unwrap()
  assert_eq(svg_s.contains("<title>Group -&gt; SE</title>"), true)
  assert_eq(svg_s.has_suffix("</svg>\n"), true)

  // Double-Elimination playoffs
  let cfg_d = svg_unwrap(
    @moonleague.GroupStageConfig::default_double_elim(2, 2, true),
  )
  let mut td = svg_unwrap(
    @moonleague.generate_group_stage(["A", "B", "C", "D", "E", "F"], cfg_d),
  )
  for g = 1; g <= 2; g = g + 1 {
    let ms = td.get_group(g).unwrap().schedule.all_matches()
    for i = 0; i < ms.length(); i = i + 1 {
      td = svg_unwrap(td.record_group_result(g, ms[i].id, 2, 1))
    }
  }
  td = svg_unwrap(td.advance_to_playoffs())
  let svg_d = td.to_playoff_svg(options=@moonleague.SvgOptions::dark()).unwrap()
  assert_eq(svg_d.contains("WINNERS BRACKET"), true)
  assert_eq(svg_d.contains("LOSERS BRACKET"), true)
}

///|
test "SVG renderer strictly escapes XML/XSS payloads and truncates long labels safely" {
  let xss_team = "<script>alert(\"xss\")</script>"
  let special_team = "A & B <C> 'D' \"E\""
  let long_team = "UltraLongEsportsOrganizationNameExceedingCardWidth2026"
  let ctrl_team = "Clean\u{0001}\tName"

  let b = svg_unwrap(
    @moonleague.generate_single_elimination(
      [xss_team, special_team, long_team, ctrl_team],
      @moonleague.SeriesFormat::bo3(),
    ),
  )
  let svg = b.to_svg(
    options=@moonleague.SvgOptions::light(title="Finals <2026> & \"Cup\" 'S1'"),
  )

  // Raw injection tags must never appear
  assert_eq(svg.contains("<script>"), false)
  assert_eq(svg.contains("</script>"), false)
  assert_eq(svg.contains("\u{0001}"), false)

  // Escaped XML entities must be present in title and team labels
  assert_eq(
    svg.contains(
      "<title>Finals &lt;2026&gt; &amp; &quot;Cup&quot; &#39;S1&#39;</title>",
    ),
    true,
  )
  assert_eq(svg.contains("&lt;script&gt;"), true)
  assert_eq(svg.contains("A &amp; B &lt;C&gt; &#39;D&#39; &quot;E&quot;"), true)
  assert_eq(svg.contains("Clean Name"), true)
  // Long team name truncated with ellipsis
  assert_eq(svg.contains("\u{2026}"), true)
}

///|
test "SVG double-elimination Light theme renders Forfeit and NotNeeded reset cleanly" {
  let mut de = svg_unwrap(
    @moonleague.generate_double_elimination_with_options(
      ["T1", "GenG", "BLG", "G2"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
      true,
    ),
  )
  // Trigger a forfeit in Match #1, then let WB champ win Grand Final so Reset is NotNeeded
  let m1 = de.playable_matches()[0]
  de = svg_unwrap(de.record_forfeit(m1.id, m1.home.team_name().unwrap()))
  while !de.is_complete() {
    let m = de.playable_matches()[0]
    de = svg_unwrap(de.record_result(m.id, m.format.wins_needed(), 0))
  }
  let svg = de.to_svg(
    options=@moonleague.SvgOptions::light(title="Light DE Cup"),
  )
  assert_eq(svg.contains("#f8fafc"), true)
  assert_eq(svg.contains("FF"), true)
  assert_eq(svg.contains("N/A"), true)
  assert_eq(svg.has_suffix("</svg>\n"), true)
}

///|
test "SVG renderer truncates long CJK team names cleanly without invalid XML control characters" {
  let cjk = "超级无敌赛博电竞冠军联赛代表队二〇二六赛季特别版"
  let b = svg_unwrap(
    @moonleague.generate_single_elimination(
      [cjk, "Clean\u{0000}\u{0007}Team"],
      @moonleague.SeriesFormat::bo1(),
    ),
  )
  let svg = b.to_svg(options=@moonleague.SvgOptions::dark())
  assert_eq(svg.contains("\u{0000}"), false)
  assert_eq(svg.contains("\u{0007}"), false)
  assert_eq(svg.contains("\u{2026}"), true)
  assert_eq(svg.has_prefix("<svg "), true)
  assert_eq(svg.has_suffix("</svg>\n"), true)
}
