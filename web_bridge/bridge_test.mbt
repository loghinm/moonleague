///|
fn parse_envelope(raw : String) -> Map[String, Json] {
  match (@json.parse(raw) catch { _ => Json::null() }) {
    Object(o) => o
    _ => abort("Expected JSON object envelope, got: " + raw)
  }
}

///|
fn get_data_obj(raw : String) -> Map[String, Json] raise {
  let env = parse_envelope(raw)
  assert_eq(env.get("ok"), Some(Json::boolean(true)))
  match env.get("data") {
    Some(Object(d)) => d
    _ => abort("Expected object in envelope.data")
  }
}

///|
fn get_str_field(obj : Map[String, Json], key : String) -> String {
  match obj.get(key) {
    Some(String(s)) => s
    _ => abort("Expected string field: " + key)
  }
}

///|
test "web_bridge presets load cleanly and produce valid MoonBit SVGs" {
  assert_eq(@web_bridge.engine_version(), "0.6.0")
  assert_eq(@web_bridge.schema_version(), 1)

  let presets_env = parse_envelope(@web_bridge.list_presets_json())
  assert_eq(presets_env.get("ok"), Some(Json::boolean(true)))

  let gs_data = get_data_obj(
    @web_bridge.load_preset_json("group_playoffs_8", "light"),
  )
  assert_eq(get_str_field(gs_data, "kind"), "group_stage")
  assert_eq(get_str_field(gs_data, "svg").has_prefix("<svg "), true)
  assert_eq(
    get_str_field(gs_data, "csv").has_prefix("stage,group,side,match_id,"),
    true,
  )
  assert_eq(
    get_str_field(gs_data, "standings_csv").has_prefix("group,rank,team,"),
    true,
  )
  assert_eq(
    get_str_field(gs_data, "ical").has_prefix("BEGIN:VCALENDAR\r\n"),
    true,
  )

  let de_data = get_data_obj(
    @web_bridge.load_preset_json("double_elim_reset_6", "dark"),
  )
  assert_eq(get_str_field(de_data, "kind"), "double_elim")
  assert_eq(get_str_field(de_data, "svg").contains("#0f172a"), true)
  // Simulating remaining Double-Elim matches triggers Grand Final Reset!
  let de_state = get_str_field(de_data, "state_json")
  let de_done = get_data_obj(
    @web_bridge.advance_stage_json(
      "double_elim", de_state, "simulate_all", "dark", "",
    ),
  )
  assert_eq(
    get_str_field(de_done, "markdown").contains("Grand Final Reset"),
    true,
  )

  let se_data = get_data_obj(
    @web_bridge.load_preset_json("single_elim_8", "light"),
  )
  assert_eq(get_str_field(se_data, "svg").has_prefix("<svg "), true)

  let sw_data = get_data_obj(@web_bridge.load_preset_json("swiss_6", "light"))
  let sw_done = get_data_obj(
    @web_bridge.advance_stage_json(
      "swiss",
      get_str_field(sw_data, "state_json"),
      "simulate_all",
      "light",
      "",
    ),
  )
  let sw_playoffs = get_data_obj(
    @web_bridge.advance_stage_json(
      "swiss",
      get_str_field(sw_done, "state_json"),
      "swiss_to_playoffs",
      "light",
      "",
    ),
  )
  assert_eq(get_str_field(sw_playoffs, "kind"), "single_elim")
  assert_eq(get_str_field(sw_playoffs, "svg").has_prefix("<svg "), true)

  let rr_data = get_data_obj(
    @web_bridge.load_preset_json("round_robin_5", "light"),
  )
  let rr_done = get_data_obj(
    @web_bridge.advance_stage_json(
      "round_robin",
      get_str_field(rr_data, "state_json"),
      "simulate_all",
      "light",
      "",
    ),
  )
  assert_eq(get_str_field(rr_done, "kind"), "round_robin")
}

