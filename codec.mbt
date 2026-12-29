///|
/// Current schema version emitted and accepted by MoonLeague JSON codecs.
pub fn codec_schema_version() -> Int32 {
  1
}

///|
fn stringify_json(json : Json, indent : Int32?) -> String {
  match indent {
    Some(n) => if n > 0 { json.stringify(indent=n) } else { json.stringify() }
    None => json.stringify()
  }
}

///|
fn parse_json_strict(input : String) -> Result[Json, LeagueError] {
  try @json.parse(input, reject_duplicate_keys=true) catch {
    err => Err(InvalidJson(err.to_string()))
  } noraise {
    val => Ok(val)
  }
}

///|
fn expect_object(
  val : Json,
  path : String,
) -> Result[Map[String, Json], LeagueError] {
  match val {
    Object(obj) => Ok(obj)
    _ => Err(InvalidSchema(path, "expected JSON object"))
  }
}

///|
fn expect_array(val : Json, path : String) -> Result[Array[Json], LeagueError] {
  match val {
    Array(arr) => Ok(arr)
    _ => Err(InvalidSchema(path, "expected JSON array"))
  }
}

///|
fn expect_field(
  obj : Map[String, Json],
  key : String,
  path : String,
) -> Result[Json, LeagueError] {
  match obj.get(key) {
    Some(v) => Ok(v)
    None => Err(InvalidSchema("\{path}.\{key}", "missing required field"))
  }
}

///|
fn expect_int32(val : Json, path : String) -> Result[Int32, LeagueError] {
  try (@json.from_json(val) : Int32) catch {
    JsonDecodeError((_, msg)) => Err(InvalidSchema(path, msg))
  } noraise {
    n => Ok(n)
  }
}

///|
fn expect_bool(val : Json, path : String) -> Result[Bool, LeagueError] {
  match val {
    True => Ok(true)
    False => Ok(false)
    _ => Err(InvalidSchema(path, "expected boolean"))
  }
}

///|
fn expect_string(val : Json, path : String) -> Result[String, LeagueError] {
  match val {
    String(s) => Ok(s)
    _ => Err(InvalidSchema(path, "expected string"))
  }
}

///|
fn expect_optional_string(
  val : Json,
  path : String,
) -> Result[String?, LeagueError] {
  match val {
    Null => Ok(None)
    String(s) => Ok(Some(s))
    _ => Err(InvalidSchema(path, "expected string or null"))
  }
}

///|
fn expect_optional_int32(
  val : Json,
  path : String,
) -> Result[Int32?, LeagueError] {
  match val {
    Null => Ok(None)
    _ =>
      match expect_int32(val, path) {
        Ok(n) => Ok(Some(n))
        Err(err) => Err(err)
      }
  }
}

