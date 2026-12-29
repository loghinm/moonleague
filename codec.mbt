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
fn swiss_tiebreaker_to_string(tb : SwissTiebreaker) -> String {
  match tb {
    MatchPoints => "MatchPoints"
    Buchholz => "Buchholz"
    MedianBuchholz => "MedianBuchholz"
    MatchWins => "MatchWins"
    GameDiff => "GameDiff"
    GamesWon => "GamesWon"
    HeadToHead => "HeadToHead"
    SeedAsc => "SeedAsc"
    NameAsc => "NameAsc"
  }
}

///|
fn swiss_tiebreaker_from_string(
  s : String,
  path : String,
) -> Result[SwissTiebreaker, LeagueError] {
  match s {
    "MatchPoints" => Ok(MatchPoints)
    "Buchholz" => Ok(Buchholz)
    "MedianBuchholz" => Ok(MedianBuchholz)
    "MatchWins" => Ok(MatchWins)
    "GameDiff" => Ok(GameDiff)
    "GamesWon" => Ok(GamesWon)
    "HeadToHead" => Ok(HeadToHead)
    "SeedAsc" => Ok(SeedAsc)
    "NameAsc" => Ok(NameAsc)
    _ => Err(InvalidSchema(path, "unknown swiss tiebreaker \"\{s}\""))
  }
}

///|
fn swiss_config_to_json_object(config : SwissConfig) -> Map[String, Json] {
  let obj : Map[String, Json] = Map([])
  obj["win_points"] = Json::number(config.win_points.to_double())
  obj["loss_points"] = Json::number(config.loss_points.to_double())
  obj["forfeit_loss_points"] = Json::number(
    config.forfeit_loss_points.to_double(),
  )
  obj["bye_points"] = Json::number(config.bye_points.to_double())
  let tbs : Array[Json] = []
  for i = 0; i < config.tiebreakers.length(); i = i + 1 {
    tbs.push(Json::string(swiss_tiebreaker_to_string(config.tiebreakers[i])))
  }
  obj["tiebreakers"] = Json::array(tbs)
  obj
}

