///|
fn[T] ical_unwrap(res : Result[T, @moonleague.LeagueError]) -> T {
  match res {
    Ok(v) => v
    Err(err) => abort("Unexpected LeagueError: " + err.message())
  }
}

///|
fn utf8_str_octets(s : String) -> Int32 {
  let mut total = 0
  for ch in s {
    let cp = ch.to_int()
    if cp <= 0x7F {
      total = total + 1
    } else if cp <= 0x7FF {
      total = total + 2
    } else if cp <= 0xFFFF {
      total = total + 3
    } else {
      total = total + 4
    }
  }
  total
}

///|
fn split_crlf_lines(ics : String) -> Array[String] {
  let lines : Array[String] = []
  let sb = StringBuilder()
  let mut i = 0
  let n = ics.length()
  while i < n {
    let ch = ics[i].to_int().unsafe_to_char()
    if ch == '\r' && i + 1 < n && ics[i + 1].to_int().unsafe_to_char() == '\n' {
      lines.push(sb.to_string())
      sb.reset()
      i = i + 2
    } else {
      sb.write_char(ch)
      i = i + 1
    }
  }
  let rem = sb.to_string()
  if !rem.is_empty() {
    lines.push(rem)
  }
  lines
}

///|
fn assert_valid_rfc5545_structure(ics : String) -> Unit raise {
  assert_eq(ics.has_prefix("BEGIN:VCALENDAR\r\n"), true)
  assert_eq(ics.has_suffix("END:VCALENDAR\r\n"), true)
  // Every newline must be CRLF (no bare LF)
  let mut prev_cr = false
  for ch in ics {
    if ch == '\n' {
      assert_eq(prev_cr, true)
    }
    prev_cr = ch == '\r'
  }
  let lines = split_crlf_lines(ics)
  let mut in_event = false
  let uids : Map[String, Bool] = Map([])
  for i = 0; i < lines.length(); i = i + 1 {
    let line = lines[i]
    // RFC 5545 Section 3.1: every physical line <= 75 UTF-8 octets
    assert_eq(utf8_str_octets(line) <= 75, true)
    if line == "BEGIN:VEVENT" {
      assert_eq(in_event, false)
      in_event = true
    } else if line == "END:VEVENT" {
      assert_eq(in_event, true)
      in_event = false
    } else if line.has_prefix("UID:") {
      assert_eq(uids.contains(line), false)
      uids[line] = true
    }
  }
  assert_eq(in_event, false)
}

///|
fn count_vevents(ics : String) -> Int32 {
  let lines = split_crlf_lines(ics)
  let mut count = 0
  for i = 0; i < lines.length(); i = i + 1 {
    if lines[i] == "BEGIN:VEVENT" {
      count = count + 1
    }
  }
  count
}

///|
fn unfold_ical(ics : String) -> String {
  let lines = split_crlf_lines(ics)
  let sb = StringBuilder()
  for i = 0; i < lines.length(); i = i + 1 {
    let line = lines[i]
    if line.has_prefix(" ") && i > 0 {
      sb.write_string(line[1:line.length()].to_owned())
    } else {
      if i > 0 {
        sb.write_string("\r\n")
      }
      sb.write_string(line)
    }
  }
  sb.write_string("\r\n")
  sb.to_string()
}

///|
test "UtcDateTime::new enforces Gregorian leap-year rules and bounds" {
  // Valid leap days: 2000 (div by 400), 2024 (div by 4)
  let y2k = ical_unwrap(@moonleague.UtcDateTime::new(2000, 2, 29, 23, 59, 59))
  assert_eq(y2k.to_ical_string(), "20000229T235959Z")
  let y2024 = ical_unwrap(@moonleague.UtcDateTime::new(2024, 2, 29, 0, 0, 0))
  assert_eq(y2024.to_ical_string(), "20240229T000000Z")

  // Invalid leap days: 2100 (century non-400), 2023 (common year)
  assert_eq(
    @moonleague.UtcDateTime::new(2100, 2, 29, 12, 0, 0)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )
  assert_eq(
    @moonleague.UtcDateTime::new(2023, 2, 29, 12, 0, 0)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )

  // Boundary rejections: year, month, day, hour, minute, second
  assert_eq(
    @moonleague.UtcDateTime::new(1969, 12, 31, 23, 59, 59)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )
  assert_eq(
    @moonleague.UtcDateTime::new(10000, 1, 1, 0, 0, 0)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )
  assert_eq(
    @moonleague.UtcDateTime::new(2026, 0, 1, 0, 0, 0)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )
  assert_eq(
    @moonleague.UtcDateTime::new(2026, 4, 31, 0, 0, 0)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )
  assert_eq(
    @moonleague.UtcDateTime::new(2026, 5, 1, 24, 0, 0)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )
  assert_eq(
    @moonleague.UtcDateTime::new(2026, 5, 1, 12, 60, 0)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )
  assert_eq(
    @moonleague.UtcDateTime::new(2026, 5, 1, 12, 0, 60)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )
}

