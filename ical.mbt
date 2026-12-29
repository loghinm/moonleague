///|
/// Validated UTC calendar timestamp (`YYYYMMDDTHHMMSSZ`) used for deterministic,
/// zero-IO RFC 5545 iCalendar export across all MoonBit targets (`wasm`, `js`, `native`).
#derive(Eq, Debug)
pub(all) struct UtcDateTime {
  year : Int32
  month : Int32
  day : Int32
  hour : Int32
  minute : Int32
  second : Int32
}

///|
fn is_leap_year(year : Int32) -> Bool {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
fn validate_utc_datetime(
  dt : UtcDateTime,
  label : String,
) -> Result[Unit, LeagueError] {
  if dt.year < 1970 || dt.year > 9999 {
    return Err(
      InvalidCalendarConfig(
        "\{label} year must be between 1970 and 9999, got \{dt.year}",
      ),
    )
  }
  if dt.month < 1 || dt.month > 12 {
    return Err(
      InvalidCalendarConfig(
        "\{label} month must be between 1 and 12, got \{dt.month}",
      ),
    )
  }
  let dim = days_in_month(dt.year, dt.month)
  if dt.day < 1 || dt.day > dim {
    return Err(
      InvalidCalendarConfig(
        "\{label} day must be between 1 and \{dim} for \{dt.year}-\{dt.month}, got \{dt.day}",
      ),
    )
  }
  if dt.hour < 0 || dt.hour > 23 {
    return Err(
      InvalidCalendarConfig(
        "\{label} hour must be between 0 and 23, got \{dt.hour}",
      ),
    )
  }
  if dt.minute < 0 || dt.minute > 59 {
    return Err(
      InvalidCalendarConfig(
        "\{label} minute must be between 0 and 59, got \{dt.minute}",
      ),
    )
  }
  if dt.second < 0 || dt.second > 59 {
    return Err(
      InvalidCalendarConfig(
        "\{label} second must be between 0 and 59, got \{dt.second}",
      ),
    )
  }
  Ok(())
}

///|
/// Construct a validated `UtcDateTime`.
/// Enforces Gregorian calendar rules (including century & 400-year leap years)
/// and valid UTC wall-clock bounds (`1970..=9999`).
pub fn UtcDateTime::new(
  year : Int32,
  month : Int32,
  day : Int32,
  hour : Int32,
  minute : Int32,
  second : Int32,
) -> Result[UtcDateTime, LeagueError] {
  let dt : UtcDateTime = { year, month, day, hour, minute, second, }
  match validate_utc_datetime(dt, "datetime") {
    Ok(_) => Ok(dt)
    Err(err) => Err(err)
  }
}

///|
/// Howard Hinnant's exact Gregorian civil-date to days-since-1970-01-01 conversion.
fn days_from_civil(year : Int64, month : Int64, day : Int64) -> Int64 {
  let y = if month <= 2L { year - 1L } else { year }
  let era = (if y >= 0L { y } else { y - 399L }) / 400L
  let yoe = y - era * 400L
  let m_adj = if month > 2L { month - 3L } else { month + 9L }
  let doy = (153L * m_adj + 2L) / 5L + day - 1L
  let doe = yoe * 365L + yoe / 4L - yoe / 100L + doy
  era * 146097L + doe - 719468L
}

///|
/// Howard Hinnant's exact days-since-1970-01-01 to Gregorian civil-date conversion.
fn civil_from_days(z_in : Int64) -> (Int32, Int32, Int32) {
  let z = z_in + 719468L
  let era = (if z >= 0L { z } else { z - 146096L }) / 146097L
  let doe = z - era * 146097L
  let yoe = (doe - doe / 1460L + doe / 36524L - doe / 146096L) / 365L
  let y = yoe + era * 400L
  let doy = doe - (365L * yoe + yoe / 4L - yoe / 100L)
  let mp = (5L * doy + 2L) / 153L
  let d = doy - (153L * mp + 2L) / 5L + 1L
  let m = if mp < 10L { mp + 3L } else { mp - 9L }
  let final_y = if m <= 2L { y + 1L } else { y }
  (final_y.to_int(), m.to_int(), d.to_int())
}

///|
/// Advance a validated `UtcDateTime` by `delta_minutes` (must stay within `1970..=9999`).
pub fn UtcDateTime::add_minutes(
  self : UtcDateTime,
  delta_minutes : Int64,
) -> Result[UtcDateTime, LeagueError] {
  match validate_utc_datetime(self, "datetime") {
    Err(err) => return Err(err)
    Ok(_) => ()
  }
  if delta_minutes > 5_000_000_000L || delta_minutes < -5_000_000_000L {
    return Err(
      InvalidCalendarConfig(
        "Computed timestamp delta exceeds supported 1970..=9999 UTC range",
      ),
    )
  }
  let base_days = days_from_civil(
    self.year.to_int64(),
    self.month.to_int64(),
    self.day.to_int64(),
  )
  let base_secs = base_days * 86400L +
    self.hour.to_int64() * 3600L +
    self.minute.to_int64() * 60L +
    self.second.to_int64()
  let total_secs = base_secs + delta_minutes * 60L
  if total_secs < 0L {
    return Err(
      InvalidCalendarConfig("Computed timestamp precedes 1970-01-01T00:00:00Z"),
    )
  }
  let new_days = total_secs / 86400L
  let rem = total_secs % 86400L
  let hour = (rem / 3600L).to_int()
  let minute = (rem % 3600L / 60L).to_int()
  let second = (rem % 60L).to_int()
  let (year, month, day) = civil_from_days(new_days)
  UtcDateTime::new(year, month, day, hour, minute, second)
}

///|
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
fn pad4(n : Int32) -> String {
  if n < 10 {
    "000\{n}"
  } else if n < 100 {
    "00\{n}"
  } else if n < 1000 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
/// Format this timestamp as an RFC 5545 UTC date-time (`YYYYMMDDTHHMMSSZ`).
pub fn UtcDateTime::to_ical_string(self : UtcDateTime) -> String {
  "\{pad4(self.year)}\{pad2(self.month)}\{pad2(self.day)}T\{pad2(self.hour)}\{pad2(self.minute)}\{pad2(self.second)}Z"
}

///|
/// Configuration options for RFC 5545 iCalendar (`.ics`) export.
///
/// Match start time for logical round index `r >= 0` and slot index `s >= 0` within that round:
/// `start_time + r * round_interval_minutes + s * match_interval_minutes`.
/// Match end time is `match_start + match_duration_minutes`.
#derive(Eq, Debug)
pub(all) struct IcalOptions {
  calendar_name : String
  prod_id : String
  uid_domain : String
  start_time : UtcDateTime
  dtstamp : UtcDateTime?
  match_duration_minutes : Int32
  match_interval_minutes : Int32
  round_interval_minutes : Int32
  location : String?
  include_completed : Bool
  include_tbd : Bool
}

///|
/// Default iCalendar options:
/// - `match_duration_minutes = 60`
/// - `match_interval_minutes = 0` (parallel tables/lobbies within the same round)
/// - `round_interval_minutes = 120` (2 hours between consecutive rounds)
/// - `include_completed = true`, `include_tbd = true`
pub fn IcalOptions::default(
  start_time : UtcDateTime,
  calendar_name~ : String = "MoonLeague Schedule",
  location? : String,
) -> IcalOptions {
  {
    calendar_name,
    prod_id: "-//MoonLeague//Tournament Scheduler//EN",
    uid_domain: "moonleague.local",
    start_time,
    dtstamp: None,
    match_duration_minutes: 60,
    match_interval_minutes: 0,
    round_interval_minutes: 120,
    location,
    include_completed: true,
    include_tbd: true,
  }
}

///|
/// Broadcast-stream iCalendar preset:
/// - `match_duration_minutes = 60`
/// - `match_interval_minutes = 90` (sequential featured stream slots within each round)
/// - `round_interval_minutes = 1440` (1 day between consecutive rounds)
pub fn IcalOptions::broadcast(
  start_time : UtcDateTime,
  calendar_name~ : String = "MoonLeague Broadcast Schedule",
  location? : String,
) -> IcalOptions {
  {
    calendar_name,
    prod_id: "-//MoonLeague//Tournament Scheduler//EN",
    uid_domain: "moonleague.local",
    start_time,
    dtstamp: None,
    match_duration_minutes: 60,
    match_interval_minutes: 90,
    round_interval_minutes: 1440,
    location,
    include_completed: true,
    include_tbd: true,
  }
}

///|
fn contains_crlf(text : String) -> Bool {
  for ch in text {
    if ch == '\r' || ch == '\n' {
      return true
    }
  }
  false
}

///|
fn validate_ical_options(
  opts : IcalOptions,
) -> Result[UtcDateTime, LeagueError] {
  match validate_utc_datetime(opts.start_time, "start_time") {
    Err(err) => return Err(err)
    Ok(_) => ()
  }
  let stamp = match opts.dtstamp {
    Some(ts) => {
      match validate_utc_datetime(ts, "dtstamp") {
        Err(err) => return Err(err)
        Ok(_) => ()
      }
      ts
    }
    None => opts.start_time
  }
  let prod = opts.prod_id.trim().to_owned()
  if prod.is_empty() || contains_crlf(opts.prod_id) {
    return Err(
      InvalidCalendarConfig("prod_id must be a non-empty single-line string"),
    )
  }
  let domain = opts.uid_domain.trim().to_owned()
  if domain.is_empty() || contains_crlf(opts.uid_domain) {
    return Err(
      InvalidCalendarConfig("uid_domain must be a non-empty single-line domain"),
    )
  }
  for ch in domain {
    if ch == ' ' || ch == '\t' || ch == '@' {
      return Err(
        InvalidCalendarConfig(
          "uid_domain must not contain whitespace or '@': \"\{domain}\"",
        ),
      )
    }
  }
  if opts.match_duration_minutes < 1 || opts.match_duration_minutes > 10080 {
    return Err(
      InvalidCalendarConfig(
        "match_duration_minutes must be between 1 and 10080, got \{opts.match_duration_minutes}",
      ),
    )
  }
  if opts.match_interval_minutes < 0 {
    return Err(
      InvalidCalendarConfig(
        "match_interval_minutes must be non-negative, got \{opts.match_interval_minutes}",
      ),
    )
  }
  if opts.round_interval_minutes < 0 {
    return Err(
      InvalidCalendarConfig(
        "round_interval_minutes must be non-negative, got \{opts.round_interval_minutes}",
      ),
    )
  }
  Ok(stamp)
}

///|
/// Escape an RFC 5545 Section 3.3.11 TEXT value:
/// backslash -> `\\`, semicolon -> `\;`, comma -> `\,`, newline -> `\n`.
fn ical_escape_text(text : String) -> String {
  let sb = StringBuilder()
  let mut prev_cr = false
  for ch in text {
    if prev_cr {
      prev_cr = false
      if ch == '\n' {
        continue
      }
    }
    match ch {
      '\\' => sb.write_string("\\\\")
      ';' => sb.write_string("\\;")
      ',' => sb.write_string("\\,")
      '\r' => {
        sb.write_string("\\n")
        prev_cr = true
      }
      '\n' => sb.write_string("\\n")
      _ => sb.write_char(ch)
    }
  }
  sb.to_string()
}

///|
/// UTF-8 encoded octet length of a Unicode scalar value.
fn utf8_char_octets(ch : Char) -> Int32 {
  let cp = ch.to_int()
  if cp <= 0x7F {
    1
  } else if cp <= 0x7FF {
    2
  } else if cp <= 0xFFFF {
    3
  } else {
    4
  }
}

///|
/// Write a single RFC 5545 content line folded at <= 75 UTF-8 octets per physical line
/// using CRLF + single space (`\r\n `), never splitting a multi-byte UTF-8 sequence.
fn write_ical_folded_line(sb : StringBuilder, line : String) -> Unit {
  let mut octets : Int32 = 0
  for ch in line {
    let w = utf8_char_octets(ch)
    if octets > 0 && octets + w > 75 {
      sb.write_string("\r\n ")
      octets = 1
    }
    sb.write_char(ch)
    octets = octets + w
  }
  sb.write_string("\r\n")
}

///|
fn write_ical_header(sb : StringBuilder, opts : IcalOptions) -> Unit {
  write_ical_folded_line(sb, "BEGIN:VCALENDAR")
  write_ical_folded_line(sb, "VERSION:2.0")
  write_ical_folded_line(sb, "PRODID:\{opts.prod_id.trim().to_owned()}")
  write_ical_folded_line(sb, "CALSCALE:GREGORIAN")
  write_ical_folded_line(sb, "METHOD:PUBLISH")
  let name = opts.calendar_name.trim().to_owned()
  if !name.is_empty() {
    write_ical_folded_line(sb, "X-WR-CALNAME:\{ical_escape_text(name)}")
  }
}

///|
fn write_ical_footer(sb : StringBuilder) -> Unit {
  write_ical_folded_line(sb, "END:VCALENDAR")
}

///|
fn write_ical_event(
  sb : StringBuilder,
  opts : IcalOptions,
  dtstamp : UtcDateTime,
  uid_local : String,
  round_index : Int32,
  slot_index : Int32,
  summary : String,
  description : String,
  status : String,
  categories : String,
) -> Result[Unit, LeagueError] {
  let offset_min = round_index.to_int64() *
    opts.round_interval_minutes.to_int64() +
    slot_index.to_int64() * opts.match_interval_minutes.to_int64()
  let dtstart = match opts.start_time.add_minutes(offset_min) {
    Ok(t) => t
    Err(err) => return Err(err)
  }
  let dtend = match
    dtstart.add_minutes(opts.match_duration_minutes.to_int64()) {
    Ok(t) => t
    Err(err) => return Err(err)
  }
  let domain = opts.uid_domain.trim().to_owned()
  write_ical_folded_line(sb, "BEGIN:VEVENT")
  write_ical_folded_line(sb, "UID:\{uid_local}@\{domain}")
  write_ical_folded_line(sb, "DTSTAMP:\{dtstamp.to_ical_string()}")
  write_ical_folded_line(sb, "DTSTART:\{dtstart.to_ical_string()}")
  write_ical_folded_line(sb, "DTEND:\{dtend.to_ical_string()}")
  write_ical_folded_line(sb, "SUMMARY:\{ical_escape_text(summary)}")
  write_ical_folded_line(sb, "DESCRIPTION:\{ical_escape_text(description)}")
  write_ical_folded_line(sb, "STATUS:\{status}")
  if !categories.is_empty() {
    write_ical_folded_line(sb, "CATEGORIES:\{categories}")
  }
  match opts.location {
    Some(loc) => {
      let clean_loc = loc.trim().to_owned()
      if !clean_loc.is_empty() {
        write_ical_folded_line(sb, "LOCATION:\{ical_escape_text(clean_loc)}")
      }
    }
    None => ()
  }
  write_ical_folded_line(sb, "END:VEVENT")
  Ok(())
}

///|
fn match_result_suffix(status : MatchStatus) -> String {
  match status {
    Pending => ""
    Completed(h, a) => " (\{h}:\{a})"
    Forfeit(w, h, a) => " (FF \{h}:\{a}, \{w} wins)"
  }
}

///|
fn match_status_detail(m : Match) -> String {
  match m.status {
    Pending => "Status: Pending"
    Completed(h, a) => {
      let w = if h > a { m.home } else { m.away }
      "Status: Completed (\{h}:\{a}, Winner: \{w})"
    }
    Forfeit(w, h, a) => "Status: Forfeit (\{h}:\{a}, Winner: \{w})"
  }
}

///|
fn bracket_result_suffix(status : BracketStatus) -> String {
  match status {
    Pending | Bye(_) => ""
    Completed(h, a) => " (\{h}:\{a})"
    Forfeit(w, h, a) => " (FF \{h}:\{a}, \{w} wins)"
  }
}

///|
fn de_result_suffix(status : DoubleElimStatus) -> String {
  match status {
    Pending | Bye(_) | DoubleBye | NotNeeded => ""
    Completed(h, a) => " (\{h}:\{a})"
    Forfeit(w, h, a) => " (FF \{h}:\{a}, \{w} wins)"
  }
}

///|
/// Export a round-robin schedule to RFC 5545 iCalendar (`.ics`).
/// Round BYEs are omitted as non-match rest days.
pub fn export_round_robin_ical(
  schedule : RoundRobinSchedule,
  options : IcalOptions,
) -> Result[String, LeagueError] {
  let dtstamp = match validate_ical_options(options) {
    Ok(ts) => ts
    Err(err) => return Err(err)
  }
  let sb = StringBuilder()
  write_ical_header(sb, options)
  for r = 0; r < schedule.rounds.length(); r = r + 1 {
    let sr = schedule.rounds[r]
    let mut slot : Int32 = 0
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      if !options.include_completed && m.is_decided() {
        continue
      }
      let round_tag = if schedule.double_leg {
        "Leg \{sr.leg} R\{sr.round}"
      } else {
        "R\{sr.round}"
      }
      let summary = "[\{round_tag}] \{m.home} vs \{m.away} (BO\{m.format.best_of})\{match_result_suffix(m.status)}"
      let desc = "MoonLeague Round-Robin\nMatch #\{m.id} | \{round_tag} | BO\{m.format.best_of}\n\{m.home} vs \{m.away}\n\{match_status_detail(m)}"
      match
        write_ical_event(
          sb,
          options,
          dtstamp,
          "moonleague-rr-m\{m.id}",
          r,
          slot,
          summary,
          desc,
          "CONFIRMED",
          "MoonLeague,Round-Robin",
        ) {
        Ok(_) => ()
        Err(err) => return Err(err)
      }
      slot = slot + 1
    }
  }
  write_ical_footer(sb)
  Ok(sb.to_string())
}

///|
/// Export a Swiss-system tournament's paired rounds to RFC 5545 iCalendar (`.ics`).
/// Odd-team round BYEs are omitted.
pub fn export_swiss_ical(
  tournament : SwissTournament,
  options : IcalOptions,
) -> Result[String, LeagueError] {
  let dtstamp = match validate_ical_options(options) {
    Ok(ts) => ts
    Err(err) => return Err(err)
  }
  let sb = StringBuilder()
  write_ical_header(sb, options)
  for r = 0; r < tournament.rounds.length(); r = r + 1 {
    let sr = tournament.rounds[r]
    let mut slot : Int32 = 0
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      if !options.include_completed && m.is_decided() {
        continue
      }
      let summary = "[Swiss R\{sr.round}] \{m.home} vs \{m.away} (BO\{m.format.best_of})\{match_result_suffix(m.status)}"
      let desc = "MoonLeague Swiss-System\nMatch #\{m.id} | Round \{sr.round}/\{tournament.total_rounds} | BO\{m.format.best_of}\n\{m.home} vs \{m.away}\n\{match_status_detail(m)}"
      match
        write_ical_event(
          sb,
          options,
          dtstamp,
          "moonleague-swiss-r\{sr.round}-m\{m.id}",
          r,
          slot,
          summary,
          desc,
          "CONFIRMED",
          "MoonLeague,Swiss",
        ) {
        Ok(_) => ()
        Err(err) => return Err(err)
      }
      slot = slot + 1
    }
  }
  write_ical_footer(sb)
  Ok(sb.to_string())
}

