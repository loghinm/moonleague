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
      // Demonstrate BO3 score validation on Match #1
      let m1 = sched.rounds[0].matches[0]
      match @moonleague.record_match_result(m1, 2, 1) {
        Ok(done) =>
          match done.winner() {
            Some(w) => println("Sample BO3 result on #\{done.id}: 2-1 -> Winner: \{w}")
            None => ()
          }
        Err(err) => println("Unexpected error: " + err.message())
      }
      match @moonleague.record_match_result(m1, 3, 0) {
        Ok(_) => ()
        Err(err) => println("Boundary check (BO3 3:0 rejected): " + err.message())
      }
    }
  }
}