///|
test "UtcDateTime::add_minutes crosses leap days, year boundaries, and rejects out-of-range deltas" {
  // Leap year transition: 2024-02-28 23:30 + 90 min -> 2024-02-29 01:00
  let feb28 = ical_unwrap(@moonleague.UtcDateTime::new(2024, 2, 28, 23, 30, 0))
  assert_eq(
    ical_unwrap(feb28.add_minutes(90L)).to_ical_string(),
    "20240229T010000Z",
  )

  // Common year transition: 2026-02-28 23:30 + 90 min -> 2026-03-01 01:00
  let feb28_26 = ical_unwrap(
    @moonleague.UtcDateTime::new(2026, 2, 28, 23, 30, 0),
  )
  assert_eq(
    ical_unwrap(feb28_26.add_minutes(90L)).to_ical_string(),
    "20260301T010000Z",
  )

  // New Year rollover: 2026-12-31 23:45 + 30 min -> 2027-01-01 00:15
  let nye = ical_unwrap(@moonleague.UtcDateTime::new(2026, 12, 31, 23, 45, 0))
  assert_eq(
    ical_unwrap(nye.add_minutes(30L)).to_ical_string(),
    "20270101T001500Z",
  )

  // Negative delta across epoch rejected
  let epoch = ical_unwrap(@moonleague.UtcDateTime::new(1970, 1, 1, 0, 10, 0))
  assert_eq(
    epoch.add_minutes(-20L)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )

  // Huge delta guarded against Int64 overflow
  assert_eq(
    epoch.add_minutes(9_000_000_000L)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )
}

///|
test "iCalendar options validation rejects empty/multiline prod_id, bad uid_domain, and invalid intervals" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 6, 1, 10, 0, 0))
  let rr = ical_unwrap(
    @moonleague.generate_round_robin(
      ["A", "B"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ),
  )
  let base = @moonleague.IcalOptions::default(start)

  let bad_prod : @moonleague.IcalOptions = { ..base, prod_id: "Line1\nLine2", }
  assert_eq(
    rr.to_ical(bad_prod)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )

  let bad_domain : @moonleague.IcalOptions = {
    ..base,
    uid_domain: "bad@domain.local",
  }
  assert_eq(
    rr.to_ical(bad_domain)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )

  let bad_dur : @moonleague.IcalOptions = { ..base, match_duration_minutes: 0, }
  assert_eq(
    rr.to_ical(bad_dur)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )

  let bad_dur_hi : @moonleague.IcalOptions = {
    ..base,
    match_duration_minutes: 10081,
  }
  assert_eq(
    rr.to_ical(bad_dur_hi)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )

  let bad_mi : @moonleague.IcalOptions = { ..base, match_interval_minutes: -5, }
  assert_eq(
    rr.to_ical(bad_mi) is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )

  let bad_ri : @moonleague.IcalOptions = { ..base, round_interval_minutes: -1, }
  assert_eq(
    rr.to_ical(bad_ri) is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )

  let bad_dtstamp : @moonleague.IcalOptions = {
    ..base,
    dtstamp: Some({
      year: 2026,
      month: 2,
      day: 30,
      hour: 0,
      minute: 0,
      second: 0,
    }),
  }
  assert_eq(
    rr.to_ical(bad_dtstamp)
    is Err(@moonleague.LeagueError::InvalidCalendarConfig(_)),
    true,
  )
}

