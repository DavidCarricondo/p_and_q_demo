# 31. Development Phases

Implementation order for the LLM-driven build. Each phase has a hard exit
criterion — the next phase does not start until it passes. Phases map to
the layer model bottom-up, with content flowing in as soon as validation
exists (placeholder-first, Section 29).

## Phase 0 — Skeleton & toolchain

Godot project (pinned version → record D-101), repo layout (26.1),
`.editorconfig`, gdtoolkit, GUT (D-102), CI running format + empty test
suite, autoload stubs registered.
**Exit:** CI green on an empty project; `main.tscn` boots to a gray
screen.

## Phase 1 — Data foundation

JSON loaders, all domain schemas + validators + cross-reference pass and
lints (9.4/9.5), `ContentDB`, localization load, `tools/validate.gd`,
placeholder generator (29.2). Author a **fixture corpus** (30.3) plus the
real demo corpus skeleton (IDs and structure from Part V, minimal text).
**Exit:** validator passes on demo corpus; deliberately broken fixtures
produce precise errors; CI runs corpus validation.

## Phase 2 — Core domain (L1)

`GameState` + queries (7.4), `ConditionEvaluator`, `EffectInterpreter` +
full op catalog with queue semantics (8.3/8.4), `InteractionResolver`
(11.4), `DialogueEngine`, `PuzzleEngine`, `QuestEngine`. Pure headless
work: built against fixtures, no rendering.
**Exit:** all L1 unit suites pass, including save round-trip and skip
identity on fixtures (30.2.1–2); ~60+ tests.

## Phase 3 — Services & first walkable room

`EventBus`, `GameStateService`, `SceneManager` + `RoomView` construction
(10.3), `ActorView` + walker (12), `AudioService`, F3 overlay + debug
console (29.3). `room_street` renders with placeholders; Dani walks with
depth scaling; street ⇄ alley transitions work.
**Exit:** walk demo playable; transition sequence order verified (10.5);
overlay shows authored polygons.

## Phase 4 — Interaction, inventory & UI shell

Verb grid, sentence line, cursor forms, inventory strip (18), intent
pipeline into the resolver, default responses, item selection/combine UI.
**Exit:** every verb usable on street content; no-response-hole scan
passes on the corpus so far (30.2.4).

## Phase 5 — Dialogue, NPCs, puzzle & quest wiring

Dialogue UI + sessions, NPC bindings, triggers + timers, sequences,
puzzle/quest engines wired to events.
**Exit:** golden-path steps 1–11 playable start to door-opening with
placeholder art; E2E runner drives steps 1–9 green.

## Phase 6 — Content complete

Full Part V corpus: all rooms, dialogues, objects, items, sequences,
`es.csv` complete with budgets (20.4), all barks and optional gags.
**Exit:** full E2E golden path green; all lints green (look-line
coverage, clue_refs, farewell options); demo completable by a human.

## Phase 7 — Persistence, menus & polish

Save/load UI + autosave (19), main/pause/options menus, toasts,
audio pass (crossfades, sfx), skip polish, settings persistence.
**Exit:** all Section 1.7 success criteria pass, including save/load
round-trip at every golden-path step and the "fourth room" walkthrough
doc (1.7.5 → Section 32).

## Phase 8 — Hardening & release candidate

Render smoke test in CI, export presets (Windows/Linux), determinism
run (30.2.3), monkey fuzz session (30.6), bug triage, final art/audio
swap if available.
**Exit:** tagged RC build; spec ↔ implementation drift audit (every
deviation either fixed or spec-amended + decision-logged).

## Sizing note

Phases 0–2 are the bulk of *engineering* risk; 5–6 the bulk of *content*
volume. Nothing in 3–8 should require reopening L1 design — if it does,
that is a spec defect to fix in the spec first (1.8).
