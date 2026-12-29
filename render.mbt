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
fn render_de_slot(slot : BracketSlot) -> String {
  match slot {
    Team(name) => escape_md_cell(name)
    Bye => "*BYE*"
    Waiting => "*TBD*"
  }
}

///|
fn render_de_match_row(
  sb : StringBuilder,
  bracket : DoubleEliminationBracket,
  m : DoubleElimMatch,
) -> Unit {
  let home = render_de_slot(m.home)
  let away = render_de_slot(m.away)
  let (score, status) = match m.status {
    Pending =>
      if m.is_playable() {
        ("vs", "Pending")
      } else {
        ("vs", "Waiting")
      }
    Bye(winner) => ("BYE", "BYE -> \{escape_md_cell(winner)}")
    DoubleBye => ("BYE", "Double BYE")
    NotNeeded => ("-", "Not Needed")
    Completed(h, a) => ("\{h} - \{a}", "Completed")
    Forfeit(winner, h, a) =>
      ("\{h} - \{a}", "Forfeit (Winner: \{escape_md_cell(winner)})")
  }
  let winner_col = match m.winner_next_match_id {
    Some(nid) =>
      if m.winner_next_is_home {
        "#\{nid} (Home)"
      } else {
        "#\{nid} (Away)"
      }
    None =>
      if m.side == GrandFinal && bracket.allow_reset {
        "Champion / Reset"
      } else {
        "Champion"
      }
  }
  let loser_col = match m.loser_next_match_id {
    Some(nid) =>
      if m.loser_next_is_home {
        "#\{nid} (Home)"
      } else {
        "#\{nid} (Away)"
      }
    None =>
      match m.side {
        Losers =>
          if m.round == bracket.lb_rounds {
            "3rd Place"
          } else {
            "Eliminated"
          }
        GrandFinal =>
          if bracket.allow_reset {
            "Runner-Up / Reset"
          } else {
            "Runner-Up"
          }
        GrandFinalReset => "Runner-Up"
        Winners => "Eliminated"
      }
  }
  sb.write_string(
    "\n| #\{m.id} | \{home} | \{score} | \{away} | \{status} | \{winner_col} | \{loser_col} |",
  )
}