///|
test "iCalendar RFC 5545 text escaping and 75-octet UTF-8 folding never split multi-byte CJK or emoji" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 7, 1, 14, 0, 0))
  let long_cjk = "中国赛区总决赛冠军之师，星辰；电竞\\俱乐部🏆🔥超长队伍名称测试用于验证UTF8多字节字符在七十五字节折行处绝对不会被截断"
  let rr = ical_unwrap(
    @moonleague.generate_round_robin(
      [long_cjk, "Team, Semi;Back\\Slash"],
      @moonleague.SeriesFormat::bo5(),
      false,
    ),
  )
  let opts = @moonleague.IcalOptions::default(
    start,
    calendar_name="MoonLeague; 秋季赛, 2026\\Pro",
    location="上海梅赛德斯-奔驰文化中心, Arena; Hall\\A",
  )
  let ics = ical_unwrap(rr.to_ical(opts))
  assert_valid_rfc5545_structure(ics)
  let unfolded = unfold_ical(ics)
  assert_eq(
    unfolded.contains("X-WR-CALNAME:MoonLeague\\; 秋季赛\\, 2026\\\\Pro\r\n"),
    true,
  )
  assert_eq(
    unfolded.contains(
      "LOCATION:上海梅赛德斯-奔驰文化中心\\, Arena\\; Hall\\\\A\r\n",
    ),
    true,
  )
  assert_eq(unfolded.contains("Team\\, Semi\\;Back\\\\Slash"), true)
  // Verify folding actually occurred
  assert_eq(ics.contains("\r\n "), true)
}

///|
test "iCalendar round-robin export omits BYEs, supports broadcast slots, and filters completed matches" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 8, 10, 12, 0, 0))
  let mut rr = ical_unwrap(
    @moonleague.generate_round_robin(
      ["T1", "GenG", "BLG", "G2"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ),
  )
  let ms = rr.all_matches()
  rr = ical_unwrap(rr.record_result(ms[0].id, 2, 1))
  rr = ical_unwrap(rr.record_forfeit(ms[1].id, ms[1].home))

  let opts = @moonleague.IcalOptions::broadcast(
    start,
    calendar_name="LCK Broadcast",
    location="LoL Park",
  )
  let full_ics = ical_unwrap(rr.to_ical(opts))
  assert_valid_rfc5545_structure(full_ics)
  assert_eq(count_vevents(full_ics), 6)
  let unfolded = unfold_ical(full_ics)
  assert_eq(unfolded.contains("DTSTART:20260810T120000Z\r\n"), true)
  assert_eq(unfolded.contains("DTEND:20260810T130000Z\r\n"), true)
  // Second match in Round 1 starts +90 min -> 13:30
  assert_eq(unfolded.contains("DTSTART:20260810T133000Z\r\n"), true)
  // Round 2 starts +1440 min -> next day 12:00
  assert_eq(unfolded.contains("DTSTART:20260811T120000Z\r\n"), true)
  assert_eq(unfolded.contains("(2:1)"), true)
  assert_eq(unfolded.contains("(FF 2:0\\,"), true)

  // include_completed = false omits the 2 decided matches -> 4 remaining events
  let pending_only : @moonleague.IcalOptions = {
    ..opts,
    include_completed: false,
  }
  let filtered_ics = ical_unwrap(rr.to_ical(pending_only))
  assert_valid_rfc5545_structure(filtered_ics)
  assert_eq(count_vevents(filtered_ics), 4)
}

///|
test "iCalendar double-leg round-robin includes Leg tags in summaries" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 9, 1, 18, 0, 0))
  let rr = ical_unwrap(
    @moonleague.generate_round_robin(
      ["A", "B", "C"],
      @moonleague.SeriesFormat::bo1(),
      true,
    ),
  )
  let ics = ical_unwrap(rr.to_ical(@moonleague.IcalOptions::default(start)))
  assert_valid_rfc5545_structure(ics)
  // 3 teams double-leg = 6 actual matches (6 BYEs omitted)
  assert_eq(count_vevents(ics), 6)
  let unfolded = unfold_ical(ics)
  assert_eq(unfolded.contains("[Leg 1 R1]"), true)
  assert_eq(unfolded.contains("[Leg 2 R4]"), true)
}

