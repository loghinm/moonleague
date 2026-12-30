///|
/// Section of a double-elimination tournament bracket.
#derive(Eq, Debug)
pub(all) enum BracketSide {
  Winners
  Losers
  GrandFinal
  GrandFinalReset
}

///|
/// Participant slot state in a double-elimination match node.
/// Explicitly separates unresolved upstream feeders (`Waiting`) from
/// permanently vacant `Bye` slots so BYE and DoubleBye cascades are exact.
#derive(Eq, Debug)
pub(all) enum BracketSlot {
  Waiting
  Bye
  Team(String)
}

///|
/// Lifecycle status of a double-elimination bracket node.
#derive(Eq, Debug)
pub(all) enum DoubleElimStatus {
  Pending
  Bye(String)
  DoubleBye
  NotNeeded
  Completed(Int32, Int32)
  Forfeit(String, Int32, Int32)
}

///|
/// A node in a double-elimination tournament bracket.
#derive(Eq, Debug)
pub(all) struct DoubleElimMatch {
  id : Int32
  side : BracketSide
  round : Int32
  position : Int32
  home : BracketSlot
  away : BracketSlot
  format : SeriesFormat
  status : DoubleElimStatus
  winner_next_match_id : Int32?
  winner_next_is_home : Bool
  loser_next_match_id : Int32?
  loser_next_is_home : Bool
}

///|
/// Deterministic double-elimination tournament bracket supporting arbitrary
/// team counts (`N >= 2`), cascading BYE / DoubleBye propagation, cross-bracket
/// anti-early-rematch drop-down mapping, and optional Grand Finals bracket reset.
#derive(Eq, Debug)
pub(all) struct DoubleEliminationBracket {
  teams : Array[Team]
  bracket_size : Int32
  wb_rounds : Int32
  lb_rounds : Int32
  format : SeriesFormat
  finals_format : SeriesFormat
  allow_reset : Bool
  matches : Array[DoubleElimMatch]
}

///|
/// Return the team name occupying this slot, or `None` for `Waiting` / `Bye`.
pub fn BracketSlot::team_name(self : BracketSlot) -> String? {
  match self {
    Team(name) => Some(name)
    Waiting | Bye => None
  }
}

///|
/// Return the advancing winner of this double-elimination node, or `None` if
/// pending, `DoubleBye`, or `NotNeeded`.
pub fn DoubleElimMatch::winner(self : DoubleElimMatch) -> String? {
  match self.status {
    Pending | DoubleBye | NotNeeded => None
    Bye(w) => Some(w)
    Completed(h, a) =>
      if h > a {
        self.home.team_name()
      } else {
        self.away.team_name()
      }
    Forfeit(w, _, _) => Some(w)
  }
}

///|
/// Return the losing team of a played or forfeited double-elimination node.
/// Returns `None` for `Pending`, `Bye`, `DoubleBye`, and `NotNeeded`.
pub fn DoubleElimMatch::loser(self : DoubleElimMatch) -> String? {
  match self.status {
    Pending | Bye(_) | DoubleBye | NotNeeded => None
    Completed(h, a) =>
      if h > a {
        self.away.team_name()
      } else {
        self.home.team_name()
      }
    Forfeit(w, _, _) =>
      match (self.home, self.away) {
        (Team(h), Team(a)) => if w == h { Some(a) } else { Some(h) }
        _ => None
      }
  }
}

///|
/// Return true if this node has reached a terminal state (anything other than `Pending`).
pub fn DoubleElimMatch::is_decided(self : DoubleElimMatch) -> Bool {
  match self.status {
    Pending => false
    Bye(_) | DoubleBye | NotNeeded | Completed(_, _) | Forfeit(_, _, _) => true
  }
}

///|
/// Return true if this node resolved automatically via `Bye` or `DoubleBye`.
pub fn DoubleElimMatch::is_bye(self : DoubleElimMatch) -> Bool {
  match self.status {
    Bye(_) | DoubleBye => true
    Pending | NotNeeded | Completed(_, _) | Forfeit(_, _, _) => false
  }
}

///|
/// Return true if this node is `Pending` and both slots hold real teams.
pub fn DoubleElimMatch::is_playable(self : DoubleElimMatch) -> Bool {
  match (self.status, self.home, self.away) {
    (Pending, Team(_), Team(_)) => true
    _ => false
  }
}

