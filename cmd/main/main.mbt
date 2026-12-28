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
                  println("Partial-season standings (after Round 1):")
                  for i = 0; i < rows.length(); i = i + 1 {
                    let row = rows[i]
                    println(
                      "  #\{row.rank} \{row.team} | P:\{row.played} W:\{row.wins} L:\{row.losses} Pts:\{row.points} GD:\{row.game_diff}",
                    )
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
