///|
/// Visual theme preset for zero-dependency SVG bracket rendering.
#derive(Eq, Debug)
pub(all) enum SvgTheme {
  Light
  Dark
}

///|
/// Configurable layout and styling options for SVG bracket rendering.
#derive(Eq, Debug)
pub(all) struct SvgOptions {
  theme : SvgTheme
  title : String?
  show_match_ids : Bool
  show_scores : Bool
  box_width : Int32
  box_height : Int32
  column_gap : Int32
  row_gap : Int32
  padding : Int32
}

///|
/// Default light-theme SVG layout preset.
pub fn SvgOptions::default() -> SvgOptions {
  {
    theme: Light,
    title: None,
    show_match_ids: true,
    show_scores: true,
    box_width: 210,
    box_height: 54,
    column_gap: 44,
    row_gap: 16,
    padding: 24,
  }
}

///|
/// Light-theme SVG layout preset with an optional custom title.
pub fn SvgOptions::light(title? : String) -> SvgOptions {
  { ..SvgOptions::default(), theme: Light, title, }
}

///|
/// Dark-theme SVG layout preset with an optional custom title.
pub fn SvgOptions::dark(title? : String) -> SvgOptions {
  { ..SvgOptions::default(), theme: Dark, title, }
}

///|
priv struct SvgPalette {
  bg : String
  card_bg : String
  card_border : String
  card_border_decided : String
  card_divider : String
  winner_bg : String
  text : String
  text_muted : String
  accent : String
  line : String
  line_active : String
  score_bg : String
  score_winner_bg : String
  score_winner_text : String
}

///|
fn palette_for(theme : SvgTheme) -> SvgPalette {
  match theme {
    Light =>
      {
        bg: "#f8fafc",
        card_bg: "#ffffff",
        card_border: "#cbd5e1",
        card_border_decided: "#94a3b8",
        card_divider: "#e2e8f0",
        winner_bg: "#eff6ff",
        text: "#0f172a",
        text_muted: "#64748b",
        accent: "#2563eb",
        line: "#cbd5e1",
        line_active: "#2563eb",
        score_bg: "#f1f5f9",
        score_winner_bg: "#2563eb",
        score_winner_text: "#ffffff",
      }
    Dark =>
      {
        bg: "#0f172a",
        card_bg: "#1e293b",
        card_border: "#334155",
        card_border_decided: "#475569",
        card_divider: "#334155",
        winner_bg: "#1e3a5f",
        text: "#f8fafc",
        text_muted: "#94a3b8",
        accent: "#38bdf8",
        line: "#475569",
        line_active: "#38bdf8",
        score_bg: "#0f172a",
        score_winner_bg: "#0284c7",
        score_winner_text: "#f8fafc",
      }
  }
}

///|
fn normalize_svg_options(opts : SvgOptions) -> SvgOptions {
  let box_width = if opts.box_width < 140 { 140 } else { opts.box_width }
  let box_height = if opts.box_height < 46 { 46 } else { opts.box_height }
  let column_gap = if opts.column_gap < 24 { 24 } else { opts.column_gap }
  let row_gap = if opts.row_gap < 10 { 10 } else { opts.row_gap }
  let padding = if opts.padding < 12 { 12 } else { opts.padding }
  { ..opts, box_width, box_height, column_gap, row_gap, padding, }
}

///|
/// Strict XML 1.0 escaping for SVG text nodes and attribute values.
/// Prevents markup injection and strips illegal XML control characters.
fn escape_xml(text : String) -> String {
  let sb = StringBuilder()
  for ch in text {
    let code = ch.to_int()
    if code < 0x20 {
      if ch == '\t' || ch == '\n' || ch == '\r' {
        sb.write_char(' ')
      }
    } else {
      match ch {
        '&' => sb.write_string("&amp;")
        '<' => sb.write_string("&lt;")
        '>' => sb.write_string("&gt;")
        '"' => sb.write_string("&quot;")
        '\'' => sb.write_string("&#39;")
        _ => sb.write_char(ch)
      }
    }
  }
  sb.to_string()
}