///|
/// Anti-early-rematch drop-down mapping from Winners Bracket round `wb_round >= 2`
/// (with `count` matches, 0-based `pos`) into the corresponding even Losers
/// Bracket round `2 * (wb_round - 1)` (also with `count` matches).
///
/// Guarantees a bijection on `0 .. count - 1`:
/// - `count == 1`: `0` (Winners Final loser -> Losers Final)
/// - Even `wb_round` (`2, 4, ...`): full reversal (`count - 1 - pos`), crossing
///   halves so WB R1/R2 losers never immediately rematch in LB R2 or LB R3.
/// - Odd `wb_round` (`3, 5, ...`):
///   - `count == 2`: straight (`pos`), preventing WB R3 losers from immediately
///     rematching their more-recent WB R2 opponents in LB R4.
///   - `count >= 4`: half-swap (`(pos + count / 2) % count`), avoiding both
///     WB R(r-2) and WB R(r-1) opponents simultaneously.
fn wb_loser_drop_position(
  wb_round : Int32,
  pos : Int32,
  count : Int32,
) -> Int32 {
  if count <= 1 {
    0
  } else if wb_round % 2 == 0 {
    count - 1 - pos
  } else if count == 2 {
    pos
  } else {
    (pos + count / 2) % count
  }
}

///|
fn de_lb_round_match_count(bracket_size : Int32, lb_round : Int32) -> Int32 {
  // lb_round is 1-based (1..2*(k-1)):
  // R1, R2 => B/4; R3, R4 => B/8; R5, R6 => B/16; ...
  let shift = (lb_round + 1) / 2 + 1
  let mut divisor : Int32 = 1
  for i = 0; i < shift; i = i + 1 {
    divisor = divisor * 2
  }
  bracket_size / divisor
}

///|
fn de_set_slot(
  matches : Array[DoubleElimMatch],
  target_id : Int32,
  is_home : Bool,
  slot : BracketSlot,
) -> Result[Unit, LeagueError] {
  let fast_idx = target_id - 1
  let idx = if fast_idx >= 0 &&
    fast_idx < matches.length() &&
    matches[fast_idx].id == target_id {
    fast_idx
  } else {
    find_de_match_index(matches, target_id)
  }
  if idx < 0 {
    return Err(UnknownMatchId(target_id))
  }
  let target = matches[idx]
  if target.is_decided() {
    return Err(MatchAlreadyDecided(target_id))
  }
  matches[idx] = if is_home {
    { ..target, home: slot, }
  } else {
    { ..target, away: slot, }
  }
  Ok(())
}

///|
/// Deterministically cascade all newly resolvable `Bye` and `DoubleBye` nodes
/// across the bracket DAG until fixpoint.
fn propagate_double_elim_byes(
  matches : Array[DoubleElimMatch],
) -> Result[Unit, LeagueError] {
  let mut changed = true
  while changed {
    changed = false
    for i = 0; i < matches.length(); i = i + 1 {
      let m = matches[i]
      if m.side == GrandFinal || m.side == GrandFinalReset {
        continue
      }
      match m.status {
        Pending =>
          match (m.home, m.away) {
            (Team(h), Bye) => {
              matches[i] = { ..m, status: DoubleElimStatus::Bye(h), }
              match m.winner_next_match_id {
                Some(nid) =>
                  match
                    de_set_slot(
                      matches,
                      nid,
                      m.winner_next_is_home,
                      BracketSlot::Team(h),
                    ) {
                    Ok(_) => ()
                    Err(err) => return Err(err)
                  }
                None => ()
              }
              match m.loser_next_match_id {
                Some(nid) =>
                  match
                    de_set_slot(
                      matches,
                      nid,
                      m.loser_next_is_home,
                      BracketSlot::Bye,
                    ) {
                    Ok(_) => ()
                    Err(err) => return Err(err)
                  }
                None => ()
              }
              changed = true
            }
            (Bye, Team(a)) => {
              matches[i] = { ..m, status: DoubleElimStatus::Bye(a), }
              match m.winner_next_match_id {
                Some(nid) =>
                  match
                    de_set_slot(
                      matches,
                      nid,
                      m.winner_next_is_home,
                      BracketSlot::Team(a),
                    ) {
                    Ok(_) => ()
                    Err(err) => return Err(err)
                  }
                None => ()
              }
              match m.loser_next_match_id {
                Some(nid) =>
                  match
                    de_set_slot(
                      matches,
                      nid,
                      m.loser_next_is_home,
                      BracketSlot::Bye,
                    ) {
                    Ok(_) => ()
                    Err(err) => return Err(err)
                  }
                None => ()
              }
              changed = true
            }
            (Bye, Bye) => {
              matches[i] = { ..m, status: DoubleElimStatus::DoubleBye, }
              match m.winner_next_match_id {
                Some(nid) =>
                  match
                    de_set_slot(
                      matches,
                      nid,
                      m.winner_next_is_home,
                      BracketSlot::Bye,
                    ) {
                    Ok(_) => ()
                    Err(err) => return Err(err)
                  }
                None => ()
              }
              match m.loser_next_match_id {
                Some(nid) =>
                  match
                    de_set_slot(
                      matches,
                      nid,
                      m.loser_next_is_home,
                      BracketSlot::Bye,
                    ) {
                    Ok(_) => ()
                    Err(err) => return Err(err)
                  }
                None => ()
              }
              changed = true
            }
            _ => ()
          }
        _ => ()
      }
    }
  }
  Ok(())
}

