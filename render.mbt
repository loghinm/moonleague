///|
/// Escape Markdown table cell special characters so arbitrary team names
/// cannot break GFM table columns or inject extra rows.
fn escape_md_cell(text : String) -> String {
  let sb = StringBuilder()
  for ch in text {
    match ch {
      '\\' => sb.write_string("\\\\")
      '|' => sb.write_string("\\|")
      '\r' => ()
      '\n' => sb.write_char(' ')
      _ => sb.write_char(ch)
    }
  }
  sb.to_string()
}

///|
fn format_signed_int(n : Int32) -> String {
  if n > 0 {
    "+\{n}"
  } else {
    "\{n}"
  }
}

///|
/// Render computed league standings as a zero-dependency GitHub Flavored
/// Markdown (GFM) table.
pub fn render_standings_markdown(rows : Array[StandingRow]) -> String {
  let sb = StringBuilder()
  sb.write_string("| Rank | Team | P | W | L | FF | Pts | GW | GL | GD |\n")
  sb.write_string(
    "| ---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
  )
  for i = 0; i < rows.length(); i = i + 1 {
    let row = rows[i]
    let team = escape_md_cell(row.team)
    let gd = format_signed_int(row.game_diff)
    sb.write_string(
      "\n| \{row.rank} | \{team} | \{row.played} | \{row.wins} | \{row.losses} | \{row.forfeit_losses} | \{row.points} | \{row.games_won} | \{row.games_lost} | \{gd} |",
    )
  }
  sb.to_string()
}

///|
/// Render a round-robin schedule as structured GitHub Flavored Markdown
/// grouped by round, including BYE annotations and match statuses.
pub fn render_schedule_markdown(schedule : RoundRobinSchedule) -> String {
  let sb = StringBuilder()
  let leg_label = if schedule.double_leg { "Double Leg" } else { "Single Leg" }
  sb.write_string(
    "## Round-Robin Schedule (\{leg_label}, BO\{schedule.format.best_of})",
  )
  for r = 0; r < schedule.rounds.length(); r = r + 1 {
    let sr = schedule.rounds[r]
    sb.write_string("\n\n### Round \{sr.round}")
    if schedule.double_leg {
      sb.write_string(" (Leg \{sr.leg})")
    }
    match sr.bye_team {
      Some(team) => sb.write_string(" — BYE: \{escape_md_cell(team)}")
      None => ()
    }
    sb.write_string("\n\n| Match | Home | Score | Away | Status |\n")
    sb.write_string("| ---: | :--- | :---: | :--- | :--- |")
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      let home = escape_md_cell(m.home)
      let away = escape_md_cell(m.away)
      let (score, status) = match m.status {
        Pending => ("vs", "Pending")
        Completed(h, a) => ("\{h} - \{a}", "Completed")
        Forfeit(winner, h, a) =>
          ("\{h} - \{a}", "Forfeit (Winner: \{escape_md_cell(winner)})")
      }
      sb.write_string(
        "\n| #\{m.id} | \{home} | \{score} | \{away} | \{status} |",
      )
    }
  }
  sb.to_string()
}

///|
/// Render a single-elimination bracket as structured GitHub Flavored Markdown
/// grouped by round, showing automatic BYEs, waiting slots, scores, and
/// next-round progression links.
pub fn render_bracket_markdown(bracket : SingleEliminationBracket) -> String {
  let sb = StringBuilder()
  let format_label = if bracket.format == bracket.finals_format {
    "BO\{bracket.format.best_of}"
  } else {
    "BO\{bracket.format.best_of} / Final BO\{bracket.finals_format.best_of}"
  }
  sb.write_string(
    "## Single-Elimination Bracket (\{bracket.teams.length()} teams, \{format_label})",
  )
  match bracket.champion() {
    Some(champ) => {
      sb.write_string("\n\n**Champion:** \{escape_md_cell(champ)}")
      match bracket.runner_up() {
        Some(ru) => sb.write_string(" | **Runner-Up:** \{escape_md_cell(ru)}")
        None => ()
      }
    }
    None => ()
  }
  for r = 1; r <= bracket.total_rounds; r = r + 1 {
    sb.write_string("\n\n### \{bracket.round_name(r)}\n\n")
    sb.write_string("| Match | Home | Score | Away | Status | Next |\n")
    sb.write_string("| ---: | :--- | :---: | :--- | :--- | :--- |")
    let round_matches = bracket.matches_in_round(r)
    for j = 0; j < round_matches.length(); j = j + 1 {
      let m = round_matches[j]
      let missing_label = if m.is_bye() { "*BYE*" } else { "*TBD*" }
      let home = match m.home {
        Some(h) => escape_md_cell(h)
        None => missing_label
      }
      let away = match m.away {
        Some(a) => escape_md_cell(a)
        None => missing_label
      }
      let (score, status) = match m.status {
        Pending =>
          if m.is_playable() {
            ("vs", "Pending")
          } else {
            ("vs", "Waiting")
          }
        Bye(winner) => ("BYE", "BYE -> \{escape_md_cell(winner)}")
        Completed(h, a) => ("\{h} - \{a}", "Completed")
        Forfeit(winner, h, a) =>
          ("\{h} - \{a}", "Forfeit (Winner: \{escape_md_cell(winner)})")
      }
      let next_col = match m.next_match_id {
        Some(nid) =>
          if m.next_is_home {
            "#\{nid} (Home)"
          } else {
            "#\{nid} (Away)"
          }
        None => "Champion"
      }
      sb.write_string(
        "\n| #\{m.id} | \{home} | \{score} | \{away} | \{status} | \{next_col} |",
      )
    }
  }
  sb.to_string()
}