///|
/// Render a double-elimination bracket as structured GitHub Flavored Markdown
/// grouped by Winners Bracket rounds, Losers Bracket rounds, Grand Final, and
/// optional Grand Final Reset.
pub fn render_double_elimination_markdown(
  bracket : DoubleEliminationBracket,
) -> String {
  let sb = StringBuilder()
  let format_label = if bracket.format == bracket.finals_format {
    "BO\{bracket.format.best_of}"
  } else {
    "BO\{bracket.format.best_of} / Finals BO\{bracket.finals_format.best_of}"
  }
  let reset_label = if bracket.allow_reset {
    "Reset Enabled"
  } else {
    "No Reset"
  }
  sb.write_string(
    "## Double-Elimination Bracket (\{bracket.teams.length()} teams, \{format_label}, \{reset_label})",
  )
  match bracket.champion() {
    Some(champ) => {
      sb.write_string("\n\n**Champion:** \{escape_md_cell(champ)}")
      match bracket.runner_up() {
        Some(ru) => sb.write_string(" | **Runner-Up:** \{escape_md_cell(ru)}")
        None => ()
      }
      match bracket.third_place() {
        Some(tp) => sb.write_string(" | **3rd Place:** \{escape_md_cell(tp)}")
        None => ()
      }
    }
    None =>
      match bracket.third_place() {
        Some(tp) => sb.write_string("\n\n**3rd Place:** \{escape_md_cell(tp)}")
        None => ()
      }
  }

  for r = 1; r <= bracket.wb_rounds; r = r + 1 {
    sb.write_string("\n\n### \{bracket.round_name(Winners, r)}\n\n")
    sb.write_string(
      "| Match | Home | Score | Away | Status | Winner -> | Loser -> |\n",
    )
    sb.write_string("| ---: | :--- | :---: | :--- | :--- | :--- | :--- |")
    let round_matches = bracket.matches_in_round(Winners, r)
    for j = 0; j < round_matches.length(); j = j + 1 {
      render_de_match_row(sb, bracket, round_matches[j])
    }
  }

  for r = 1; r <= bracket.lb_rounds; r = r + 1 {
    sb.write_string("\n\n### \{bracket.round_name(Losers, r)}\n\n")
    sb.write_string(
      "| Match | Home | Score | Away | Status | Winner -> | Loser -> |\n",
    )
    sb.write_string("| ---: | :--- | :---: | :--- | :--- | :--- | :--- |")
    let round_matches = bracket.matches_in_round(Losers, r)
    for j = 0; j < round_matches.length(); j = j + 1 {
      render_de_match_row(sb, bracket, round_matches[j])
    }
  }

  match bracket.grand_final() {
    Some(gf) => {
      sb.write_string("\n\n### \{bracket.round_name(GrandFinal, 1)}\n\n")
      sb.write_string(
        "| Match | Home | Score | Away | Status | Winner -> | Loser -> |\n",
      )
      sb.write_string("| ---: | :--- | :---: | :--- | :--- | :--- | :--- |")
      render_de_match_row(sb, bracket, gf)
    }
    None => ()
  }

  match bracket.grand_final_reset() {
    Some(reset) => {
      sb.write_string("\n\n### \{bracket.round_name(GrandFinalReset, 2)}\n\n")
      sb.write_string(
        "| Match | Home | Score | Away | Status | Winner -> | Loser -> |\n",
      )
      sb.write_string("| ---: | :--- | :---: | :--- | :--- | :--- | :--- |")
      render_de_match_row(sb, bracket, reset)
    }
    None => ()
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
/// Convenience method to render this double-elimination bracket directly to Markdown.
pub fn DoubleEliminationBracket::to_markdown(
  self : DoubleEliminationBracket,
) -> String {
  render_double_elimination_markdown(self)
}

///|
/// Render a multi-stage `GroupStageTournament` (Group Stage tables + schedules,
/// qualified playoff seeds, and active playoff bracket if started) as GitHub
/// Flavored Markdown.
pub fn render_group_stage_markdown(tournament : GroupStageTournament) -> String {
  let sb = StringBuilder()
  let playoff_label = match tournament.config.playoff_format {
    SingleElimination => "Single-Elimination Playoffs"
    DoubleElimination(allow_reset) =>
      if allow_reset {
        "Double-Elimination Playoffs (Reset Enabled)"
      } else {
        "Double-Elimination Playoffs (No Reset)"
      }
  }
  let legs_label = if tournament.config.group_double_leg {
    "Double Round-Robin"
  } else {
    "Single Round-Robin"
  }
  sb.write_string(
    "# Multi-Stage Tournament (\{tournament.teams.length()} teams, \{tournament.config.group_count} groups, Top \{tournament.config.advance_per_group} -> \{playoff_label})\n\n",
  )
  sb.write_string(
    "**Group Stage Format:** \{legs_label}, BO\{tournament.config.group_format.best_of}",
  )
  match tournament.champion() {
    Some(champ) => {
      sb.write_string(" | **Champion:** \{escape_md_cell(champ)}")
      match tournament.runner_up() {
        Some(ru) => sb.write_string(" | **Runner-Up:** \{escape_md_cell(ru)}")
        None => ()
      }
    }
    None => ()
  }

  for i = 0; i < tournament.groups.length(); i = i + 1 {
    let g = tournament.groups[i]
    let status_tag = if g.is_complete() { "Complete" } else { "In Progress" }
    sb.write_string("\n\n## \{escape_md_cell(g.name)} (\{status_tag})\n\n")
    match tournament.group_standings(g.index) {
      Ok(rows) => sb.write_string(render_standings_markdown(rows))
      Err(_) => ()
    }
    sb.write_string("\n\n")
    sb.write_string(render_schedule_markdown(g.schedule))
  }

  if tournament.playoff_seeds.length() > 0 {
    sb.write_string("\n\n## Playoff Seeding\n\n")
    sb.write_string("| Seed | Team |\n")
    sb.write_string("| ---: | :--- |")
    for i = 0; i < tournament.playoff_seeds.length(); i = i + 1 {
      sb.write_string(
        "\n| #\{i + 1} | \{escape_md_cell(tournament.playoff_seeds[i])} |",
      )
    }
  }

  match tournament.playoffs {
    None => ()
    Some(Single(b)) => {
      sb.write_string("\n\n")
      sb.write_string(render_bracket_markdown(b))
    }
    Some(Double(b)) => {
      sb.write_string("\n\n")
      sb.write_string(render_double_elimination_markdown(b))
    }
  }

  sb.to_string()
}

///|
/// Convenience method to render this Swiss tournament directly to Markdown.
pub fn SwissTournament::to_markdown(self : SwissTournament) -> String {
  render_swiss_tournament_markdown(self)
}

///|
/// Convenience method to render this multi-stage group tournament directly to Markdown.
pub fn GroupStageTournament::to_markdown(self : GroupStageTournament) -> String {
  render_group_stage_markdown(self)
}