///|
/// Generate a deterministic double-elimination bracket using `format` for all
/// rounds with Grand Finals bracket reset enabled (`allow_reset = true`).
pub fn generate_double_elimination(
  raw_seeded_names : Array[String],
  format : SeriesFormat,
) -> Result[DoubleEliminationBracket, LeagueError] {
  generate_double_elimination_with_options(
    raw_seeded_names, format, format, true,
  )
}

///|
/// Generate a deterministic double-elimination bracket with:
/// - `format` for Winners & Losers Bracket rounds
/// - `finals_format` for Grand Final (and Grand Final Reset when enabled)
/// - `allow_reset` controlling whether a Lower Bracket champion winning Grand
///   Final triggers a decisive Grand Final Reset match.
///
/// Guarantees:
/// - Supports arbitrary `N >= 2` teams (including `N = 2` and non-powers of 2).
/// - Standard top-seed BYE placement in Winners Round 1 with immediate
///   cascading `Bye` / `DoubleBye` propagation into WB R2 and LB R1/R2.
/// - Cross-bracket anti-early-rematch drop-down mapping from WB to LB.
/// - Exactly `2N - 2` real played matches (or `2N - 1` when Bracket Reset is
///   triggered) across all valid completions.
pub fn generate_double_elimination_with_options(
  raw_seeded_names : Array[String],
  format : SeriesFormat,
  finals_format : SeriesFormat,
  allow_reset : Bool,
) -> Result[DoubleEliminationBracket, LeagueError] {
  if format.best_of < 1 || format.best_of % 2 == 0 {
    return Err(InvalidBestOf(format.best_of))
  }
  if finals_format.best_of < 1 || finals_format.best_of % 2 == 0 {
    return Err(InvalidBestOf(finals_format.best_of))
  }
  let teams = match validate_teams(raw_seeded_names) {
    Err(err) => return Err(err)
    Ok(valid) => valid
  }
  let n = teams.length()
  let bracket_size = next_power_of_two(n)
  let wb_rounds = log2_power_of_two(bracket_size)
  let lb_rounds = if wb_rounds > 1 { 2 * (wb_rounds - 1) } else { 0 }

  // Precompute 1-based match IDs for WB rounds, LB rounds, GF, and optional Reset.
  let wb_offsets : Array[Int32] = []
  let wb_counts : Array[Int32] = []
  let mut cursor : Int32 = 1
  let mut count = bracket_size / 2
  for r = 0; r < wb_rounds; r = r + 1 {
    wb_offsets.push(cursor)
    wb_counts.push(count)
    cursor = cursor + count
    count = count / 2
  }

  let lb_offsets : Array[Int32] = []
  let lb_counts : Array[Int32] = []
  for l = 1; l <= lb_rounds; l = l + 1 {
    let lc = de_lb_round_match_count(bracket_size, l)
    lb_offsets.push(cursor)
    lb_counts.push(lc)
    cursor = cursor + lc
  }

  let gf_id = cursor
  let reset_id = gf_id + 1

  let matches : Array[DoubleElimMatch] = []
  let seed_order = build_seed_order(bracket_size)

  // 1. Construct Winners Bracket matches (rounds 1..wb_rounds).
  for r = 0; r < wb_rounds; r = r + 1 {
    let r_num = r + 1
    let r_count = wb_counts[r]
    let r_offset = wb_offsets[r]
    for p = 0; p < r_count; p = p + 1 {
      let (home, away) = if r == 0 {
        let hs = seed_order[p * 2]
        let as_ = seed_order[p * 2 + 1]
        let h_slot = if hs <= n {
          BracketSlot::Team(teams[hs - 1].name)
        } else {
          BracketSlot::Bye
        }
        let a_slot = if as_ <= n {
          BracketSlot::Team(teams[as_ - 1].name)
        } else {
          BracketSlot::Bye
        }
        (h_slot, a_slot)
      } else {
        (BracketSlot::Waiting, BracketSlot::Waiting)
      }
      let (winner_next_match_id, winner_next_is_home) = if r < wb_rounds - 1 {
        (Some(wb_offsets[r + 1] + p / 2), p % 2 == 0)
      } else {
        (Some(gf_id), true)
      }
      let (loser_next_match_id, loser_next_is_home) = if wb_rounds == 1 {
        // N = 2: WB R1 loser proceeds directly to Grand Final as LB side.
        (Some(gf_id), false)
      } else if r == 0 {
        // WB R1 losers pair into LB R1.
        (Some(lb_offsets[0] + p / 2), p % 2 == 0)
      } else {
        // WB R(r+1) losers drop into even LB round 2*r (1-based index 2*r - 1)
        // in the home slot using anti-early-rematch cross-bracket mapping.
        let target_lb_idx = 2 * r - 1
        let drop_pos = wb_loser_drop_position(r_num, p, r_count)
        (Some(lb_offsets[target_lb_idx] + drop_pos), true)
      }
      matches.push({
        id: r_offset + p,
        side: BracketSide::Winners,
        round: r_num,
        position: p + 1,
        home,
        away,
        format,
        status: DoubleElimStatus::Pending,
        winner_next_match_id,
        winner_next_is_home,
        loser_next_match_id,
        loser_next_is_home,
      })
    }
  }

  // 2. Construct Losers Bracket matches (rounds 1..lb_rounds).
  for l = 0; l < lb_rounds; l = l + 1 {
    let l_num = l + 1
    let l_count = lb_counts[l]
    let l_offset = lb_offsets[l]
    let is_last_lb = l == lb_rounds - 1
    let is_odd_lb = l_num % 2 == 1
    for p = 0; p < l_count; p = p + 1 {
      let (winner_next_match_id, winner_next_is_home) = if is_last_lb {
        (Some(gf_id), false)
      } else if is_odd_lb {
        // Odd LB round winner feeds directly into same position of next even LB
        // round's away slot (meeting a WB drop-down in home).
        (Some(lb_offsets[l + 1] + p), false)
      } else {
        // Even LB round winners consolidate in pairs into next odd LB round.
        (Some(lb_offsets[l + 1] + p / 2), p % 2 == 0)
      }
      matches.push({
        id: l_offset + p,
        side: BracketSide::Losers,
        round: l_num,
        position: p + 1,
        home: BracketSlot::Waiting,
        away: BracketSlot::Waiting,
        format,
        status: DoubleElimStatus::Pending,
        winner_next_match_id,
        winner_next_is_home,
        loser_next_match_id: None,
        loser_next_is_home: false,
      })
    }
  }

  // 3. Construct Grand Final (and conditional Grand Final Reset if enabled).
  matches.push({
    id: gf_id,
    side: BracketSide::GrandFinal,
    round: 1,
    position: 1,
    home: BracketSlot::Waiting,
    away: BracketSlot::Waiting,
    format: finals_format,
    status: DoubleElimStatus::Pending,
    winner_next_match_id: None,
    winner_next_is_home: false,
    loser_next_match_id: None,
    loser_next_is_home: false,
  })

  if allow_reset {
    matches.push({
      id: reset_id,
      side: BracketSide::GrandFinalReset,
      round: 2,
      position: 1,
      home: BracketSlot::Waiting,
      away: BracketSlot::Waiting,
      format: finals_format,
      status: DoubleElimStatus::Pending,
      winner_next_match_id: None,
      winner_next_is_home: false,
      loser_next_match_id: None,
      loser_next_is_home: false,
    })
  }

  // 4. Cascade all initial first-round BYEs and LB DoubleByes immediately.
  match propagate_double_elim_byes(matches) {
    Ok(_) => ()
    Err(err) => return Err(err)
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
/// Return a human-readable round label for a `(side, round)` section.
pub fn DoubleEliminationBracket::round_name(
  self : DoubleEliminationBracket,
  side : BracketSide,
  round : Int32,
) -> String {
  match side {
    Winners =>
      if round < 1 || round > self.wb_rounds {
        "Winners Round \{round}"
      } else {
        let remaining = self.wb_rounds - round
        if remaining == 0 {
          "Winners Final"
        } else if remaining == 1 {
          "Winners Semifinals"
        } else if remaining == 2 {
          "Winners Quarterfinals"
        } else {
          let mut participants : Int32 = 2
          for i = 0; i < remaining; i = i + 1 {
            participants = participants * 2
          }
          "Winners Round of \{participants}"
        }
      }
    Losers =>
      if round < 1 || round > self.lb_rounds {
        "Losers Round \{round}"
      } else if round == self.lb_rounds {
        "Losers Final"
      } else if self.lb_rounds >= 2 && round == self.lb_rounds - 1 {
        "Losers Semifinal"
      } else {
        "Losers Round \{round}"
      }
    GrandFinal => "Grand Final"
    GrandFinalReset => "Grand Final Reset"
  }
}

///|
/// Look up a double-elimination match by its 1-based `match_id`.
pub fn DoubleEliminationBracket::get_match(
  self : DoubleEliminationBracket,
  match_id : Int32,
) -> DoubleElimMatch? {
  for i = 0; i < self.matches.length(); i = i + 1 {
    if self.matches[i].id == match_id {
      return Some(self.matches[i])
    }
  }
  None
}

///|
/// Return all matches belonging to `side`, in canonical order.
pub fn DoubleEliminationBracket::matches_in_side(
  self : DoubleEliminationBracket,
  side : BracketSide,
) -> Array[DoubleElimMatch] {
  let out : Array[DoubleElimMatch] = []
  for i = 0; i < self.matches.length(); i = i + 1 {
    if self.matches[i].side == side {
      out.push(self.matches[i])
    }
  }
  out
}

///|
/// Return all matches in `(side, round)`, ordered by `position`.
pub fn DoubleEliminationBracket::matches_in_round(
  self : DoubleEliminationBracket,
  side : BracketSide,
  round : Int32,
) -> Array[DoubleElimMatch] {
  let out : Array[DoubleElimMatch] = []
  for i = 0; i < self.matches.length(); i = i + 1 {
    let m = self.matches[i]
    if m.side == side && m.round == round {
      out.push(m)
    }
  }
  out
}

///|
/// Return all currently playable matches (`Pending` with two real teams).
pub fn DoubleEliminationBracket::playable_matches(
  self : DoubleEliminationBracket,
) -> Array[DoubleElimMatch] {
  let out : Array[DoubleElimMatch] = []
  for i = 0; i < self.matches.length(); i = i + 1 {
    if self.matches[i].is_playable() {
      out.push(self.matches[i])
    }
  }
  out
}

///|
/// Return the Grand Final match node.
pub fn DoubleEliminationBracket::grand_final(
  self : DoubleEliminationBracket,
) -> DoubleElimMatch? {
  for i = 0; i < self.matches.length(); i = i + 1 {
    if self.matches[i].side == GrandFinal {
      return Some(self.matches[i])
    }
  }
  None
}

///|
/// Return the Grand Final Reset match node when `allow_reset` is enabled.
pub fn DoubleEliminationBracket::grand_final_reset(
  self : DoubleEliminationBracket,
) -> DoubleElimMatch? {
  for i = 0; i < self.matches.length(); i = i + 1 {
    if self.matches[i].side == GrandFinalReset {
      return Some(self.matches[i])
    }
  }
  None
}

///|
/// Return true if `allow_reset` is enabled and the Lower Bracket champion won
/// Grand Final, triggering the decisive Grand Final Reset match.
pub fn DoubleEliminationBracket::is_reset_triggered(
  self : DoubleEliminationBracket,
) -> Bool {
  if !self.allow_reset {
    return false
  }
  match self.grand_final() {
    Some(gf) =>
      match (gf.winner(), gf.away.team_name()) {
        (Some(w), Some(lb_champ)) => w == lb_champ
        _ => false
      }
    None => false
  }
}

///|
/// Return the tournament champion once decided, or `None` while still in progress.
pub fn DoubleEliminationBracket::champion(
  self : DoubleEliminationBracket,
) -> String? {
  let gf = match self.grand_final() {
    Some(m) => m
    None => return None
  }
  let gf_winner = match gf.winner() {
    Some(w) => w
    None => return None
  }
  if !self.allow_reset {
    return Some(gf_winner)
  }
  match gf.home.team_name() {
    Some(wb_champ) =>
      if gf_winner == wb_champ {
        Some(wb_champ)
      } else {
        match self.grand_final_reset() {
          Some(reset) => reset.winner()
          None => None
        }
      }
    None => None
  }
}

///|
/// Return the tournament runner-up once decided, or `None` while still in progress.
pub fn DoubleEliminationBracket::runner_up(
  self : DoubleEliminationBracket,
) -> String? {
  let gf = match self.grand_final() {
    Some(m) => m
    None => return None
  }
  let gf_winner = match gf.winner() {
    Some(w) => w
    None => return None
  }
  if !self.allow_reset {
    return gf.loser()
  }
  match gf.home.team_name() {
    Some(wb_champ) =>
      if gf_winner == wb_champ {
        gf.loser()
      } else {
        match self.grand_final_reset() {
          Some(reset) => reset.loser()
          None => None
        }
      }
    None => None
  }
}

///|
/// Return the 3rd-place finisher (loser of Losers Final) once decided.
/// Returns `None` for 2-team brackets or while Losers Final is pending.
pub fn DoubleEliminationBracket::third_place(
  self : DoubleEliminationBracket,
) -> String? {
  if self.lb_rounds <= 0 {
    return None
  }
  let lf = self.matches_in_round(Losers, self.lb_rounds)
  if lf.is_empty() {
    None
  } else {
    lf[0].loser()
  }
}

///|
/// Return true once the tournament champion is decided.
pub fn DoubleEliminationBracket::is_complete(
  self : DoubleEliminationBracket,
) -> Bool {
  match self.champion() {
    Some(_) => true
    None => false
  }
}

///|
fn find_de_match_index(
  matches : Array[DoubleElimMatch],
  match_id : Int32,
) -> Int32 {
  for i = 0; i < matches.length(); i = i + 1 {
    if matches[i].id == match_id {
      return i
    }
  }
  -1
}

///|
fn advance_double_elim_match(
  self : DoubleEliminationBracket,
  idx : Int32,
  updated_match : DoubleElimMatch,
  winner : String,
  loser : String,
) -> Result[DoubleEliminationBracket, LeagueError] {
  let new_matches : Array[DoubleElimMatch] = []
  for i = 0; i < self.matches.length(); i = i + 1 {
    new_matches.push(self.matches[i])
  }
  new_matches[idx] = updated_match

  match updated_match.side {
    Winners | Losers => {
      match updated_match.winner_next_match_id {
        Some(nid) =>
          match
            de_set_slot(
              new_matches,
              nid,
              updated_match.winner_next_is_home,
              BracketSlot::Team(winner),
            ) {
            Ok(_) => ()
            Err(err) => return Err(err)
          }
        None => ()
      }
      match updated_match.loser_next_match_id {
        Some(nid) =>
          match
            de_set_slot(
              new_matches,
              nid,
              updated_match.loser_next_is_home,
              BracketSlot::Team(loser),
            ) {
            Ok(_) => ()
            Err(err) => return Err(err)
          }
        None => ()
      }
      match propagate_double_elim_byes(new_matches) {
        Ok(_) => ()
        Err(err) => return Err(err)
      }
    }
    GrandFinal =>
      if self.allow_reset {
        let reset_idx = new_matches.length() - 1
        if reset_idx >= 0 && new_matches[reset_idx].side == GrandFinalReset {
          let reset_node = new_matches[reset_idx]
          if reset_node.is_decided() {
            return Err(MatchAlreadyDecided(reset_node.id))
          }
          match updated_match.home.team_name() {
            Some(wb_champ) =>
              if winner == wb_champ {
                // Undefeated WB Champion won GF: Reset is not needed.
                new_matches[reset_idx] = {
                  ..reset_node,
                  status: DoubleElimStatus::NotNeeded,
                }
              } else {
                // LB Champion won GF: trigger Bracket Reset!
                new_matches[reset_idx] = {
                  ..reset_node,
                  home: updated_match.home,
                  away: updated_match.away,
                }
              }
            None => ()
          }
        }
      }
    GrandFinalReset => ()
  }

  Ok({ ..self, matches: new_matches, })
}

///|
/// Record a validated normal-play BO(2k-1) result on double-elimination match
/// `match_id`, immutably advancing both winner and loser (and cascading any
/// downstream `Bye` / `DoubleBye` nodes or Grand Final Reset transition).
pub fn DoubleEliminationBracket::record_result(
  self : DoubleEliminationBracket,
  match_id : Int32,
  home_score : Int32,
  away_score : Int32,
) -> Result[DoubleEliminationBracket, LeagueError] {
  let idx = find_de_match_index(self.matches, match_id)
  if idx < 0 {
    return Err(UnknownMatchId(match_id))
  }
  let m = self.matches[idx]
  if m.is_decided() {
    return Err(MatchAlreadyDecided(match_id))
  }
  let (home, away) = match (m.home, m.away) {
    (Team(h), Team(a)) => (h, a)
    _ => return Err(BracketMatchNotReady(match_id))
  }
  match validate_score(m.format, home_score, away_score) {
    Err(err) => Err(err)
    Ok(_) => {
      let (winner, loser) = if home_score > away_score {
        (home, away)
      } else {
        (away, home)
      }
      let updated = {
        ..m,
        status: DoubleElimStatus::Completed(home_score, away_score),
      }
      advance_double_elim_match(self, idx, updated, winner, loser)
    }
  }
}

///|
/// Record a forfeit (walkover) on double-elimination match `match_id`,
/// immutably advancing `winner_name` and dropping the forfeiting side while
/// preserving distinct `Forfeit` status.
pub fn DoubleEliminationBracket::record_forfeit(
  self : DoubleEliminationBracket,
  match_id : Int32,
  winner_name : String,
) -> Result[DoubleEliminationBracket, LeagueError] {
  let idx = find_de_match_index(self.matches, match_id)
  if idx < 0 {
    return Err(UnknownMatchId(match_id))
  }
  let m = self.matches[idx]
  if m.is_decided() {
    return Err(MatchAlreadyDecided(match_id))
  }
  let (home, away) = match (m.home, m.away) {
    (Team(h), Team(a)) => (h, a)
    _ => return Err(BracketMatchNotReady(match_id))
  }
  if m.format.best_of < 1 || m.format.best_of % 2 == 0 {
    return Err(InvalidBestOf(m.format.best_of))
  }
  let trimmed = winner_name.trim().to_owned()
  let wins_needed = m.format.wins_needed()
  let (updated_status, loser) = if trimmed == home {
    (DoubleElimStatus::Forfeit(home, wins_needed, 0), away)
  } else if trimmed == away {
    (DoubleElimStatus::Forfeit(away, 0, wins_needed), home)
  } else {
    return Err(UnknownTeamInMatch(trimmed))
  }
  let updated = { ..m, status: updated_status, }
  advance_double_elim_match(self, idx, updated, trimmed, loser)
}

///|
fn de_clear_slot(
  matches : Array[DoubleElimMatch],
  root_match_id : Int32,
  target_id : Int32,
  is_home : Bool,
) -> Result[Unit, LeagueError] {
  let idx = find_de_match_index(matches, target_id)
  if idx < 0 {
    return Err(UnknownMatchId(target_id))
  }
  let target = matches[idx]
  match target.status {
    Completed(_, _) | Forfeit(_, _, _) =>
      Err(DownstreamMatchDecided(root_match_id, target_id))
    DoubleBye | NotNeeded => Err(MatchNotResettable(target_id))
    Pending => {
      matches[idx] = if is_home {
        { ..target, home: BracketSlot::Waiting, }
      } else {
        { ..target, away: BracketSlot::Waiting, }
      }
      Ok(())
    }
    Bye(_) => {
      // A downstream Bye node auto-advanced the team that our upstream match
      // delivered into this slot (against a structural Bye in the other slot).
      // Recursively clear its cascaded advancement before reverting this node
      // back to Pending with the upstream slot restored to Waiting.
      match target.winner_next_match_id {
        Some(nid) =>
          match
            de_clear_slot(
              matches,
              root_match_id,
              nid,
              target.winner_next_is_home,
            ) {
            Ok(_) => ()
            Err(err) => return Err(err)
          }
        None => ()
      }
      let cur = matches[idx]
      matches[idx] = if is_home {
        {
          ..cur,
          home: BracketSlot::Waiting,
          status: DoubleElimStatus::Pending,
        }
      } else {
        {
          ..cur,
          away: BracketSlot::Waiting,
          status: DoubleElimStatus::Pending,
        }
      }
      Ok(())
    }
  }
}

///|
/// Safely revert a decided (`Completed` or `Forfeit`) double-elimination match
/// `match_id` back to `Pending`, rolling back both winner and loser placements,
/// any downstream auto-resolved `Bye` cascades, and any `GrandFinalReset`
/// activation or `NotNeeded` transition.
///
/// Safety guarantees:
/// - Rejects unknown `match_id` (`UnknownMatchId`)
/// - Rejects `Pending` matches (`MatchNotDecided`)
/// - Rejects automatic `Bye`, `DoubleBye`, and `NotNeeded` nodes (`MatchNotResettable`)
/// - Rejects resetting if any played/forfeited downstream match (including across
///   a cascaded LB `Bye` node or a decided `GrandFinalReset`) depends on this
///   match (`DownstreamMatchDecided`)
pub fn DoubleEliminationBracket::reset_match(
  self : DoubleEliminationBracket,
  match_id : Int32,
) -> Result[DoubleEliminationBracket, LeagueError] {
  let idx = find_de_match_index(self.matches, match_id)
  if idx < 0 {
    return Err(UnknownMatchId(match_id))
  }
  let m = self.matches[idx]
  match m.status {
    Pending => return Err(MatchNotDecided(match_id))
    Bye(_) | DoubleBye | NotNeeded => return Err(MatchNotResettable(match_id))
    Completed(_, _) | Forfeit(_, _, _) => ()
  }

  let new_matches : Array[DoubleElimMatch] = []
  for i = 0; i < self.matches.length(); i = i + 1 {
    new_matches.push(self.matches[i])
  }

  match m.side {
    Winners | Losers => {
      match m.winner_next_match_id {
        Some(nid) =>
          match
            de_clear_slot(new_matches, match_id, nid, m.winner_next_is_home) {
            Ok(_) => ()
            Err(err) => return Err(err)
          }
        None => ()
      }
      match m.loser_next_match_id {
        Some(nid) =>
          match
            de_clear_slot(new_matches, match_id, nid, m.loser_next_is_home) {
            Ok(_) => ()
            Err(err) => return Err(err)
          }
        None => ()
      }
    }
    GrandFinal =>
      if self.allow_reset {
        let reset_idx = new_matches.length() - 1
        if reset_idx >= 0 && new_matches[reset_idx].side == GrandFinalReset {
          let reset_node = new_matches[reset_idx]
          match reset_node.status {
            Completed(_, _) | Forfeit(_, _, _) =>
              return Err(DownstreamMatchDecided(match_id, reset_node.id))
            Pending | NotNeeded =>
              new_matches[reset_idx] = {
                ..reset_node,
                home: BracketSlot::Waiting,
                away: BracketSlot::Waiting,
                status: DoubleElimStatus::Pending,
              }
            Bye(_) | DoubleBye => return Err(MatchNotResettable(reset_node.id))
          }
        }
      }
    GrandFinalReset => ()
  }

  new_matches[idx] = { ..m, status: DoubleElimStatus::Pending, }
  Ok({ ..self, matches: new_matches, })
}

///|
/// Atomically replace the score of decided double-elimination match `match_id`
/// and re-propagate winner, loser, `Bye` cascades, and Grand Final Reset state.
pub fn DoubleEliminationBracket::correct_result(
  self : DoubleEliminationBracket,
  match_id : Int32,
  home_score : Int32,
  away_score : Int32,
) -> Result[DoubleEliminationBracket, LeagueError] {
  match self.reset_match(match_id) {
    Err(err) => Err(err)
    Ok(reset) => reset.record_result(match_id, home_score, away_score)
  }
}

///|
/// Atomically replace the result of decided double-elimination match `match_id`
/// with a forfeit and re-propagate winner, loser, and downstream bracket state.
pub fn DoubleEliminationBracket::correct_forfeit(
  self : DoubleEliminationBracket,
  match_id : Int32,
  winner_name : String,
) -> Result[DoubleEliminationBracket, LeagueError] {
  match self.reset_match(match_id) {
    Err(err) => Err(err)
    Ok(reset) => reset.record_forfeit(match_id, winner_name)
  }
}