///|
fn validate_envelope(
  obj : Map[String, Json],
  expected_kind : String,
) -> Result[Unit, LeagueError] {
  let ver_json = match expect_field(obj, "schema_version", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let ver = match expect_int32(ver_json, "$.schema_version") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  if ver != codec_schema_version() {
    return Err(
      InvalidSchema(
        "$.schema_version",
        "unsupported schema version \{ver}, expected \{codec_schema_version()}",
      ),
    )
  }
  let kind_json = match expect_field(obj, "kind", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let kind = match expect_string(kind_json, "$.kind") {
    Ok(k) => k
    Err(err) => return Err(err)
  }
  if kind != expected_kind {
    return Err(
      InvalidSchema(
        "$.kind",
        "expected kind \"\{expected_kind}\", got \"\{kind}\"",
      ),
    )
  }
  Ok(())
}

///|
fn tiebreaker_to_string(tb : Tiebreaker) -> String {
  match tb {
    MatchPoints => "MatchPoints"
    MatchWins => "MatchWins"
    GameDiff => "GameDiff"
    GamesWon => "GamesWon"
    HeadToHead => "HeadToHead"
    NameAsc => "NameAsc"
  }
}

///|
fn tiebreaker_from_string(
  s : String,
  path : String,
) -> Result[Tiebreaker, LeagueError] {
  match s {
    "MatchPoints" => Ok(MatchPoints)
    "MatchWins" => Ok(MatchWins)
    "GameDiff" => Ok(GameDiff)
    "GamesWon" => Ok(GamesWon)
    "HeadToHead" => Ok(HeadToHead)
    "NameAsc" => Ok(NameAsc)
    _ => Err(InvalidSchema(path, "unknown tiebreaker \"\{s}\""))
  }
}

///|
fn series_format_to_json(format : SeriesFormat) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["best_of"] = Json::number(format.best_of.to_double())
  Json::object(obj)
}

///|
fn series_format_from_json(
  val : Json,
  path : String,
) -> Result[SeriesFormat, LeagueError] {
  let obj = match expect_object(val, path) {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  let bo_json = match expect_field(obj, "best_of", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let best_of = match expect_int32(bo_json, "\{path}.best_of") {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  SeriesFormat::new(best_of)
}

///|
fn team_to_json(team : Team) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["id"] = Json::number(team.id.to_double())
  obj["name"] = Json::string(team.name)
  Json::object(obj)
}

///|
fn teams_from_json(
  val : Json,
  path : String,
) -> Result[Array[Team], LeagueError] {
  let arr = match expect_array(val, path) {
    Ok(a) => a
    Err(err) => return Err(err)
  }
  let teams : Array[Team] = []
  let raw_names : Array[String] = []
  let seen_ids : Map[Int32, Bool] = Map([])
  for i = 0; i < arr.length(); i = i + 1 {
    let elem_path = "\{path}[\{i}]"
    let obj = match expect_object(arr[i], elem_path) {
      Ok(o) => o
      Err(err) => return Err(err)
    }
    let id_json = match expect_field(obj, "id", elem_path) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let id = match expect_int32(id_json, "\{elem_path}.id") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    if id < 1 {
      return Err(
        InvalidSchema("\{elem_path}.id", "team id must be >= 1, got \{id}"),
      )
    }
    if seen_ids.contains(id) {
      return Err(InvalidSchema("\{elem_path}.id", "duplicate team id \{id}"))
    }
    seen_ids[id] = true
    let name_json = match expect_field(obj, "name", elem_path) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let name = match expect_string(name_json, "\{elem_path}.name") {
      Ok(s) => s
      Err(err) => return Err(err)
    }
    let trimmed = name.trim().to_owned()
    if trimmed.is_empty() {
      return Err(EmptyTeamName(i))
    }
    if trimmed != name {
      return Err(
        InvalidSchema(
          "\{elem_path}.name",
          "team name must not have leading or trailing whitespace",
        ),
      )
    }
    raw_names.push(name)
    teams.push({ id, name, })
  }
  match validate_teams(raw_names) {
    Err(err) => Err(err)
    Ok(_) => Ok(teams)
  }
}

///|
fn match_status_to_json(status : MatchStatus) -> Json {
  let obj : Map[String, Json] = Map([])
  match status {
    Pending => obj["kind"] = Json::string("Pending")
    Completed(h, a) => {
      obj["kind"] = Json::string("Completed")
      obj["home_score"] = Json::number(h.to_double())
      obj["away_score"] = Json::number(a.to_double())
    }
    Forfeit(winner, h, a) => {
      obj["kind"] = Json::string("Forfeit")
      obj["winner"] = Json::string(winner)
      obj["home_score"] = Json::number(h.to_double())
      obj["away_score"] = Json::number(a.to_double())
    }
  }
  Json::object(obj)
}

///|
fn match_status_from_json(
  val : Json,
  format : SeriesFormat,
  home : String,
  away : String,
  path : String,
) -> Result[MatchStatus, LeagueError] {
  let obj = match expect_object(val, path) {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  let kind_json = match expect_field(obj, "kind", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let kind = match expect_string(kind_json, "\{path}.kind") {
    Ok(k) => k
    Err(err) => return Err(err)
  }
  match kind {
    "Pending" => Ok(MatchStatus::Pending)
    "Completed" => {
      let h_json = match expect_field(obj, "home_score", path) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let a_json = match expect_field(obj, "away_score", path) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let h = match expect_int32(h_json, "\{path}.home_score") {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      let a = match expect_int32(a_json, "\{path}.away_score") {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      validate_score(format, h, a)
    }
    "Forfeit" => {
      let w_json = match expect_field(obj, "winner", path) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let h_json = match expect_field(obj, "home_score", path) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let a_json = match expect_field(obj, "away_score", path) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let winner = match expect_string(w_json, "\{path}.winner") {
        Ok(s) => s
        Err(err) => return Err(err)
      }
      if winner != home && winner != away {
        return Err(UnknownTeamInMatch(winner))
      }
      let h = match expect_int32(h_json, "\{path}.home_score") {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      let a = match expect_int32(a_json, "\{path}.away_score") {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      if h < 0 || a < 0 {
        return Err(NegativeScore(h, a))
      }
      let wins_needed = format.wins_needed()
      if h > wins_needed || a > wins_needed {
        return Err(ScoreExceedsTarget(h, a, wins_needed))
      }
      Ok(MatchStatus::Forfeit(winner, h, a))
    }
    _ => Err(InvalidSchema("\{path}.kind", "unknown match status \"\{kind}\""))
  }
}

///|
fn match_to_json(m : Match) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["id"] = Json::number(m.id.to_double())
  obj["round"] = Json::number(m.round.to_double())
  obj["leg"] = Json::number(m.leg.to_double())
  obj["home"] = Json::string(m.home)
  obj["away"] = Json::string(m.away)
  obj["format"] = series_format_to_json(m.format)
  obj["status"] = match_status_to_json(m.status)
  Json::object(obj)
}

///|
fn schedule_round_to_json(sr : ScheduleRound) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["round"] = Json::number(sr.round.to_double())
  obj["leg"] = Json::number(sr.leg.to_double())
  obj["bye_team"] = match sr.bye_team {
    Some(name) => Json::string(name)
    None => Json::null()
  }
  let ms : Array[Json] = []
  for i = 0; i < sr.matches.length(); i = i + 1 {
    ms.push(match_to_json(sr.matches[i]))
  }
  obj["matches"] = Json::array(ms)
  Json::object(obj)
}

///|
fn bracket_status_to_json(status : BracketStatus) -> Json {
  let obj : Map[String, Json] = Map([])
  match status {
    Pending => obj["kind"] = Json::string("Pending")
    Bye(winner) => {
      obj["kind"] = Json::string("Bye")
      obj["winner"] = Json::string(winner)
    }
    Completed(h, a) => {
      obj["kind"] = Json::string("Completed")
      obj["home_score"] = Json::number(h.to_double())
      obj["away_score"] = Json::number(a.to_double())
    }
    Forfeit(winner, h, a) => {
      obj["kind"] = Json::string("Forfeit")
      obj["winner"] = Json::string(winner)
      obj["home_score"] = Json::number(h.to_double())
      obj["away_score"] = Json::number(a.to_double())
    }
  }
  Json::object(obj)
}

///|
fn bracket_match_to_json(m : BracketMatch) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["id"] = Json::number(m.id.to_double())
  obj["round"] = Json::number(m.round.to_double())
  obj["position"] = Json::number(m.position.to_double())
  obj["home"] = match m.home {
    Some(h) => Json::string(h)
    None => Json::null()
  }
  obj["away"] = match m.away {
    Some(a) => Json::string(a)
    None => Json::null()
  }
  obj["format"] = series_format_to_json(m.format)
  obj["status"] = bracket_status_to_json(m.status)
  obj["next_match_id"] = match m.next_match_id {
    Some(nid) => Json::number(nid.to_double())
    None => Json::null()
  }
  obj["next_is_home"] = Json::boolean(m.next_is_home)
  Json::object(obj)
}

///|
fn standing_row_to_json(row : StandingRow) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["rank"] = Json::number(row.rank.to_double())
  obj["team"] = Json::string(row.team)
  obj["played"] = Json::number(row.played.to_double())
  obj["wins"] = Json::number(row.wins.to_double())
  obj["losses"] = Json::number(row.losses.to_double())
  obj["forfeit_losses"] = Json::number(row.forfeit_losses.to_double())
  obj["points"] = Json::number(row.points.to_double())
  obj["games_won"] = Json::number(row.games_won.to_double())
  obj["games_lost"] = Json::number(row.games_lost.to_double())
  obj["game_diff"] = Json::number(row.game_diff.to_double())
  Json::object(obj)
}

///|
/// Encode a `StandingsConfig` to a deterministic JSON string with schema envelope.
pub fn encode_standings_config_json(
  config : StandingsConfig,
  indent? : Int32,
) -> String {
  let obj : Map[String, Json] = Map([])
  obj["schema_version"] = Json::number(codec_schema_version().to_double())
  obj["kind"] = Json::string("standings_config")
  obj["win_points"] = Json::number(config.win_points.to_double())
  obj["loss_points"] = Json::number(config.loss_points.to_double())
  obj["forfeit_loss_points"] = Json::number(
    config.forfeit_loss_points.to_double(),
  )
  let tbs : Array[Json] = []
  for i = 0; i < config.tiebreakers.length(); i = i + 1 {
    tbs.push(Json::string(tiebreaker_to_string(config.tiebreakers[i])))
  }
  obj["tiebreakers"] = Json::array(tbs)
  stringify_json(Json::object(obj), indent)
}

///|
/// Decode and validate a `StandingsConfig` from a JSON string.
pub fn decode_standings_config_json(
  input : String,
) -> Result[StandingsConfig, LeagueError] {
  let root = match parse_json_strict(input) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let obj = match expect_object(root, "$") {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  match validate_envelope(obj, "standings_config") {
    Ok(_) => ()
    Err(err) => return Err(err)
  }
  let wp_json = match expect_field(obj, "win_points", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let lp_json = match expect_field(obj, "loss_points", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let fp_json = match expect_field(obj, "forfeit_loss_points", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let tb_json = match expect_field(obj, "tiebreakers", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let win_points = match expect_int32(wp_json, "$.win_points") {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let loss_points = match expect_int32(lp_json, "$.loss_points") {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let forfeit_loss_points = match
    expect_int32(fp_json, "$.forfeit_loss_points") {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let tb_arr = match expect_array(tb_json, "$.tiebreakers") {
    Ok(a) => a
    Err(err) => return Err(err)
  }
  let tiebreakers : Array[Tiebreaker] = []
  for i = 0; i < tb_arr.length(); i = i + 1 {
    let elem_path = "$.tiebreakers[\{i}]"
    let s = match expect_string(tb_arr[i], elem_path) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let tb = match tiebreaker_from_string(s, elem_path) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    tiebreakers.push(tb)
  }
  Ok({ win_points, loss_points, forfeit_loss_points, tiebreakers, })
}

///|
/// Encode computed `StandingRow` entries to a deterministic JSON string.
pub fn encode_standings_json(
  rows : Array[StandingRow],
  indent? : Int32,
) -> String {
  let obj : Map[String, Json] = Map([])
  obj["schema_version"] = Json::number(codec_schema_version().to_double())
  obj["kind"] = Json::string("standings")
  let arr : Array[Json] = []
  for i = 0; i < rows.length(); i = i + 1 {
    arr.push(standing_row_to_json(rows[i]))
  }
  obj["rows"] = Json::array(arr)
  stringify_json(Json::object(obj), indent)
}

///|
/// Decode and validate a JSON standings snapshot.
/// Enforces non-negative counts, unique non-empty team names, positive ranks,
/// `played == wins + losses`, `forfeit_losses <= losses`, and
/// `game_diff == games_won - games_lost`.
pub fn decode_standings_json(
  input : String,
) -> Result[Array[StandingRow], LeagueError] {
  let root = match parse_json_strict(input) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let obj = match expect_object(root, "$") {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  match validate_envelope(obj, "standings") {
    Ok(_) => ()
    Err(err) => return Err(err)
  }
  let rows_json = match expect_field(obj, "rows", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let arr = match expect_array(rows_json, "$.rows") {
    Ok(a) => a
    Err(err) => return Err(err)
  }
  let rows : Array[StandingRow] = []
  let seen_teams : Map[String, Bool] = Map([])
  for i = 0; i < arr.length(); i = i + 1 {
    let p = "$.rows[\{i}]"
    let robj = match expect_object(arr[i], p) {
      Ok(o) => o
      Err(err) => return Err(err)
    }
    let rank_j = match expect_field(robj, "rank", p) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let team_j = match expect_field(robj, "team", p) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let played_j = match expect_field(robj, "played", p) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let wins_j = match expect_field(robj, "wins", p) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let losses_j = match expect_field(robj, "losses", p) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let ff_j = match expect_field(robj, "forfeit_losses", p) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let pts_j = match expect_field(robj, "points", p) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let gw_j = match expect_field(robj, "games_won", p) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let gl_j = match expect_field(robj, "games_lost", p) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let gd_j = match expect_field(robj, "game_diff", p) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let rank = match expect_int32(rank_j, "\{p}.rank") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let team = match expect_string(team_j, "\{p}.team") {
      Ok(s) => s
      Err(err) => return Err(err)
    }
    let played = match expect_int32(played_j, "\{p}.played") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let wins = match expect_int32(wins_j, "\{p}.wins") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let losses = match expect_int32(losses_j, "\{p}.losses") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let forfeit_losses = match expect_int32(ff_j, "\{p}.forfeit_losses") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let points = match expect_int32(pts_j, "\{p}.points") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let games_won = match expect_int32(gw_j, "\{p}.games_won") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let games_lost = match expect_int32(gl_j, "\{p}.games_lost") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let game_diff = match expect_int32(gd_j, "\{p}.game_diff") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    if rank < 1 {
      return Err(InvalidSchema("\{p}.rank", "rank must be >= 1, got \{rank}"))
    }
    let trimmed = team.trim().to_owned()
    if trimmed.is_empty() {
      return Err(EmptyTeamName(i))
    }
    if trimmed != team {
      return Err(
        InvalidSchema(
          "\{p}.team",
          "team name must not have leading or trailing whitespace",
        ),
      )
    }
    if seen_teams.contains(team) {
      return Err(DuplicateTeamName(team))
    }
    seen_teams[team] = true
    if played < 0 ||
      wins < 0 ||
      losses < 0 ||
      forfeit_losses < 0 ||
      games_won < 0 ||
      games_lost < 0 {
      return Err(
        InvalidSchema(
          p, "played/wins/losses/forfeit_losses/games cannot be negative",
        ),
      )
    }
    if played != wins + losses {
      return Err(
        InvalidSchema(
          "\{p}.played",
          "played (\{played}) must equal wins + losses (\{wins + losses})",
        ),
      )
    }
    if forfeit_losses > losses {
      return Err(
        InvalidSchema(
          "\{p}.forfeit_losses",
          "forfeit_losses (\{forfeit_losses}) cannot exceed losses (\{losses})",
        ),
      )
    }
    if game_diff != games_won - games_lost {
      return Err(
        InvalidSchema(
          "\{p}.game_diff",
          "game_diff (\{game_diff}) must equal games_won - games_lost (\{games_won - games_lost})",
        ),
      )
    }
    rows.push({
      rank,
      team,
      played,
      wins,
      losses,
      forfeit_losses,
      points,
      games_won,
      games_lost,
      game_diff,
    })
  }
  Ok(rows)
}

///|
/// Encode a `RoundRobinSchedule` to a deterministic JSON string with schema envelope.
pub fn encode_round_robin_json(
  schedule : RoundRobinSchedule,
  indent? : Int32,
) -> String {
  let obj : Map[String, Json] = Map([])
  obj["schema_version"] = Json::number(codec_schema_version().to_double())
  obj["kind"] = Json::string("round_robin_schedule")
  let teams_arr : Array[Json] = []
  for i = 0; i < schedule.teams.length(); i = i + 1 {
    teams_arr.push(team_to_json(schedule.teams[i]))
  }
  obj["teams"] = Json::array(teams_arr)
  obj["format"] = series_format_to_json(schedule.format)
  obj["double_leg"] = Json::boolean(schedule.double_leg)
  let rounds_arr : Array[Json] = []
  for i = 0; i < schedule.rounds.length(); i = i + 1 {
    rounds_arr.push(schedule_round_to_json(schedule.rounds[i]))
  }
  obj["rounds"] = Json::array(rounds_arr)
  stringify_json(Json::object(obj), indent)
}

///|
/// Decode and strictly validate a `RoundRobinSchedule` from JSON.
///
/// Enforces:
/// - Strict JSON parsing (rejects syntax errors and duplicate object keys)
/// - Schema version and `kind == "round_robin_schedule"`
/// - Valid teams (`>= 2`, non-blank, trimmed, unique names and positive IDs)
/// - Valid `SeriesFormat` on schedule and every match
/// - Unique positive match IDs, matching round/leg metadata, legal leg range
/// - Registered teams in `home`, `away`, and `bye_team`, no self-matches
/// - No team playing twice or playing while on `bye_team` in the same round
/// - Valid BO(2k-1) scores on `Completed` matches and valid `Forfeit` payloads
pub fn decode_round_robin_json(
  input : String,
) -> Result[RoundRobinSchedule, LeagueError] {
  let root = match parse_json_strict(input) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let obj = match expect_object(root, "$") {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  match validate_envelope(obj, "round_robin_schedule") {
    Ok(_) => ()
    Err(err) => return Err(err)
  }
  let teams_j = match expect_field(obj, "teams", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let format_j = match expect_field(obj, "format", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let double_leg_j = match expect_field(obj, "double_leg", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let rounds_j = match expect_field(obj, "rounds", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let teams = match teams_from_json(teams_j, "$.teams") {
    Ok(t) => t
    Err(err) => return Err(err)
  }
  let format = match series_format_from_json(format_j, "$.format") {
    Ok(f) => f
    Err(err) => return Err(err)
  }
  let double_leg = match expect_bool(double_leg_j, "$.double_leg") {
    Ok(b) => b
    Err(err) => return Err(err)
  }
  let rounds_arr = match expect_array(rounds_j, "$.rounds") {
    Ok(a) => a
    Err(err) => return Err(err)
  }
  let team_set : Map[String, Bool] = Map([])
  for i = 0; i < teams.length(); i = i + 1 {
    team_set[teams[i].name] = true
  }
  let seen_match_ids : Map[Int32, Bool] = Map([])
  let seen_round_nums : Map[Int32, Bool] = Map([])
  let rounds : Array[ScheduleRound] = []
  for r = 0; r < rounds_arr.length(); r = r + 1 {
    let rp = "$.rounds[\{r}]"
    let robj = match expect_object(rounds_arr[r], rp) {
      Ok(o) => o
      Err(err) => return Err(err)
    }
    let round_j = match expect_field(robj, "round", rp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let leg_j = match expect_field(robj, "leg", rp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let bye_j = match expect_field(robj, "bye_team", rp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let matches_j = match expect_field(robj, "matches", rp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let round_num = match expect_int32(round_j, "\{rp}.round") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    if round_num < 1 {
      return Err(
        InvalidSchema("\{rp}.round", "round must be >= 1, got \{round_num}"),
      )
    }
    if seen_round_nums.contains(round_num) {
      return Err(
        InvalidSchema("\{rp}.round", "duplicate round number \{round_num}"),
      )
    }
    seen_round_nums[round_num] = true
    let leg = match expect_int32(leg_j, "\{rp}.leg") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    if (!double_leg && leg != 1) || (double_leg && leg != 1 && leg != 2) {
      return Err(
        InvalidSchema(
          "\{rp}.leg",
          "invalid leg \{leg} for double_leg=\{double_leg}",
        ),
      )
    }
    let bye_team = match expect_optional_string(bye_j, "\{rp}.bye_team") {
      Ok(b) => b
      Err(err) => return Err(err)
    }
    let used_in_round : Map[String, Bool] = Map([])
    match bye_team {
      Some(bt) => {
        if !team_set.contains(bt) {
          return Err(UnknownTeamInMatch(bt))
        }
        used_in_round[bt] = true
      }
      None => ()
    }
    let m_arr = match expect_array(matches_j, "\{rp}.matches") {
      Ok(a) => a
      Err(err) => return Err(err)
    }
    let matches : Array[Match] = []
    for j = 0; j < m_arr.length(); j = j + 1 {
      let mp = "\{rp}.matches[\{j}]"
      let mobj = match expect_object(m_arr[j], mp) {
        Ok(o) => o
        Err(err) => return Err(err)
      }
      let id_j = match expect_field(mobj, "id", mp) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let m_round_j = match expect_field(mobj, "round", mp) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let m_leg_j = match expect_field(mobj, "leg", mp) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let home_j = match expect_field(mobj, "home", mp) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let away_j = match expect_field(mobj, "away", mp) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let m_fmt_j = match expect_field(mobj, "format", mp) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let status_j = match expect_field(mobj, "status", mp) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let id = match expect_int32(id_j, "\{mp}.id") {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      if id < 1 {
        return Err(
          InvalidSchema("\{mp}.id", "match id must be >= 1, got \{id}"),
        )
      }
      if seen_match_ids.contains(id) {
        return Err(InvalidSchema("\{mp}.id", "duplicate match id \{id}"))
      }
      seen_match_ids[id] = true
      let m_round = match expect_int32(m_round_j, "\{mp}.round") {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      if m_round != round_num {
        return Err(
          InvalidSchema(
            "\{mp}.round",
            "match round \{m_round} does not match parent round \{round_num}",
          ),
        )
      }
      let m_leg = match expect_int32(m_leg_j, "\{mp}.leg") {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      if m_leg != leg {
        return Err(
          InvalidSchema(
            "\{mp}.leg",
            "match leg \{m_leg} does not match parent leg \{leg}",
          ),
        )
      }
      let home = match expect_string(home_j, "\{mp}.home") {
        Ok(s) => s
        Err(err) => return Err(err)
      }
      let away = match expect_string(away_j, "\{mp}.away") {
        Ok(s) => s
        Err(err) => return Err(err)
      }
      if !team_set.contains(home) {
        return Err(UnknownTeamInMatch(home))
      }
      if !team_set.contains(away) {
        return Err(UnknownTeamInMatch(away))
      }
      if home == away {
        return Err(SelfMatchNotAllowed(home))
      }
      if used_in_round.contains(home) {
        return Err(
          InvalidSchema(
            "\{mp}.home",
            "team \"\{home}\" already appears or has a BYE in round \{round_num}",
          ),
        )
      }
      used_in_round[home] = true
      if used_in_round.contains(away) {
        return Err(
          InvalidSchema(
            "\{mp}.away",
            "team \"\{away}\" already appears or has a BYE in round \{round_num}",
          ),
        )
      }
      used_in_round[away] = true
      let m_format = match series_format_from_json(m_fmt_j, "\{mp}.format") {
        Ok(f) => f
        Err(err) => return Err(err)
      }
      let status = match
        match_status_from_json(status_j, m_format, home, away, "\{mp}.status") {
        Ok(st) => st
        Err(err) => return Err(err)
      }
      matches.push({
        id,
        round: m_round,
        leg: m_leg,
        home,
        away,
        format: m_format,
        status,
      })
    }
    rounds.push({ round: round_num, leg, matches, bye_team, })
  }
  Ok({ teams, format, double_leg, rounds, })
}

///|
/// Encode a `SingleEliminationBracket` to a deterministic JSON string with schema envelope.
pub fn encode_bracket_json(
  bracket : SingleEliminationBracket,
  indent? : Int32,
) -> String {
  let obj : Map[String, Json] = Map([])
  obj["schema_version"] = Json::number(codec_schema_version().to_double())
  obj["kind"] = Json::string("single_elimination_bracket")
  let teams_arr : Array[Json] = []
  for i = 0; i < bracket.teams.length(); i = i + 1 {
    teams_arr.push(team_to_json(bracket.teams[i]))
  }
  obj["teams"] = Json::array(teams_arr)
  obj["bracket_size"] = Json::number(bracket.bracket_size.to_double())
  obj["total_rounds"] = Json::number(bracket.total_rounds.to_double())
  obj["format"] = series_format_to_json(bracket.format)
  obj["finals_format"] = series_format_to_json(bracket.finals_format)
  let ms : Array[Json] = []
  for i = 0; i < bracket.matches.length(); i = i + 1 {
    ms.push(bracket_match_to_json(bracket.matches[i]))
  }
  obj["matches"] = Json::array(ms)
  stringify_json(Json::object(obj), indent)
}

///|
fn bracket_status_from_json(
  val : Json,
  round : Int32,
  format : SeriesFormat,
  home : String?,
  away : String?,
  path : String,
) -> Result[BracketStatus, LeagueError] {
  let obj = match expect_object(val, path) {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  let kind_json = match expect_field(obj, "kind", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let kind = match expect_string(kind_json, "\{path}.kind") {
    Ok(k) => k
    Err(err) => return Err(err)
  }
  match kind {
    "Pending" =>
      if round == 1 {
        match (home, away) {
          (Some(_), Some(_)) => Ok(BracketStatus::Pending)
          _ =>
            Err(
              InvalidSchema(
                path, "Round 1 Pending match must have both home and away participants",
              ),
            )
        }
      } else {
        Ok(BracketStatus::Pending)
      }
    "Bye" => {
      if round != 1 {
        return Err(InvalidSchema(path, "Bye status is only allowed in round 1"))
      }
      let w_json = match expect_field(obj, "winner", path) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let winner = match expect_string(w_json, "\{path}.winner") {
        Ok(s) => s
        Err(err) => return Err(err)
      }
      match (home, away) {
        (Some(h), None) =>
          if h == winner {
            Ok(BracketStatus::Bye(winner))
          } else {
            Err(
              InvalidSchema(
                "\{path}.winner",
                "Bye winner \"\{winner}\" does not match home participant \"\{h}\"",
              ),
            )
          }
        (None, Some(a)) =>
          if a == winner {
            Ok(BracketStatus::Bye(winner))
          } else {
            Err(
              InvalidSchema(
                "\{path}.winner",
                "Bye winner \"\{winner}\" does not match away participant \"\{a}\"",
              ),
            )
          }
        (Some(_), Some(_)) =>
          Err(
            InvalidSchema(
              path, "Bye node cannot have both home and away participants",
            ),
          )
        (None, None) =>
          Err(
            InvalidSchema(
              path, "Bye node must have exactly one participant (zero bye-vs-bye)",
            ),
          )
      }
    }
    "Completed" => {
      match (home, away) {
        (Some(_), Some(_)) => ()
        _ =>
          return Err(
            InvalidSchema(
              path, "Completed bracket match must have both home and away participants",
            ),
          )
      }
      let h_json = match expect_field(obj, "home_score", path) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let a_json = match expect_field(obj, "away_score", path) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let h = match expect_int32(h_json, "\{path}.home_score") {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      let a = match expect_int32(a_json, "\{path}.away_score") {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      match validate_score(format, h, a) {
        Err(err) => Err(err)
        Ok(_) => Ok(BracketStatus::Completed(h, a))
      }
    }
    "Forfeit" => {
      let (h_name, a_name) = match (home, away) {
        (Some(h), Some(a)) => (h, a)
        _ =>
          return Err(
            InvalidSchema(
              path, "Forfeit bracket match must have both home and away participants",
            ),
          )
      }
      let w_json = match expect_field(obj, "winner", path) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let h_json = match expect_field(obj, "home_score", path) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let a_json = match expect_field(obj, "away_score", path) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let winner = match expect_string(w_json, "\{path}.winner") {
        Ok(s) => s
        Err(err) => return Err(err)
      }
      if winner != h_name && winner != a_name {
        return Err(UnknownTeamInMatch(winner))
      }
      let h = match expect_int32(h_json, "\{path}.home_score") {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      let a = match expect_int32(a_json, "\{path}.away_score") {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      if h < 0 || a < 0 {
        return Err(NegativeScore(h, a))
      }
      let wins_needed = format.wins_needed()
      if h > wins_needed || a > wins_needed {
        return Err(ScoreExceedsTarget(h, a, wins_needed))
      }
      Ok(BracketStatus::Forfeit(winner, h, a))
    }
    _ =>
      Err(InvalidSchema("\{path}.kind", "unknown bracket status \"\{kind}\""))
  }
}

///|
/// Decode and strictly validate a `SingleEliminationBracket` from JSON.
///
/// Enforces:
/// - Strict JSON parsing (rejects syntax errors and duplicate object keys)
/// - Schema version and `kind == "single_elimination_bracket"`
/// - Valid teams, power-of-2 `bracket_size`, matching `total_rounds`, and
///   exact `bracket_size - 1` nodes ordered by `(round, position)`
/// - Valid `SeriesFormat` and `finals_format`
/// - Valid tree links (`next_match_id` points into `round + 1`, unique target
///   slots, final round has `next_match_id == null`)
/// - Zero bye-vs-bye, `Bye` restricted to round 1, no duplicate teams in round 1
/// - Advancement consistency: every decided node's winner matches its target
///   downstream slot, and every `Pending` node's target slot is still `null`
pub fn decode_bracket_json(
  input : String,
) -> Result[SingleEliminationBracket, LeagueError] {
  let root = match parse_json_strict(input) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let obj = match expect_object(root, "$") {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  match validate_envelope(obj, "single_elimination_bracket") {
    Ok(_) => ()
    Err(err) => return Err(err)
  }
  let teams_j = match expect_field(obj, "teams", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let bs_j = match expect_field(obj, "bracket_size", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let tr_j = match expect_field(obj, "total_rounds", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let fmt_j = match expect_field(obj, "format", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let fin_fmt_j = match expect_field(obj, "finals_format", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let matches_j = match expect_field(obj, "matches", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let teams = match teams_from_json(teams_j, "$.teams") {
    Ok(t) => t
    Err(err) => return Err(err)
  }
  let bracket_size = match expect_int32(bs_j, "$.bracket_size") {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let expected_bs = next_power_of_two(teams.length())
  if bracket_size != expected_bs {
    return Err(
      InvalidSchema(
        "$.bracket_size",
        "expected bracket_size \{expected_bs} for \{teams.length()} teams, got \{bracket_size}",
      ),
    )
  }
  let total_rounds = match expect_int32(tr_j, "$.total_rounds") {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let expected_tr = log2_power_of_two(bracket_size)
  if total_rounds != expected_tr {
    return Err(
      InvalidSchema(
        "$.total_rounds",
        "expected total_rounds \{expected_tr} for bracket_size \{bracket_size}, got \{total_rounds}",
      ),
    )
  }
  let format = match series_format_from_json(fmt_j, "$.format") {
    Ok(f) => f
    Err(err) => return Err(err)
  }
  let finals_format = match
    series_format_from_json(fin_fmt_j, "$.finals_format") {
    Ok(f) => f
    Err(err) => return Err(err)
  }
  let m_arr = match expect_array(matches_j, "$.matches") {
    Ok(a) => a
    Err(err) => return Err(err)
  }
  let expected_matches = bracket_size - 1
  if m_arr.length() != expected_matches {
    return Err(
      InvalidSchema(
        "$.matches",
        "expected \{expected_matches} bracket matches, got \{m_arr.length()}",
      ),
    )
  }
  let team_set : Map[String, Bool] = Map([])
  for i = 0; i < teams.length(); i = i + 1 {
    team_set[teams[i].name] = true
  }
  let matches : Array[BracketMatch] = []
  let id_to_idx : Map[Int32, Int32] = Map([])
  let seen_r1_teams : Map[String, Bool] = Map([])
  let mut expected_round : Int32 = 1
  let mut expected_pos : Int32 = 1
  let mut expected_in_round : Int32 = bracket_size / 2
  for i = 0; i < m_arr.length(); i = i + 1 {
    let mp = "$.matches[\{i}]"
    let mobj = match expect_object(m_arr[i], mp) {
      Ok(o) => o
      Err(err) => return Err(err)
    }
    let id_j = match expect_field(mobj, "id", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let r_j = match expect_field(mobj, "round", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let pos_j = match expect_field(mobj, "position", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let home_j = match expect_field(mobj, "home", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let away_j = match expect_field(mobj, "away", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let mf_j = match expect_field(mobj, "format", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let st_j = match expect_field(mobj, "status", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let next_id_j = match expect_field(mobj, "next_match_id", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let next_home_j = match expect_field(mobj, "next_is_home", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let id = match expect_int32(id_j, "\{mp}.id") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    if id < 1 {
      return Err(InvalidSchema("\{mp}.id", "match id must be >= 1, got \{id}"))
    }
    if id_to_idx.contains(id) {
      return Err(InvalidSchema("\{mp}.id", "duplicate bracket match id \{id}"))
    }
    id_to_idx[id] = i
    let round = match expect_int32(r_j, "\{mp}.round") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let position = match expect_int32(pos_j, "\{mp}.position") {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    if round != expected_round || position != expected_pos {
      return Err(
        InvalidSchema(
          mp,
          "expected (round=\{expected_round}, position=\{expected_pos}), got (round=\{round}, position=\{position})",
        ),
      )
    }
    if expected_pos == expected_in_round {
      expected_round = expected_round + 1
      expected_pos = 1
      expected_in_round = expected_in_round / 2
    } else {
      expected_pos = expected_pos + 1
    }
    let home = match expect_optional_string(home_j, "\{mp}.home") {
      Ok(s) => s
      Err(err) => return Err(err)
    }
    let away = match expect_optional_string(away_j, "\{mp}.away") {
      Ok(s) => s
      Err(err) => return Err(err)
    }
    match home {
      Some(h) => {
        if !team_set.contains(h) {
          return Err(UnknownTeamInMatch(h))
        }
        if round == 1 {
          if seen_r1_teams.contains(h) {
            return Err(
              InvalidSchema(
                "\{mp}.home",
                "team \"\{h}\" appears more than once in round 1",
              ),
            )
          }
          seen_r1_teams[h] = true
        }
      }
      None => ()
    }
    match away {
      Some(a) => {
        if !team_set.contains(a) {
          return Err(UnknownTeamInMatch(a))
        }
        if round == 1 {
          if seen_r1_teams.contains(a) {
            return Err(
              InvalidSchema(
                "\{mp}.away",
                "team \"\{a}\" appears more than once in round 1",
              ),
            )
          }
          seen_r1_teams[a] = true
        }
      }
      None => ()
    }
    match (home, away) {
      (Some(h), Some(a)) => if h == a { return Err(SelfMatchNotAllowed(h)) }
      _ => ()
    }
    let m_format = match series_format_from_json(mf_j, "\{mp}.format") {
      Ok(f) => f
      Err(err) => return Err(err)
    }
    let status = match
      bracket_status_from_json(
        st_j,
        round,
        m_format,
        home,
        away,
        "\{mp}.status",
      ) {
      Ok(st) => st
      Err(err) => return Err(err)
    }
    let next_match_id = match
      expect_optional_int32(next_id_j, "\{mp}.next_match_id") {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let next_is_home = match expect_bool(next_home_j, "\{mp}.next_is_home") {
      Ok(b) => b
      Err(err) => return Err(err)
    }
    matches.push({
      id,
      round,
      position,
      home,
      away,
      format: m_format,
      status,
      next_match_id,
      next_is_home,
    })
  }
  if seen_r1_teams.length() != teams.length() {
    return Err(
      InvalidSchema(
        "$.matches",
        "round 1 must seed all \{teams.length()} teams, found \{seen_r1_teams.length()}",
      ),
    )
  }
  // Second pass: validate tree links and advancement consistency.
  let claimed_slots : Map[String, Bool] = Map([])
  for i = 0; i < matches.length(); i = i + 1 {
    let m = matches[i]
    let mp = "$.matches[\{i}]"
    if m.round == total_rounds {
      match m.next_match_id {
        Some(nid) =>
          return Err(
            InvalidSchema(
              "\{mp}.next_match_id",
              "final match must not have next_match_id (got \{nid})",
            ),
          )
        None => ()
      }
    } else {
      let nid = match m.next_match_id {
        Some(v) => v
        None =>
          return Err(
            InvalidSchema(
              "\{mp}.next_match_id",
              "non-final match #\{m.id} must specify next_match_id",
            ),
          )
      }
      let next_idx = match id_to_idx.get(nid) {
        Some(idx) => idx
        None => return Err(UnknownMatchId(nid))
      }
      let target = matches[next_idx]
      if target.round != m.round + 1 {
        return Err(
          InvalidSchema(
            "\{mp}.next_match_id",
            "match #\{m.id} in round \{m.round} must feed into round \{m.round + 1}, got round \{target.round}",
          ),
        )
      }
      let slot_key = "\{nid}:\{m.next_is_home}"
      if claimed_slots.contains(slot_key) {
        return Err(
          InvalidSchema(
            "\{mp}.next_match_id",
            "duplicate feeder into target slot \{slot_key}",
          ),
        )
      }
      claimed_slots[slot_key] = true
      let target_slot = if m.next_is_home { target.home } else { target.away }
      match m.winner() {
        Some(w) =>
          if target_slot != Some(w) {
            return Err(
              InvalidSchema(
                mp,
                "advancement mismatch: winner \"\{w}\" of match #\{m.id} must occupy target slot in match #\{nid}",
              ),
            )
          }
        None =>
          if target_slot != None {
            return Err(
              InvalidSchema(
                mp,
                "advancement mismatch: pending match #\{m.id} cannot have populated target slot in match #\{nid}",
              ),
            )
          }
      }
    }
  }
  Ok({ teams, bracket_size, total_rounds, format, finals_format, matches, })
}

///|
/// Convenience method to serialize this `StandingsConfig` to JSON.
pub fn StandingsConfig::to_json_string(
  self : StandingsConfig,
  indent? : Int32,
) -> String {
  encode_standings_config_json(self, indent?)
}

///|
/// Convenience method to serialize this `RoundRobinSchedule` to JSON.
pub fn RoundRobinSchedule::to_json_string(
  self : RoundRobinSchedule,
  indent? : Int32,
) -> String {
  encode_round_robin_json(self, indent?)
}

///|
/// Convenience method to serialize this `SingleEliminationBracket` to JSON.
pub fn SingleEliminationBracket::to_json_string(
  self : SingleEliminationBracket,
  indent? : Int32,
) -> String {
  encode_bracket_json(self, indent?)
}