///|
test "web_bridge enforces zero-panic LeagueError guards and XSS SVG escaping" {
  let req = "{\"kind\":\"single_elim\",\"teams\":[\"<script>alert(1)</script>\",\"T1\",\"GenG\",\"BLG\"],\"format_bo\":3,\"finals_bo\":5,\"theme\":\"light\"}"
  let created = get_data_obj(@web_bridge.create_tournament_json(req))
  let svg = get_str_field(created, "svg")
  assert_eq(svg.contains("<script>"), false)
  assert_eq(svg.contains("&lt;script&gt;"), true)

  // Invalid BO3 score 3-0 must return ok:false with readable LeagueError diagnostic
  let state = get_str_field(created, "state_json")
  let bad = parse_envelope(
    @web_bridge.record_result_json(
      "single_elim", state, 1, 3, 0, 0, "playoff", "light", "",
    ),
  )
  assert_eq(bad.get("ok"), Some(Json::boolean(false)))
  assert_eq(get_str_field(bad, "error").is_empty(), false)

  // Valid forfeit must succeed
  let ff = get_data_obj(
    @web_bridge.record_forfeit_json(
      "single_elim", state, 1, "BLG", 0, "playoff", "light", "",
    ),
  )
  assert_eq(get_str_field(ff, "svg").contains("FF"), true)

  // Tampered JSON import must return ok:false
  let tampered = parse_envelope(
    @web_bridge.inspect_tournament_json(
      "single_elim", "{\"schema_version\":99}", "light", "",
    ),
  )
  assert_eq(tampered.get("ok"), Some(Json::boolean(false)))
}

///|
test "web_bridge custom group_stage double_elim and theme re-inspection" {
  let req = "{\"kind\":\"group_stage\",\"teams\":[\"Alpha\",\"Beta\",\"Gamma\",\"Delta\",\"Epsilon\",\"Zeta\",\"Eta\",\"Theta\"],\"group_count\":2,\"advance_per_group\":2,\"format_bo\":3,\"finals_bo\":5,\"playoff_format\":\"double_elim\",\"allow_reset\":true,\"theme\":\"light\",\"title\":\"Custom Cup\"}"
  let created = get_data_obj(@web_bridge.create_tournament_json(req))
  assert_eq(get_str_field(created, "kind"), "group_stage")
  assert_eq(get_str_field(created, "title"), "Custom Cup")

  // Simulate all group matches and double-elim playoffs to completion
  let completed = get_data_obj(
    @web_bridge.advance_stage_json(
      "group_stage",
      get_str_field(created, "state_json"),
      "simulate_all",
      "dark",
      "Custom Cup",
    ),
  )
  assert_eq(get_str_field(completed, "svg").contains("#0f172a"), true)

  // Re-inspect same state with light theme without mutating state
  let light_view = get_data_obj(
    @web_bridge.inspect_tournament_json(
      "group_stage",
      get_str_field(completed, "state_json"),
      "light",
      "Custom Cup Light",
    ),
  )
  assert_eq(get_str_field(light_view, "svg").contains("#ffffff"), true)
  assert_eq(get_str_field(light_view, "title"), "Custom Cup Light")

  // Unknown preset and unsupported action return explicit errors without panicking
  let bad_preset = parse_envelope(
    @web_bridge.load_preset_json("nonexistent_preset", "light"),
  )
  assert_eq(bad_preset.get("ok"), Some(Json::boolean(false)))

  let bad_action = parse_envelope(
    @web_bridge.advance_stage_json(
      "single_elim", "{}", "unknown_action", "light", "",
    ),
  )
  assert_eq(bad_action.get("ok"), Some(Json::boolean(false)))
}

///|
test "web_bridge exports RFC 4180 CSV with formula guard and RFC 5545 iCalendar" {
  let req = "{\"kind\":\"round_robin\",\"teams\":[\"=SUM(A1:A2)\",\"Alpha, Beta\",\"T1\"],\"format_bo\":3,\"title\":\"CSV & iCal; Test, Cup\"}"
  let created = get_data_obj(@web_bridge.create_tournament_json(req))
  let csv = get_str_field(created, "csv")
  let standings_csv = get_str_field(created, "standings_csv")
  let ics = get_str_field(created, "ical")

  assert_eq(csv.contains("'=SUM(A1:A2)"), true)
  assert_eq(csv.contains("\"Alpha, Beta\""), true)
  assert_eq(standings_csv.contains("'=SUM(A1:A2)"), true)
  assert_eq(ics.has_prefix("BEGIN:VCALENDAR\r\n"), true)
  assert_eq(ics.contains("BEGIN:VEVENT\r\n"), true)
  assert_eq(ics.contains("X-WR-CALNAME:CSV & iCal\\; Test\\, Cup\r\n"), true)
  assert_eq(ics.has_suffix("END:VCALENDAR\r\n"), true)
}