///|
test "iCalendar Swiss export omits BYEs and generates unique UIDs across rounds" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 10, 1, 10, 0, 0))
  let mut sw = ical_unwrap(
    @moonleague.generate_swiss(
      ["T1", "GenG", "BLG", "G2", "TL"],
      2,
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SwissConfig::default(),
    ),
  )
  let r1 = sw.rounds[0].matches
  sw = ical_unwrap(sw.record_result(r1[0].id, 2, 0))
  sw = ical_unwrap(sw.record_result(r1[1].id, 1, 2))
  sw = ical_unwrap(sw.pair_next_round())

  let opts = @moonleague.IcalOptions::default(start)
  let ics = ical_unwrap(sw.to_ical(opts))
  assert_valid_rfc5545_structure(ics)
  // 2 rounds x 2 matches = 4 events (2 BYEs omitted)
  assert_eq(count_vevents(ics), 4)
  let unfolded = unfold_ical(ics)
  assert_eq(unfolded.contains("UID:moonleague-swiss-r1-m"), true)
  assert_eq(unfolded.contains("UID:moonleague-swiss-r2-m"), true)
  assert_eq(unfolded.contains("CATEGORIES:MoonLeague,Swiss\r\n"), true)
}

///|
test "iCalendar single-elimination export omits BYEs and marks TBD matches TENTATIVE" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 10, 15, 16, 0, 0))
  let b = ical_unwrap(
    @moonleague.generate_single_elimination_with_finals(
      ["T1", "GenG", "BLG", "G2", "TL"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
    ),
  )
  let opts = @moonleague.IcalOptions::default(start)
  let ics_with_tbd = ical_unwrap(b.to_ical(opts))
  assert_valid_rfc5545_structure(ics_with_tbd)
  // 5 teams => 4 real matches (1 QF playable + 2 SF + 1 GF), 3 BYEs omitted
  assert_eq(count_vevents(ics_with_tbd), 4)
  let unfolded = unfold_ical(ics_with_tbd)
  assert_eq(unfolded.contains("STATUS:CONFIRMED\r\n"), true)
  assert_eq(unfolded.contains("STATUS:TENTATIVE\r\n"), true)
  assert_eq(unfolded.contains("vs TBD"), true)

  // With include_tbd = false, only the playable matches (QF1 + SF2 where both seeds are known) remain
  let no_tbd : @moonleague.IcalOptions = { ..opts, include_tbd: false, }
  let ics_no_tbd = ical_unwrap(b.to_ical(no_tbd))
  assert_valid_rfc5545_structure(ics_no_tbd)
  assert_eq(count_vevents(ics_no_tbd), 2)
  assert_eq(unfold_ical(ics_no_tbd).contains("STATUS:TENTATIVE"), false)
}

///|
test "iCalendar double-elimination handles Bye, DoubleBye, NotNeeded, and active GrandFinalReset" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 11, 1, 9, 0, 0))
  let opts = @moonleague.IcalOptions::default(start)

  // Case 1: WB champion wins Grand Final -> Reset is NotNeeded -> omitted from .ics
  let mut de1 = ical_unwrap(
    @moonleague.generate_double_elimination_with_options(
      ["T1", "GenG", "BLG", "G2", "TL"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
      true,
    ),
  )
  while !de1.is_complete() {
    let m = de1.playable_matches()[0]
    de1 = ical_unwrap(de1.record_result(m.id, m.format.wins_needed(), 0))
  }
  let ics1 = ical_unwrap(de1.to_ical(opts))
  assert_valid_rfc5545_structure(ics1)
  // 5 teams without reset => exactly 2*5 - 2 = 8 real matches
  assert_eq(count_vevents(ics1), 8)
  assert_eq(unfold_ical(ics1).contains("Grand Final Reset"), false)

  // Case 2: LB champion wins Grand Final -> Reset triggered -> 2*5 - 1 = 9 real matches
  let mut de2 = ical_unwrap(
    @moonleague.generate_double_elimination_with_options(
      ["T1", "GenG", "BLG", "G2", "TL"],
      @moonleague.SeriesFormat::bo3(),
      @moonleague.SeriesFormat::bo5(),
      true,
    ),
  )
  while !de2.is_complete() {
    let m = de2.playable_matches()[0]
    let (h, a) = match m.side {
      GrandFinal => (1, 3)
      GrandFinalReset => (2, 3)
      _ => (2, 0)
    }
    de2 = ical_unwrap(de2.record_result(m.id, h, a))
  }
  let ics2 = ical_unwrap(de2.to_ical(opts))
  assert_valid_rfc5545_structure(ics2)
  assert_eq(count_vevents(ics2), 9)
  assert_eq(unfold_ical(ics2).contains("[Grand Final Reset]"), true)
}