///|
fn write_single_elim_events(
  sb : StringBuilder,
  bracket : SingleEliminationBracket,
  options : IcalOptions,
  dtstamp : UtcDateTime,
  uid_prefix : String,
  round_offset : Int32,
  stage_label : String,
) -> Result[Unit, LeagueError] {
  let round_slots : Map[Int32, Int32] = Map([])
  for i = 0; i < bracket.matches.length(); i = i + 1 {
    let m = bracket.matches[i]
    if m.is_bye() {
      continue
    }
    if !options.include_completed && m.is_decided() {
      continue
    }
    let has_tbd = m.home is None || m.away is None
    if !options.include_tbd && has_tbd {
      continue
    }
    let home = match m.home {
      Some(h) => h
      None => "TBD"
    }
    let away = match m.away {
      Some(a) => a
      None => "TBD"
    }
    let rname = bracket.round_name(m.round)
    let r_idx = round_offset + (m.round - 1)
    let slot = match round_slots.get(r_idx) {
      Some(s) => s
      None => 0
    }
    round_slots[r_idx] = slot + 1
    let status = if has_tbd { "TENTATIVE" } else { "CONFIRMED" }
    let detail = match m.status {
      Pending =>
        if has_tbd {
          "Status: Waiting for feeder match"
        } else {
          "Status: Pending"
        }
      Bye(w) => "Status: BYE (\{w})"
      Completed(h, a) => {
        let w = match m.winner() {
          Some(name) => name
          None => ""
        }
        "Status: Completed (\{h}:\{a}, Winner: \{w})"
      }
      Forfeit(w, h, a) => "Status: Forfeit (\{h}:\{a}, Winner: \{w})"
    }
    let summary = "[\{rname}] \{home} vs \{away} (BO\{m.format.best_of})\{bracket_result_suffix(m.status)}"
    let desc = "\{stage_label}\nMatch #\{m.id} | \{rname} (Pos \{m.position}) | BO\{m.format.best_of}\n\{home} vs \{away}\n\{detail}"
    match
      write_ical_event(
        sb,
        options,
        dtstamp,
        "\{uid_prefix}-m\{m.id}",
        r_idx,
        slot,
        summary,
        desc,
        status,
        "MoonLeague,Playoffs,Single-Elimination",
      ) {
      Ok(_) => ()
      Err(err) => return Err(err)
    }
  }
  Ok(())
}