///|
fn truncate_label(text : String, max_chars : Int32) -> String {
  let limit = if max_chars < 6 { 6 } else { max_chars }
  let chars : Array[Char] = []
  for ch in text {
    chars.push(ch)
  }
  if chars.length() <= limit {
    return text
  }
  let sb = StringBuilder()
  let keep = limit - 1
  for i = 0; i < keep; i = i + 1 {
    sb.write_char(chars[i])
  }
  sb.write_char('\u{2026}')
  sb.to_string()
}

///|
priv struct SvgCardData {
  match_id : Int32
  home_label : String
  away_label : String
  home_score : String
  away_score : String
  home_is_winner : Bool
  away_is_winner : Bool
  home_muted : Bool
  away_muted : Bool
  is_decided : Bool
  tag_label : String
}

///|
priv struct SvgBoxPos {
  x : Int32
  y : Int32
  cy : Int32
}

///|
fn write_svg_header(
  sb : StringBuilder,
  width : Int32,
  height : Int32,
  title_text : String,
  subtitle_text : String?,
  pal : SvgPalette,
  opts : SvgOptions,
) -> Unit {
  let esc_title = escape_xml(title_text)
  sb.write_string(
    "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 \{width} \{height}\" width=\"\{width}\" height=\"\{height}\" role=\"img\" aria-label=\"\{esc_title}\">\n",
  )
  sb.write_string("  <title>\{esc_title}</title>\n")
  sb.write_string("  <style>\n")
  sb.write_string(
    "    .ml-font { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; }\n",
  )
  sb.write_string("    .ml-title { font-size: 16px; font-weight: 700; }\n")
  sb.write_string("    .ml-sub { font-size: 12px; font-weight: 600; }\n")
  sb.write_string(
    "    .ml-section { font-size: 12px; font-weight: 700; letter-spacing: 0.04em; }\n",
  )
  sb.write_string("    .ml-round { font-size: 11px; font-weight: 600; }\n")
  sb.write_string("    .ml-team { font-size: 12px; font-weight: 500; }\n")
  sb.write_string("    .ml-winner { font-size: 12px; font-weight: 700; }\n")
  sb.write_string("    .ml-score { font-size: 11px; font-weight: 700; }\n")
  sb.write_string("    .ml-meta { font-size: 9px; font-weight: 600; }\n")
  sb.write_string("  </style>\n")
  sb.write_string(
    "  <rect x=\"0\" y=\"0\" width=\"\{width}\" height=\"\{height}\" rx=\"12\" fill=\"\{pal.bg}\" />\n",
  )
  let title_y = opts.padding + 16
  sb.write_string(
    "  <text x=\"\{opts.padding}\" y=\"\{title_y}\" class=\"ml-font ml-title\" fill=\"\{pal.text}\">\{esc_title}</text>\n",
  )
  match subtitle_text {
    Some(sub) => {
      let esc_sub = escape_xml(sub)
      let sub_y = title_y + 18
      sb.write_string(
        "  <text x=\"\{opts.padding}\" y=\"\{sub_y}\" class=\"ml-font ml-sub\" fill=\"\{pal.accent}\">\{esc_sub}</text>\n",
      )
    }
    None => ()
  }
}

///|
fn write_orthogonal_connector(
  sb : StringBuilder,
  x1 : Int32,
  y1 : Int32,
  x2 : Int32,
  y2 : Int32,
  active : Bool,
  pal : SvgPalette,
) -> Unit {
  let stroke = if active { pal.line_active } else { pal.line }
  let sw = if active { "2" } else { "1.5" }
  let xm = x1 + (x2 - x1) / 2
  sb.write_string(
    "  <path d=\"M \{x1} \{y1} H \{xm} V \{y2} H \{x2}\" fill=\"none\" stroke=\"\{stroke}\" stroke-width=\"\{sw}\" stroke-linecap=\"round\" stroke-linejoin=\"round\" />\n",
  )
}

