# 8. Event & Scripting System

This section defines the game's nervous system (the **EventBus**) and its
scripting language (the **effect-op catalog**). Together they carry every
consequence in the game: object reactions, dialogue side effects, quest
advancement, timed events, scripted sequences, and — later — full cutscenes.

## 8.1 EventBus semantics

- **Typed events.** Every event has a name from the closed catalog (8.2) and
  a payload dictionary with a fixed, documented shape. Free-form ad-hoc
  events are forbidden — new event types are added to the catalog (and this
  section) explicitly.
- **Synchronous, ordered dispatch.** `EventBus.publish(event)` calls
  subscribers immediately, in subscription order. Subscribers MUST NOT
  mutate `GameState` directly; if a subscriber needs consequences, it
  **enqueues effects** (8.4) — this is what keeps ordering deterministic.
- **Subscription** is by event name, optionally filtered by payload fields
  (e.g., `room_entered` where `room_id == "room_street"`). Engine systems
  (QuestEngine, PuzzleEngine, TriggerSystem, presentation) subscribe at
  startup; content never subscribes directly — content uses triggers (8.5).
- **Logging.** Every published event and every executed effect is appended
  to a ring-buffer debug log (last N=500 entries), dumpable on error — the
  primary debugging tool for data-driven behavior.

## 8.2 Event catalog (binding)

| Event | Payload | Emitted by |
|-------|---------|-----------|
| `flag_changed` | `name, old, new` | EffectInterpreter |
| `entity_state_changed` | `entity_id, old, new` | EffectInterpreter |
| `entity_var_changed` | `entity_id, key, old, new` | EffectInterpreter |
| `entity_moved` | `entity_id, from_room, to_room` | EffectInterpreter |
| `item_added` | `item_id, source` (`world/combine/script`) | EffectInterpreter |
| `item_removed` | `item_id, reason` (`used/combined/dropped/script`) | EffectInterpreter |
| `items_combined` | `item_a, item_b, result_item` | EffectInterpreter |
| `interaction_performed` | `verb, target_id, item_id?` | InteractionResolver |
| `interaction_blocked` | `verb, target_id, item_id?, reason` | InteractionResolver |
| `room_entered` | `room_id, entry_id, first_time: bool` | SceneManager |
| `room_exited` | `room_id` | SceneManager |
| `dialogue_started` / `dialogue_ended` | `dialogue_id` | DialogueService |
| `dialogue_line_shown` | `dialogue_id, node_id, speaker_id` | DialogueService |
| `dialogue_choice_made` | `dialogue_id, node_id, option_id` | DialogueService |
| `quest_started` / `quest_completed` | `quest_id` | QuestEngine |
| `quest_stage_changed` | `quest_id, old_stage, new_stage` | QuestEngine |
| `puzzle_step_changed` | `puzzle_id, step_id, old, new` | PuzzleEngine |
| `puzzle_solved` | `puzzle_id` | PuzzleEngine |
| `timer_elapsed` | `timer_id` | TimerSystem |
| `sequence_started` / `sequence_ended` | `sequence_id, skipped: bool` | EffectInterpreter |
| `game_loaded` | `slot` | SaveService (presentation refresh hook) |

## 8.3 Effect-op catalog (binding)

Effects are the **only** write path into the game. An *effect list* is an
ordered array of ops. Ops are either **instant** or **blocking** (they hold
the list until something finishes — the queue, not the caller, waits).

### State ops (instant)

| Op | Params | Notes |
|----|--------|-------|
| `set_flag` | `name, value` | emits `flag_changed` |
| `inc_flag` | `name, by = 1` | numeric flags |
| `set_entity_state` | `entity_id, state` | emits `entity_state_changed`; runs the state's enter/exit effects |
| `set_entity_var` | `entity_id, key, value` | |
| `inc_entity_var` | `entity_id, key, by = 1` | |
| `move_entity` | `entity_id, room_id, position?` | `room_id: null` hides the entity |
| `add_item` | `item_id` | no-op with warning if already held |
| `remove_item` | `item_id` | |
| `set_quest_stage` | `quest_id, stage` | `start_quest`/`complete_quest` are conveniences over this |
| `set_puzzle_step` | `puzzle_id, step_id, status` | statuses: Section 16 |
| `start_puzzle` | `puzzle_id` | convenience: activates the puzzle's root steps (Section 16.2) |
| `enable_trigger` / `disable_trigger` | `trigger_id` | |
| `start_timer` | `timer_id, seconds` | persisted in `GameState.timers` |
| `cancel_timer` | `timer_id` | |

### Presentation & flow ops