///|
test "iCalendar multi-stage group-to-playoffs orders playoffs chronologically after group stage" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 12, 1, 10, 0, 0))
  let cfg = ical_unwrap(@moonleague.GroupStageConfig::default_single_elim(2, 2))
  let mut gs = ical_unwrap(
    @moonleague.generate_group_stage(
      ["T1", "GenG", "BLG", "HLE", "G2", "TES", "TL", "FLY"],
      cfg,
    ),
  )
  for g = 1; g <= gs.group_count(); g = g + 1 {
    let ms = gs.get_group(g).unwrap().schedule.all_matches()
    for i = 0; i < ms.length(); i = i + 1 {
      gs = ical_unwrap(gs.record_group_result(g, ms[i].id, 2, 0))
    }
  }
  gs = ical_unwrap(gs.advance_to_playoffs())

  let opts = @moonleague.IcalOptions::default(start)
  let ics = ical_unwrap(gs.to_ical(opts))
  assert_valid_rfc5545_structure(ics)
  // 2 groups x 6 group matches + 3 playoff matches = 15 events
  assert_eq(count_vevents(ics), 15)
  let unfolded = unfold_ical(ics)
  // Group stage has 3 rounds (r = 0, 1, 2 -> 10:00, 12:00, 14:00)
  // Playoffs start at round_offset = 3 -> Semifinals at 16:00, Grand Final at 18:00
  assert_eq(unfolded.contains("DTSTART:20261201T160000Z\r\n"), true)
  assert_eq(unfolded.contains("DTSTART:20261201T180000Z\r\n"), true)
  assert_eq(unfolded.contains("UID:moonleague-gs-g1-m"), true)
  assert_eq(unfolded.contains("UID:moonleague-gs-po-m"), true)
}

///|
test "iCalendar multi-stage with double-elimination playoffs exports all stages cleanly" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 12, 5, 10, 0, 0))
  let cfg = ical_unwrap(
    @moonleague.GroupStageConfig::default_double_elim(2, 2, false),
  )
  let mut gs = ical_unwrap(
    @moonleague.generate_group_stage(
      ["T1", "GenG", "BLG", "HLE", "G2", "TES", "TL", "FLY"],
      cfg,
    ),
  )
  for g = 1; g <= gs.group_count(); g = g + 1 {
    let ms = gs.get_group(g).unwrap().schedule.all_matches()
    for i = 0; i < ms.length(); i = i + 1 {
      gs = ical_unwrap(gs.record_group_result(g, ms[i].id, 2, 1))
    }
  }
  gs = ical_unwrap(gs.advance_to_playoffs())
  let ics = ical_unwrap(gs.to_ical(@moonleague.IcalOptions::default(start)))
  assert_valid_rfc5545_structure(ics)
  // 12 group matches + 6 double-elim (4 teams, allow_reset=false) = 18 events
  assert_eq(count_vevents(ics), 18)
  assert_eq(unfold_ical(ics).contains("Double-Elimination"), true)
}

///|
test "iCalendar custom dtstamp overrides default start_time DTSTAMP" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 11, 20, 15, 0, 0))
  let stamp = ical_unwrap(@moonleague.UtcDateTime::new(2026, 11, 1, 8, 30, 45))
  let rr = ical_unwrap(
    @moonleague.generate_round_robin(
      ["Alpha", "Beta"],
      @moonleague.SeriesFormat::bo3(),
      false,
    ),
  )
  let opts : @moonleague.IcalOptions = {
    ..@moonleague.IcalOptions::default(start),
    dtstamp: Some(stamp),
  }
  let ics = ical_unwrap(rr.to_ical(opts))
  assert_valid_rfc5545_structure(ics)
  let unfolded = unfold_ical(ics)
  assert_eq(unfolded.contains("DTSTAMP:20261101T083045Z\r\n"), true)
  assert_eq(unfolded.contains("DTSTART:20261120T150000Z\r\n"), true)
}

