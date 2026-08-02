# 16. Puzzle Framework

A puzzle is a named goal decomposed into **steps** forming a dependency
graph. The framework tracks progress, evaluates completion, and reports
events; it never implements puzzle *content* — steps are completed by the
same flags, states, and items everything else uses. The demo ships one
puzzle; the framework is built for many, interlinked, branching ones.

## 16.1 Puzzle definition schema

```jsonc
{
  "id": "puzzle_enter_bar",
  "_note": "Get inside the apparently-closed bar.",

  "steps": {
    "learn_password": {
      "_note": "Find out there IS a password (flyer / overheard chatter).",
      "depends_on": [],                        // no prerequisites → starts active
      "done_when": [ { "flag": "street.knows_password", "is": true } ],
      "clue_refs": [ "obj_flyer_stack.look", "dlg_drunk.intro" ],   // REQUIRED, non-empty (Pillar 3)
      "on_done": [ { "op": "say_line", "speaker_id": "pc_player",
                     "text_key": "puzzle_enter_bar.learn_password.done" } ]
    },
    "distract_bouncer": {
      "depends_on": [],
      "done_when": [ { "entity_state": "npc_bouncer", "is": "distracted" } ],
      "clue_refs": [ "npc_bouncer.look.guarding" ],
      "on_done": []
    },
    "open_door": {
      "depends_on": ["learn_password", "distract_bouncer"],   // parallel prerequisites (AND)
      "done_when": [ { "entity_state": "obj_bar_door", "is": "open" } ],
      "clue_refs": [ "obj_bar_door.look.closed" ],
      "on_done": []
    }
  },

  "solved_when": [ { "puzzle_step": ["puzzle_enter_bar", "open_door"], "is": "done" } ],
  "on_solved": [ { "op": "set_quest_stage", "quest_id": "quest_find_friend",
                   "stage": "find_friend_inside" } ]
}
```

## 16.2 Step lifecycle & engine semantics (binding)

Step statuses: `inactive` → `active` → `done` (stored in
`GameState.puzzles`, Section 7.2).

1. **Activation.** A step is `active` when all `depends_on` steps are
   `done` (empty list → active from puzzle start). Puzzles themselves
   start tracking at first reference: either an explicit
   `set_puzzle_step` effect or the quest/trigger that introduces them
   runs `start_puzzle` — a convenience op alias for activating root steps.
2. **Completion — two paths, usable together:**
   - *Declarative:* `done_when` condition trees are re-evaluated by the
     `PuzzleEngine` whenever a relevant event fires (the engine extracts
     the referenced flags/entities/items at load and subscribes narrowly —
     no per-frame polling).
   - *Imperative:* an explicit `set_puzzle_step` effect (for steps whose
     completion is a scripted moment rather than a state predicate).
3. On step completion: status → `done`, `puzzle_step_changed` event,
   `on_done` effects enqueued, dependent steps activate (their own
   `puzzle_step_changed` events fire).
4. When `solved_when` passes: `puzzle_solved` event + `on_solved` effects,
   exactly once (latched in state).
5. **Steps never regress** in v1: `done` is final (no un-solving; keeps
   save states monotonic and honest). Regressable puzzles would need an
   explicit future `revocable: true` design — roadmap.

## 16.3 Expressing the required puzzle topologies

| Topology | Expression |
|----------|-----------|
| **Multi-step** | linear `depends_on` chains |
| **Parallel** | multiple root steps / shared dependents (AND-join via `depends_on`) |
| **Conditional** | `done_when` trees; steps gated on flags from other systems |
| **Branching (alternative solutions)** | `solved_when` over step combinations, e.g. `{ "any": [ {step A done}, {step B done} ] }` — solve by either path; unused-path steps simply stay unfinished |
| **Cross-puzzle links** | `done_when`/`solved_when` may reference *other* puzzles' steps (`puzzle_step` leaf is global) — global puzzle state is one namespace |

## 16.4 Honesty enforcement (Pillar 3)

- `clue_refs` is a REQUIRED non-empty list per step, naming localization
  keys (examine lines, dialogue nodes) that foreshadow the step. The
  validator checks the keys exist; the lint report lists each step with
  its clues for design review. This is metadata — it drives no runtime
  behavior, but it makes "where's the clue?" a mechanical question.
- Recommended authoring bar (checked in review, not code): ≥2 independent
  clues for any step gating main-quest progress.

## 16.5 Extensibility analysis

- **Demo requirements:** `puzzle_enter_bar` (final design in Part V)
  exercising: two parallel roots, an AND-join, both completion paths
  (declarative + imperative), and `on_solved` chaining into the quest.
- **Future requirements:** dozens of concurrent puzzles, red herrings,
  alternative-solution scoring, hint systems.
- **How the architecture supports expansion:** puzzles are pure data over
  the universal condition grammar; the engine is a thin, generic DAG
  evaluator — content complexity never adds engine complexity. Hints can
  be generated from `clue_refs` + `attempts` counters without new data.
- **Known limitations:** no step regression (16.2.5); `done_when`
  subscription extraction requires conditions to reference concrete IDs
  (no wildcard conditions — acceptable: content is enumerable).
- **Potential improvements:** an auto-hint service (surface an unused
  `clue_ref` after N stuck-minutes — reads existing data); a puzzle-graph
  visualizer export; telemetry counters per step for difficulty tuning.
