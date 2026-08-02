# 27. Naming Conventions & Coding Conventions

Uniformity is a scalability feature: with hundreds of content files and an
LLM implementer, predictable names are what keep the project greppable and
generatable. Everything here is binding.

## 27.1 Identifier naming (recap + completions)

| Thing | Convention | Example |
|-------|-----------|---------|
| Entity/content IDs | English, `snake_case`, kind prefix (Section 6.1/6.2) | `obj_bar_door`, `dlg_bouncer`, `seq_intro_street`, `trg_bar_first_enter`, `mk_street_center`, `rg_near_door`, `hs_graffiti`, `entry_from_alley`, `exit_to_alley` |
| States | English `snake_case`, adjectives/participles | `closed`, `distracted`, `taken` |
| Flags | `<domain>.<snake_case_fact>` (Section 7.3) | `street.knows_password` |
| Entity vars | `snake_case` nouns/counters | `times_annoyed`, `rel_pc_player` |
| Localization keys | Section 20.2 grammar | `obj_bar_door.look.closed` |
| Sounds | `sfx_ / music_ / amb_` + source | `sfx_door_creak`, `amb_street_night` |
| Verbs, events, ops | fixed catalogs (Sections 8, 11) — never invented ad hoc | |

## 27.2 GDScript conventions

Follow the official GDScript style guide, plus:

- **Static typing everywhere** (Section 4.1): typed params, returns,
  variables; `Array[Type]`/typed dictionaries where the engine allows.
- Files: one class per file; `class_name` in PascalCase equals file name in
  snake_case (`interaction_resolver.gd` → `InteractionResolver`).
- `snake_case` functions/variables, `PascalCase` types, `SCREAMING_SNAKE`
  constants, `_underscore` prefix for private members.
- **No magic strings:** verbs, event names, op names, node types, and
  state statuses are `const` in dedicated namespace classes
  (`Verbs.LOOK`, `Events.ROOM_ENTERED`, `Ops.SET_FLAG`); content strings
  (IDs, keys) appear only in data files and tests.
- Signals: past tense (`room_loaded`); but gameplay communication uses the
  EventBus, not ad-hoc node signals — node signals are for intra-scene UI
  wiring only.
- **Layer purity:** `core/` scripts extend `RefCounted`, never `Node`; no
  `await` in `core/` (the effect queue's blocking mechanics are driven by
  `services/` calling `advance()` — L1 stays synchronous and testable).
- Errors: content problems → `push_error` with `file/id/field` context and
  fail startup (debug) per Section 5.6; runtime recoverables →
  `push_warning` + skip, never crash.
- Comments: `##` doc comments on every public class/method; inline
  comments only for non-obvious constraints (project-wide rule).
- Formatting: `gdformat`/`gdlint` (gdtoolkit) run in CI; default settings.

## 27.3 Scene (.tscn) conventions

- Node names PascalCase (`RoomView`, `SentenceLine`); generic views never
  contain content-specific nodes (content comes from data at runtime —
  Section 10.3).
- Presentation scripts attach only to their scene root; child access via
  `%UniqueName` scene-unique names, not deep paths.

## 27.4 Data file conventions

- One ID per file, filename = ID (Section 9.1); two-space indent, stable
  key order per Appendix B, UTF-8, LF endings (`.editorconfig` enforces).
- `_note` fields: English, author-facing, ignored by loaders.
- Spanish appears **only** in `data/locale/es.csv` values — never in any
  other data file (keys reference it). CI greps non-ASCII outside
  `locale/` and `assets/` as a lint.

## 27.5 Git conventions

- Conventional Commits (`feat:`, `fix:`, `content:`, `spec:`, `test:`);
  `content:` is reserved for pure data/locale changes.
- One system or one content batch per commit; spec changes accompany any
  behavior change (spec-first rule, Section 1.8).

## 27.6 Extensibility analysis

- **Demo/future requirements & support:** conventions are the contract
  that lets many future contributors (human or LLM) produce
  indistinguishable output; catalogs-as-constants make grep-driven
  refactors safe.
- **Known limitations:** conventions live in prose — drift is possible.
  Mitigation: everything mechanically checkable is linted (gdlint, CI
  greps, validator); the rest is review discipline.
- **Potential improvements:** a project-specific gdlint plugin for layer
  purity (import graph check core → no Node references).