///|
fn swiss_config_from_object(
  obj : Map[String, Json],
  path : String,
) -> Result[SwissConfig, LeagueError] {
  let wp_j = match expect_field(obj, "win_points", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let lp_j = match expect_field(obj, "loss_points", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let fp_j = match expect_field(obj, "forfeit_loss_points", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let bp_j = match expect_field(obj, "bye_points", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let tb_j = match expect_field(obj, "tiebreakers", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let win_points = match expect_int32(wp_j, "\{path}.win_points") {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let loss_points = match expect_int32(lp_j, "\{path}.loss_points") {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let forfeit_loss_points = match
    expect_int32(fp_j, "\{path}.forfeit_loss_points") {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let bye_points = match expect_int32(bp_j, "\{path}.bye_points") {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let tb_arr = match expect_array(tb_j, "\{path}.tiebreakers") {
    Ok(a) => a
    Err(err) => return Err(err)
  }
  let tiebreakers : Array[SwissTiebreaker] = []
  for i = 0; i < tb_arr.length(); i = i + 1 {
    let ep = "\{path}.tiebreakers[\{i}]"
    let s = match expect_string(tb_arr[i], ep) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let tb = match swiss_tiebreaker_from_string(s, ep) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    tiebreakers.push(tb)
  }
  Ok({ win_points, loss_points, forfeit_loss_points, bye_points, tiebreakers, })
}

///|
fn swiss_standing_row_to_json(row : SwissStandingRow) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["rank"] = Json::number(row.rank.to_double())
  obj["seed"] = Json::number(row.seed.to_double())
  obj["team"] = Json::string(row.team)
  obj["played"] = Json::number(row.played.to_double())
  obj["wins"] = Json::number(row.wins.to_double())
  obj["losses"] = Json::number(row.losses.to_double())
  obj["byes"] = Json::number(row.byes.to_double())
  obj["forfeit_losses"] = Json::number(row.forfeit_losses.to_double())
  obj["points"] = Json::number(row.points.to_double())
  obj["buchholz"] = Json::number(row.buchholz.to_double())
  obj["median_buchholz"] = Json::number(row.median_buchholz.to_double())
  obj["games_won"] = Json::number(row.games_won.to_double())
  obj["games_lost"] = Json::number(row.games_lost.to_double())
  obj["game_diff"] = Json::number(row.game_diff.to_double())
  Json::object(obj)
}

///|
fn swiss_round_to_json(sr : SwissRound) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["round"] = Json::number(sr.round.to_double())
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
/// Encode a `SwissConfig` to a deterministic JSON string with schema envelope.
pub fn encode_swiss_config_json(
  config : SwissConfig,
  indent? : Int32,
) -> String {
  let obj = swiss_config_to_json_object(config)
  obj["schema_version"] = Json::number(codec_schema_version().to_double())
  obj["kind"] = Json::string("swiss_config")
  stringify_json(Json::object(obj), indent)
}

///|
/// Decode and validate a `SwissConfig` from a JSON string.
pub fn decode_swiss_config_json(
  input : String,
) -> Result[SwissConfig, LeagueError] {
  let root = match parse_json_strict(input) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let obj = match expect_object(root, "$") {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  match validate_envelope(obj, "swiss_config") {
    Ok(_) => ()
    Err(err) => return Err(err)
  }
  swiss_config_from_object(obj, "$")
}

///|
/// Encode computed `SwissStandingRow` entries to a deterministic JSON string.
pub fn encode_swiss_standings_json(
  rows : Array[SwissStandingRow],
  indent? : Int32,
) -> String {
  let obj : Map[String, Json] = Map([])
  obj["schema_version"] = Json::number(codec_schema_version().to_double())
  obj["kind"] = Json::string("swiss_standings")
  let arr : Array[Json] = []
  for i = 0; i < rows.length(); i = i + 1 {
    arr.push(swiss_standing_row_to_json(rows[i]))
  }
  obj["rows"] = Json::array(arr)
  stringify_json(Json::object(obj), indent)
}

///|
fn expect_field_int32(
  obj : Map[String, Json],
  key : String,
  path : String,
) -> Result[Int32, LeagueError] {
  match expect_field(obj, key, path) {
    Ok(v) => expect_int32(v, "\{path}.\{key}")
    Err(err) => Err(err)
  }
}

///|
fn expect_field_string(
  obj : Map[String, Json],
  key : String,
  path : String,
) -> Result[String, LeagueError] {
  match expect_field(obj, key, path) {
    Ok(v) => expect_string(v, "\{path}.\{key}")
    Err(err) => Err(err)
  }
}

///|
/// Decode and strictly validate a Swiss standings JSON snapshot.
pub fn decode_swiss_standings_json(
  input : String,
) -> Result[Array[SwissStandingRow], LeagueError] {
  let root = match parse_json_strict(input) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let obj = match expect_object(root, "$") {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  match validate_envelope(obj, "swiss_standings") {
    Ok(_) => ()
    Err(err) => return Err(err)
  }
  let rows_j = match expect_field(obj, "rows", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let arr = match expect_array(rows_j, "$.rows") {
    Ok(a) => a
    Err(err) => return Err(err)
  }
  let rows : Array[SwissStandingRow] = []
  let seen_teams : Map[String, Bool] = Map([])
  for i = 0; i < arr.length(); i = i + 1 {
    let p = "$.rows[\{i}]"
    let robj = match expect_object(arr[i], p) {
      Ok(o) => o
      Err(err) => return Err(err)
    }
    let rank = match expect_field_int32(robj, "rank", p) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let seed = match expect_field_int32(robj, "seed", p) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let team = match expect_field_string(robj, "team", p) {
      Ok(s) => s
      Err(err) => return Err(err)
    }
    let played = match expect_field_int32(robj, "played", p) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let wins = match expect_field_int32(robj, "wins", p) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let losses = match expect_field_int32(robj, "losses", p) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let byes = match expect_field_int32(robj, "byes", p) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let forfeit_losses = match expect_field_int32(robj, "forfeit_losses", p) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let points = match expect_field_int32(robj, "points", p) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let buchholz = match expect_field_int32(robj, "buchholz", p) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let median_buchholz = match expect_field_int32(robj, "median_buchholz", p) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let games_won = match expect_field_int32(robj, "games_won", p) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let games_lost = match expect_field_int32(robj, "games_lost", p) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let game_diff = match expect_field_int32(robj, "game_diff", p) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    if rank != i + 1 {
      return Err(
        InvalidSchema(
          "\{p}.rank",
          "expected sequential rank \{i + 1}, got \{rank}",
        ),
      )
    }
    if seed < 1 {
      return Err(InvalidSchema("\{p}.seed", "seed must be >= 1, got \{seed}"))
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
      byes < 0 ||
      forfeit_losses < 0 ||
      games_won < 0 ||
      games_lost < 0 {
      return Err(InvalidSchema(p, "counts must be non-negative"))
    }
    if played != wins + losses {
      return Err(
        InvalidSchema(
          p,
          "played (\{played}) must equal wins (\{wins}) + losses (\{losses})",
        ),
      )
    }
    if forfeit_losses > losses {
      return Err(
        InvalidSchema(
          p,
          "forfeit_losses (\{forfeit_losses}) cannot exceed losses (\{losses})",
        ),
      )
    }
    if game_diff != games_won - games_lost {
      return Err(
        InvalidSchema(
          p,
          "game_diff (\{game_diff}) must equal games_won - games_lost (\{games_won - games_lost})",
        ),
      )
    }
    rows.push({
      rank,
      seed,
      team,
      played,
      wins,
      losses,
      byes,
      forfeit_losses,
      points,
      buchholz,
      median_buchholz,
      games_won,
      games_lost,
      game_diff,
    })
  }
  Ok(rows)
}

///|
/// Encode a `SwissTournament` to a deterministic JSON string with schema envelope.
pub fn encode_swiss_tournament_json(
  tournament : SwissTournament,
  indent? : Int32,
) -> String {
  let obj : Map[String, Json] = Map([])
  obj["schema_version"] = Json::number(codec_schema_version().to_double())
  obj["kind"] = Json::string("swiss_tournament")
  let teams_arr : Array[Json] = []
  for i = 0; i < tournament.teams.length(); i = i + 1 {
    teams_arr.push(team_to_json(tournament.teams[i]))
  }
  obj["teams"] = Json::array(teams_arr)
  obj["total_rounds"] = Json::number(tournament.total_rounds.to_double())
  obj["format"] = series_format_to_json(tournament.format)
  obj["config"] = Json::object(swiss_config_to_json_object(tournament.config))
  let rounds_arr : Array[Json] = []
  for i = 0; i < tournament.rounds.length(); i = i + 1 {
    rounds_arr.push(swiss_round_to_json(tournament.rounds[i]))
  }
  obj["rounds"] = Json::array(rounds_arr)
  stringify_json(Json::object(obj), indent)
}

///|
/// Decode and strictly validate a `SwissTournament` from JSON.
///
/// Enforces:
/// - Strict JSON parsing (rejects syntax errors and duplicate object keys)
/// - Schema version and `kind == "swiss_tournament"`
/// - Valid teams, `total_rounds` within `1 .. max_swiss_rounds(N)`, valid
///   `SeriesFormat`, and valid `SwissConfig`
/// - Sequential rounds `1 .. k` (`1 <= k <= total_rounds`), with all rounds
///   prior to the latest round fully decided
/// - Exact BYE presence (none for even `N`, unique eligible team for odd `N`,
///   at most one BYE per team across all rounds)
/// - Zero rematches across rounds, unique positive match IDs, exact `N / 2`
///   matches per round, every team accounted for strictly once per round, and
///   valid BO(2k-1) scores / forfeits
pub fn decode_swiss_tournament_json(
  input : String,
) -> Result[SwissTournament, LeagueError] {
  let root = match parse_json_strict(input) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let obj = match expect_object(root, "$") {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  match validate_envelope(obj, "swiss_tournament") {
    Ok(_) => ()
    Err(err) => return Err(err)
  }
  let teams_j = match expect_field(obj, "teams", "$") {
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
  let cfg_j = match expect_field(obj, "config", "$") {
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
  let total_rounds = match expect_int32(tr_j, "$.total_rounds") {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let max_allowed = max_swiss_rounds(teams.length())
  if total_rounds < 1 || total_rounds > max_allowed {
    return Err(InvalidSwissRounds(total_rounds, max_allowed))
  }
  let format = match series_format_from_json(fmt_j, "$.format") {
    Ok(f) => f
    Err(err) => return Err(err)
  }
  let cfg_obj = match expect_object(cfg_j, "$.config") {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  let config = match swiss_config_from_object(cfg_obj, "$.config") {
    Ok(c) => c
    Err(err) => return Err(err)
  }
  let rounds_arr = match expect_array(rounds_j, "$.rounds") {
    Ok(a) => a
    Err(err) => return Err(err)
  }
  if rounds_arr.length() < 1 || rounds_arr.length() > total_rounds {
    return Err(
      InvalidSchema(
        "$.rounds",
        "expected between 1 and \{total_rounds} paired rounds, got \{rounds_arr.length()}",
      ),
    )
  }
  let team_set : Map[String, Bool] = Map([])
  for i = 0; i < teams.length(); i = i + 1 {
    team_set[teams[i].name] = true
  }
  let seen_match_ids : Map[Int32, Bool] = Map([])
  let seen_pairs : Map[String, Bool] = Map([])
  let seen_byes : Map[String, Bool] = Map([])
  let rounds : Array[SwissRound] = []
  let expected_matches_per_round = teams.length() / 2
  let is_odd = teams.length() % 2 == 1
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
    if round_num != r + 1 {
      return Err(
        InvalidSchema(
          "\{rp}.round",
          "expected sequential round \{r + 1}, got \{round_num}",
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
        if !is_odd {
          return Err(
            InvalidSchema(
              "\{rp}.bye_team",
              "even-team Swiss round cannot have a bye_team",
            ),
          )
        }
        if !team_set.contains(bt) {
          return Err(UnknownTeamInMatch(bt))
        }
        if seen_byes.contains(bt) {
          return Err(
            InvalidSchema(
              "\{rp}.bye_team",
              "team \"\{bt}\" cannot receive more than one BYE",
            ),
          )
        }
        seen_byes[bt] = true
        used_in_round[bt] = true
      }
      None =>
        if is_odd {
          return Err(
            InvalidSchema(
              "\{rp}.bye_team",
              "odd-team Swiss round must assign a bye_team",
            ),
          )
        }
    }
    let m_arr = match expect_array(matches_j, "\{rp}.matches") {
      Ok(a) => a
      Err(err) => return Err(err)
    }
    if m_arr.length() != expected_matches_per_round {
      return Err(
        InvalidSchema(
          "\{rp}.matches",
          "expected \{expected_matches_per_round} matches in round \{round_num}, got \{m_arr.length()}",
        ),
      )
    }
    let matches : Array[Match] = []
    for j = 0; j < m_arr.length(); j = j + 1 {
      let mp = "\{rp}.matches[\{j}]"
      let mobj = match expect_object(m_arr[j], mp) {
        Ok(o) => o
        Err(err) => return Err(err)
      }
      let id = match expect_field_int32(mobj, "id", mp) {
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
      let m_round = match expect_field_int32(mobj, "round", mp) {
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
      let m_leg = match expect_field_int32(mobj, "leg", mp) {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      if m_leg != 1 {
        return Err(
          InvalidSchema("\{mp}.leg", "Swiss match leg must be 1, got \{m_leg}"),
        )
      }
      let home = match expect_field_string(mobj, "home", mp) {
        Ok(s) => s
        Err(err) => return Err(err)
      }
      let away = match expect_field_string(mobj, "away", mp) {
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
            "team \"\{home}\" appears more than once in round \{round_num}",
          ),
        )
      }
      if used_in_round.contains(away) {
        return Err(
          InvalidSchema(
            "\{mp}.away",
            "team \"\{away}\" appears more than once in round \{round_num}",
          ),
        )
      }
      used_in_round[home] = true
      used_in_round[away] = true
      let pair_key = canonical_unordered_pair(home, away)
      if seen_pairs.contains(pair_key) {
        return Err(
          InvalidSchema(
            mp,
            "duplicate Swiss pairing between \"\{home}\" and \"\{away}\"",
          ),
        )
      }
      seen_pairs[pair_key] = true
      let m_fmt_j = match expect_field(mobj, "format", mp) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let m_format = match series_format_from_json(m_fmt_j, "\{mp}.format") {
        Ok(f) => f
        Err(err) => return Err(err)
      }
      let st_j = match expect_field(mobj, "status", mp) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let status = match
        match_status_from_json(st_j, m_format, home, away, "\{mp}.status") {
        Ok(st) => st
        Err(err) => return Err(err)
      }
      if r + 1 < rounds_arr.length() &&
        !(status is Completed(_, _)) &&
        !(status is Forfeit(_, _, _)) {
        return Err(SwissRoundIncomplete(round_num))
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
    rounds.push({ round: round_num, matches, bye_team, })
  }
  Ok({ teams, total_rounds, format, config, rounds, })
}

///|
fn bracket_side_to_string(side : BracketSide) -> String {
  match side {
    Winners => "Winners"
    Losers => "Losers"
    GrandFinal => "GrandFinal"
    GrandFinalReset => "GrandFinalReset"
  }
}

///|
fn bracket_side_from_string(
  s : String,
  path : String,
) -> Result[BracketSide, LeagueError] {
  match s {
    "Winners" => Ok(Winners)
    "Losers" => Ok(Losers)
    "GrandFinal" => Ok(GrandFinal)
    "GrandFinalReset" => Ok(GrandFinalReset)
    _ => Err(InvalidSchema(path, "unknown bracket side \"\{s}\""))
  }
}

///|
fn bracket_slot_to_json(slot : BracketSlot) -> Json {
  let obj : Map[String, Json] = Map([])
  match slot {
    Waiting => obj["kind"] = Json::string("Waiting")
    Bye => obj["kind"] = Json::string("Bye")
    Team(name) => {
      obj["kind"] = Json::string("Team")
      obj["team"] = Json::string(name)
    }
  }
  Json::object(obj)
}

///|
fn bracket_slot_from_json(
  val : Json,
  team_set : Map[String, Bool],
  path : String,
) -> Result[BracketSlot, LeagueError] {
  let obj = match expect_object(val, path) {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  let kind = match expect_field_string(obj, "kind", path) {
    Ok(k) => k
    Err(err) => return Err(err)
  }
  match kind {
    "Waiting" => Ok(BracketSlot::Waiting)
    "Bye" => Ok(BracketSlot::Bye)
    "Team" => {
      let name = match expect_field_string(obj, "team", path) {
        Ok(s) => s
        Err(err) => return Err(err)
      }
      if !team_set.contains(name) {
        return Err(UnknownTeamInMatch(name))
      }
      Ok(BracketSlot::Team(name))
    }
    _ => Err(InvalidSchema("\{path}.kind", "unknown bracket slot \"\{kind}\""))
  }
}

///|
fn double_elim_status_to_json(status : DoubleElimStatus) -> Json {
  let obj : Map[String, Json] = Map([])
  match status {
    Pending => obj["kind"] = Json::string("Pending")
    Bye(winner) => {
      obj["kind"] = Json::string("Bye")
      obj["winner"] = Json::string(winner)
    }
    DoubleBye => obj["kind"] = Json::string("DoubleBye")
    NotNeeded => obj["kind"] = Json::string("NotNeeded")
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
fn double_elim_status_from_json(
  val : Json,
  side : BracketSide,
  format : SeriesFormat,
  home : BracketSlot,
  away : BracketSlot,
  path : String,
) -> Result[DoubleElimStatus, LeagueError] {
  let obj = match expect_object(val, path) {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  let kind = match expect_field_string(obj, "kind", path) {
    Ok(k) => k
    Err(err) => return Err(err)
  }
  match kind {
    "Pending" => {
      if side == Winners || side == Losers {
        match (home, away) {
          (Team(_), Bye) | (Bye, Team(_)) | (Bye, Bye) =>
            return Err(
              InvalidSchema(
                path, "Pending match cannot hold unresolved BYE slots; BYE cascade must be applied",
              ),
            )
          _ => ()
        }
      }
      Ok(DoubleElimStatus::Pending)
    }
    "Bye" => {
      if side == GrandFinal || side == GrandFinalReset {
        return Err(
          InvalidSchema(
            path, "Bye status is not allowed on Grand Final or Grand Final Reset",
          ),
        )
      }
      let winner = match expect_field_string(obj, "winner", path) {
        Ok(s) => s
        Err(err) => return Err(err)
      }
      match (home, away) {
        (Team(h), Bye) =>
          if h == winner {
            Ok(DoubleElimStatus::Bye(winner))
          } else {
            Err(
              InvalidSchema(
                "\{path}.winner",
                "Bye winner \"\{winner}\" does not match home participant \"\{h}\"",
              ),
            )
          }
        (Bye, Team(a)) =>
          if a == winner {
            Ok(DoubleElimStatus::Bye(winner))
          } else {
            Err(
              InvalidSchema(
                "\{path}.winner",
                "Bye winner \"\{winner}\" does not match away participant \"\{a}\"",
              ),
            )
          }
        _ =>
          Err(
            InvalidSchema(
              path, "Bye node must have exactly one Team slot and one Bye slot",
            ),
          )
      }
    }
    "DoubleBye" => {
      if side != Losers {
        return Err(
          InvalidSchema(
            path, "DoubleBye status is only allowed in Losers Bracket nodes",
          ),
        )
      }
      match (home, away) {
        (Bye, Bye) => Ok(DoubleElimStatus::DoubleBye)
        _ =>
          Err(
            InvalidSchema(
              path, "DoubleBye node must have (Bye, Bye) participant slots",
            ),
          )
      }
    }
    "NotNeeded" => {
      if side != GrandFinalReset {
        return Err(
          InvalidSchema(
            path, "NotNeeded status is only allowed on GrandFinalReset",
          ),
        )
      }
      match (home, away) {
        (Waiting, Waiting) => Ok(DoubleElimStatus::NotNeeded)
        _ =>
          Err(
            InvalidSchema(
              path, "NotNeeded GrandFinalReset node must have (Waiting, Waiting) slots",
            ),
          )
      }
    }
    "Completed" => {
      match (home, away) {
        (Team(_), Team(_)) => ()
        _ =>
          return Err(
            InvalidSchema(
              path, "Completed double-elimination match must have two Team slots",
            ),
          )
      }
      let h = match expect_field_int32(obj, "home_score", path) {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      let a = match expect_field_int32(obj, "away_score", path) {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      match validate_score(format, h, a) {
        Err(err) => Err(err)
        Ok(_) => Ok(DoubleElimStatus::Completed(h, a))
      }
    }
    "Forfeit" => {
      let (h_name, a_name) = match (home, away) {
        (Team(h), Team(a)) => (h, a)
        _ =>
          return Err(
            InvalidSchema(
              path, "Forfeit double-elimination match must have two Team slots",
            ),
          )
      }
      let winner = match expect_field_string(obj, "winner", path) {
        Ok(s) => s
        Err(err) => return Err(err)
      }
      if winner != h_name && winner != a_name {
        return Err(UnknownTeamInMatch(winner))
      }
      let h = match expect_field_int32(obj, "home_score", path) {
        Ok(n) => n
        Err(err) => return Err(err)
      }
      let a = match expect_field_int32(obj, "away_score", path) {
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
      Ok(DoubleElimStatus::Forfeit(winner, h, a))
    }
    _ =>
      Err(
        InvalidSchema(
          "\{path}.kind",
          "unknown double-elimination status \"\{kind}\"",
        ),
      )
  }
}

///|
fn double_elim_match_to_json(m : DoubleElimMatch) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["id"] = Json::number(m.id.to_double())
  obj["side"] = Json::string(bracket_side_to_string(m.side))
  obj["round"] = Json::number(m.round.to_double())
  obj["position"] = Json::number(m.position.to_double())
  obj["home"] = bracket_slot_to_json(m.home)
  obj["away"] = bracket_slot_to_json(m.away)
  obj["format"] = series_format_to_json(m.format)
  obj["status"] = double_elim_status_to_json(m.status)
  obj["winner_next_match_id"] = match m.winner_next_match_id {
    Some(nid) => Json::number(nid.to_double())
    None => Json::null()
  }
  obj["winner_next_is_home"] = Json::boolean(m.winner_next_is_home)
  obj["loser_next_match_id"] = match m.loser_next_match_id {
    Some(nid) => Json::number(nid.to_double())
    None => Json::null()
  }
  obj["loser_next_is_home"] = Json::boolean(m.loser_next_is_home)
  Json::object(obj)
}

///|
/// Encode a `DoubleEliminationBracket` to a deterministic JSON string with schema envelope.
pub fn encode_double_elimination_json(
  bracket : DoubleEliminationBracket,
  indent? : Int32,
) -> String {
  let obj : Map[String, Json] = Map([])
  obj["schema_version"] = Json::number(codec_schema_version().to_double())
  obj["kind"] = Json::string("double_elimination_bracket")
  let teams_arr : Array[Json] = []
  for i = 0; i < bracket.teams.length(); i = i + 1 {
    teams_arr.push(team_to_json(bracket.teams[i]))
  }
  obj["teams"] = Json::array(teams_arr)
  obj["bracket_size"] = Json::number(bracket.bracket_size.to_double())
  obj["wb_rounds"] = Json::number(bracket.wb_rounds.to_double())
  obj["lb_rounds"] = Json::number(bracket.lb_rounds.to_double())
  obj["format"] = series_format_to_json(bracket.format)
  obj["finals_format"] = series_format_to_json(bracket.finals_format)
  obj["allow_reset"] = Json::boolean(bracket.allow_reset)
  let ms : Array[Json] = []
  for i = 0; i < bracket.matches.length(); i = i + 1 {
    ms.push(double_elim_match_to_json(bracket.matches[i]))
  }
  obj["matches"] = Json::array(ms)
  stringify_json(Json::object(obj), indent)
}

///|
/// Decode and strictly validate a `DoubleEliminationBracket` from JSON.
///
/// Enforces:
/// - Strict JSON parsing (rejects syntax errors and duplicate object keys)
/// - Schema version and `kind == "double_elimination_bracket"`
/// - Valid teams, exact power-of-2 `bracket_size`, matching `wb_rounds` /
///   `lb_rounds`, valid `format` / `finals_format`, and exact node count in
///   canonical `(side, round, position)` order
/// - Zero unresolved BYE slots, zero WB R1 `Waiting` or `(Bye, Bye)` nodes,
///   and every team seeded strictly once in Winners Round 1
/// - Valid DAG feeder topology (unique target slot claims for both winner and
///   loser links, valid cross-bracket round transitions)
/// - Exact advancement consistency for `Pending`, `Bye`, `DoubleBye`,
///   `Completed`, `Forfeit`, and conditional `GrandFinalReset` (`NotNeeded` vs
///   triggered reset)
pub fn decode_double_elimination_json(
  input : String,
) -> Result[DoubleEliminationBracket, LeagueError] {
  let root = match parse_json_strict(input) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let obj = match expect_object(root, "$") {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  match validate_envelope(obj, "double_elimination_bracket") {
    Ok(_) => ()
    Err(err) => return Err(err)
  }
  let teams_j = match expect_field(obj, "teams", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let teams = match teams_from_json(teams_j, "$.teams") {
    Ok(t) => t
    Err(err) => return Err(err)
  }
  let bracket_size = match expect_field_int32(obj, "bracket_size", "$") {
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
  let wb_rounds = match expect_field_int32(obj, "wb_rounds", "$") {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let expected_wb = log2_power_of_two(bracket_size)
  if wb_rounds != expected_wb {
    return Err(
      InvalidSchema(
        "$.wb_rounds",
        "expected wb_rounds \{expected_wb} for bracket_size \{bracket_size}, got \{wb_rounds}",
      ),
    )
  }
  let lb_rounds = match expect_field_int32(obj, "lb_rounds", "$") {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let expected_lb = if wb_rounds > 1 { 2 * (wb_rounds - 1) } else { 0 }
  if lb_rounds != expected_lb {
    return Err(
      InvalidSchema(
        "$.lb_rounds",
        "expected lb_rounds \{expected_lb} for wb_rounds \{wb_rounds}, got \{lb_rounds}",
      ),
    )
  }
  let fmt_j = match expect_field(obj, "format", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let fin_fmt_j = match expect_field(obj, "finals_format", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let allow_reset_j = match expect_field(obj, "allow_reset", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let matches_j = match expect_field(obj, "matches", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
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
  let allow_reset = match expect_bool(allow_reset_j, "$.allow_reset") {
    Ok(b) => b
    Err(err) => return Err(err)
  }
  let m_arr = match expect_array(matches_j, "$.matches") {
    Ok(a) => a
    Err(err) => return Err(err)
  }

  // Build expected canonical (side, round, position) schedule for validation.
  let expected_coords : Array[(BracketSide, Int32, Int32)] = []
  let mut wb_c = bracket_size / 2
  for r = 1; r <= wb_rounds; r = r + 1 {
    for p = 1; p <= wb_c; p = p + 1 {
      expected_coords.push((BracketSide::Winners, r, p))
    }
    wb_c = wb_c / 2
  }
  for l = 1; l <= lb_rounds; l = l + 1 {
    let lc = de_lb_round_match_count(bracket_size, l)
    for p = 1; p <= lc; p = p + 1 {
      expected_coords.push((BracketSide::Losers, l, p))
    }
  }
  expected_coords.push((BracketSide::GrandFinal, 1, 1))
  if allow_reset {
    expected_coords.push((BracketSide::GrandFinalReset, 2, 1))
  }

  if m_arr.length() != expected_coords.length() {
    return Err(
      InvalidSchema(
        "$.matches",
        "expected \{expected_coords.length()} double-elimination matches, got \{m_arr.length()}",
      ),
    )
  }

  let team_set : Map[String, Bool] = Map([])
  for i = 0; i < teams.length(); i = i + 1 {
    team_set[teams[i].name] = true
  }

  let matches : Array[DoubleElimMatch] = []
  let id_to_idx : Map[Int32, Int32] = Map([])
  let seen_r1_teams : Map[String, Bool] = Map([])
  for i = 0; i < m_arr.length(); i = i + 1 {
    let mp = "$.matches[\{i}]"
    let mobj = match expect_object(m_arr[i], mp) {
      Ok(o) => o
      Err(err) => return Err(err)
    }
    let id = match expect_field_int32(mobj, "id", mp) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    if id < 1 {
      return Err(InvalidSchema("\{mp}.id", "match id must be >= 1, got \{id}"))
    }
    if id_to_idx.contains(id) {
      return Err(
        InvalidSchema("\{mp}.id", "duplicate double-elimination match id \{id}"),
      )
    }
    id_to_idx[id] = i
    let side_str = match expect_field_string(mobj, "side", mp) {
      Ok(s) => s
      Err(err) => return Err(err)
    }
    let side = match bracket_side_from_string(side_str, "\{mp}.side") {
      Ok(s) => s
      Err(err) => return Err(err)
    }
    let round = match expect_field_int32(mobj, "round", mp) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let position = match expect_field_int32(mobj, "position", mp) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    let (exp_side, exp_round, exp_pos) = expected_coords[i]
    if side != exp_side || round != exp_round || position != exp_pos {
      return Err(
        InvalidSchema(
          mp,
          "expected (\{bracket_side_to_string(exp_side)}, round=\{exp_round}, position=\{exp_pos}), got (\{side_str}, round=\{round}, position=\{position})",
        ),
      )
    }
    let home_j = match expect_field(mobj, "home", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let away_j = match expect_field(mobj, "away", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let home = match bracket_slot_from_json(home_j, team_set, "\{mp}.home") {
      Ok(s) => s
      Err(err) => return Err(err)
    }
    let away = match bracket_slot_from_json(away_j, team_set, "\{mp}.away") {
      Ok(s) => s
      Err(err) => return Err(err)
    }
    match (home, away) {
      (Team(h), Team(a)) => if h == a { return Err(SelfMatchNotAllowed(h)) }
      _ => ()
    }
    if side == Winners && round == 1 {
      match (home, away) {
        (Waiting, _) | (_, Waiting) =>
          return Err(
            InvalidSchema(
              mp, "Winners Round 1 slots must be Team or Bye, not Waiting",
            ),
          )
        (Bye, Bye) =>
          return Err(
            InvalidSchema(
              mp, "Winners Round 1 cannot contain a Bye-vs-Bye match",
            ),
          )
        _ => ()
      }
      match home {
        Team(h) => {
          if seen_r1_teams.contains(h) {
            return Err(
              InvalidSchema(
                "\{mp}.home",
                "team \"\{h}\" appears more than once in Winners Round 1",
              ),
            )
          }
          seen_r1_teams[h] = true
        }
        _ => ()
      }
      match away {
        Team(a) => {
          if seen_r1_teams.contains(a) {
            return Err(
              InvalidSchema(
                "\{mp}.away",
                "team \"\{a}\" appears more than once in Winners Round 1",
              ),
            )
          }
          seen_r1_teams[a] = true
        }
        _ => ()
      }
    }
    let mf_j = match expect_field(mobj, "format", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let m_format = match series_format_from_json(mf_j, "\{mp}.format") {
      Ok(f) => f
      Err(err) => return Err(err)
    }
    let st_j = match expect_field(mobj, "status", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let status = match
      double_elim_status_from_json(
        st_j,
        side,
        m_format,
        home,
        away,
        "\{mp}.status",
      ) {
      Ok(st) => st
      Err(err) => return Err(err)
    }
    let wn_id_j = match expect_field(mobj, "winner_next_match_id", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let wn_home_j = match expect_field(mobj, "winner_next_is_home", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let ln_id_j = match expect_field(mobj, "loser_next_match_id", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let ln_home_j = match expect_field(mobj, "loser_next_is_home", mp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let winner_next_match_id = match
      expect_optional_int32(wn_id_j, "\{mp}.winner_next_match_id") {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let winner_next_is_home = match
      expect_bool(wn_home_j, "\{mp}.winner_next_is_home") {
      Ok(b) => b
      Err(err) => return Err(err)
    }
    let loser_next_match_id = match
      expect_optional_int32(ln_id_j, "\{mp}.loser_next_match_id") {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let loser_next_is_home = match
      expect_bool(ln_home_j, "\{mp}.loser_next_is_home") {
      Ok(b) => b
      Err(err) => return Err(err)
    }
    matches.push({
      id,
      side,
      round,
      position,
      home,
      away,
      format: m_format,
      status,
      winner_next_match_id,
      winner_next_is_home,
      loser_next_match_id,
      loser_next_is_home,
    })
  }

  if seen_r1_teams.length() != teams.length() {
    return Err(
      InvalidSchema(
        "$.matches",
        "Winners Round 1 must seed all \{teams.length()} teams, found \{seen_r1_teams.length()}",
      ),
    )
  }

  // Second pass: validate DAG topology, unique feeder slots, and exact advancement.
  let claimed_slots : Map[String, Bool] = Map([])
  for i = 0; i < matches.length(); i = i + 1 {
    let m = matches[i]
    let mp = "$.matches[\{i}]"
    match m.side {
      Winners => {
        // Validate winner_next link
        let wnid = match m.winner_next_match_id {
          Some(v) => v
          None =>
            return Err(
              InvalidSchema(
                "\{mp}.winner_next_match_id",
                "Winners match #\{m.id} must specify winner_next_match_id",
              ),
            )
        }
        let wn_idx = match id_to_idx.get(wnid) {
          Some(idx) => idx
          None => return Err(UnknownMatchId(wnid))
        }
        let w_target = matches[wn_idx]
        if m.round < wb_rounds {
          if w_target.side != Winners || w_target.round != m.round + 1 {
            return Err(
              InvalidSchema(
                "\{mp}.winner_next_match_id",
                "Winners round \{m.round} winner must feed Winners round \{m.round + 1}",
              ),
            )
          }
        } else if w_target.side != GrandFinal || !m.winner_next_is_home {
          return Err(
            InvalidSchema(
              "\{mp}.winner_next_match_id",
              "Winners Final winner must feed GrandFinal home slot",
            ),
          )
        }
        let w_key = "\{wnid}:\{m.winner_next_is_home}"
        if claimed_slots.contains(w_key) {
          return Err(
            InvalidSchema(
              "\{mp}.winner_next_match_id",
              "duplicate feeder into target slot \{w_key}",
            ),
          )
        }
        claimed_slots[w_key] = true
        let w_slot = if m.winner_next_is_home {
          w_target.home
        } else {
          w_target.away
        }
        let expected_w_slot = match m.status {
          Pending => BracketSlot::Waiting
          Bye(w) => BracketSlot::Team(w)
          DoubleBye => BracketSlot::Bye
          Completed(_, _) | Forfeit(_, _, _) =>
            match m.winner() {
              Some(w) => BracketSlot::Team(w)
              None => BracketSlot::Waiting
            }
          NotNeeded => BracketSlot::Waiting
        }
        if w_slot != expected_w_slot {
          return Err(
            InvalidSchema(
              mp,
              "winner advancement mismatch from match #\{m.id} into match #\{wnid}",
            ),
          )
        }

        // Validate loser_next link
        let lnid = match m.loser_next_match_id {
          Some(v) => v
          None =>
            return Err(
              InvalidSchema(
                "\{mp}.loser_next_match_id",
                "Winners match #\{m.id} must specify loser_next_match_id",
              ),
            )
        }
        let ln_idx = match id_to_idx.get(lnid) {
          Some(idx) => idx
          None => return Err(UnknownMatchId(lnid))
        }
        let l_target = matches[ln_idx]
        if wb_rounds == 1 {
          if l_target.side != GrandFinal || m.loser_next_is_home {
            return Err(
              InvalidSchema(
                "\{mp}.loser_next_match_id",
                "2-team Winners Round 1 loser must feed GrandFinal away slot",
              ),
            )
          }
        } else if m.round == 1 {
          if l_target.side != Losers || l_target.round != 1 {
            return Err(
              InvalidSchema(
                "\{mp}.loser_next_match_id",
                "Winners Round 1 loser must feed Losers Round 1",
              ),
            )
          }
        } else {
          let expected_lb_r = 2 * (m.round - 1)
          if l_target.side != Losers ||
            l_target.round != expected_lb_r ||
            !m.loser_next_is_home {
            return Err(
              InvalidSchema(
                "\{mp}.loser_next_match_id",
                "Winners round \{m.round} loser must feed Losers round \{expected_lb_r} home slot",
              ),
            )
          }
        }
        let l_key = "\{lnid}:\{m.loser_next_is_home}"
        if claimed_slots.contains(l_key) {
          return Err(
            InvalidSchema(
              "\{mp}.loser_next_match_id",
              "duplicate feeder into target slot \{l_key}",
            ),
          )
        }
        claimed_slots[l_key] = true
        let l_slot = if m.loser_next_is_home {
          l_target.home
        } else {
          l_target.away
        }
        let expected_l_slot = match m.status {
          Pending => BracketSlot::Waiting
          Bye(_) | DoubleBye => BracketSlot::Bye
          Completed(_, _) | Forfeit(_, _, _) =>
            match m.loser() {
              Some(l) => BracketSlot::Team(l)
              None => BracketSlot::Waiting
            }
          NotNeeded => BracketSlot::Waiting
        }
        if l_slot != expected_l_slot {
          return Err(
            InvalidSchema(
              mp,
              "loser drop-down mismatch from match #\{m.id} into match #\{lnid}",
            ),
          )
        }
      }
      Losers => {
        match m.loser_next_match_id {
          Some(nid) =>
            return Err(
              InvalidSchema(
                "\{mp}.loser_next_match_id",
                "Losers match #\{m.id} must not have loser_next_match_id (got \{nid})",
              ),
            )
          None => ()
        }
        let wnid = match m.winner_next_match_id {
          Some(v) => v
          None =>
            return Err(
              InvalidSchema(
                "\{mp}.winner_next_match_id",
                "Losers match #\{m.id} must specify winner_next_match_id",
              ),
            )
        }
        let wn_idx = match id_to_idx.get(wnid) {
          Some(idx) => idx
          None => return Err(UnknownMatchId(wnid))
        }
        let w_target = matches[wn_idx]
        if m.round == lb_rounds {
          if w_target.side != GrandFinal || m.winner_next_is_home {
            return Err(
              InvalidSchema(
                "\{mp}.winner_next_match_id",
                "Losers Final winner must feed GrandFinal away slot",
              ),
            )
          }
        } else if w_target.side != Losers || w_target.round != m.round + 1 {
          return Err(
            InvalidSchema(
              "\{mp}.winner_next_match_id",
              "Losers round \{m.round} winner must feed Losers round \{m.round + 1}",
            ),
          )
        } else if m.round % 2 == 1 && m.winner_next_is_home {
          return Err(
            InvalidSchema(
              "\{mp}.winner_next_is_home",
              "Odd Losers round \{m.round} winner must feed away slot of Losers round \{m.round + 1}",
            ),
          )
        }
        let w_key = "\{wnid}:\{m.winner_next_is_home}"
        if claimed_slots.contains(w_key) {
          return Err(
            InvalidSchema(
              "\{mp}.winner_next_match_id",
              "duplicate feeder into target slot \{w_key}",
            ),
          )
        }
        claimed_slots[w_key] = true
        let w_slot = if m.winner_next_is_home {
          w_target.home
        } else {
          w_target.away
        }
        let expected_w_slot = match m.status {
          Pending => BracketSlot::Waiting
          Bye(w) => BracketSlot::Team(w)
          DoubleBye => BracketSlot::Bye
          Completed(_, _) | Forfeit(_, _, _) =>
            match m.winner() {
              Some(w) => BracketSlot::Team(w)
              None => BracketSlot::Waiting
            }
          NotNeeded => BracketSlot::Waiting
        }
        if w_slot != expected_w_slot {
          return Err(
            InvalidSchema(
              mp,
              "winner advancement mismatch from Losers match #\{m.id} into match #\{wnid}",
            ),
          )
        }
      }
      GrandFinal => {
        match m.winner_next_match_id {
          Some(nid) =>
            return Err(
              InvalidSchema(
                "\{mp}.winner_next_match_id",
                "GrandFinal must not have winner_next_match_id (got \{nid})",
              ),
            )
          None => ()
        }
        match m.loser_next_match_id {
          Some(nid) =>
            return Err(
              InvalidSchema(
                "\{mp}.loser_next_match_id",
                "GrandFinal must not have loser_next_match_id (got \{nid})",
              ),
            )
          None => ()
        }
        if allow_reset {
          let reset = matches[matches.length() - 1]
          let rp = "$.matches[\{matches.length() - 1}]"
          match m.status {
            Pending =>
              if reset.status != Pending ||
                reset.home != Waiting ||
                reset.away != Waiting {
                return Err(
                  InvalidSchema(
                    rp, "GrandFinalReset must be Pending with (Waiting, Waiting) while GrandFinal is Pending",
                  ),
                )
              }
            Completed(_, _) | Forfeit(_, _, _) =>
              match (m.winner(), m.home.team_name()) {
                (Some(w), Some(wb_champ)) =>
                  if w == wb_champ {
                    if reset.status != NotNeeded ||
                      reset.home != Waiting ||
                      reset.away != Waiting {
                      return Err(
                        InvalidSchema(
                          rp, "GrandFinalReset must be NotNeeded with (Waiting, Waiting) when Winners Champion wins GrandFinal",
                        ),
                      )
                    }
                  } else if reset.home != m.home ||
                    reset.away != m.away ||
                    reset.status == NotNeeded {
                    return Err(
                      InvalidSchema(
                        rp, "GrandFinalReset must carry GrandFinal teams and not be NotNeeded when Losers Champion wins GrandFinal",
                      ),
                    )
                  }
                _ =>
                  return Err(
                    InvalidSchema(
                      mp, "decided GrandFinal must have valid home and winner teams",
                    ),
                  )
              }
            _ => ()
          }
        }
      }
      GrandFinalReset => {
        match m.winner_next_match_id {
          Some(nid) =>
            return Err(
              InvalidSchema(
                "\{mp}.winner_next_match_id",
                "GrandFinalReset must not have winner_next_match_id (got \{nid})",
              ),
            )
          None => ()
        }
        match m.loser_next_match_id {
          Some(nid) =>
            return Err(
              InvalidSchema(
                "\{mp}.loser_next_match_id",
                "GrandFinalReset must not have loser_next_match_id (got \{nid})",
              ),
            )
          None => ()
        }
      }
    }
  }

  Ok({
    teams,
    bracket_size,
    wb_rounds,
    lb_rounds,
    format,
    finals_format,
    allow_reset,
    matches,
  })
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
/// Convenience method to serialize this `SwissConfig` to JSON.
pub fn SwissConfig::to_json_string(
  self : SwissConfig,
  indent? : Int32,
) -> String {
  encode_swiss_config_json(self, indent?)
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

///|
/// Convenience method to serialize this `DoubleEliminationBracket` to JSON.
pub fn DoubleEliminationBracket::to_json_string(
  self : DoubleEliminationBracket,
  indent? : Int32,
) -> String {
  encode_double_elimination_json(self, indent?)
}

///|
fn prefix_schema_error(err : LeagueError, prefix : String) -> LeagueError {
  match err {
    InvalidSchema(path, detail) =>
      if path == "$" {
        InvalidSchema(prefix, detail)
      } else {
        InvalidSchema("\{prefix}\{path}", detail)
      }
    other => other
  }
}

///|
fn playoff_format_to_json(pf : PlayoffFormat) -> Json {
  let obj : Map[String, Json] = Map([])
  match pf {
    SingleElimination => obj["type"] = Json::string("SingleElimination")
    DoubleElimination(allow_reset) => {
      obj["type"] = Json::string("DoubleElimination")
      obj["allow_reset"] = Json::boolean(allow_reset)
    }
  }
  Json::object(obj)
}

///|
fn playoff_format_from_json(
  val : Json,
  path : String,
) -> Result[PlayoffFormat, LeagueError] {
  let obj = match expect_object(val, path) {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  let t = match expect_field_string(obj, "type", path) {
    Ok(s) => s
    Err(err) => return Err(err)
  }
  match t {
    "SingleElimination" => Ok(SingleElimination)
    "DoubleElimination" => {
      let ar_json = match expect_field(obj, "allow_reset", path) {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      let allow_reset = match expect_bool(ar_json, "\{path}.allow_reset") {
        Ok(b) => b
        Err(err) => return Err(err)
      }
      Ok(DoubleElimination(allow_reset))
    }
    other =>
      Err(
        InvalidSchema(
          "\{path}.type",
          "Unknown playoff format '\{other}' (expected SingleElimination or DoubleElimination)",
        ),
      )
  }
}

///|
fn group_stage_config_to_json_object(
  config : GroupStageConfig,
) -> Map[String, Json] {
  let obj : Map[String, Json] = Map([])
  obj["group_count"] = Json::number(config.group_count.to_double())
  obj["advance_per_group"] = Json::number(config.advance_per_group.to_double())
  obj["group_format"] = series_format_to_json(config.group_format)
  obj["group_double_leg"] = Json::boolean(config.group_double_leg)
  obj["standings_config"] = match
    parse_json_strict(encode_standings_config_json(config.standings_config)) {
    Ok(v) => v
    Err(_) => Json::null()
  }
  obj["playoff_format"] = playoff_format_to_json(config.playoff_format)
  obj["playoff_series_format"] = series_format_to_json(
    config.playoff_series_format,
  )
  obj["playoff_finals_format"] = series_format_to_json(
    config.playoff_finals_format,
  )
  obj
}

///|
fn group_stage_config_from_object(
  obj : Map[String, Json],
  path : String,
) -> Result[GroupStageConfig, LeagueError] {
  let group_count = match expect_field_int32(obj, "group_count", path) {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let advance_per_group = match
    expect_field_int32(obj, "advance_per_group", path) {
    Ok(n) => n
    Err(err) => return Err(err)
  }
  let gf_json = match expect_field(obj, "group_format", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let group_format = match
    series_format_from_json(gf_json, "\{path}.group_format") {
    Ok(f) => f
    Err(err) => return Err(err)
  }
  let gdl_json = match expect_field(obj, "group_double_leg", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let group_double_leg = match
    expect_bool(gdl_json, "\{path}.group_double_leg") {
    Ok(b) => b
    Err(err) => return Err(err)
  }
  let sc_json = match expect_field(obj, "standings_config", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let standings_config = match
    decode_standings_config_json(sc_json.stringify()) {
    Ok(c) => c
    Err(err) => return Err(prefix_schema_error(err, "\{path}.standings_config"))
  }
  let pf_json = match expect_field(obj, "playoff_format", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let playoff_format = match
    playoff_format_from_json(pf_json, "\{path}.playoff_format") {
    Ok(pf) => pf
    Err(err) => return Err(err)
  }
  let psf_json = match expect_field(obj, "playoff_series_format", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let playoff_series_format = match
    series_format_from_json(psf_json, "\{path}.playoff_series_format") {
    Ok(f) => f
    Err(err) => return Err(err)
  }
  let pff_json = match expect_field(obj, "playoff_finals_format", path) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let playoff_finals_format = match
    series_format_from_json(pff_json, "\{path}.playoff_finals_format") {
    Ok(f) => f
    Err(err) => return Err(err)
  }
  match
    GroupStageConfig::new(
      group_count, advance_per_group, group_format, group_double_leg, standings_config,
      playoff_format, playoff_series_format, playoff_finals_format,
    ) {
    Ok(cfg) => Ok(cfg)
    Err(InvalidGroupConfig(detail)) => Err(InvalidSchema(path, detail))
    Err(err) => Err(err)
  }
}

///|
/// Encode a `GroupStageConfig` to a deterministic JSON string with schema envelope.
pub fn encode_group_stage_config_json(
  config : GroupStageConfig,
  indent? : Int32,
) -> String {
  let obj = group_stage_config_to_json_object(config)
  obj["schema_version"] = Json::number(codec_schema_version().to_double())
  obj["kind"] = Json::string("group_stage_config")
  stringify_json(Json::object(obj), indent)
}

///|
/// Decode and validate a `GroupStageConfig` from a JSON string.
pub fn decode_group_stage_config_json(
  input : String,
) -> Result[GroupStageConfig, LeagueError] {
  let root = match parse_json_strict(input) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let obj = match expect_object(root, "$") {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  match validate_envelope(obj, "group_stage_config") {
    Ok(_) => ()
    Err(err) => return Err(err)
  }
  group_stage_config_from_object(obj, "$")
}

///|
/// Encode a `GroupStageTournament` to a deterministic JSON string with schema envelope.
pub fn encode_group_stage_json(
  tournament : GroupStageTournament,
  indent? : Int32,
) -> String {
  let obj : Map[String, Json] = Map([])
  obj["schema_version"] = Json::number(codec_schema_version().to_double())
  obj["kind"] = Json::string("group_stage_tournament")
  let teams_arr : Array[Json] = []
  for i = 0; i < tournament.teams.length(); i = i + 1 {
    teams_arr.push(team_to_json(tournament.teams[i]))
  }
  obj["teams"] = Json::array(teams_arr)
  obj["config"] = Json::object(
    group_stage_config_to_json_object(tournament.config),
  )
  let groups_arr : Array[Json] = []
  for i = 0; i < tournament.groups.length(); i = i + 1 {
    let g = tournament.groups[i]
    let gobj : Map[String, Json] = Map([])
    gobj["index"] = Json::number(g.index.to_double())
    gobj["name"] = Json::string(g.name)
    gobj["schedule"] = match
      parse_json_strict(encode_round_robin_json(g.schedule)) {
      Ok(v) => v
      Err(_) => Json::null()
    }
    groups_arr.push(Json::object(gobj))
  }
  obj["groups"] = Json::array(groups_arr)
  let seeds_arr : Array[Json] = []
  for i = 0; i < tournament.playoff_seeds.length(); i = i + 1 {
    seeds_arr.push(Json::string(tournament.playoff_seeds[i]))
  }
  obj["playoff_seeds"] = Json::array(seeds_arr)
  obj["playoffs"] = match tournament.playoffs {
    None => Json::null()
    Some(Single(b)) => {
      let pobj : Map[String, Json] = Map([])
      pobj["type"] = Json::string("Single")
      pobj["bracket"] = match parse_json_strict(encode_bracket_json(b)) {
        Ok(v) => v
        Err(_) => Json::null()
      }
      Json::object(pobj)
    }
    Some(Double(b)) => {
      let pobj : Map[String, Json] = Map([])
      pobj["type"] = Json::string("Double")
      pobj["bracket"] = match
        parse_json_strict(encode_double_elimination_json(b)) {
        Ok(v) => v
        Err(_) => Json::null()
      }
      Json::object(pobj)
    }
  }
  stringify_json(Json::object(obj), indent)
}

///|
/// Decode and strictly validate a `GroupStageTournament` from a JSON string.
///
/// Validates:
/// - Schema envelope, team uniqueness, and `GroupStageConfig` invariants
/// - Exact group count, sequential group indices, format/leg consistency, and
///   disjoint complete partition of tournament teams across groups
/// - Full round-robin schedule invariants for every group
/// - Consistency between `playoff_seeds`, `playoffs`, group completion, and
///   configured playoff format/series formats/reset rules
pub fn decode_group_stage_json(
  input : String,
) -> Result[GroupStageTournament, LeagueError] {
  let root = match parse_json_strict(input) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let obj = match expect_object(root, "$") {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  match validate_envelope(obj, "group_stage_tournament") {
    Ok(_) => ()
    Err(err) => return Err(err)
  }

  let teams_json = match expect_field(obj, "teams", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let teams = match teams_from_json(teams_json, "$.teams") {
    Ok(ts) => ts
    Err(err) => return Err(err)
  }

  let cfg_json = match expect_field(obj, "config", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let cfg_obj = match expect_object(cfg_json, "$.config") {
    Ok(o) => o
    Err(err) => return Err(err)
  }
  let config = match group_stage_config_from_object(cfg_obj, "$.config") {
    Ok(c) => c
    Err(err) => return Err(err)
  }

  let groups_json = match expect_field(obj, "groups", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let groups_arr = match expect_array(groups_json, "$.groups") {
    Ok(a) => a
    Err(err) => return Err(err)
  }
  if groups_arr.length() != config.group_count {
    return Err(
      InvalidSchema(
        "$.groups",
        "Expected \{config.group_count} groups per config, got \{groups_arr.length()}",
      ),
    )
  }

  // Validate team partition across all groups matches `teams` 1-to-1.
  let team_set : Map[String, Bool] = Map([])
  for i = 0; i < teams.length(); i = i + 1 {
    team_set[teams[i].name] = true
  }
  let seen_in_groups : Map[String, Bool] = Map([])
  let groups : Array[TournamentGroup] = []
  let mut all_groups_complete = true

  for i = 0; i < groups_arr.length(); i = i + 1 {
    let gp = "$.groups[\{i}]"
    let gobj = match expect_object(groups_arr[i], gp) {
      Ok(o) => o
      Err(err) => return Err(err)
    }
    let idx = match expect_field_int32(gobj, "index", gp) {
      Ok(n) => n
      Err(err) => return Err(err)
    }
    if idx != i + 1 {
      return Err(
        InvalidSchema(
          "\{gp}.index",
          "Expected 1-based group index \{i + 1}, got \{idx}",
        ),
      )
    }
    let name = match expect_field_string(gobj, "name", gp) {
      Ok(s) => s
      Err(err) => return Err(err)
    }
    if name.trim() == "" {
      return Err(InvalidSchema("\{gp}.name", "Group name must not be empty"))
    }
    let sched_json = match expect_field(gobj, "schedule", gp) {
      Ok(v) => v
      Err(err) => return Err(err)
    }
    let schedule = match decode_round_robin_json(sched_json.stringify()) {
      Ok(s) => s
      Err(err) => return Err(prefix_schema_error(err, "\{gp}.schedule"))
    }
    if schedule.format != config.group_format {
      return Err(
        InvalidSchema(
          "\{gp}.schedule.format",
          "Group schedule format BO\{schedule.format.best_of} does not match config BO\{config.group_format.best_of}",
        ),
      )
    }
    if schedule.double_leg != config.group_double_leg {
      return Err(
        InvalidSchema(
          "\{gp}.schedule.double_leg",
          "Group schedule double_leg does not match config",
        ),
      )
    }
    if schedule.teams.length() < config.advance_per_group {
      return Err(
        InvalidSchema(
          "\{gp}.schedule.teams",
          "Group has \{schedule.teams.length()} teams, fewer than advance_per_group=\{config.advance_per_group}",
        ),
      )
    }
    for j = 0; j < schedule.teams.length(); j = j + 1 {
      let tn = schedule.teams[j].name
      if !team_set.contains(tn) {
        return Err(
          InvalidSchema(
            "\{gp}.schedule.teams[\{j}]",
            "Group team '\{tn}' does not exist in tournament teams",
          ),
        )
      }
      if seen_in_groups.contains(tn) {
        return Err(
          InvalidSchema(
            "\{gp}.schedule.teams[\{j}]",
            "Team '\{tn}' appears in multiple groups",
          ),
        )
      }
      seen_in_groups[tn] = true
    }
    let tg : TournamentGroup = { index: idx, name, schedule, }
    if !tg.is_complete() {
      all_groups_complete = false
    }
    groups.push(tg)
  }

  if seen_in_groups.length() != teams.length() {
    return Err(
      InvalidSchema(
        "$.groups",
        "Groups cover \{seen_in_groups.length()} teams, expected all \{teams.length()} tournament teams",
      ),
    )
  }

  // Validate playoff_seeds
  let seeds_json = match expect_field(obj, "playoff_seeds", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let seeds_arr = match expect_array(seeds_json, "$.playoff_seeds") {
    Ok(a) => a
    Err(err) => return Err(err)
  }
  let playoff_seeds : Array[String] = []
  let seen_seeds : Map[String, Bool] = Map([])
  for i = 0; i < seeds_arr.length(); i = i + 1 {
    let sp = "$.playoff_seeds[\{i}]"
    let sn = match expect_string(seeds_arr[i], sp) {
      Ok(s) => s
      Err(err) => return Err(err)
    }
    if !team_set.contains(sn) {
      return Err(
        InvalidSchema(sp, "Playoff seed '\{sn}' does not exist in teams"),
      )
    }
    if seen_seeds.contains(sn) {
      return Err(InvalidSchema(sp, "Duplicate playoff seed '\{sn}'"))
    }
    seen_seeds[sn] = true
    playoff_seeds.push(sn)
  }

  // Validate playoffs object or null
  let playoffs_json = match expect_field(obj, "playoffs", "$") {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  let expected_qualifiers = config.group_count * config.advance_per_group
  let playoffs : PlayoffBracket? = match playoffs_json {
    Json::Null => {
      if playoff_seeds.length() != 0 {
        return Err(
          InvalidSchema(
            "$.playoff_seeds", "playoff_seeds must be empty when playoffs is null",
          ),
        )
      }
      None
    }
    other => {
      if !all_groups_complete {
        return Err(
          InvalidSchema(
            "$.playoffs", "Playoffs cannot be active while group stage has pending matches",
          ),
        )
      }
      if playoff_seeds.length() != expected_qualifiers {
        return Err(
          InvalidSchema(
            "$.playoff_seeds",
            "Expected \{expected_qualifiers} playoff seeds, got \{playoff_seeds.length()}",
          ),
        )
      }
      let all_rows : Array[Array[StandingRow]] = []
      for gi = 0; gi < groups.length(); gi = gi + 1 {
        match groups[gi].schedule.standings(config.standings_config) {
          Ok(rows) => all_rows.push(rows)
          Err(err) =>
            return Err(prefix_schema_error(err, "$.groups[\{gi}].schedule"))
        }
      }
      let expected_seeds = compute_cross_group_playoff_seeds(
        all_rows,
        config.advance_per_group,
      )
      if playoff_seeds != expected_seeds {
        return Err(
          InvalidSchema(
            "$.playoff_seeds", "Playoff seeds do not match deterministic cross-group qualification from group standings",
          ),
        )
      }
      let pobj = match expect_object(other, "$.playoffs") {
        Ok(o) => o
        Err(err) => return Err(err)
      }
      let ptype = match expect_field_string(pobj, "type", "$.playoffs") {
        Ok(s) => s
        Err(err) => return Err(err)
      }
      let b_json = match expect_field(pobj, "bracket", "$.playoffs") {
        Ok(v) => v
        Err(err) => return Err(err)
      }
      match (config.playoff_format, ptype) {
        (SingleElimination, "Single") => {
          let b = match decode_bracket_json(b_json.stringify()) {
            Ok(v) => v
            Err(err) =>
              return Err(prefix_schema_error(err, "$.playoffs.bracket"))
          }
          if b.teams.length() != playoff_seeds.length() {
            return Err(
              InvalidSchema(
                "$.playoffs.bracket.teams", "Playoff bracket team count does not match playoff_seeds",
              ),
            )
          }
          for i = 0; i < playoff_seeds.length(); i = i + 1 {
            if b.teams[i].name != playoff_seeds[i] {
              return Err(
                InvalidSchema(
                  "$.playoffs.bracket.teams[\{i}]",
                  "Playoff bracket seed mismatch at index \{i}",
                ),
              )
            }
          }
          if b.format != config.playoff_series_format {
            return Err(
              InvalidSchema(
                "$.playoffs.bracket.format", "Playoff bracket format does not match config.playoff_series_format",
              ),
            )
          }
          if b.finals_format != config.playoff_finals_format {
            return Err(
              InvalidSchema(
                "$.playoffs.bracket.finals_format", "Playoff bracket finals_format does not match config.playoff_finals_format",
              ),
            )
          }
          Some(PlayoffBracket::Single(b))
        }
        (DoubleElimination(allow_reset), "Double") => {
          let b = match decode_double_elimination_json(b_json.stringify()) {
            Ok(v) => v
            Err(err) =>
              return Err(prefix_schema_error(err, "$.playoffs.bracket"))
          }
          if b.teams.length() != playoff_seeds.length() {
            return Err(
              InvalidSchema(
                "$.playoffs.bracket.teams", "Playoff bracket team count does not match playoff_seeds",
              ),
            )
          }
          for i = 0; i < playoff_seeds.length(); i = i + 1 {
            if b.teams[i].name != playoff_seeds[i] {
              return Err(
                InvalidSchema(
                  "$.playoffs.bracket.teams[\{i}]",
                  "Playoff bracket seed mismatch at index \{i}",
                ),
              )
            }
          }
          if b.format != config.playoff_series_format {
            return Err(
              InvalidSchema(
                "$.playoffs.bracket.format", "Playoff bracket format does not match config.playoff_series_format",
              ),
            )
          }
          if b.finals_format != config.playoff_finals_format {
            return Err(
              InvalidSchema(
                "$.playoffs.bracket.finals_format", "Playoff bracket finals_format does not match config.playoff_finals_format",
              ),
            )
          }
          if b.allow_reset != allow_reset {
            return Err(
              InvalidSchema(
                "$.playoffs.bracket.allow_reset", "Playoff bracket allow_reset does not match config.playoff_format",
              ),
            )
          }
          Some(PlayoffBracket::Double(b))
        }
        _ =>
          return Err(
            InvalidSchema(
              "$.playoffs.type",
              "Playoffs bracket type '\{ptype}' does not match config.playoff_format",
            ),
          )
      }
    }
  }

  Ok({ teams, config, groups, playoff_seeds, playoffs, })
}

///|
/// Convenience method to serialize this `SwissTournament` to JSON.
pub fn SwissTournament::to_json_string(
  self : SwissTournament,
  indent? : Int32,
) -> String {
  encode_swiss_tournament_json(self, indent?)
}

///|
/// Convenience method to serialize this `GroupStageConfig` to JSON.
pub fn GroupStageConfig::to_json_string(
  self : GroupStageConfig,
  indent? : Int32,
) -> String {
  encode_group_stage_config_json(self, indent?)
}

///|
/// Convenience method to serialize this `GroupStageTournament` to JSON.
pub fn GroupStageTournament::to_json_string(
  self : GroupStageTournament,
  indent? : Int32,
) -> String {
  encode_group_stage_json(self, indent?)
}
