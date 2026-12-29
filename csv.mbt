///|
/// Configuration options for RFC 4180 CSV export.
///
/// - `delimiter`: field separator character (default `','`; also supports `';'` or `'\t'`)
/// - `include_header`: whether to emit the column header row (default `true`)
/// - `crlf`: when `true`, terminates rows with `\r\n` (strict RFC 4180); when `false`, uses `\n`
/// - `sanitize_formulas`: when `true`, prefixes text cells that begin with spreadsheet formula
///   triggers (`=`, `+`, `-`, `@`, `\t`, `\r`) with a leading apostrophe `'` to defend against
///   CSV formula injection in Excel / Google Sheets / LibreOffice Calc. Numeric columns (such as
///   negative `game_diff` values) are never altered.
#derive(Eq, Debug)
pub(all) struct CsvOptions {
  delimiter : Char
  include_header : Bool
  crlf : Bool
  sanitize_formulas : Bool
}

///|
/// Default CSV options: comma-delimited, header included, LF endings, formula-injection guard on.
pub fn CsvOptions::default() -> CsvOptions {
  {
    delimiter: ',',
    include_header: true,
    crlf: false,
    sanitize_formulas: true,
  }
}

///|
/// Strict RFC 4180 CSV options: comma-delimited, header included, CRLF (`\r\n`) endings,
/// formula-injection guard on.
pub fn CsvOptions::rfc4180() -> CsvOptions {
  { delimiter: ',', include_header: true, crlf: true, sanitize_formulas: true, }
}

///|
/// Raw CSV options: comma-delimited, header included, LF endings, without formula prefixing.
pub fn CsvOptions::raw() -> CsvOptions {
  {
    delimiter: ',',
    include_header: true,
    crlf: false,
    sanitize_formulas: false,
  }
}

///|
fn csv_eol(opts : CsvOptions) -> String {
  if opts.crlf {
    "\r\n"
  } else {
    "\n"
  }
}

///|
fn is_formula_trigger(ch : Char) -> Bool {
  ch == '=' || ch == '+' || ch == '-' || ch == '@' || ch == '\t' || ch == '\r'
}

///|
fn needs_formula_guard(text : String) -> Bool {
  let mut first = true
  for ch in text {
    if first {
      first = false
      if is_formula_trigger(ch) {
        return true
      }
    }
    if ch == ' ' || ch == '\t' || ch == '\r' || ch == '\n' {
      continue
    }
    return is_formula_trigger(ch)
  }
  false
}

///|
fn csv_quote_cell(raw : String, opts : CsvOptions) -> String {
  let mut needs_quotes = false
  for ch in raw {
    if ch == opts.delimiter || ch == '"' || ch == '\n' || ch == '\r' {
      needs_quotes = true
      break
    }
  }
  if !needs_quotes {
    return raw
  }
  let sb = StringBuilder()
  sb.write_char('"')
  for ch in raw {
    if ch == '"' {
      sb.write_string("\"\"")
    } else {
      sb.write_char(ch)
    }
  }
  sb.write_char('"')
  sb.to_string()
}

///|
fn csv_text_cell(value : String, opts : CsvOptions) -> String {
  let safe = if opts.sanitize_formulas && needs_formula_guard(value) {
    "'" + value
  } else {
    value
  }
  csv_quote_cell(safe, opts)
}

///|
fn csv_num_cell(value : String, opts : CsvOptions) -> String {
  csv_quote_cell(value, opts)
}

///|
fn write_csv_row(
  sb : StringBuilder,
  cells : Array[String],
  opts : CsvOptions,
) -> Unit {
  for i = 0; i < cells.length(); i = i + 1 {
    if i > 0 {
      sb.write_char(opts.delimiter)
    }
    sb.write_string(cells[i])
  }
  sb.write_string(csv_eol(opts))
}

///|
fn csv_match_status_fields(m : Match) -> (String, String, String, String) {
  match m.status {
    Pending => ("pending", "", "", "")
    Completed(h, a) => {
      let winner = if h > a { m.home } else { m.away }
      ("completed", "\{h}", "\{a}", winner)
    }
    Forfeit(winner, h, a) => ("forfeit", "\{h}", "\{a}", winner)
  }
}

