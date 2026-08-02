# Appendix B — Consolidated Data Schema Reference

Normative quick reference for validators and authors (9.5). Types:
`str`, `int`, `float`, `bool`, `arr[T]`, `obj`, `cond` (D-007 tree),
`fx` (effect list, 8.3), `key` (localization key, must exist in `es.csv`),
`id:<prefix>` (must exist in corpus). ● = required.

## B.1 `game.json`
| Field | Type | Notes |
|-------|------|-------|
| `starting_room` ● | `id:room_` | |
| `starting_entry` ● | `str` | entry in that room |
| `starting_inventory` | `arr[id:item_]` | default `[]` |
| `initial_flags` | `obj` | flag → value |
| `initial_quest` | `obj` | `{quest_id, stage}` |
| `pinned_locale` ● | `str` | `"es"` |

## B.2 Room (`data/rooms/`, Section 10.1)
| Field | Type | Notes |
|-------|------|-------|
| `id` ●, `display_name_key` ●, `background` ●, `size` ● | | `size: arr[int][2]` |
| `walkable` ● | `obj` | `polygons ● arr[poly]`, `holes arr[poly]`; `poly = arr[arr[float][2]]` |
| `depth_scale` | `obj` | `y_top, scale_top, y_bottom, scale_bottom`; default flat 1.0 |
| `entries` ● | `arr[obj]` | `id ●, position ●, facing ●` |
| `exits` | `arr[obj]` | `id ●, polygon ●, target_room ●, target_entry ●, cursor, conditions, blocked_text_key` |
| `placements` | `arr[obj]` | `entity_id ●, position ●, facing, walk_to` |
| `hotspots` | `arr[obj]` | `id ●(hs_), display_name_key ●, polygon ●, interactions ●, walk_to, priority` |
| `regions` | `arr[obj]` | `id ●(rg_), polygon ●` |
| `markers` | `arr[obj]` | `id ●(mk_), position ●` |
| `audio` | `obj` | `music, ambient` (`id:` or `null`) |
| `on_first_enter`, `on_enter`, `on_exit` | `fx` | sugar → triggers (10.1) |

## B.3 Entity common (objects `obj_`, shared by actors)
| Field | Type | Notes |
|-------|------|-------|
| `id` ●, `display_name_key` ● | | |
| `initial_state` ● | `str` | must be in `states` |
| `states` ● | `obj` | state → `{sprite/sprite_anim, examine_key, interaction_set, default_verb, on_enter_effects, on_exit_effects, nav_hole}` |
| `capabilities` | `obj` | `portable{grants_item_id ●}`, `openable{starts_locked, unlocked_by}`, `pushable`, `container{items}`, `talkable{dialogue_id}` (6.5) |
| `interactions` | `obj` | set name → verb → rule; `"*"` fallback set (11.3) |
| `default_verb` | `str` | fallback `look` |
| `priority` | `int` | hotspot pick tiebreak (11.4) |

**Interaction rule:** `{conditions: cond, effects ●: fx, blocked: {effects: fx}, pc_anim: str}`;
`use_item`: map `id:item_ → rule`.

## B.4 Actor (`pc_`, `npc_`; extends B.3)
| Field | Type | Notes |
|-------|------|-------|
| `walk_speed` ● | `float` | px/s at scale 1 |
| `facings` ● | `arr[str]` | of `left,right,up,down` |
| `animations` ● | `obj` | `idle_*`/`walk_*` per facing ●; `talk_*` for speakers; `interact`; `mirror_left_right: bool` |
| `portrait`, `text_color` | | subtitle color hex (18.3) |
| NPC only: `dialogues` ● | `arr[obj]` | `{conditions, dialogue_id ●}` ordered; last entry unconditional (lint) |
| NPC only: `relationships`, `inventory`, `schedule` | | `schedule` must be `[]` in demo (15.6) |

## B.5 Item (`data/items/`, Section 13.1)
`id ●, display_name_key ●, icon ●, examine_key ●, droppable (false),
world_object (id:obj_|null), use_alone (rule), use_on (map id → rule),
combine (map id:item_ → {result ●: id:item_, effects})` — combine
registered on one side only (lint).

## B.6 Dialogue (`data/dialogues/`, Section 14.1)
| Field | Type | Notes |
|-------|------|-------|
| `id` ●, `start` ● | | `start`: node id **or** `arr[{conditions, node ●}]` |
| `nodes` ● | `obj` | node id → node |

**Node:** `type ● ∈ {line, choice, branch}`.
`line`: `speaker ●` (any placed entity — 21.7), `text_key` (implied
`dlg.node` if omitted), `variants`, `auto`, `duration_sec`, `effects`,
`next ●` (node id | `"@end"`) or `next_dialogue`.
`choice`: `options ● arr[{id ●, text_key, conditions, once, effects, next ●}]`
(≥1 always-available option — lint).
`branch`: `cases ● arr[{conditions, next ●}]` (last case unconditional — lint).

## B.7 Quest (Section 17.1)
`id ●, name_key ●, description_key, stages ● arr[{id ●, summary_key ●,
on_enter: fx, terminal: bool, _note}], allow_skips (false)`.

## B.8 Puzzle (Section 16.1)
`id ●, steps ● obj{step id → {depends_on ● arr[str], done_when: cond,
clue_refs ● arr[key] (non-empty — lint), on_done: fx, _note}},
solved_when ●: cond, on_solved: fx`.

## B.9 Trigger (Section 8.5)
`id ●(trg_), on ● {event ● (catalog 8.2), match: obj}, conditions,
effects ●: fx, fire_limit (1|int|"unlimited"), enabled (true)`.

## B.10 Sequence (Section 8.7)
`id ●(seq_), locks_input (true), skippable (true), effects ●: fx`.

## B.11 Audio registry & defaults
`audio_registry.json`: sound id (`sfx_/music_/amb_`) → `{path ●, bus ●,
loop}`. `default_responses.json`: verb (11.1) + `blocked` + `unreachable`
→ `{text_key ●, variants}`.

## B.12 Condition leaves (9.3 + 15.4)
`flag / has_item / entity_state / entity_var / in_room / quest_stage /
puzzle_step / node_visits / attempts` with operators
`is, gt, gte, lt, lte, contains`; composites `all, any, not`.

## B.13 Effect ops
The op catalog of Section 8.3 is normative, including `start_puzzle` and
the 21.7 amendment (`say_line.speaker_id`: any placed entity).

## B.14 Save file (Section 19.1)
`{meta_save{slot, timestamp_iso, playtime_sec, room_display_name,
schema_version, content_version, game_version}, state: <GameState 7.2>}`.
