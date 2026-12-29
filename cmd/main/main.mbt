///|
fn main {
  println("MoonLeague v" + @moonleague.version())
  let teams = ["T1", "GenG", "BLG", "G2", "TL"]
  match
    @moonleague.generate_round_robin(
      teams,
      @moonleague.SeriesFormat::bo3(),
      false,
    ) {
    Err(err) => println("Schedule error: " + err.message())
    Ok(sched) => {
      println(
        "Generated single round-robin (BO3): \{sched.teams.length()} teams, \{sched.rounds.length()} rounds, \{sched.total_matches()} matches",
      )
      for r = 0; r < sched.rounds.length(); r = r + 1 {
        let sr = sched.rounds[r]
        let bye_str = match sr.bye_team {
          Some(name) => " | BYE: " + name
          None => ""
        }
        println("Round \{sr.round}\{bye_str}")
        for j = 0; j < sr.matches.length(); j = j + 1 {
          let m = sr.matches[j]
          println("  #\{m.id}: \{m.home} vs \{m.away}")
        }
      }
      // Demonstrate BO3 score validation, boundary rejection, and partial-season standings
      let m1 = sched.rounds[0].matches[0]
      let m2 = sched.rounds[0].matches[1]
      match sched.record_result(m1.id, 2, 1) {
        Ok(sched1) => {
          println("Sample BO3 result on #\{m1.id}: \{m1.home} 2-1 \{m1.away}")
          match sched1.record_result(m2.id, 2, 0) {
            Ok(sched2) => {
              println(
                "Sample BO3 result on #\{m2.id}: \{m2.home} 2-0 \{m2.away}",
              )
              match sched2.standings(@moonleague.StandingsConfig::default()) {
                Ok(rows) => {
                  println("\nPartial-season standings (Markdown):")
                  println(@moonleague.render_standings_markdown(rows))
                  match @moonleague.top_seeds_from_standings(rows, 3) {
                    Ok(seeds) =>
                      match
                        @moonleague.generate_single_elimination_with_finals(
                          seeds,
                          @moonleague.SeriesFormat::bo3(),
                          @moonleague.SeriesFormat::bo5(),
                        ) {
                        Ok(b0) =>
                          match b0.record_result(2, 2, 1) {
                            Ok(b1) =>
                              match b1.record_result(3, 3, 2) {
                                Ok(b2) => {
                                  println(
                                    "\nTop-3 Playoffs (Seed #1 BYE, BO3 / Final BO5):",
                                  )
                                  println(b2.to_markdown())
                                  let json_str = b2.to_json_string()
                                  match
                                    @moonleague.decode_bracket_json(json_str) {
                                    Ok(restored) =>
                                      println(
                                        "\nJSON round-trip verified (v\{@moonleague.codec_schema_version()}, \{json_str.length()} bytes, equal=\{restored == b2})",
                                      )
                                    Err(err) =>
                                      println(
                                        "JSON round-trip error: " +
                                        err.message(),
                                      )
                                  }
                                }
                                Err(err) =>
                                  println("Final error: " + err.message())
                              }
                            Err(err) =>
                              println("Semifinal error: " + err.message())
                          }
                        Err(err) => println("Bracket error: " + err.message())
                      }
                    Err(err) => println("Seeding error: " + err.message())
                  }
                }
                Err(err) => println("Standings error: " + err.message())
              }
            }
            Err(err) => println("Unexpected error: " + err.message())
          }
        }
        Err(err) => println("Unexpected error: " + err.message())
      }
      match @moonleague.record_match_result(m1, 3, 0) {
        Ok(_) => ()
        Err(err) =>
          println("Boundary check (BO3 3:0 rejected): " + err.message())
      }
    }
  }
}