///|
fn csv_bracket_status_fields(
  m : BracketMatch,
) -> (String, String, String, String) {
  match m.status {
    Pending =>
      if m.is_playable() {
        ("pending", "", "", "")
      } else {
        ("waiting", "", "", "")
      }
    Bye(winner) => ("bye", "", "", winner)
    Completed(h, a) => {
      let winner = match m.winner() {
        Some(w) => w
        None => ""
      }
      ("completed", "\{h}", "\{a}", winner)
    }
    Forfeit(winner, h, a) => ("forfeit", "\{h}", "\{a}", winner)
  }
}

///|
fn csv_de_status_fields(
  m : DoubleElimMatch,
) -> (String, String, String, String) {
  match m.status {
    Pending =>
      if m.is_playable() {
        ("pending", "", "", "")
      } else {
        ("waiting", "", "", "")
      }
    Bye(winner) => ("bye", "", "", winner)
    DoubleBye => ("double_bye", "", "", "")
    NotNeeded => ("not_needed", "", "", "")
    Completed(h, a) => {
      let winner = match m.winner() {
        Some(w) => w
        None => ""
      }
      ("completed", "\{h}", "\{a}", winner)
    }
    Forfeit(winner, h, a) => ("forfeit", "\{h}", "\{a}", winner)
  }
}

///|
fn csv_de_side_name(side : BracketSide) -> String {
  match side {
    Winners => "winners"
    Losers => "losers"
    GrandFinal => "grand_final"
    GrandFinalReset => "grand_final_reset"
  }
}

///|
fn csv_de_slot_name(slot : BracketSlot) -> String {
  match slot {
    Team(name) => name
    Bye => "BYE"
    Waiting => ""
  }
}

///|
/// Export league standings rows to RFC 4180 CSV.
/// Columns: `rank,team,played,wins,losses,forfeit_losses,points,games_won,games_lost,game_diff`.
pub fn export_standings_csv(
  rows : Array[StandingRow],
  options~ : CsvOptions = CsvOptions::default(),
) -> String {
  let sb = StringBuilder()
  if options.include_header {
    write_csv_row(
      sb,
      [
        "rank", "team", "played", "wins", "losses", "forfeit_losses", "points", "games_won",
        "games_lost", "game_diff",
      ],
      options,
    )
  }
  for i = 0; i < rows.length(); i = i + 1 {
    let r = rows[i]
    write_csv_row(
      sb,
      [
        csv_num_cell("\{r.rank}", options),
        csv_text_cell(r.team, options),
        csv_num_cell("\{r.played}", options),
        csv_num_cell("\{r.wins}", options),
        csv_num_cell("\{r.losses}", options),
        csv_num_cell("\{r.forfeit_losses}", options),
        csv_num_cell("\{r.points}", options),
        csv_num_cell("\{r.games_won}", options),
        csv_num_cell("\{r.games_lost}", options),
        csv_num_cell("\{r.game_diff}", options),
      ],
      options,
    )
  }
  sb.to_string()
}

///|
/// Export Swiss-system standings rows (including Seed, BYEs, Buchholz, and Median-Buchholz)
/// to RFC 4180 CSV.
/// Columns: `rank,seed,team,played,wins,losses,byes,forfeit_losses,points,buchholz,median_buchholz,games_won,games_lost,game_diff`.
pub fn export_swiss_standings_csv(
  rows : Array[SwissStandingRow],
  options~ : CsvOptions = CsvOptions::default(),
) -> String {
  let sb = StringBuilder()
  if options.include_header {
    write_csv_row(
      sb,
      [
        "rank", "seed", "team", "played", "wins", "losses", "byes", "forfeit_losses",
        "points", "buchholz", "median_buchholz", "games_won", "games_lost", "game_diff",
      ],
      options,
    )
  }
  for i = 0; i < rows.length(); i = i + 1 {
    let r = rows[i]
    write_csv_row(
      sb,
      [
        csv_num_cell("\{r.rank}", options),
        csv_num_cell("\{r.seed}", options),
        csv_text_cell(r.team, options),
        csv_num_cell("\{r.played}", options),
        csv_num_cell("\{r.wins}", options),
        csv_num_cell("\{r.losses}", options),
        csv_num_cell("\{r.byes}", options),
        csv_num_cell("\{r.forfeit_losses}", options),
        csv_num_cell("\{r.points}", options),
        csv_num_cell("\{r.buchholz}", options),
        csv_num_cell("\{r.median_buchholz}", options),
        csv_num_cell("\{r.games_won}", options),
        csv_num_cell("\{r.games_lost}", options),
        csv_num_cell("\{r.game_diff}", options),
      ],
      options,
    )
  }
  sb.to_string()
}

