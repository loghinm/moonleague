import type * as MoonBit from "./moonbit.d.ts";

export function advance_stage_json(kind: MoonBit.String,
                                   state_json: MoonBit.String,
                                   action: MoonBit.String,
                                   theme: MoonBit.String,
                                   title: MoonBit.String): MoonBit.String;

export function record_forfeit_json(kind: MoonBit.String,
                                    state_json: MoonBit.String,
                                    match_id: MoonBit.Int,
                                    forfeiting_team: MoonBit.String,
                                    group_index: MoonBit.Int,
                                    stage: MoonBit.String,
                                    theme: MoonBit.String,
                                    title: MoonBit.String): MoonBit.String;

export function record_result_json(kind: MoonBit.String,
                                   state_json: MoonBit.String,
                                   match_id: MoonBit.Int,
                                   home_score: MoonBit.Int,
                                   away_score: MoonBit.Int,
                                   group_index: MoonBit.Int,
                                   stage: MoonBit.String,
                                   theme: MoonBit.String,
                                   title: MoonBit.String): MoonBit.String;

export function inspect_tournament_json(kind: MoonBit.String,
                                        state_json: MoonBit.String,
                                        theme: MoonBit.String,
                                        title: MoonBit.String): MoonBit.String;

export function create_tournament_json(request_json: MoonBit.String): MoonBit.String;

export function load_preset_json(preset_id: MoonBit.String,
                                 theme: MoonBit.String): MoonBit.String;

export function list_presets_json(): MoonBit.String;

export function schema_version(): MoonBit.Int;

export function engine_version(): MoonBit.String;