///|
/// Export a single-elimination bracket to RFC 5545 iCalendar (`.ics`).
/// First-round BYEs are omitted; unresolved TBD matches are marked `STATUS:TENTATIVE`.
pub fn export_bracket_ical(
  bracket : SingleEliminationBracket,
  options : IcalOptions,
) -> Result[String, LeagueError] {
  let dtstamp = match validate_ical_options(options) {
    Ok(ts) => ts
    Err(err) => return Err(err)
  }
  let sb = StringBuilder()
  write_ical_header(sb, options)
  match
    write_single_elim_events(
      sb, bracket, options, dtstamp, "moonleague-se", 0, "MoonLeague Single-Elimination",
    ) {
    Ok(_) => ()
    Err(err) => return Err(err)
  }
  write_ical_footer(sb)
  Ok(sb.to_string())
}

///|
fn de_chronological_round(
  bracket : DoubleEliminationBracket,
  m : DoubleElimMatch,
) -> Int32 {
  let gf_round = if bracket.wb_rounds >= bracket.lb_rounds + 1 {
    bracket.wb_rounds
  } else {
    bracket.lb_rounds + 1
  }
  match m.side {
    Winners => m.round - 1
    Losers => m.round
    GrandFinal => gf_round
    GrandFinalReset => gf_round + 1
  }
}

