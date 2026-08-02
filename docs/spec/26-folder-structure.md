# 26. Folder Structure & Asset Organization

One repository contains engine project, content, assets, spec, and tests.
Layout mirrors the layer model (Section 5.1) so an implementer can map any
file to its layer at a glance.

## 26.1 Repository layout (binding)

```
project.godot
main.tscn                       # bootstrap (Section 4.4)
core/                           # L1 — engine-agnostic, headless-testable
  state/                        #   game_state.gd, queries
  conditions/                   #   condition_evaluator.gd
  effects/                      #   effect_interpreter.gd, effect_queue.gd, ops/
  interaction/                  #   interaction_resolver.gd
  dialogue/                     #   dialogue_engine.gd
  puzzle/                       #   puzzle_engine.gd
  quest/                        #   quest_engine.gd
  validation/                   #   one validator per content domain + cross-ref pass
services/                       # L2 — autoload singletons
  content_db.gd  game_state_service.gd  event_bus.gd  scene_manager.gd
  dialogue_service.gd  audio_service.gd  save_service.gd  localization_helper.gd
presentation/                   # L3 — Godot scenes & scripts
  rooms/                        #   room_view.tscn/.gd, entity_view, hotspot_node
  actors/                       #   actor_view.tscn/.gd, walker.gd
  ui/                           #   verb_grid, sentence_line, inventory_strip,
                                #   dialogue_ui, menus, save_panel, toasts
  cursor/
data/                           # L0 — content corpus (Section 9.1, JSON)
  game.json  rooms/  objects/  actors/  items/  dialogues/  quests/
  puzzles/  triggers/  sequences/  defaults/  audio/  locale/es.csv
assets/
  rooms/<room_id>/bg.png        # 1920×1080 PNG per room (layers later: bg_<layer>.png)
  sprites/<actor_id>/           # sprite sheets + .tres SpriteFrames if generated
  items/<item_id>.png           # 96×96 inventory icons
  cursors/                      # 48×48
  audio/music/  audio/ambient/  audio/sfx/     # OGG / WAV per Section 4.6
  fonts/  ui/
tests/
  unit/                         # L1 tests
  content/                      # corpus validation & lint tests
  e2e/                          # golden-path playthrough (Section 30)
  fixtures/                     # minimal synthetic corpora for unit tests
tools/
  validate.gd                   # headless corpus validation entry point
  debug_console.gd  overlay_f3.gd
docs/spec/                      # this specification
```

## 26.2 Asset rules

- File and directory names: `lowercase_snake_case`, ASCII only (no
  accents in paths — Spanish lives in content, not filenames).
- Every asset is referenced from exactly one registry point: rooms name
  their own `bg.png` by convention; sounds only via
  `data/audio/audio_registry.json`; icons by `item` definition. Orphan
  assets are a CI warning.
- **Placeholder discipline:** placeholders are committed with the same
  names/dimensions as final art (a gray box named `obj_dumpster` is fine);
  swapping art never touches data. Placeholder generation: Section 29.
- Sprite animation naming: `anim_<name>_<facing>` matching the actor
  schema (12.2); mirrored facings omit their own files when
  `mirror_left_right` is set.
- Audio loudness: music/ambient normalized to −16 LUFS, SFX peak ≤ −3 dB
  (placeholder-stage rule of thumb; final mix pass is roadmap).

## 26.3 Extensibility analysis

- **Demo requirements:** exactly the tree above; empty dirs carry
  `.gitkeep`.
- **Future requirements:** dozens of rooms/actors, VO
  (`assets/vo/<lang>/`), mods (`mods/<mod_id>/data/…` overlay — Section
  32), localized fonts.
- **How the architecture supports expansion:** per-ID files and per-room
  asset dirs scale linearly; layer-mirrored code layout keeps growth
  navigable; the registry rule prevents asset sprawl.
- **Known limitations:** flat per-domain data dirs get large at full-game
  scale (hundreds of files) — mitigated by strict prefixes and search;
  chaptered subdirectories are an allowed future refinement (loader
  globs recursively already).
- **Potential improvements:** asset-manifest generation with hash-based
  change detection; texture atlas packing pass for release builds.
