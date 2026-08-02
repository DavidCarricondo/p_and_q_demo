# 7. Game State Model

`GameState` is the single authoritative record of everything mutable in a
playthrough. If a fact can change during play and must survive a save/load,
it lives here — nowhere else. Nodes, services, and UI hold **no** gameplay
state of their own beyond transient presentation (a tween in flight, a
hovered hotspot).

## 7.1 Principles

1. **Single source of truth.** One `GameState` instance, owned by
   `GameStateService`.
2. **Minimal.** Only *diffs from authored defaults* are stored (see 7.3).
   Anything derivable from L0 content + this state is derived, not stored.
3. **Serializable at any frame boundary.** Plain data types only
   (`bool/int/float/String/Array/Dictionary`); no object references, no
   node paths. Save strategy: Section 19.
4. **Mutation is centralized.** Only the `EffectInterpreter` (L1) writes to
   `GameState`, and every write emits a corresponding event on the
   `EventBus`. All other code reads through typed query methods on
   `GameStateService`.
5. **Deterministic.** Identical state + identical intents ⇒ identical
   resulting state. No wall-clock reads inside mutations (timed events get
   time injected — Section 8).

## 7.2 State shape

Concrete field-by-field schema (serialization format finalized by D-006):

```jsonc
{
  "meta": {
    "schema_version": 1,          // integer; bumped on breaking shape changes (Section 19)
    "content_version": "demo",    // content revision the state was created with
    "playtime_sec": 0.0
  },

  "current_room_id": "room_street",

  // Sparse entity overlay (Section 6.3): an entry exists ONLY once an entity
  // deviates from its L0 defaults. Reads fall through to ContentDB defaults.
  "entities": {
    "obj_bar_door": { "state": "open" },
    "npc_bouncer":  { "state": "distracted", "vars": { "times_annoyed": 3 } },
    "pc_player":    { "room_id": "room_street", "position": [960, 830], "facing": "left" }
  },

  "inventory": ["item_flyer", "item_coin"],   // ordered list of item IDs (order = UI order)

  // Global flags: dotted namespace, snake_case, values bool | int | String.
  "flags": {
    "street.knows_password": true,
    "meta.intro_seen": true
  },

  "quests":  { "quest_find_friend": { "stage": "get_inside", "vars": {} } },   // Section 17
  "puzzles": { "puzzle_enter_bar": { "steps": { "learn_password": "done",
                                                 "distract_bouncer": "active" } } }, // Section 16

  "dialogue": {
    // Visit counters power conditional dialogue and escalating jokes (Pillar 2).
    "node_visits":   { "dlg_bouncer.intro": 2, "dlg_bouncer.ask_pass": 1 },
    "choices_taken": { "dlg_bouncer.intro.opt_joke": 1 }
  },

  "triggers": { "trg_street_first_enter": { "fired": 1, "disabled": true } },  // Section 8

  "timers": { "timer_bouncer_returns": { "remaining_sec": 12.5 } },            // Section 8.6

  "interactions": {
    // Attempt counters per (entity, verb) for sequential flavor-line variants.
    "attempts": { "obj_bar_door|open": 4 }
  }
}
```

Notes:

- **`entities` is sparse by design**: new content added in a patch simply has
  no overlay entry in old saves and takes its authored defaults — saves stay
  small and forward-tolerant.
- **`inventory` order matters** (stable UI ordering); item possession checks
  are membership tests. Multiples of an item are not supported (matches the
  singleton entity rule, Section 6.3).
- **All keys are IDs or dotted flag names** — English, `snake_case`,
  validated: writing a flag is open (flags are created on first write), but
  every *entity/quest/puzzle/dialogue/trigger* key MUST exist in `ContentDB`
  or the effect fails loudly (Section 5.6).

## 7.3 Flag policy — what goes where

Three scopes of mutable variables exist; authors choose the narrowest that
fits:

| Scope | Lives in | Use for | Example |
|-------|----------|---------|---------|
| **Entity var** | `entities.<id>.vars` | facts about one entity | `npc_bouncer.vars.times_annoyed` |
| **Quest var** | `quests.<id>.vars` | facts scoped to a quest's lifetime | `quest_find_friend.vars.hints_given` |
| **Global flag** | `flags` | cross-cutting facts several systems read | `street.knows_password` |

Rules for global flags:

- Dotted namespace `<domain>.<name>`; demo domains: `street`, `alley`,
  `bar`, `meta`. New domains are free but must be words, not abbreviations.
- Booleans default to `false` when absent; numeric flags to `0`. A condition
  reading an unset flag is therefore valid, never an error.
- Flags are *facts*, not commands: `bar.music_playing`, never
  `bar.play_music_now` (commands are effect ops, Section 8).

## 7.4 Query API (read side)

`GameStateService` exposes typed queries used by the `ConditionEvaluator`,
UI, and tests. Minimum set (names are binding):

```gdscript
get_entity_state(id: String) -> String          # overlay or L0 default
get_entity_var(id: String, key: String, default: Variant = null) -> Variant
get_entity_room(id: String) -> String           # "" if nowhere
has_item(item_id: String) -> bool
get_flag(name: String, default: Variant = false) -> Variant
get_quest_stage(quest_id: String) -> String     # "" if not started
get_puzzle_step(puzzle_id: String, step_id: String) -> String
get_node_visits(dialogue_node_id: String) -> int
get_attempts(entity_id: String, verb: String) -> int
```

The write side is **not** public API: it is the fixed catalog of effect ops
(Section 8) executed by the `EffectInterpreter`.

## 7.5 Lifecycle

- **New game:** `GameState.new_game()` produces the minimal state: `meta`,
  `current_room_id` = starting room (from L0 game config), empty overlays,
  starting inventory from L0 game config (may be empty).
- **During play:** mutations via effects only; every mutation emits its
  event (`flag_changed`, `entity_state_changed`, `item_added`, …;
  catalog in Section 8).
- **Save/load:** `to_dict()` / `from_dict()` round-trip the exact shape
  above; `schema_version` gates migrations (Section 19).
- **Reset/replay:** tests construct arbitrary states via `from_dict()` —
  this is the backbone of scripted end-to-end tests (Section 30).

## 7.6 Extensibility analysis

- **Demo requirements:** every field above is exercised by the demo loop —
  including `interactions.attempts` (escalating door-knocking jokes) and
  `dialogue.node_visits` (bouncer getting progressively less patient).
- **Future requirements:** multiple endings (global flags + quest stages
  already express them), achievements (a subscriber counting events — no
  state-shape change), NPC schedules (entity vars + a future `clock` field
  in `meta`), multiple save slots (Section 19 — state shape is
  slot-agnostic).
- **How the architecture supports expansion:** sparse overlays make content
  growth free; new subsystems add a new top-level key (e.g., `"schedules"`)
  plus a `schema_version` bump — additive, migratable.
- **Known limitations:** flag namespace is open — typos create new flags
  silently on write. Mitigation: conditions referencing flags that no
  effect ever writes are reported by a CI lint (Section 30); stricter
  declared-flag schemas are a potential improvement.
- **Potential improvements:** declared flag registry with types; a debug
  overlay showing live state diffs; state snapshots per room-transition for
  an "undo to room entry" accessibility feature.