| Op | Params | Blocking? |
|----|--------|-----------|
| `say_line` | `speaker_id, text_key` | ✔ (until line dismissed/skipped) |
| `play_anim` | `entity_id, anim, wait: bool = false` | ✔ if `wait` |
| `play_sfx` | `sfx_id` | ✘ |
| `play_music` / `stop_music` | `music_id? , fade_sec = 1.0` | ✘ |
| `set_ambient` | `amb_id?, fade_sec = 1.0` | ✘ |
| `move_actor` | `actor_id, marker_id \| position, wait: bool = true` | ✔ if `wait` (pathfinds like a player walk) |
| `face_actor` | `actor_id, direction \| target_id` | ✘ |
| `wait` | `seconds` | ✔ |
| `change_room` | `room_id, entry_id` | ✔ (until transition completes) |
| `start_dialogue` | `dialogue_id` | ✔ (until dialogue ends) |
| `run_sequence` | `sequence_id` | ✔ (inlines the sequence's list) |
| `show_text` | `text_key` (narrator/UI toast) | ✘ |

### Control ops

| Op | Params | Notes |
|----|--------|-------|
| `if` | `condition, then: [ops], else?: [ops]` | condition grammar: Section 9 |
| `random_one_of` | `lists: [[ops], …]` | uses the seeded RNG service (Section 2.1 §4) |

The catalog is a **controlled vocabulary**: adding an op is a code change +
a spec update here (deliberate, per Section 5.7). Unknown ops fail content
validation at startup.

## 8.4 Execution semantics (deterministic by construction)

1. Effect lists are executed by the `EffectInterpreter` **one at a time**
   from a FIFO queue; a running list executes its ops strictly in order.
2. Blocking ops suspend the list until their completion signal, then resume.
3. Events published mid-execution dispatch synchronously, but any effects
   enqueued by subscribers (quests, triggers) are **appended to the queue**
   — never nested — so cascades run in a flat, loggable order.
4. `if`/`run_sequence` inline their chosen ops immediately after the current
   op (depth-first within the current list) — a sequence is one atomic list.
5. Re-entrancy guard: the queue drains fully before player input produces a
   new intent (input is soft-locked while the queue is non-empty, except
   `skip`).

## 8.5 Triggers (content-defined subscriptions)

A **trigger** is the data-facing way to react to events — content never
touches the EventBus API. Definition shape (`trg_` prefix):

```jsonc
{
  "id": "trg_street_first_enter",
  "on": { "event": "room_entered", "match": { "room_id": "room_street", "first_time": true } },
  "conditions": [],                    // optional extra conditions (Section 9 grammar)
  "effects": [ { "op": "run_sequence", "sequence_id": "seq_intro_street" } ],
  "fire_limit": 1,                     // 1 | N | "unlimited"
  "enabled": true                      // initial; runtime toggle via effects
}
```

- Trigger runtime state (`fired` count, `disabled`) lives in
  `GameState.triggers` (Section 7).
- Triggers are global by definition but conventionally filtered by room via
  `match`; evaluation order among simultaneously-matching triggers is their
  declaration order in data (stable, documented, testable).
- **Walk-in triggers** (player enters a polygon region) are hotspot features
  of rooms (Section 10) that publish a `region_entered`-style event via the
  standard `interaction_performed` machinery — no special path.

## 8.6 Timed events

- `start_timer` persists `remaining_sec` in `GameState.timers`; the
  TimerSystem (part of `GameStateService`'s process tick) decrements it with
  injected delta time and publishes `timer_elapsed` when it hits zero.
- Timers survive save/load by construction (they're state) and pause
  automatically while the game is paused or a blocking dialogue runs
  (design default: timers tick only during free play — deviations need a
  per-timer `ticks_during` field later).
- Per Section 2.3, timers create *liveliness* (the bouncer comes back, music
  changes), never fail states.

## 8.7 Scripted sequences & future cutscenes

A **sequence** (`seq_` prefix) is a named, reusable effect list defined in
data, with two extra fields:

```jsonc
{
  "id": "seq_intro_street",
  "locks_input": true,
  "skippable": true,      // Esc fast-forwards: blocking ops complete instantly,
                          // instant ops still execute — end state is identical
  "effects": [
    { "op": "move_actor", "actor_id": "pc_player", "marker_id": "mk_street_center" },
    { "op": "say_line", "speaker_id": "pc_player", "text_key": "seq_intro_street.line1" },
    { "op": "play_sfx", "sfx_id": "sfx_muffled_music" }
  ]
}
```

The **skip invariant** is binding: skipping a sequence MUST leave
`GameState` byte-identical to playing it through (only presentation is
fast-forwarded). This single invariant is what makes future cinematic
cutscenes safe: a cutscene is a long sequence, nothing more.

## 8.8 Extensibility analysis

- **Demo requirements:** intro sequence, door/bouncer reactions, one timer,
  a handful of triggers; every op in the catalog gets used at least once by
  demo content or tests.
- **Future requirements:** cutscenes (sequences — done), achievements (an
  AchievementService subscribing to events; zero changes here), branching
  endings (triggers + `if` ops), schedules (TimerSystem + entity effects).
- **How the architecture supports expansion:** closed catalogs + flat queue
  = every new feature is either a new subscriber (reads events) or a new op
  (extends the vocabulary); neither disturbs existing content.
- **Known limitations:** no parallel effect tracks (two actors animating
  simultaneously requires `wait: false` choreography rather than true
  timelines); acceptable for demo-scale scenes, and a future `parallel` op
  can add tracks without breaking the queue model.
- **Potential improvements:** a `parallel` op with join semantics; an
  effect-trace visualizer over the ring-buffer log; conditional event
  subscriptions with debounce for schedule-driven NPCs.
