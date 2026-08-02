# 5. Architecture Overview

This section defines the layering, module map, and data flow that every
subsequent section plugs into. Its central idea: **a small engine-agnostic
core mutates a single authoritative game state through data-defined effects;
Godot nodes only present that state and forward player intent.**

## 5.1 Layer model

Four layers, with strict one-way dependencies (a layer may only depend on
layers above it in this table):

| Layer | Name | Contents | Godot coupling |
|-------|------|----------|----------------|
| L0 | **Content Data** | Room, object, NPC, item, dialogue, quest, puzzle, trigger definitions; localization tables | None (pure data files) |
| L1 | **Core Domain** | `GameState`, interaction resolver, effect interpreter, dialogue engine, puzzle engine, quest engine, condition evaluator | None (plain `RefCounted` GDScript; headless-testable) |
| L2 | **Services** | Autoload singletons bridging core to the running game: `ContentDB`, `GameStateService`, `EventBus`, `SceneManager`, `DialogueService`, `AudioService`, `SaveService`, `LocalizationHelper` | Godot runtime, no scene-tree node logic |
| L3 | **Presentation** | Room views, actor views, hotspot nodes, walk system, UI (cursor, verbs, inventory, dialogue), animation/sound playback | Full Godot scene tree |

**Dependency rules (enforced by review and by tests where possible):**

- L1 never references nodes, the scene tree, or any `Node`-derived class.
- L3 never mutates game state directly; it calls services (L2), which call
  core (L1).
- Communication back down to L3 happens **only** via events on the
  `EventBus` — presentation subscribes; core and services never hold
  references to presentation nodes.
- L0 is inert: data never contains code, only declarative structures
  (conditions and effects are data interpreted by L1 — see 5.4).

## 5.2 Module map

| Module | Layer | Responsibility (single sentence) |
|--------|-------|----------------------------------|
| `ContentDB` | L2 | Loads, schema-validates, and indexes all L0 content by ID at startup; read-only afterwards. |
| `GameState` | L1 | Owns all mutable gameplay state (Section 7); pure data + mutation methods; fully serializable. |
| `GameStateService` | L2 | Holds the live `GameState` instance; exposes queries/mutations; emits state-change events. |
| `ConditionEvaluator` | L1 | Evaluates declarative condition expressions (Section 9) against `GameState`. |
| `EffectInterpreter` | L1 | Executes declarative effect operations (Section 8) — the only code path that mutates `GameState`. |
| `InteractionResolver` | L1 | Given (verb, target[, item]) + state, selects the interaction rule to run (Section 11). |
| `DialogueEngine` | L1 | Walks dialogue trees, filters options by condition, yields lines/choices/effects (Section 14). |
| `PuzzleEngine` | L1 | Tracks puzzle step state and evaluates step completion (Section 16). |
| `QuestEngine` | L1 | Advances quest stages in response to events (Section 17). |
| `EventBus` | L2 | Typed publish/subscribe hub for all game events (Section 8). |
| `SceneManager` | L2 | Loads/unloads Rooms, handles transitions, spawns actors at entry points (Sections 10, 12). |
| `DialogueService` | L2 | Runs a `DialogueEngine` session and coordinates with UI and actors. |
| `AudioService` | L2 | Plays music/ambient/SFX by sound ID on the proper bus. |
| `SaveService` | L2 | Serializes/deserializes `GameState` (+ metadata) to disk (Section 19). |
| `LocalizationHelper` | L2 | Thin wrapper over `TranslationServer`: key → Spanish text, with missing-key reporting. |
| `RoomView`, `ActorView`, `HotspotNode`, UI scenes | L3 | Render state, play animations, capture input, forward intents (Sections 10–12, 18). |

## 5.3 The intent → effect data flow

Every gameplay change follows one canonical pipeline. There are no side
channels: dialogue choices, puzzle completions, triggers, and scripted
events all flow through the same effect interpreter.