///|
test "iCalendar omits X-WR-CALNAME and LOCATION when blank" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 5, 1, 10, 0, 0))
  let rr = ical_unwrap(
    @moonleague.generate_round_robin(
      ["Alpha", "Beta"],
      @moonleague.SeriesFormat::bo1(),
      false,
    ),
  )
  let opts : @moonleague.IcalOptions = {
    ..@moonleague.IcalOptions::default(
      start,
      calendar_name="   ",
      location="  ",
    ),
  }
  let ics = ical_unwrap(rr.to_ical(opts))
  assert_valid_rfc5545_structure(ics)
  assert_eq(ics.contains("X-WR-CALNAME"), false)
  assert_eq(ics.contains("LOCATION:"), false)
}

///|
test "iCalendar export is deterministic across repeated invocations" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 6, 15, 12, 0, 0))
  let b = ical_unwrap(
    @moonleague.generate_double_elimination(
      ["T1", "GenG", "BLG", "G2", "TL", "FLY"],
      @moonleague.SeriesFormat::bo3(),
    ),
  )
  let opts = @moonleague.IcalOptions::broadcast(start)
  let a1 = ical_unwrap(b.to_ical(opts))
  let a2 = ical_unwrap(b.to_ical(opts))
  assert_eq(a1, a2)
  assert_valid_rfc5545_structure(a1)
}

///|
test "iCalendar renders Forfeit summaries in Single- and Double-Elim brackets" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 9, 10, 12, 0, 0))
  let opts = @moonleague.IcalOptions::default(start)

  let mut se = ical_unwrap(
    @moonleague.generate_single_elimination(
      ["T1", "GenG", "BLG", "G2"],
      @moonleague.SeriesFormat::bo3(),
    ),
  )
  se = ical_unwrap(se.record_forfeit(1, "T1"))
  let se_ics = ical_unwrap(se.to_ical(opts))
  assert_valid_rfc5545_structure(se_ics)
  assert_eq(unfold_ical(se_ics).contains("(FF 2:0\\, T1 wins)"), true)

  let mut de = ical_unwrap(
    @moonleague.generate_double_elimination(
      ["T1", "GenG", "BLG", "G2"],
      @moonleague.SeriesFormat::bo3(),
    ),
  )
  de = ical_unwrap(de.record_forfeit(1, "G2"))
  let de_ics = ical_unwrap(de.to_ical(opts))
  assert_valid_rfc5545_structure(de_ics)
  assert_eq(unfold_ical(de_ics).contains("(FF 0:2\\, G2 wins)"), true)
}

///|
test "iCalendar handles pre-playoffs GroupStage and empty filtered calendar cleanly" {
  let start = ical_unwrap(@moonleague.UtcDateTime::new(2026, 11, 15, 10, 0, 0))
  let cfg = ical_unwrap(@moonleague.GroupStageConfig::default_single_elim(2, 1))
  let gs = ical_unwrap(
    @moonleague.generate_group_stage(["A", "B", "C", "D"], cfg),
  )
  let gs_ics = ical_unwrap(gs.to_ical(@moonleague.IcalOptions::default(start)))
  assert_valid_rfc5545_structure(gs_ics)
  // 2 groups of 2 => 1 match per group = 2 events, zero playoff events
  assert_eq(count_vevents(gs_ics), 2)

  // Completed 2-team bracket with include_completed=false emits a valid 0-event VCALENDAR
  let mut b = ical_unwrap(
    @moonleague.generate_single_elimination(
      ["A", "B"],
      @moonleague.SeriesFormat::bo1(),
    ),
  )
  b = ical_unwrap(b.record_result(1, 1, 0))
  let no_done : @moonleague.IcalOptions = {
    ..@moonleague.IcalOptions::default(start),
    include_completed: false,
  }
  let empty_ics = ical_unwrap(b.to_ical(no_done))
  assert_valid_rfc5545_structure(empty_ics)
  assert_eq(count_vevents(empty_ics), 0)
}