///|
/// Export a round-robin schedule (including odd-team round BYEs) to RFC 4180 CSV.
/// Columns: `match_id,round,leg,home,away,best_of,status,home_score,away_score,winner`.
pub fn export_round_robin_csv(
  schedule : RoundRobinSchedule,
  options~ : CsvOptions = CsvOptions::default(),
) -> String {
  let sb = StringBuilder()
  if options.include_header {
    write_csv_row(
      sb,
      [
        "match_id", "round", "leg", "home", "away", "best_of", "status", "home_score",
        "away_score", "winner",
      ],
      options,
    )
  }
  for r = 0; r < schedule.rounds.length(); r = r + 1 {
    let sr = schedule.rounds[r]
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      let (status, hs, as_, winner) = csv_match_status_fields(m)
      write_csv_row(
        sb,
        [
          csv_num_cell("\{m.id}", options),
          csv_num_cell("\{m.round}", options),
          csv_num_cell("\{m.leg}", options),
          csv_text_cell(m.home, options),
          csv_text_cell(m.away, options),
          csv_num_cell("\{m.format.best_of}", options),
          csv_text_cell(status, options),
          csv_num_cell(hs, options),
          csv_num_cell(as_, options),
          csv_text_cell(winner, options),
        ],
        options,
      )
    }
    match sr.bye_team {
      Some(team) =>
        write_csv_row(
          sb,
          [
            "",
            csv_num_cell("\{sr.round}", options),
            csv_num_cell("\{sr.leg}", options),
            csv_text_cell(team, options),
            "BYE",
            csv_num_cell("\{schedule.format.best_of}", options),
            "bye",
            "",
            "",
            csv_text_cell(team, options),
          ],
          options,
        )
      None => ()
    }
  }
  sb.to_string()
}

///|
/// Export a Swiss-system tournament's paired rounds (including odd-team BYEs)
/// to RFC 4180 CSV.
/// Columns: `match_id,round,home,away,best_of,status,home_score,away_score,winner`.
pub fn export_swiss_csv(
  tournament : SwissTournament,
  options~ : CsvOptions = CsvOptions::default(),
) -> String {
  let sb = StringBuilder()
  if options.include_header {
    write_csv_row(
      sb,
      [
        "match_id", "round", "home", "away", "best_of", "status", "home_score", "away_score",
        "winner",
      ],
      options,
    )
  }
  for r = 0; r < tournament.rounds.length(); r = r + 1 {
    let sr = tournament.rounds[r]
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      let (status, hs, as_, winner) = csv_match_status_fields(m)
      write_csv_row(
        sb,
        [
          csv_num_cell("\{m.id}", options),
          csv_num_cell("\{m.round}", options),
          csv_text_cell(m.home, options),
          csv_text_cell(m.away, options),
          csv_num_cell("\{m.format.best_of}", options),
          csv_text_cell(status, options),
          csv_num_cell(hs, options),
          csv_num_cell(as_, options),
          csv_text_cell(winner, options),
        ],
        options,
      )
    }
    match sr.bye_team {
      Some(team) =>
        write_csv_row(
          sb,
          [
            "",
            csv_num_cell("\{sr.round}", options),
            csv_text_cell(team, options),
            "BYE",
            csv_num_cell("\{tournament.format.best_of}", options),
            "bye",
            "",
            "",
            csv_text_cell(team, options),
          ],
          options,
        )
      None => ()
    }
  }
  sb.to_string()
}

