///|
fn[T] unwrap_or_abort(res : Result[T, @moonleague.LeagueError]) -> T {
  match res {
    Ok(v) => v
    Err(err) => abort("MoonLeague error: " + err.message())
  }
}

///|
fn main {
  println("============================================================")
  println(
    "MoonLeague v\{@moonleague.version()} — End-to-End Tournament Engine Demo",
  )
  println("============================================================")

  // ------------------------------------------------------------------
  // Stage 1: 6-Team, 3-Round BO3 Swiss-System Stage (Buchholz Ranking)
  // ------------------------------------------------------------------
  let swiss_teams = ["T1", "GenG", "BLG", "G2", "TL", "FLY"]
  let mut swiss = unwrap_or_abort(
    @moonleague.generate_swiss(
      swiss_teams,
      3,
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SwissConfig::default(),
    ),
  )
  println(
    "\n[Stage 1] Swiss-System Qualifier (6 teams, 3 rounds, BO3, Buchholz tiebreakers)",
  )

  // Deterministic sample match results across 3 Swiss rounds
  let round_scores : Array[Array[(Int32, Int32)]] = [
    [(2, 0), (2, 1), (2, 1)],
    [(2, 1), (1, 2), (2, 0)],
    [(2, 0), (2, 1), (0, 2)],
  ]
  for r = 0; r < 3; r = r + 1 {
    let matches = swiss.rounds[r].matches
    for j = 0; j < matches.length(); j = j + 1 {
      let (hs, as_) = round_scores[r][j]
      swiss = unwrap_or_abort(swiss.record_result(matches[j].id, hs, as_))
    }
    if r < 2 {
      swiss = unwrap_or_abort(swiss.pair_next_round())
    }
  }

  println(swiss.to_markdown())
  let swiss_rows = unwrap_or_abort(swiss.standings())
  println("\nFinal Swiss Standings (with Buchholz & Median-Buchholz):")
  println(@moonleague.render_swiss_standings_markdown(swiss_rows))

  let swiss_json = swiss.to_json_string()
  let swiss_restored = unwrap_or_abort(
    @moonleague.decode_swiss_tournament_json(swiss_json),
  )
  println(
    "Swiss JSON round-trip verified (schema v\{@moonleague.codec_schema_version()}, \{swiss_json.length()} bytes, equal=\{swiss_restored == swiss})",
  )

  // ------------------------------------------------------------------
  // Stage 2: Top-4 Playoffs Single-Elimination Bracket (BO3 / Final BO5)
  // ------------------------------------------------------------------
  let playoff_seeds = unwrap_or_abort(
    @moonleague.top_seeds_from_swiss_standings(swiss_rows, 4),
  )
  println(
    "\n[Stage 2] Top-4 Playoffs Bracket (BO3 Semifinals, BO5 Grand Final)",
  )
  let mut bracket = unwrap_or_abort(
    @moonleague.generate_single_elimination_with_finals(
      playoff_seeds,
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ),
  )
  bracket = unwrap_or_abort(bracket.record_result(1, 2, 1))
  bracket = unwrap_or_abort(bracket.record_result(2, 2, 0))
  bracket = unwrap_or_abort(bracket.record_result(3, 3, 2))
  println(bracket.to_markdown())

  let champ = match bracket.champion() {
    Some(name) => name
    None => "TBD"
  }
  let runner = match bracket.runner_up() {
    Some(name) => name
    None => "TBD"
  }
  println("Champion: \{champ} | Runner-up: \{runner}")

  let bracket_json = bracket.to_json_string()
  let bracket_restored = unwrap_or_abort(
    @moonleague.decode_bracket_json(bracket_json),
  )
  println(
    "Playoffs JSON round-trip verified (schema v\{@moonleague.codec_schema_version()}, \{bracket_json.length()} bytes, equal=\{bracket_restored == bracket})",
  )

  // ------------------------------------------------------------------
  // Stage 3: Odd-Team Round-Robin + Explicit Boundary Guard Check
  // ------------------------------------------------------------------
  println("\n[Stage 3] 5-Team Round-Robin Snapshot & Boundary Guard")
  let rr0 = unwrap_or_abort(
    @moonleague.generate_round_robin(
      ["T1", "GenG", "BLG", "G2", "TL"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ),
  )
  let m1 = rr0.rounds[0].matches[0]
  let rr1 = unwrap_or_abort(rr0.record_result(m1.id, 2, 1))
  let rr_rows = unwrap_or_abort(
    rr1.standings(@moonleague.StandingsConfig::default()),
  )
  println(
    "Round-Robin: \{rr1.teams.length()} teams, \{rr1.rounds.length()} rounds, \{rr1.total_matches()} matches (top row: #\{rr_rows[0].rank} \{rr_rows[0].team}, \{rr_rows[0].points} pts)",
  )
  match @moonleague.record_match_result(m1, 3, 0) {
    Ok(_) => ()
    Err(err) => println("Boundary check (BO3 3:0 rejected): " + err.message())
  }

  // ------------------------------------------------------------------
  // Stage 4: 6-Team Double-Elimination Bracket with Grand Final Reset
  // ------------------------------------------------------------------
  println(
    "\n[Stage 4] 6-Team Double-Elimination Bracket (BO3 / Finals BO5, Reset Enabled)",
  )
  let mut de = unwrap_or_abort(
    @moonleague.generate_double_elimination_with_options(
      ["T1", "GenG", "BLG", "G2", "TL", "FLY"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
      true,
    ),
  )
  // Deterministically play out until Grand Final, then trigger a Lower Bracket Reset!
  while !de.is_complete() {
    let next_matches = de.playable_matches()
    let m = next_matches[0]
    let (hs, as_) = match m.side {
      GrandFinal => (1, 3) // LB Champion forces Bracket Reset!
      GrandFinalReset => (2, 3) // LB Champion completes the comeback!
      _ => (2, 1)
    }
    de = unwrap_or_abort(de.record_result(m.id, hs, as_))
  }
  println(de.to_markdown())
  let de_json = de.to_json_string()
  let de_restored = unwrap_or_abort(
    @moonleague.decode_double_elimination_json(de_json),
  )
  println(
    "Double-Elim JSON round-trip verified (reset_triggered=\{de.is_reset_triggered()}, \{de_json.length()} bytes, equal=\{de_restored == de})",
  )
  let de_svg = de.to_svg(
    options=@moonleague.SvgOptions::dark(
      title="MoonLeague — Double-Elimination (Grand Final Reset)",
    ),
  )
  println(
    "Double-Elim Dark SVG generated (\{de_svg.length()} bytes, valid_svg=\{de_svg.has_prefix("<svg ") && de_svg.has_suffix("</svg>\n")})",
  )

  // ------------------------------------------------------------------
  // Stage 5: 8-Team Multi-Stage Group Stage -> Playoffs + SVG Rendering
  // ------------------------------------------------------------------
  println(
    "\n[Stage 5] Multi-Stage Tournament (2 Groups x 4 Teams -> Cross-Group Top-4 Playoffs + SVG)",
  )
  let gs_cfg = unwrap_or_abort(
    @moonleague.GroupStageConfig::default_single_elim(2, 2),
  )
  let mut gs = unwrap_or_abort(
    @moonleague.generate_group_stage(
      ["T1", "GenG", "BLG", "HLE", "G2", "TES", "TL", "FLY"],
      gs_cfg,
    ),
  )
  for g = 1; g <= gs.group_count(); g = g + 1 {
    let ms = gs.get_group(g).unwrap().schedule.all_matches()
    for i = 0; i < ms.length(); i = i + 1 {
      let away_games : Int32 = if (g + i) % 2 == 0 { 0 } else { 1 }
      gs = unwrap_or_abort(gs.record_group_result(g, ms[i].id, 2, away_games))
    }
  }
  gs = unwrap_or_abort(gs.advance_to_playoffs())
  while !gs.is_complete() {
    let playable = match gs.playoffs {
      Some(@moonleague.PlayoffBracket::Single(b)) => b.playable_matches()
      _ => abort("Expected Single-Elimination playoffs")
    }
    let m = playable[0]
    let w = m.format.wins_needed()
    gs = unwrap_or_abort(gs.record_playoff_result(m.id, w, 1))
  }
  println(gs.to_markdown())
  let gs_json = gs.to_json_string()
  let gs_restored = unwrap_or_abort(
    @moonleague.decode_group_stage_json(gs_json),
  )
  println(
    "Group-Stage JSON round-trip verified (\{gs_json.length()} bytes, equal=\{gs_restored == gs})",
  )
  let gs_svg = gs
    .to_playoff_svg(
      options=@moonleague.SvgOptions::light(
        title="MoonLeague — Group Stage to Playoffs",
      ),
    )
    .unwrap()
  println(
    "Playoffs Light SVG generated (\{gs_svg.length()} bytes, valid_svg=\{gs_svg.has_prefix("<svg ") && gs_svg.has_suffix("</svg>\n")})",
  )

  // ------------------------------------------------------------------
  // Stage 6: RFC 4180 CSV (Formula-Safe) & RFC 5545 iCalendar (.ics) Export
  // ------------------------------------------------------------------
  println(
    "\n[Stage 6] RFC 4180 CSV & RFC 5545 iCalendar (.ics) Schedule Exports",
  )
  let swiss_csv = @moonleague.export_swiss_standings_csv(swiss_rows)
  let gs_csv = gs.to_csv(options=@moonleague.CsvOptions::rfc4180())
  let gs_standings_csv = unwrap_or_abort(gs.to_standings_csv())
  println(
    "CSV Exports: Swiss standings (\{swiss_csv.length()} bytes), Group->Playoffs schedule RFC 4180 CRLF (\{gs_csv.length()} bytes), Group standings (\{gs_standings_csv.length()} bytes)",
  )

  // Formula-injection sanitization guard demonstration
  let risky_rr = unwrap_or_abort(
    @moonleague.generate_round_robin(
      ["=CMD|' /C calc'!A0", "Safe, \"Quoted\" Team"],
      @moonleague.SeriesFormat::bo1(),
      false,
    ),
  )
  let safe_csv = risky_rr.to_csv()
  println(
    "CSV Formula-Injection Guard verified (leading apostrophe applied=\{safe_csv.contains("'=CMD")})",
  )

  // RFC 5545 iCalendar export with broadcast preset + calendar date guard check
  let kickoff = unwrap_or_abort(
    @moonleague.UtcDateTime::new(2026, 12, 30, 12, 0, 0),
  )
  let ical_opts = @moonleague.IcalOptions::broadcast(
    kickoff,
    calendar_name="MoonLeague Worlds 2026",
    location="Main Arena, Hall A",
  )
  let gs_ics = unwrap_or_abort(gs.to_ical(ical_opts))
  println(
    "iCalendar (.ics) Broadcast Export generated (\{gs_ics.length()} bytes, valid_ics=\{gs_ics.has_prefix("BEGIN:VCALENDAR\r\n") && gs_ics.has_suffix("END:VCALENDAR\r\n")})",
  )
  match @moonleague.UtcDateTime::new(2026, 2, 29, 12, 0, 0) {
    Ok(_) => ()
    Err(err) =>
      println("Calendar boundary check (2026-02-29 rejected): " + err.message())
  }
}