///|
fn write_double_elim_events(
  sb : StringBuilder,
  bracket : DoubleEliminationBracket,
  options : IcalOptions,
  dtstamp : UtcDateTime,
  uid_prefix : String,
  round_offset : Int32,
  stage_label : String,
) -> Result[Unit, LeagueError] {
  let round_slots : Map[Int32, Int32] = Map([])
  for i = 0; i < bracket.matches.length(); i = i + 1 {
    let m = bracket.matches[i]
    match m.status {
      Bye(_) | DoubleBye | NotNeeded => continue
      _ => ()
    }
    if !options.include_completed && m.is_decided() {
      continue
    }
    let has_tbd = match (m.home, m.away) {
      (Team(_), Team(_)) => false
      _ => true
    }
    if !options.include_tbd && has_tbd {
      continue
    }
    let home = match m.home {
      Team(name) => name
      Bye => "BYE"
      Waiting => "TBD"
    }
    let away = match m.away {
      Team(name) => name
      Bye => "BYE"
      Waiting => "TBD"
    }
    let rname = bracket.round_name(m.side, m.round)
    let r_idx = round_offset + de_chronological_round(bracket, m)
    let slot = match round_slots.get(r_idx) {
      Some(s) => s
      None => 0
    }
    round_slots[r_idx] = slot + 1
    let status = if has_tbd { "TENTATIVE" } else { "CONFIRMED" }
    let detail = match m.status {
      Pending =>
        if has_tbd {
          "Status: Waiting for feeder match"
        } else {
          "Status: Pending"
        }
      Completed(h, a) => {
        let w = match m.winner() {
          Some(name) => name
          None => ""
        }
        "Status: Completed (\{h}:\{a}, Winner: \{w})"
      }
      Forfeit(w, h, a) => "Status: Forfeit (\{h}:\{a}, Winner: \{w})"
      Bye(_) | DoubleBye | NotNeeded => ""
    }
    let summary = "[\{rname}] \{home} vs \{away} (BO\{m.format.best_of})\{de_result_suffix(m.status)}"
    let desc = "\{stage_label}\nMatch #\{m.id} | \{rname} (Pos \{m.position}) | BO\{m.format.best_of}\n\{home} vs \{away}\n\{detail}"
    match
      write_ical_event(
        sb,
        options,
        dtstamp,
        "\{uid_prefix}-m\{m.id}",
        r_idx,
        slot,
        summary,
        desc,
        status,
        "MoonLeague,Playoffs,Double-Elimination",
      ) {
      Ok(_) => ()
      Err(err) => return Err(err)
    }
  }
  Ok(())
}

