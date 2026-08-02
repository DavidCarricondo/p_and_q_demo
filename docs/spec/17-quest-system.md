# 17. Quest System

Quests are the narrative spine: named goals with ordered **stages**,
advanced explicitly by effects and surfaced diegetically (Pillar 4 — the
world tells you where you are; a journal UI is future work). Where puzzles
track *how* the player solves something, quests track *why* and *what's
next*.

## 17.1 Quest definition schema

```jsonc
{
  "id": "quest_find_friend",
  "name_key": "quest_find_friend.name",            // → "¿Dónde está Marcos?" (future journal; unused by demo UI)
  "description_key": "quest_find_friend.desc",

  "stages": [                                      // declaration order = canonical progression order
    {
      "id": "reach_bar",
      "_note": "Intro: get to the bar entrance.",
      "summary_key": "quest_find_friend.reach_bar.summary",
      "on_enter": []
    },
    {
      "id": "get_inside",
      "summary_key": "quest_find_friend.get_inside.summary",
      "on_enter": [ { "op": "start_puzzle", "puzzle_id": "puzzle_enter_bar" } ]
    },
    {
      "id": "find_friend_inside",
      "summary_key": "quest_find_friend.find_friend_inside.summary",
      "on_enter": []
    },
    {
      "id": "completed",
      "terminal": true,
      "summary_key": "quest_find_friend.completed.summary",
      "on_enter": [ { "op": "run_sequence", "sequence_id": "seq_demo_finale" } ]
    }
  ],

  "allow_skips": false                              // true → stages may be jumped forward (branching quests)
}
```

## 17.2 Engine semantics (binding)

1. **Start:** `start_quest` (alias: `set_quest_stage` to the first stage)
   → entry appears in `GameState.quests`, `quest_started` event, first
   stage's `on_enter` effects run.
2. **Advance:** only via `set_quest_stage` effects (from dialogue options,
   triggers, `puzzle.on_solved`, sequences). The `QuestEngine` validates
   the transition: with `allow_skips: false`, only the next stage in
   declaration order is legal (illegal transitions log + skip — content
   bug, not crash); with `allow_skips: true`, any *forward* stage is legal
   (branching quests converge by skipping unused stages).
   Backward transitions are never legal (monotonic, like puzzle steps).
3. On advance: `quest_stage_changed` event, new stage's `on_enter` effects.
   Entering a `terminal: true` stage additionally emits `quest_completed`.
4. **Multiple concurrent quests** are supported by construction (the state
   is a map). Side quests are just more quest files.
5. Quest *facts* (who told you what) belong in flags/entity vars — quest
   `vars` (Section 7.2) hold quest-scoped bookkeeping like `hints_given`.

## 17.3 Diegetic surfacing rules (authoring guidance)

- Every stage's `summary_key` is written as the PC's own words («Tengo que
  entrar como sea.») — reusable later by a journal UI, usable today by the
  `look`-at-self rule («Mirar» on the PC yields the current stage summary:
  a standing convention wired as an interaction rule on `pc_player`).
- Stage transitions SHOULD be accompanied by an audible/visible beat
  authored in `on_enter` (a line, a sting) — silent progress violates
  Pillar 4.

## 17.4 Extensibility analysis

- **Demo requirements:** the single quest above (final content in Part V)
  exercising start, three advances, puzzle chaining, and terminal
  completion with a finale sequence.
- **Future requirements:** many concurrent main/side quests, branching
  quest lines, a journal UI, achievements tied to quest events, multiple
  endings (terminal stage per ending).
- **How the architecture supports expansion:** quests are data; the engine
  is a validated stage walker. A journal is a pure subscriber rendering
  `summary_key`s; endings are alternative terminal stages selected by
  whatever effects the narrative authors; achievements subscribe to
  `quest_completed`.
- **Known limitations:** stages are linear-with-skips, not a graph — a
  quest needing true parallel sub-goals models them as a puzzle (the DAG
  lives there) or as sibling quests; no failure stages (no failable quests
  in this design philosophy, Section 2.3).
- **Potential improvements:** journal UI; per-stage optional
  `expires_with` cleanup effects; quest-line grouping metadata for a
  future chapter select.