///|
fn write_match_card(
  sb : StringBuilder,
  x : Int32,
  y : Int32,
  card : SvgCardData,
  pal : SvgPalette,
  opts : SvgOptions,
) -> Unit {
  let w = opts.box_width
  let h = opts.box_height
  let half = h / 2
  let score_w : Int32 = if opts.show_scores { 32 } else { 0 }
  let text_max_chars = (w - score_w - 22) / 7
  let border = if card.is_decided {
    pal.card_border_decided
  } else {
    pal.card_border
  }

  sb.write_string("  <g data-match-id=\"\{card.match_id}\">\n")
  // Outer card background
  sb.write_string(
    "    <rect x=\"\{x}\" y=\"\{y}\" width=\"\{w}\" height=\"\{h}\" rx=\"6\" fill=\"\{pal.card_bg}\" stroke=\"\{border}\" stroke-width=\"1.2\" />\n",
  )
  // Winner row highlight
  if card.home_is_winner {
    sb.write_string(
      "    <rect x=\"\{x + 1}\" y=\"\{y + 1}\" width=\"\{w - 2}\" height=\"\{half - 1}\" rx=\"5\" fill=\"\{pal.winner_bg}\" />\n",
    )
  } else if card.away_is_winner {
    sb.write_string(
      "    <rect x=\"\{x + 1}\" y=\"\{y + half}\" width=\"\{w - 2}\" height=\"\{h - half - 1}\" rx=\"5\" fill=\"\{pal.winner_bg}\" />\n",
    )
  }
  // Center divider
  sb.write_string(
    "    <line x1=\"\{x}\" y1=\"\{y + half}\" x2=\"\{x + w}\" y2=\"\{y + half}\" stroke=\"\{pal.card_divider}\" stroke-width=\"1\" />\n",
  )

  // Home team text
  let home_text_y = y + half / 2 + 4
  let home_cls = if card.home_is_winner {
    "ml-font ml-winner"
  } else {
    "ml-font ml-team"
  }
  let home_fill = if card.home_muted { pal.text_muted } else { pal.text }
  let home_disp = escape_xml(truncate_label(card.home_label, text_max_chars))
  sb.write_string(
    "    <text x=\"\{x + 10}\" y=\"\{home_text_y}\" class=\"\{home_cls}\" fill=\"\{home_fill}\">\{home_disp}</text>\n",
  )

  // Away team text
  let away_text_y = y + half + (h - half) / 2 + 4
  let away_cls = if card.away_is_winner {
    "ml-font ml-winner"
  } else {
    "ml-font ml-team"
  }
  let away_fill = if card.away_muted { pal.text_muted } else { pal.text }
  let away_disp = escape_xml(truncate_label(card.away_label, text_max_chars))
  sb.write_string(
    "    <text x=\"\{x + 10}\" y=\"\{away_text_y}\" class=\"\{away_cls}\" fill=\"\{away_fill}\">\{away_disp}</text>\n",
  )

  // Score cells
  if opts.show_scores {
    let sx = x + w - score_w
    let home_sbg = if card.home_is_winner {
      pal.score_winner_bg
    } else {
      pal.score_bg
    }
    let home_sfg = if card.home_is_winner {
      pal.score_winner_text
    } else {
      pal.text_muted
    }
    let away_sbg = if card.away_is_winner {
      pal.score_winner_bg
    } else {
      pal.score_bg
    }
    let away_sfg = if card.away_is_winner {
      pal.score_winner_text
    } else {
      pal.text_muted
    }
    sb.write_string(
      "    <rect x=\"\{sx}\" y=\"\{y + 1}\" width=\"\{score_w - 1}\" height=\"\{half - 1}\" rx=\"4\" fill=\"\{home_sbg}\" />\n",
    )
    sb.write_string(
      "    <rect x=\"\{sx}\" y=\"\{y + half}\" width=\"\{score_w - 1}\" height=\"\{h - half - 1}\" rx=\"4\" fill=\"\{away_sbg}\" />\n",
    )
    let scx = sx + score_w / 2
    let esc_hs = escape_xml(card.home_score)
    let esc_as = escape_xml(card.away_score)
    sb.write_string(
      "    <text x=\"\{scx}\" y=\"\{home_text_y}\" text-anchor=\"middle\" class=\"ml-font ml-score\" fill=\"\{home_sfg}\">\{esc_hs}</text>\n",
    )
    sb.write_string(
      "    <text x=\"\{scx}\" y=\"\{away_text_y}\" text-anchor=\"middle\" class=\"ml-font ml-score\" fill=\"\{away_sfg}\">\{esc_as}</text>\n",
    )
  }

  // Optional match ID / metadata tag floating cleanly above top-left corner
  if opts.show_match_ids || card.tag_label != "" {
    let meta_str = if opts.show_match_ids && card.tag_label != "" {
      "M\{card.match_id} · \{card.tag_label}"
    } else if opts.show_match_ids {
      "M\{card.match_id}"
    } else {
      card.tag_label
    }
    let esc_meta = escape_xml(meta_str)
    sb.write_string(
      "    <text x=\"\{x + 2}\" y=\"\{y - 4}\" class=\"ml-font ml-meta\" fill=\"\{pal.text_muted}\">\{esc_meta}</text>\n",
    )
  }

  sb.write_string("  </g>\n")
}