///|
/// Export a single-elimination bracket to RFC 4180 CSV.
/// Columns: `match_id,round,round_name,position,home,away,best_of,status,home_score,away_score,winner,next_match_id,next_slot`.
pub fn export_bracket_csv(
  bracket : SingleEliminationBracket,
  options~ : CsvOptions = CsvOptions::default(),
) -> String {
  let sb = StringBuilder()
  if options.include_header {
    write_csv_row(
      sb,
      [
        "match_id", "round", "round_name", "position", "home", "away", "best_of",
        "status", "home_score", "away_score", "winner", "next_match_id", "next_slot",
      ],
      options,
    )
  }
  for i = 0; i < bracket.matches.length(); i = i + 1 {
    let m = bracket.matches[i]
    let (status, hs, as_, winner) = csv_bracket_status_fields(m)
    let missing_label = if m.is_bye() { "BYE" } else { "" }
    let home = match m.home {
      Some(h) => h
      None => missing_label
    }
    let away = match m.away {
      Some(a) => a
      None => missing_label
    }
    let (next_id, next_slot) = match m.next_match_id {
      Some(nid) => ("\{nid}", if m.next_is_home { "home" } else { "away" })
      None => ("", "")
    }
    write_csv_row(
      sb,
      [
        csv_num_cell("\{m.id}", options),
        csv_num_cell("\{m.round}", options),
        csv_text_cell(bracket.round_name(m.round), options),
        csv_num_cell("\{m.position}", options),
        csv_text_cell(home, options),
        csv_text_cell(away, options),
        csv_num_cell("\{m.format.best_of}", options),
        csv_text_cell(status, options),
        csv_num_cell(hs, options),
        csv_num_cell(as_, options),
        csv_text_cell(winner, options),
        csv_num_cell(next_id, options),
        csv_text_cell(next_slot, options),
      ],
      options,
    )
  }
  sb.to_string()
}

///|
/// Export a double-elimination bracket to RFC 4180 CSV.
/// Columns: `match_id,side,round,round_name,position,home,away,best_of,status,home_score,away_score,winner,winner_next_match_id,loser_next_match_id`.
pub fn export_double_elimination_csv(
  bracket : DoubleEliminationBracket,
  options~ : CsvOptions = CsvOptions::default(),
) -> String {
  let sb = StringBuilder()
  if options.include_header {
    write_csv_row(
      sb,
      [
        "match_id", "side", "round", "round_name", "position", "home", "away", "best_of",
        "status", "home_score", "away_score", "winner", "winner_next_match_id", "loser_next_match_id",
      ],
      options,
    )
  }
  for i = 0; i < bracket.matches.length(); i = i + 1 {
    let m = bracket.matches[i]
    let (status, hs, as_, winner) = csv_de_status_fields(m)
    let w_next = match m.winner_next_match_id {
      Some(nid) => "\{nid}"
      None => ""
    }
    let l_next = match m.loser_next_match_id {
      Some(nid) => "\{nid}"
      None => ""
    }
    write_csv_row(
      sb,
      [
        csv_num_cell("\{m.id}", options),
        csv_text_cell(csv_de_side_name(m.side), options),
        csv_num_cell("\{m.round}", options),
        csv_text_cell(bracket.round_name(m.side, m.round), options),
        csv_num_cell("\{m.position}", options),
        csv_text_cell(csv_de_slot_name(m.home), options),
        csv_text_cell(csv_de_slot_name(m.away), options),
        csv_num_cell("\{m.format.best_of}", options),
        csv_text_cell(status, options),
        csv_num_cell(hs, options),
        csv_num_cell(as_, options),
        csv_text_cell(winner, options),
        csv_num_cell(w_next, options),
        csv_num_cell(l_next, options),
      ],
      options,
    )
  }
  sb.to_string()
}