///|
/// Export a double-elimination bracket to RFC 5545 iCalendar (`.ics`).
/// `Bye`, `DoubleBye`, and `NotNeeded` nodes are omitted; `GrandFinalReset` is included
/// when active (or `Pending` with `include_tbd: true`).
pub fn export_double_elimination_ical(
  bracket : DoubleEliminationBracket,
  options : IcalOptions,
) -> Result[String, LeagueError] {
  let dtstamp = match validate_ical_options(options) {
    Ok(ts) => ts
    Err(err) => return Err(err)
  }
  let sb = StringBuilder()
  write_ical_header(sb, options)
  match
    write_double_elim_events(
      sb, bracket, options, dtstamp, "moonleague-de", 0, "MoonLeague Double-Elimination",
    ) {
    Ok(_) => ()
    Err(err) => return Err(err)
  }
  write_ical_footer(sb)
  Ok(sb.to_string())
}

///|
/// Export a multi-stage group-stage tournament (group matches followed chronologically
/// by playoff bracket matches when started) to RFC 5545 iCalendar (`.ics`).
pub fn export_group_stage_ical(
  tournament : GroupStageTournament,
  options : IcalOptions,
) -> Result[String, LeagueError] {
  let dtstamp = match validate_ical_options(options) {
    Ok(ts) => ts
    Err(err) => return Err(err)
  }
  let sb = StringBuilder()
  write_ical_header(sb, options)
  let round_slots : Map[Int32, Int32] = Map([])
  let mut max_group_rounds : Int32 = 0
  for gi = 0; gi < tournament.groups.length(); gi = gi + 1 {
    let g = tournament.groups[gi]
    let num_rounds = g.schedule.rounds.length()
    if num_rounds > max_group_rounds {
      max_group_rounds = num_rounds
    }
    for r = 0; r < num_rounds; r = r + 1 {
      let sr = g.schedule.rounds[r]
      for j = 0; j < sr.matches.length(); j = j + 1 {
        let m = sr.matches[j]
        if !options.include_completed && m.is_decided() {
          continue
        }
        let slot = match round_slots.get(r) {
          Some(s) => s
          None => 0
        }
        round_slots[r] = slot + 1
        let summary = "[\{g.name} R\{sr.round}] \{m.home} vs \{m.away} (BO\{m.format.best_of})\{match_result_suffix(m.status)}"
        let desc = "MoonLeague Group Stage (\{g.name})\nMatch #\{m.id} | Leg \{sr.leg} Round \{sr.round} | BO\{m.format.best_of}\n\{m.home} vs \{m.away}\n\{match_status_detail(m)}"
        match
          write_ical_event(
            sb,
            options,
            dtstamp,
            "moonleague-gs-g\{g.index}-m\{m.id}",
            r,
            slot,
            summary,
            desc,
            "CONFIRMED",
            "MoonLeague,Group-Stage,\{ical_escape_text(g.name)}",
          ) {
          Ok(_) => ()
          Err(err) => return Err(err)
        }
      }
    }
  }
  match tournament.playoffs {
    None => ()
    Some(Single(b)) =>
      match
        write_single_elim_events(
          sb, b, options, dtstamp, "moonleague-gs-po", max_group_rounds, "MoonLeague Playoffs (Single-Elimination)",
        ) {
        Ok(_) => ()
        Err(err) => return Err(err)
      }
    Some(Double(b)) =>
      match
        write_double_elim_events(
          sb, b, options, dtstamp, "moonleague-gs-po", max_group_rounds, "MoonLeague Playoffs (Double-Elimination)",
        ) {
        Ok(_) => ()
        Err(err) => return Err(err)
      }
  }
  write_ical_footer(sb)
  Ok(sb.to_string())
}