///|
fn single_match_to_card(m : BracketMatch) -> SvgCardData {
  let home_label = match m.home {
    Some(name) => name
    None => if m.is_bye() { "BYE" } else { "TBD" }
  }
  let away_label = match m.away {
    Some(name) => name
    None => if m.is_bye() { "BYE" } else { "TBD" }
  }
  let home_muted = match m.home {
    Some(_) => false
    None => true
  }
  let away_muted = match m.away {
    Some(_) => false
    None => true
  }
  let (home_score, away_score, tag_label) = match m.status {
    Pending => ("-", "-", "BO\{m.format.best_of}")
    Bye(_) => ("-", "-", "BYE")
    Completed(h, a) => ("\{h}", "\{a}", "BO\{m.format.best_of}")
    Forfeit(winner, _, _) =>
      if Some(winner) == m.home {
        ("W", "FF", "FF")
      } else {
        ("FF", "W", "FF")
      }
  }
  let w = m.winner()
  let home_is_winner = match (w, m.home) {
    (Some(wn), Some(hn)) => wn == hn
    _ => false
  }
  let away_is_winner = match (w, m.away) {
    (Some(wn), Some(an)) => wn == an
    _ => false
  }
  {
    match_id: m.id,
    home_label,
    away_label,
    home_score,
    away_score,
    home_is_winner,
    away_is_winner,
    home_muted,
    away_muted,
    is_decided: m.is_decided(),
    tag_label,
  }
}

///|
fn de_slot_label(slot : BracketSlot) -> (String, Bool) {
  match slot {
    Team(name) => (name, false)
    Waiting => ("TBD", true)
    Bye => ("BYE", true)
  }
}

///|
fn de_match_to_card(m : DoubleElimMatch) -> SvgCardData {
  let (home_label, home_muted) = de_slot_label(m.home)
  let (away_label, away_muted) = de_slot_label(m.away)
  let (home_score, away_score, base_tag) = match m.status {
    Pending => ("-", "-", "BO\{m.format.best_of}")
    NotNeeded => ("-", "-", "N/A")
    Bye(_) => ("-", "-", "BYE")
    DoubleBye => ("-", "-", "BYE")
    Completed(h, a) => ("\{h}", "\{a}", "BO\{m.format.best_of}")
    Forfeit(winner, _, _) =>
      if Some(winner) == m.home.team_name() {
        ("W", "FF", "FF")
      } else {
        ("FF", "W", "FF")
      }
  }
  let tag_label = match m.loser_next_match_id {
    Some(lid) => "\{base_tag} · L->M\{lid}"
    None => base_tag
  }
  let w = m.winner()
  let home_is_winner = match (w, m.home.team_name()) {
    (Some(wn), Some(hn)) => wn == hn
    _ => false
  }
  let away_is_winner = match (w, m.away.team_name()) {
    (Some(wn), Some(an)) => wn == an
    _ => false
  }
  {
    match_id: m.id,
    home_label,
    away_label,
    home_score,
    away_score,
    home_is_winner,
    away_is_winner,
    home_muted,
    away_muted,
    is_decided: m.is_decided(),
    tag_label,
  }
}

