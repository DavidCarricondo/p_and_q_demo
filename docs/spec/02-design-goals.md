# 2. Design Goals, Non-Goals & Constraints

## 2.1 Design goals (ranked)

When goals conflict, the higher-ranked goal wins.

1. **Scalability of architecture.** Every system is designed for the full
   game's order of magnitude (dozens of scenes, dozens of NPCs, hundreds of
   objects and items, large dialogue trees), then exercised by tiny demo
   content. No demo-specific shortcuts; no code path that would need
   rewriting when content grows 100×.

2. **Data-driven content.** Scenes, objects, NPCs, items, dialogues, quests,
   puzzles, triggers, and interactions are defined in data files validated
   against explicit schemas (Section 9). Adding or changing content MUST NOT
   require engine-code changes. Code implements *systems*; data defines
   *content*.

3. **LLM-implementability and maintainability.** The project is built through
   AI-assisted coding. Therefore: text-based formats everywhere, explicit
   schemas, small single-responsibility modules, deterministic behavior,
   exhaustive naming conventions (Section 27), and no logic hidden in
   editor-only configuration that an LLM cannot read or diff.

4. **Testability and determinism.** Core systems run headless (no rendering)
   for tests. Game logic is deterministic given the same inputs and state;
   randomness, if ever used, flows through a seedable service. Full game
   state is serializable at any frame boundary (Sections 7, 19).

5. **Classic genre fidelity.** The game must *feel* like a classic point &
   click: verb-based interactions, inventory puzzles, dialogue trees,
   hand-crafted hotspots, and constant feedback. Genre conventions are only
   broken deliberately, never by accident of architecture.

6. **Comedy as a systemic feature.** «El Bar» is a comedy (D-003). The
   architecture treats humor as content: every blocked, absurd, or redundant
   interaction can resolve to a custom Spanish flavor line instead of a
   generic refusal. Default fallback lines exist, but the data model always
   allows a hand-written override per object × verb × state.

7. **Spanish-first, localization-ready.** All player-facing text lives behind
   string keys with Spanish as the authored language (Section 20). No
   player-visible string is ever embedded in code or in structural data
   fields.

## 2.2 Technical goals

- **Single source of truth.** One authoritative `GameState` (Section 7) owns
  all mutable gameplay state. Nodes and UI *render* state; they never own it.
- **Decoupling via events.** Systems communicate through a typed event bus
  (Section 8). A system may be added, removed, or tested in isolation without
  touching its peers.
- **Engine-agnostic core.** Game logic (state, rules, dialogue, puzzles,
  quests) is plain GDScript operating on plain data, isolated from Godot
  node/scene specifics behind thin adapters. This keeps the content model
  portable and headless-testable even though the presentation is pure Godot.
- **Everything addressable by stable ID.** Every scene, object, NPC, item,
  dialogue node, quest, puzzle, trigger, and sound has a unique, stable,
  human-readable English ID (Section 9). IDs are the universal currency of
  data files, save files, events, and tests.
- **Fail loudly at load, never at play.** All content data is validated
  against schemas at project load (and in CI). A malformed data file is a
  startup error with a precise message, not a runtime surprise mid-game.

## 2.3 Non-goals

These are consciously *not* goals, for the demo or the architecture:

- **Photorealism or 3D.** The presentation is 2D backgrounds + sprites.
- **Action mechanics.** No combat, reflex challenges, timers that punish, or
  fail states requiring reloads. (Timed *events* exist; player-hostile time
  pressure does not.)
- **Procedural content.** All content is hand-authored data.
- **General-purpose engine building.** We build an adventure-game framework
  on Godot, not a rival to Godot. When Godot offers a mature built-in
  (navigation, audio buses, localization tables), we use it rather than
  reinventing it — wrapped behind our own interfaces where save/test
  concerns require.
- **Editor tooling for the demo.** Custom in-editor content tools are a
  future-roadmap item (Section 32), not a demo deliverable. Data files are
  authored as text.

## 2.4 Constraints

- **Engine:** Godot 4.x + GDScript (D-001). No C#/GDExtension modules unless
  a future Decision Log entry approves one.
- **Team:** one human product owner + LLM implementer. Anything requiring
  sustained manual editor fiddling (hand-painted navigation meshes, visual
  shader graphs) must have a text-authorable alternative.
- **Art & audio:** the demo may ship with placeholder assets. The
  architecture references assets only by path/ID, so placeholder → final art
  is a pure asset swap. Asset specs (sizes, formats) live in Section 26.
- **Performance:** modest — a 2D adventure must hold 60 FPS on ordinary
  desktop hardware. Performance never justifies architectural shortcuts at
  this scale; the real scalability constraints are *content management*
  ones (ID collisions, data validation, dialogue volume), and those are what
  the architecture optimizes for.
- **Accessibility (demo minimum):** readable font sizes, no information
  conveyed by color alone, all audio cues mirrored by visual/text feedback.
  Fuller accessibility (subtitles config, input remapping) is roadmap.

## 2.5 Trade-off principles

For the implementer, in ambiguous situations:

1. Prefer **data over code**; prefer **explicit over clever**.
2. Prefer **a generic system exercised by one example** over a special case —
   but do not build speculative features no section requires ("future-ready"
   means the *data model* anticipates growth, not that unused logic ships).
3. Priority order for the demo: **correctness → extensibility → clarity →
   performance → polish**.
4. If two sections of this spec appear to conflict, or a needed rule is
   missing: stop and raise it as a Decision Log question (Section 1.8). Never
   silently choose.