///|
/// Export a multi-stage group-stage tournament (all group matches/BYEs followed by
/// playoff bracket matches when started) to a unified RFC 4180 CSV table.
/// Columns: `stage,group,side,match_id,round,round_name,leg,position,home,away,best_of,status,home_score,away_score,winner`.
pub fn export_group_stage_csv(
  tournament : GroupStageTournament,
  options~ : CsvOptions = CsvOptions::default(),
) -> String {
  let sb = StringBuilder()
  if options.include_header {
    write_csv_row(
      sb,
      [
        "stage", "group", "side", "match_id", "round", "round_name", "leg", "position",
        "home", "away", "best_of", "status", "home_score", "away_score", "winner",
      ],
      options,
    )
  }
  for gi = 0; gi < tournament.groups.length(); gi = gi + 1 {
    let g = tournament.groups[gi]
    for r = 0; r < g.schedule.rounds.length(); r = r + 1 {
      let sr = g.schedule.rounds[r]
      for j = 0; j < sr.matches.length(); j = j + 1 {
        let m = sr.matches[j]
        let (status, hs, as_, winner) = csv_match_status_fields(m)
        write_csv_row(
          sb,
          [
            "group_stage",
            csv_text_cell(g.name, options),
            "group",
            csv_num_cell("\{m.id}", options),
            csv_num_cell("\{m.round}", options),
            csv_text_cell("\{g.name} Round \{m.round}", options),
            csv_num_cell("\{m.leg}", options),
            csv_num_cell("\{j + 1}", options),
            csv_text_cell(m.home, options),
            csv_text_cell(m.away, options),
            csv_num_cell("\{m.format.best_of}", options),
            csv_text_cell(status, options),
            csv_num_cell(hs, options),
            csv_num_cell(as_, options),
            csv_text_cell(winner, options),
          ],
          options,
        )
      }
      match sr.bye_team {
        Some(team) =>
          write_csv_row(
            sb,
            [
              "group_stage",
              csv_text_cell(g.name, options),
              "group",
              "",
              csv_num_cell("\{sr.round}", options),
              csv_text_cell("\{g.name} Round \{sr.round}", options),
              csv_num_cell("\{sr.leg}", options),
              "",
              csv_text_cell(team, options),
              "BYE",
              csv_num_cell("\{g.schedule.format.best_of}", options),
              "bye",
              "",
              "",
              csv_text_cell(team, options),
            ],
            options,
          )
        None => ()
      }
    }
  }
  match tournament.playoffs {
    None => ()
    Some(Single(b)) =>
      for i = 0; i < b.matches.length(); i = i + 1 {
        let m = b.matches[i]
        let (status, hs, as_, winner) = csv_bracket_status_fields(m)
        let missing_label = if m.is_bye() { "BYE" } else { "" }
        let home = match m.home {
          Some(h) => h
          None => missing_label
        }
        let away = match m.away {
          Some(a) => a
          None => missing_label
        }
        write_csv_row(
          sb,
          [
            "playoffs",
            "",
            "single",
            csv_num_cell("\{m.id}", options),
            csv_num_cell("\{m.round}", options),
            csv_text_cell(b.round_name(m.round), options),
            "1",
            csv_num_cell("\{m.position}", options),
            csv_text_cell(home, options),
            csv_text_cell(away, options),
            csv_num_cell("\{m.format.best_of}", options),
            csv_text_cell(status, options),
            csv_num_cell(hs, options),
            csv_num_cell(as_, options),
            csv_text_cell(winner, options),
          ],
          options,
        )
      }
    Some(Double(b)) =>
      for i = 0; i < b.matches.length(); i = i + 1 {
        let m = b.matches[i]
        let (status, hs, as_, winner) = csv_de_status_fields(m)
        write_csv_row(
          sb,
          [
            "playoffs",
            "",
            csv_text_cell(csv_de_side_name(m.side), options),
            csv_num_cell("\{m.id}", options),
            csv_num_cell("\{m.round}", options),
            csv_text_cell(b.round_name(m.side, m.round), options),
            "1",
            csv_num_cell("\{m.position}", options),
            csv_text_cell(csv_de_slot_name(m.home), options),
            csv_text_cell(csv_de_slot_name(m.away), options),
            csv_num_cell("\{m.format.best_of}", options),
            csv_text_cell(status, options),
            csv_num_cell(hs, options),
            csv_num_cell(as_, options),
            csv_text_cell(winner, options),
          ],
          options,
        )
      }
  }
  sb.to_string()
}