///|
/// Render computed Swiss-system standings (including Seed, BYEs, Buchholz, and
/// Median-Buchholz) as a zero-dependency GitHub Flavored Markdown (GFM) table.
pub fn render_swiss_standings_markdown(
  rows : Array[SwissStandingRow],
) -> String {
  let sb = StringBuilder()
  sb.write_string(
    "| Rank | Seed | Team | P | W | L | BYE | FF | Pts | BH | MBH | GW | GL | GD |\n",
  )
  sb.write_string(
    "| ---: | ---: | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
  )
  for i = 0; i < rows.length(); i = i + 1 {
    let row = rows[i]
    let team = escape_md_cell(row.team)
    let gd = format_signed_int(row.game_diff)
    sb.write_string(
      "\n| \{row.rank} | \{row.seed} | \{team} | \{row.played} | \{row.wins} | \{row.losses} | \{row.byes} | \{row.forfeit_losses} | \{row.points} | \{row.buchholz} | \{row.median_buchholz} | \{row.games_won} | \{row.games_lost} | \{gd} |",
    )
  }
  sb.to_string()
}

///|
/// Render a Swiss-system tournament's paired rounds as structured GitHub
/// Flavored Markdown grouped by round, including BYE annotations and match
/// statuses.
pub fn render_swiss_tournament_markdown(tournament : SwissTournament) -> String {
  let sb = StringBuilder()
  sb.write_string(
    "## Swiss Tournament (\{tournament.teams.length()} teams, \{tournament.rounds.length()}/\{tournament.total_rounds} rounds, BO\{tournament.format.best_of})",
  )
  for r = 0; r < tournament.rounds.length(); r = r + 1 {
    let sr = tournament.rounds[r]
    sb.write_string("\n\n### Round \{sr.round}")
    match sr.bye_team {
      Some(team) => sb.write_string(" — BYE: \{escape_md_cell(team)}")
      None => ()
    }
    sb.write_string("\n\n| Match | Home | Score | Away | Status |\n")
    sb.write_string("| ---: | :--- | :---: | :--- | :--- |")
    for j = 0; j < sr.matches.length(); j = j + 1 {
      let m = sr.matches[j]
      let home = escape_md_cell(m.home)
      let away = escape_md_cell(m.away)
      let (score, status) = match m.status {
        Pending => ("vs", "Pending")
        Completed(h, a) => ("\{h} - \{a}", "Completed")
        Forfeit(winner, h, a) =>
          ("\{h} - \{a}", "Forfeit (Winner: \{escape_md_cell(winner)})")
      }
      sb.write_string(
        "\n| #\{m.id} | \{home} | \{score} | \{away} | \{status} |",
      )
    }
  }
  sb.to_string()
}

///|
/// Convenience method to render this schedule directly to Markdown.
pub fn RoundRobinSchedule::to_markdown(self : RoundRobinSchedule) -> String {
  render_schedule_markdown(self)
}

///|
/// Convenience method to render this bracket directly to Markdown.
pub fn SingleEliminationBracket::to_markdown(
  self : SingleEliminationBracket,
) -> String {
  render_bracket_markdown(self)
}

///|
/// Convenience method to render this Swiss tournament directly to Markdown.
pub fn SwissTournament::to_markdown(self : SwissTournament) -> String {
  render_swiss_tournament_markdown(self)
}