///|
/// Render a `SingleEliminationBracket` as a self-contained, zero-dependency SVG
/// document with orthogonal connectors, round labels, score badges, and strict
/// XML escaping.
pub fn render_bracket_svg(
  bracket : SingleEliminationBracket,
  options? : SvgOptions,
) -> String {
  let opts = normalize_svg_options(
    match options {
      Some(o) => o
      None => SvgOptions::default()
    },
  )
  let pal = palette_for(opts.theme)
  let rounds = bracket.total_rounds
  let r1_count = bracket.bracket_size / 2
  let col_step = opts.box_width + opts.column_gap
  let slot_unit = opts.box_height + opts.row_gap

  let header_h : Int32 = match bracket.champion() {
    Some(_) => 58
    None => 40
  }
  let round_label_h : Int32 = 28
  let top_offset = opts.padding + header_h + round_label_h

  let tree_height = r1_count * slot_unit - opts.row_gap
  let width = opts.padding * 2 +
    rounds * opts.box_width +
    (rounds - 1) * opts.column_gap
  let height = top_offset + tree_height + opts.padding

  let title_text = match opts.title {
    Some(t) => t
    None => "Single-Elimination Bracket (\{bracket.teams.length()} Teams)"
  }
  let subtitle : String? = match bracket.champion() {
    Some(champ) =>
      match bracket.runner_up() {
        Some(ru) => Some("Champion: \{champ}  |  Runner-Up: \{ru}")
        None => Some("Champion: \{champ}")
      }
    None => None
  }

  let sb = StringBuilder()
  write_svg_header(sb, width, height, title_text, subtitle, pal, opts)

  // Precompute box positions by match id.
  let pos_map : Map[Int32, SvgBoxPos] = Map([])
  for r = 1; r <= rounds; r = r + 1 {
    let x = opts.padding + (r - 1) * col_step
    let round_label = escape_xml(bracket.round_name(r))
    sb.write_string(
      "  <text x=\"\{x}\" y=\"\{top_offset - 14}\" class=\"ml-font ml-round\" fill=\"\{pal.text_muted}\">\{round_label}</text>\n",
    )
    let r_matches = bracket.matches_in_round(r)
    let step = slot_unit << (r - 1)
    for i = 0; i < r_matches.length(); i = i + 1 {
      let cy = top_offset + i * step + (step - opts.row_gap) / 2
      let y = cy - opts.box_height / 2
      pos_map[r_matches[i].id] = { x, y, cy, }
    }
  }

  // Draw connectors behind cards.
  for i = 0; i < bracket.matches.length(); i = i + 1 {
    let m = bracket.matches[i]
    match m.next_match_id {
      Some(nid) =>
        match (pos_map.get(m.id), pos_map.get(nid)) {
          (Some(src), Some(dst)) =>
            write_orthogonal_connector(
              sb,
              src.x + opts.box_width,
              src.cy,
              dst.x,
              dst.cy,
              m.is_decided(),
              pal,
            )
          _ => ()
        }
      None => ()
    }
  }

  // Draw match cards.
  for i = 0; i < bracket.matches.length(); i = i + 1 {
    let m = bracket.matches[i]
    match pos_map.get(m.id) {
      Some(pos) =>
        write_match_card(sb, pos.x, pos.y, single_match_to_card(m), pal, opts)
      None => ()
    }
  }

  sb.write_string("</svg>\n")
  sb.to_string()
}