///|
/// Export all group standings from a multi-stage tournament into a single RFC 4180 CSV table
/// with a leading `group` column.
/// Columns: `group,rank,team,played,wins,losses,forfeit_losses,points,games_won,games_lost,game_diff`.
pub fn export_group_stage_standings_csv(
  tournament : GroupStageTournament,
  options~ : CsvOptions = CsvOptions::default(),
) -> Result[String, LeagueError] {
  let sb = StringBuilder()
  if options.include_header {
    write_csv_row(
      sb,
      [
        "group", "rank", "team", "played", "wins", "losses", "forfeit_losses", "points",
        "games_won", "games_lost", "game_diff",
      ],
      options,
    )
  }
  for gi = 0; gi < tournament.groups.length(); gi = gi + 1 {
    let g = tournament.groups[gi]
    let rows = match tournament.group_standings(g.index) {
      Ok(r) => r
      Err(err) => return Err(err)
    }
    for i = 0; i < rows.length(); i = i + 1 {
      let r = rows[i]
      write_csv_row(
        sb,
        [
          csv_text_cell(g.name, options),
          csv_num_cell("\{r.rank}", options),
          csv_text_cell(r.team, options),
          csv_num_cell("\{r.played}", options),
          csv_num_cell("\{r.wins}", options),
          csv_num_cell("\{r.losses}", options),
          csv_num_cell("\{r.forfeit_losses}", options),
          csv_num_cell("\{r.points}", options),
          csv_num_cell("\{r.games_won}", options),
          csv_num_cell("\{r.games_lost}", options),
          csv_num_cell("\{r.game_diff}", options),
        ],
        options,
      )
    }
  }
  Ok(sb.to_string())
}

///|
/// Convenience method to export this round-robin schedule directly to RFC 4180 CSV.
pub fn RoundRobinSchedule::to_csv(
  self : RoundRobinSchedule,
  options~ : CsvOptions = CsvOptions::default(),
) -> String {
  export_round_robin_csv(self, options~)
}

///|
/// Convenience method to export this Swiss tournament's paired rounds directly to RFC 4180 CSV.
pub fn SwissTournament::to_csv(
  self : SwissTournament,
  options~ : CsvOptions = CsvOptions::default(),
) -> String {
  export_swiss_csv(self, options~)
}

///|
/// Convenience method to export this single-elimination bracket directly to RFC 4180 CSV.
pub fn SingleEliminationBracket::to_csv(
  self : SingleEliminationBracket,
  options~ : CsvOptions = CsvOptions::default(),
) -> String {
  export_bracket_csv(self, options~)
}

///|
/// Convenience method to export this double-elimination bracket directly to RFC 4180 CSV.
pub fn DoubleEliminationBracket::to_csv(
  self : DoubleEliminationBracket,
  options~ : CsvOptions = CsvOptions::default(),
) -> String {
  export_double_elimination_csv(self, options~)
}

///|
/// Convenience method to export this multi-stage tournament's full schedule directly to RFC 4180 CSV.
pub fn GroupStageTournament::to_csv(
  self : GroupStageTournament,
  options~ : CsvOptions = CsvOptions::default(),
) -> String {
  export_group_stage_csv(self, options~)
}

///|
/// Convenience method to export all group standings of this multi-stage tournament to RFC 4180 CSV.
pub fn GroupStageTournament::to_standings_csv(
  self : GroupStageTournament,
  options~ : CsvOptions = CsvOptions::default(),
) -> Result[String, LeagueError] {
  export_group_stage_standings_csv(self, options~)
}