```mermaid
flowchart LR
    A[Player input\nL3] -->|intent: verb + target + item| B[InteractionResolver\nL1]
    B -->|matched rule| C{Conditions pass?\nConditionEvaluator}
    C -->|no| D[Blocked-interaction\nresponse rule]
    C -->|yes| E[Effect list\nfrom content data L0]
    D --> E
    E --> F[EffectInterpreter\nL1]
    F -->|mutations| G[(GameState\nL1)]
    F -->|events| H[EventBus\nL2]
    H --> I[Presentation reacts\nL3: anims, sounds, UI, room changes]
    H --> J[QuestEngine / PuzzleEngine / triggers\nmay enqueue further effects]
    J --> F
```

Key properties:

1. **Intents, not actions.** L3 sends *what the player wants* («usar llave
   inglesa en puerta»), never the outcome. Outcomes are decided by L1 from
   L0 data.
2. **Effects are data.** An interaction's consequences are a list of
   declarative operations (`set_flag`, `add_item`, `play_anim`,
   `change_room`, `start_dialogue`, `say_line`, …; full catalog in
   Section 8). Content authors compose effects; code only interprets them.
3. **Events close the loop.** Every mutation publishes an event; quests,
   puzzles, triggers, and presentation all react to events, never poll.
4. **Reentrancy is queued.** Effects triggered by events (e.g., quest
   advancement firing a scripted event) are appended to an effect queue and
   run in order — never recursively — so execution order is deterministic
   and loggable.

## 5.4 Why this shape scales

- **Hundreds of objects / dozens of NPCs:** all behavior lives in L0 data
  indexed by ID; adding content grows data files, not code.
- **Cutscenes and scripted events:** a cutscene is just a longer effect list
  (with `wait`, `move_actor`, `say_line` ops) run through the same queue —
  no new machinery (Section 8).
- **Save/load:** serialize `GameState`; everything else is derived
  (Section 19).
- **Multiplayer (speculative):** the intent → resolver → effects pipeline is
  a natural command stream; deterministic effects make state replication
  feasible without redesign.
- **Modding:** content is inert data validated by schema; a mod is more L0
  files (Section 32).

## 5.5 Startup sequence

1. `main.tscn` boots → services initialize in fixed order:
   `LocalizationHelper` → `ContentDB` (load + validate **all** content,
   abort with a precise error report on any violation) → `GameStateService`
   (new game state or empty) → remaining services.
2. Main menu (L3) offers «Nueva partida» / «Continuar» (if a save exists) /
   «Salir».
3. New game: `GameStateService` builds initial state from L0 defaults →
   `SceneManager` loads the starting Room at its default entry point →
   gameplay loop begins.

## 5.6 Error-handling philosophy

- **Content errors** (bad ID reference, schema violation, missing
  localization key): fatal at startup / CI, with file + ID + field in the
  message. Never discovered mid-play.
- **Runtime logic errors** (e.g., an effect targeting a despawned actor):
  logged loudly with full context, effect skipped, game continues — a comedy
  adventure must degrade gracefully, not crash.
- **Missing-content fallbacks** (e.g., no flavor line for a verb): resolved
  by the default-response system (Section 11), which is itself content.

## 5.7 Extensibility analysis

- **Demo requirements:** the pipeline above, exercised end-to-end by one
  quest, one puzzle, 2–3 Rooms.
- **Future requirements:** cutscenes, achievements, multiple endings,
  schedules, modding, more languages — each maps to a listed extension point
  (new effect ops, new event subscribers, more L0 data).
- **How the architecture supports expansion:** strict layering + single
  effect pipeline means new features are new *interpreters of existing
  events* or new *effect ops*, both additive.
- **Known limitations:** the effect-op catalog is a controlled vocabulary —
  novel mechanics (e.g., a sliding-tile minigame) need a new op or an
  embedded sub-scene, which is a code change by design (kept deliberate).
- **Potential improvements:** an in-editor content browser over `ContentDB`;
  an effect-trace debugger UI replaying the effect queue log.