///|
/// Render a `DoubleEliminationBracket` as a self-contained, zero-dependency SVG
/// document showing Winners Bracket (upper band), Losers Bracket (lower band),
/// and Grand Final (+ optional Grand Final Reset) on the right.
pub fn render_double_elimination_svg(
  bracket : DoubleEliminationBracket,
  options? : SvgOptions,
) -> String {
  let opts = normalize_svg_options(
    match options {
      Some(o) => o
      None => SvgOptions::default()
    },
  )
  let pal = palette_for(opts.theme)
  let col_step = opts.box_width + opts.column_gap
  let slot_unit = opts.box_height + opts.row_gap

  let header_h : Int32 = match bracket.champion() {
    Some(_) => 58
    None => 40
  }
  let section_label_h : Int32 = 36
  let wb_top = opts.padding + header_h + section_label_h

  let wb_r1_count = bracket.bracket_size / 2
  let wb_height = wb_r1_count * slot_unit - opts.row_gap

  let has_lb = bracket.lb_rounds > 0
  let section_gap : Int32 = if has_lb { 44 } else { 0 }
  let lb_top = wb_top +
    wb_height +
    section_gap +
    (if has_lb { section_label_h } else { 0 })

  // Compute max matches in any LB round to size the LB vertical band cleanly.
  let mut lb_max_rows : Int32 = 0
  for r = 1; r <= bracket.lb_rounds; r = r + 1 {
    let cnt = bracket.matches_in_round(Losers, r).length()
    if cnt > lb_max_rows {
      lb_max_rows = cnt
    }
  }
  let lb_height = if lb_max_rows > 0 {
    lb_max_rows * slot_unit - opts.row_gap
  } else {
    0
  }

  let pre_gf_cols = if bracket.wb_rounds >= bracket.lb_rounds {
    bracket.wb_rounds
  } else {
    bracket.lb_rounds
  }
  let gf_cols : Int32 = if bracket.allow_reset { 2 } else { 1 }
  let total_cols = pre_gf_cols + gf_cols

  let width = opts.padding * 2 +
    total_cols * opts.box_width +
    (total_cols - 1) * opts.column_gap
  let content_bottom = if has_lb {
    lb_top + lb_height
  } else {
    wb_top + wb_height
  }
  let height = content_bottom + opts.padding

  let title_text = match opts.title {
    Some(t) => t
    None => "Double-Elimination Bracket (\{bracket.teams.length()} Teams)"
  }
  let subtitle : String? = match bracket.champion() {
    Some(champ) => {
      let mut s = "Champion: \{champ}"
      match bracket.runner_up() {
        Some(ru) => s = "\{s}  |  Runner-Up: \{ru}"
        None => ()
      }
      match bracket.third_place() {
        Some(tp) => s = "\{s}  |  3rd: \{tp}"
        None => ()
      }
      Some(s)
    }
    None =>
      match bracket.third_place() {
        Some(tp) => Some("3rd Place: \{tp}")
        None => None
      }
  }

  let sb = StringBuilder()
  write_svg_header(sb, width, height, title_text, subtitle, pal, opts)

  let pos_map : Map[Int32, SvgBoxPos] = Map([])

  // Winners Bracket section header & match layout
  sb.write_string(
    "  <text x=\"\{opts.padding}\" y=\"\{wb_top - 24}\" class=\"ml-font ml-section\" fill=\"\{pal.accent}\">WINNERS BRACKET</text>\n",
  )
  for r = 1; r <= bracket.wb_rounds; r = r + 1 {
    let x = opts.padding + (r - 1) * col_step
    let rlabel = escape_xml(bracket.round_name(Winners, r))
    sb.write_string(
      "  <text x=\"\{x}\" y=\"\{wb_top - 10}\" class=\"ml-font ml-round\" fill=\"\{pal.text_muted}\">\{rlabel}</text>\n",
    )
    let r_matches = bracket.matches_in_round(Winners, r)
    let step = slot_unit << (r - 1)
    for i = 0; i < r_matches.length(); i = i + 1 {
      let cy = wb_top + i * step + (step - opts.row_gap) / 2
      let y = cy - opts.box_height / 2
      pos_map[r_matches[i].id] = { x, y, cy, }
    }
  }

  // Losers Bracket section header & match layout
  if has_lb {
    sb.write_string(
      "  <line x1=\"\{opts.padding}\" y1=\"\{wb_top + wb_height + section_gap / 2}\" x2=\"\{width - opts.padding}\" y2=\"\{wb_top + wb_height + section_gap / 2}\" stroke=\"\{pal.card_divider}\" stroke-width=\"1\" stroke-dasharray=\"4 4\" />\n",
    )
    sb.write_string(
      "  <text x=\"\{opts.padding}\" y=\"\{lb_top - 24}\" class=\"ml-font ml-section\" fill=\"\{pal.accent}\">LOSERS BRACKET</text>\n",
    )
    for r = 1; r <= bracket.lb_rounds; r = r + 1 {
      let x = opts.padding + (r - 1) * col_step
      let rlabel = escape_xml(bracket.round_name(Losers, r))
      sb.write_string(
        "  <text x=\"\{x}\" y=\"\{lb_top - 10}\" class=\"ml-font ml-round\" fill=\"\{pal.text_muted}\">\{rlabel}</text>\n",
      )
      let r_matches = bracket.matches_in_round(Losers, r)
      let cnt = r_matches.length()
      if cnt > 0 {
        let band_step = if cnt == lb_max_rows {
          slot_unit
        } else {
          (lb_height + opts.row_gap) / cnt
        }
        for i = 0; i < cnt; i = i + 1 {
          let cy = lb_top + i * band_step + (band_step - opts.row_gap) / 2
          let y = cy - opts.box_height / 2
          pos_map[r_matches[i].id] = { x, y, cy, }
        }
      }
    }
  }

  // Grand Final & optional Grand Final Reset columns
  let gf_x = opts.padding + pre_gf_cols * col_step
  let wb_final_cy = wb_top + wb_height / 2
  let gf_cy = if has_lb {
    let lb_final_cy = lb_top + lb_height / 2
    (wb_final_cy + lb_final_cy) / 2
  } else {
    wb_final_cy
  }
  match bracket.grand_final() {
    Some(gf) => {
      let gf_y = gf_cy - opts.box_height / 2
      pos_map[gf.id] = { x: gf_x, y: gf_y, cy: gf_cy, }
      sb.write_string(
        "  <text x=\"\{gf_x}\" y=\"\{wb_top - 24}\" class=\"ml-font ml-section\" fill=\"\{pal.accent}\">FINALS</text>\n",
      )
      let glabel = escape_xml(bracket.round_name(GrandFinal, 1))
      sb.write_string(
        "  <text x=\"\{gf_x}\" y=\"\{wb_top - 10}\" class=\"ml-font ml-round\" fill=\"\{pal.text_muted}\">\{glabel}</text>\n",
      )
    }
    None => ()
  }
  match bracket.grand_final_reset() {
    Some(reset) => {
      let rx = gf_x + col_step
      let ry = gf_cy - opts.box_height / 2
      pos_map[reset.id] = { x: rx, y: ry, cy: gf_cy, }
      let rlabel = escape_xml(bracket.round_name(GrandFinalReset, 2))
      sb.write_string(
        "  <text x=\"\{rx}\" y=\"\{wb_top - 10}\" class=\"ml-font ml-round\" fill=\"\{pal.text_muted}\">\{rlabel}</text>\n",
      )
    }
    None => ()
  }

  // Draw all winner progression connectors behind cards.
  for i = 0; i < bracket.matches.length(); i = i + 1 {
    let m = bracket.matches[i]
    match m.winner_next_match_id {
      Some(nid) =>
        match (pos_map.get(m.id), pos_map.get(nid)) {
          (Some(src), Some(dst)) =>
            write_orthogonal_connector(
              sb,
              src.x + opts.box_width,
              src.cy,
              dst.x,
              dst.cy,
              m.is_decided(),
              pal,
            )
          _ => ()
        }
      None => ()
    }
  }

  // Draw match cards.
  for i = 0; i < bracket.matches.length(); i = i + 1 {
    let m = bracket.matches[i]
    match pos_map.get(m.id) {
      Some(pos) =>
        write_match_card(sb, pos.x, pos.y, de_match_to_card(m), pal, opts)
      None => ()
    }
  }

  sb.write_string("</svg>\n")
  sb.to_string()
}

///|
/// Convenience method to render this single-elimination bracket directly to SVG.
pub fn SingleEliminationBracket::to_svg(
  self : SingleEliminationBracket,
  options? : SvgOptions,
) -> String {
  render_bracket_svg(self, options?)
}

///|
/// Convenience method to render this double-elimination bracket directly to SVG.
pub fn DoubleEliminationBracket::to_svg(
  self : DoubleEliminationBracket,
  options? : SvgOptions,
) -> String {
  render_double_elimination_svg(self, options?)
}

///|
/// Render the active playoff bracket of a `GroupStageTournament` to SVG, or
/// return `None` if playoffs have not started yet.
pub fn GroupStageTournament::to_playoff_svg(
  self : GroupStageTournament,
  options? : SvgOptions,
) -> String? {
  match self.playoffs {
    None => None
    Some(Single(b)) => Some(render_bracket_svg(b, options?))
    Some(Double(b)) => Some(render_double_elimination_svg(b, options?))
  }
}