///|
/// Convenience method to export this round-robin schedule to RFC 5545 iCalendar (`.ics`).
pub fn RoundRobinSchedule::to_ical(
  self : RoundRobinSchedule,
  options : IcalOptions,
) -> Result[String, LeagueError] {
  export_round_robin_ical(self, options)
}

///|
/// Convenience method to export this Swiss tournament to RFC 5545 iCalendar (`.ics`).
pub fn SwissTournament::to_ical(
  self : SwissTournament,
  options : IcalOptions,
) -> Result[String, LeagueError] {
  export_swiss_ical(self, options)
}

///|
/// Convenience method to export this single-elimination bracket to RFC 5545 iCalendar (`.ics`).
pub fn SingleEliminationBracket::to_ical(
  self : SingleEliminationBracket,
  options : IcalOptions,
) -> Result[String, LeagueError] {
  export_bracket_ical(self, options)
}

///|
/// Convenience method to export this double-elimination bracket to RFC 5545 iCalendar (`.ics`).
pub fn DoubleEliminationBracket::to_ical(
  self : DoubleEliminationBracket,
  options : IcalOptions,
) -> Result[String, LeagueError] {
  export_double_elimination_ical(self, options)
}

///|
/// Convenience method to export this multi-stage tournament to RFC 5545 iCalendar (`.ics`).
pub fn GroupStageTournament::to_ical(
  self : GroupStageTournament,
  options : IcalOptions,
) -> Result[String, LeagueError] {
  export_group_stage_ical(self, options)
}
