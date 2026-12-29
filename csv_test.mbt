///|
fn[T] csv_unwrap(res : Result[T, @moonleague.LeagueError]) -> T {
  match res {
    Ok(v) => v
    Err(err) => abort("Unexpected LeagueError: " + err.message())
  }
}

///|
fn count_occurrences(haystack : String, needle : String) -> Int32 {
  if needle.is_empty() {
    return 0
  }
  let mut count = 0
  let mut start = 0
  let n_len = needle.length()
  let h_len = haystack.length()
  while start + n_len <= h_len {
    if haystack[start:start + n_len].to_owned() == needle {
      count = count + 1
      start = start + n_len
    } else {
      start = start + 1
    }
  }
  count
}

///|
test "CSV standings export emits exact header, rows, and keeps negative game_diff numeric" {
  let mut rr = csv_unwrap(
    @moonleague.generate_round_robin(
      ["T1", "GenG", "BLG"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ),
  )
  let ms = rr.all_matches()
  rr = csv_unwrap(rr.record_result(ms[0].id, 2, 0))
  rr = csv_unwrap(rr.record_result(ms[1].id, 2, 1))
  rr = csv_unwrap(rr.record_result(ms[2].id, 0, 2))
  let rows = csv_unwrap(rr.standings(@moonleague.StandingsConfig::default()))
  let csv = @moonleague.export_standings_csv(rows)
  assert_eq(
    csv.has_prefix(
      "rank,team,played,wins,losses,forfeit_losses,points,games_won,games_lost,game_diff\n",
    ),
    true,
  )
  // Negative game_diff values must remain raw numeric (not prefixed with ')
  assert_eq(csv.contains(",-"), true)
  assert_eq(csv.contains(",'-"), false)
  // Header + 3 team rows = 4 lines
  assert_eq(count_occurrences(csv, "\n"), 4)
}

///|
test "CSV formula injection defense neutralizes =, +, -, @, tab, and leading-space triggers" {
  let rows : Array[@moonleague.StandingRow] = [
    {
      rank: 1,
      team: "=CMD|' /C calc'!A0",
      played: 1,
      wins: 1,
      losses: 0,
      forfeit_losses: 0,
      points: 3,
      games_won: 2,
      games_lost: 0,
      game_diff: 2,
    },
    {
      rank: 2,
      team: "+2+3",
      played: 1,
      wins: 0,
      losses: 1,
      forfeit_losses: 0,
      points: 0,
      games_won: 0,
      games_lost: 2,
      game_diff: -2,
    },
    {
      rank: 3,
      team: "-HYPERLINK(\"http://evil\")",
      played: 1,
      wins: 0,
      losses: 1,
      forfeit_losses: 0,
      points: 0,
      games_won: 1,
      games_lost: 2,
      game_diff: -1,
    },
    {
      rank: 4,
      team: "@SUM(1+1)",
      played: 0,
      wins: 0,
      losses: 0,
      forfeit_losses: 0,
      points: 0,
      games_won: 0,
      games_lost: 0,
      game_diff: 0,
    },
    {
      rank: 5,
      team: "  =1+1",
      played: 0,
      wins: 0,
      losses: 0,
      forfeit_losses: 0,
      points: 0,
      games_won: 0,
      games_lost: 0,
      game_diff: 0,
    },
    {
      rank: 6,
      team: "\t=2+2",
      played: 0,
      wins: 0,
      losses: 0,
      forfeit_losses: 0,
      points: 0,
      games_won: 0,
      games_lost: 0,
      game_diff: 0,
    },
  ]
  let safe_csv = @moonleague.export_standings_csv(rows)
  assert_eq(safe_csv.contains("'=CMD|' /C calc'!A0"), true)
  assert_eq(safe_csv.contains("'+2+3"), true)
  assert_eq(safe_csv.contains("\"'-HYPERLINK(\"\"http://evil\"\")\""), true)
  assert_eq(safe_csv.contains("'@SUM(1+1)"), true)
  assert_eq(safe_csv.contains("'  =1+1"), true)
  assert_eq(safe_csv.contains("'\t=2+2"), true)
  // Numeric negative game_diff stays unprefixed
  assert_eq(safe_csv.contains(",-2\n"), true)
  assert_eq(safe_csv.contains(",-1\n"), true)

  // Raw mode opts out of apostrophe prefixing while keeping RFC 4180 quoting
  let raw_csv = @moonleague.export_standings_csv(
    rows,
    options=@moonleague.CsvOptions::raw(),
  )
  assert_eq(raw_csv.contains(",=CMD|"), true)
  assert_eq(raw_csv.contains(",+2+3,"), true)
  assert_eq(raw_csv.contains("\"-HYPERLINK(\"\"http://evil\"\")\""), true)
}

///|
test "CSV RFC 4180 quoting handles commas, embedded double-quotes, CRLF, and custom delimiters" {
  let rows : Array[@moonleague.StandingRow] = [
    {
      rank: 1,
      team: "Alpha, \"Prime\"\nClub",
      played: 2,
      wins: 2,
      losses: 0,
      forfeit_losses: 0,
      points: 6,
      games_won: 4,
      games_lost: 0,
      game_diff: 4,
    },
    {
      rank: 2,
      team: "星辰战队;Pro",
      played: 2,
      wins: 0,
      losses: 2,
      forfeit_losses: 0,
      points: 0,
      games_won: 0,
      games_lost: 4,
      game_diff: -4,
    },
  ]
  let rfc = @moonleague.export_standings_csv(
    rows,
    options=@moonleague.CsvOptions::rfc4180(),
  )
  assert_eq(rfc.contains("\r\n"), true)
  assert_eq(rfc.contains("\"Alpha, \"\"Prime\"\"\nClub\""), true)
  assert_eq(rfc.contains("星辰战队;Pro"), true)

  // Semicolon delimiter quotes the semicolon team name and omits header when requested
  let semi_opts : @moonleague.CsvOptions = {
    delimiter: ';',
    include_header: false,
    crlf: false,
    sanitize_formulas: true,
  }
  let semi = @moonleague.export_standings_csv(rows, options=semi_opts)
  assert_eq(semi.has_prefix("1;"), true)
  assert_eq(semi.contains("\"星辰战队;Pro\""), true)
  assert_eq(semi.contains("rank;team"), false)
}

///|
test "CSV round-robin export includes odd-team BYEs, completed, forfeit, and pending rows" {
  let mut rr = csv_unwrap(
    @moonleague.generate_round_robin(
      ["T1", "GenG", "BLG"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ),
  )
  let ms = rr.all_matches()
  rr = csv_unwrap(rr.record_result(ms[0].id, 2, 1))
  rr = csv_unwrap(rr.record_forfeit(ms[1].id, ms[1].away))
  let csv = rr.to_csv()
  assert_eq(
    csv.has_prefix(
      "match_id,round,leg,home,away,best_of,status,home_score,away_score,winner\n",
    ),
    true,
  )
  assert_eq(csv.contains(",completed,2,1,\{ms[0].home}\n"), true)
  assert_eq(csv.contains(",forfeit,0,2,\{ms[1].away}\n"), true)
  assert_eq(csv.contains(",pending,,,\n"), true)
  // 3 rounds => 3 BYE rows
  assert_eq(count_occurrences(csv, ",BYE,3,bye,,,"), 3)
  // Header + 3 matches + 3 BYEs = 7 lines
  assert_eq(count_occurrences(csv, "\n"), 7)
}

///|
test "CSV double-leg round-robin export emits both legs accurately" {
  let rr = csv_unwrap(
    @moonleague.generate_round_robin(
      ["A", "B", "C", "D"],
      @moonleague.SeriesFormat::bo1(),
      true,
    ),
  )
  let csv = @moonleague.export_round_robin_csv(rr)
  // 4 teams double leg = 12 matches + 1 header = 13 lines
  assert_eq(count_occurrences(csv, "\n"), 13)
  assert_eq(csv.contains(",1,1,"), true)
  assert_eq(csv.contains(",4,2,"), true)
}

///|
test "CSV Swiss tournament and standings export include Buchholz, Median-Buchholz, and odd BYEs" {
  let mut sw = csv_unwrap(
    @moonleague.generate_swiss(
      ["T1", "GenG", "BLG", "G2", "TL"],
      3,
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SwissConfig::default(),
    ),
  )
  for r = 0; r < 3; r = r + 1 {
    let ms = sw.rounds[r].matches
    for j = 0; j < ms.length(); j = j + 1 {
      sw = csv_unwrap(sw.record_result(ms[j].id, 2, j % 2))
    }
    if r < 2 {
      sw = csv_unwrap(sw.pair_next_round())
    }
  }
  let sched_csv = sw.to_csv()
  assert_eq(
    sched_csv.has_prefix(
      "match_id,round,home,away,best_of,status,home_score,away_score,winner\n",
    ),
    true,
  )
  // 3 rounds x (2 matches + 1 BYE) + header = 10 lines
  assert_eq(count_occurrences(sched_csv, "\n"), 10)
  assert_eq(count_occurrences(sched_csv, ",BYE,3,bye,,,"), 3)

  let rows = csv_unwrap(sw.standings())
  let st_csv = @moonleague.export_swiss_standings_csv(rows)
  assert_eq(
    st_csv.has_prefix(
      "rank,seed,team,played,wins,losses,byes,forfeit_losses,points,buchholz,median_buchholz,games_won,games_lost,game_diff\n",
    ),
    true,
  )
  assert_eq(count_occurrences(st_csv, "\n"), 6)
}

///|
test "CSV single-elimination bracket export emits round names, BYEs, waiting, and feeder links" {
  let mut b = csv_unwrap(
    @moonleague.generate_single_elimination_with_finals(
      ["T1", "GenG", "BLG", "G2", "TL"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ),
  )
  let playable = b.playable_matches()
  b = csv_unwrap(b.record_result(playable[0].id, 2, 1))
  let csv = b.to_csv()
  assert_eq(
    csv.has_prefix(
      "match_id,round,round_name,position,home,away,best_of,status,home_score,away_score,winner,next_match_id,next_slot\n",
    ),
    true,
  )
  assert_eq(csv.contains(",Quarterfinals,"), true)
  assert_eq(csv.contains(",Semifinals,"), true)
  assert_eq(csv.contains(",Final,"), true)
  assert_eq(csv.contains(",BYE,"), true)
  assert_eq(csv.contains(",bye,,,"), true)
  assert_eq(csv.contains(",waiting,,,"), true)
  assert_eq(csv.contains(",completed,2,1,"), true)
  assert_eq(csv.contains(",home\n") || csv.contains(",away\n"), true)
}

///|
test "CSV double-elimination export covers winners, losers, grand final, reset, and not_needed" {
  let mut de_no_reset = csv_unwrap(
    @moonleague.generate_double_elimination_with_options(
      ["T1", "GenG", "BLG", "G2", "TL"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
      true,
    ),
  )
  // Let WB champion win Grand Final so GrandFinalReset becomes not_needed
  while !de_no_reset.is_complete() {
    let m = de_no_reset.playable_matches()[0]
    let w = m.format.wins_needed()
    de_no_reset = csv_unwrap(de_no_reset.record_result(m.id, w, 0))
  }
  let csv1 = de_no_reset.to_csv()
  assert_eq(
    csv1.has_prefix(
      "match_id,side,round,round_name,position,home,away,best_of,status,home_score,away_score,winner,winner_next_match_id,loser_next_match_id\n",
    ),
    true,
  )
  assert_eq(csv1.contains(",winners,"), true)
  assert_eq(csv1.contains(",losers,"), true)
  assert_eq(csv1.contains(",grand_final,"), true)
  assert_eq(csv1.contains(",grand_final_reset,"), true)
  assert_eq(csv1.contains(",not_needed,"), true)
  assert_eq(csv1.contains(",bye,"), true)
  assert_eq(csv1.contains(",double_bye,"), true)

  // Now trigger Grand Final Reset and verify completed reset row
  let mut de_reset = csv_unwrap(
    @moonleague.generate_double_elimination_with_options(
      ["T1", "GenG", "BLG", "G2"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
      true,
    ),
  )
  while !de_reset.is_complete() {
    let m = de_reset.playable_matches()[0]
    let (h, a) = match m.side {
      GrandFinal => (1, 3)
      GrandFinalReset => (2, 3)
      _ => (2, 0)
    }
    de_reset = csv_unwrap(de_reset.record_result(m.id, h, a))
  }
  let csv2 = de_reset.to_csv()
  assert_eq(csv2.contains(",grand_final_reset,"), true)
  assert_eq(csv2.contains(",completed,2,3,"), true)
}

///|
test "CSV group-stage unified schedule and standings export support single- and double-elim playoffs" {
  let cfg = csv_unwrap(
    @moonleague.GroupStageConfig::default_double_elim(2, 2, true),
  )
  let mut gs = csv_unwrap(
    @moonleague.generate_group_stage(
      ["T1", "GenG", "BLG", "HLE", "G2", "TES", "TL", "FLY"],
      cfg,
    ),
  )
  for g = 1; g <= gs.group_count(); g = g + 1 {
    let ms = gs.get_group(g).unwrap().schedule.all_matches()
    for i = 0; i < ms.length(); i = i + 1 {
      gs = csv_unwrap(gs.record_group_result(g, ms[i].id, 2, i % 2))
    }
  }
  gs = csv_unwrap(gs.advance_to_playoffs())

  let sched_csv = gs.to_csv()
  assert_eq(
    sched_csv.has_prefix(
      "stage,group,side,match_id,round,round_name,leg,position,home,away,best_of,status,home_score,away_score,winner\n",
    ),
    true,
  )
  assert_eq(sched_csv.contains("group_stage,Group A,group,"), true)
  assert_eq(sched_csv.contains("group_stage,Group B,group,"), true)
  assert_eq(sched_csv.contains("playoffs,,winners,"), true)
  assert_eq(sched_csv.contains("playoffs,,losers,"), true)
  assert_eq(sched_csv.contains("playoffs,,grand_final,"), true)

  let st_csv = csv_unwrap(gs.to_standings_csv())
  assert_eq(
    st_csv.has_prefix(
      "group,rank,team,played,wins,losses,forfeit_losses,points,games_won,games_lost,game_diff\n",
    ),
    true,
  )
  // Header + 8 teams across 2 groups = 9 lines
  assert_eq(count_occurrences(st_csv, "\n"), 9)
  assert_eq(st_csv.contains("Group A,1,"), true)
  assert_eq(st_csv.contains("Group B,1,"), true)
}

///|
test "CSV group-stage export handles odd-sized groups with BYEs and single-elim playoffs" {
  let cfg = csv_unwrap(@moonleague.GroupStageConfig::default_single_elim(2, 2))
  let mut gs = csv_unwrap(
    @moonleague.generate_group_stage(
      ["T1", "GenG", "BLG", "HLE", "G2", "TES"],
      cfg,
    ),
  )
  for g = 1; g <= gs.group_count(); g = g + 1 {
    let ms = gs.get_group(g).unwrap().schedule.all_matches()
    for i = 0; i < ms.length(); i = i + 1 {
      gs = csv_unwrap(gs.record_group_result(g, ms[i].id, 2, 0))
    }
  }
  gs = csv_unwrap(gs.advance_to_playoffs())
  let csv = @moonleague.export_group_stage_csv(gs)
  // 2 groups of 3 => 3 BYEs per group = 6 BYE rows
  assert_eq(count_occurrences(csv, ",BYE,3,bye,,,"), 6)
  assert_eq(csv.contains("playoffs,,single,"), true)
}

///|
test "CSV export with tab delimiter (TSV) quotes embedded tabs properly" {
  let rr = csv_unwrap(
    @moonleague.generate_round_robin(
      ["Alpha\tBeta", "Gamma"],
      @moonleague.SeriesFormat::bo1(),
      false,
    ),
  )
  let tsv_opts : @moonleague.CsvOptions = {
    delimiter: '\t',
    include_header: true,
    crlf: false,
    sanitize_formulas: true,
  }
  let tsv = rr.to_csv(options=tsv_opts)
  assert_eq(tsv.has_prefix("match_id\tround\tleg\thome\taway\t"), true)
  assert_eq(tsv.contains("\"Alpha\tBeta\""), true)
}

///|
test "CSV export handles forfeit in single-elimination and double-elimination brackets" {
  let mut se = csv_unwrap(
    @moonleague.generate_single_elimination(
      ["T1", "GenG", "BLG", "G2"],
      @moonleague.SeriesFormat::bo3(),
    ),
  )
  se = csv_unwrap(se.record_forfeit(1, "T1"))
  let se_csv = se.to_csv()
  assert_eq(se_csv.contains(",forfeit,2,0,T1,"), true)

  let mut de = csv_unwrap(
    @moonleague.generate_double_elimination(
      ["T1", "GenG", "BLG", "G2"],
      @moonleague.SeriesFormat::bo3(),
    ),
  )
  de = csv_unwrap(de.record_forfeit(1, "G2"))
  let de_csv = de.to_csv()
  assert_eq(de_csv.contains(",forfeit,0,2,G2,"), true)
}

///|
test "CSV export with include_header=false and empty standings array yields empty string" {
  let opts : @moonleague.CsvOptions = {
    delimiter: ',',
    include_header: false,
    crlf: false,
    sanitize_formulas: true,
  }
  let empty_std : Array[@moonleague.StandingRow] = []
  assert_eq(@moonleague.export_standings_csv(empty_std, options=opts), "")
  let empty_sw : Array[@moonleague.SwissStandingRow] = []
  assert_eq(@moonleague.export_swiss_standings_csv(empty_sw, options=opts), "")
}

///|
test "CSV export sanitizes team names with leading formula triggers across all tournament types" {
  let teams = ["=T1", "+GenG", "-BLG", "@G2"]
  let se = csv_unwrap(
    @moonleague.generate_single_elimination(
      teams,
      @moonleague.SeriesFormat::bo3(),
    ),
  )
  let se_csv = se.to_csv()
  assert_eq(se_csv.contains("'=T1"), true)
  assert_eq(se_csv.contains("'+GenG"), true)
  assert_eq(se_csv.contains("'-BLG"), true)
  assert_eq(se_csv.contains("'@G2"), true)
}

///|
test "CSV export handles pre-playoffs GroupStageTournament and sanitizes group standings formulas" {
  let cfg = csv_unwrap(@moonleague.GroupStageConfig::default_single_elim(2, 1))
  let gs = csv_unwrap(
    @moonleague.generate_group_stage(
      ["=Alpha", "+Beta", "-Gamma", "@Delta"],
      cfg,
    ),
  )
  let sched_csv = gs.to_csv()
  assert_eq(sched_csv.contains("group_stage,Group A,group,"), true)
  assert_eq(sched_csv.contains("playoffs,"), false)
  assert_eq(sched_csv.contains("'=Alpha"), true)

  let st_csv = csv_unwrap(gs.to_standings_csv())
  assert_eq(st_csv.contains("'=Alpha"), true)
  assert_eq(st_csv.contains("'+Beta"), true)
  assert_eq(st_csv.contains("'-Gamma"), true)
  assert_eq(st_csv.contains("'@Delta"), true)
}

///|
test "CSV export handles minimal 2-team DoubleEliminationBracket without reset" {
  let de = csv_unwrap(
    @moonleague.generate_double_elimination_with_options(
      ["Alpha", "Beta"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
      false,
    ),
  )
  let csv = de.to_csv(options=@moonleague.CsvOptions::rfc4180())
  assert_eq(csv.contains("\r\n"), true)
  assert_eq(csv.contains(",winners,"), true)
  assert_eq(csv.contains(",grand_final,"), true)
  assert_eq(csv.contains(",grand_final_reset,"), false)
}
