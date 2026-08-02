# 19. Save/Load Strategy

Saving is architecturally trivial by design: `GameState` (Section 7) is the
complete mutable truth, so a save is `GameState.to_dict()` plus metadata.
This section fixes formats, slots, timing rules, and migration policy.

## 19.1 Save file format & layout

- Location: `user://saves/slot_<n>/` (Godot user dir), one directory per
  slot:
  - `state.json` — `{ "meta_save": {...}, "state": <GameState dict> }`
  - `thumb.png` — 480×270 screenshot taken at save time.
- `meta_save` fields: `slot`, `timestamp_iso`, `playtime_sec`,
  `room_display_name` (already-localized Spanish string for the save UI),
  `schema_version`, `content_version`, `game_version`.
- JSON, UTF-8, pretty-printed (debuggability outweighs size at these
  scales; a save is a few KB).

## 19.2 Slots & timing

- **8 manual slots + 1 autosave slot** (`slot_auto`), all visible in the
  same panel (autosave labeled «Automático», not manually writable).
- **Autosave** triggers on: quest stage change and room entry, debounced to
  at most once per 30 s. Autosave never triggers mid-queue.
- **Manual save** is allowed whenever the effect queue is empty and no
  dialogue session is open (the «Guardar» entry is disabled otherwise).
  This guarantees saves only capture settled states — no serialization of
  in-flight sequences, walks (position settles per 12.2), or dialogue
  cursors, which keeps the save shape small and the load path simple.
- **Load** (from menu or pause): tear down current room → replace
  `GameState` via `from_dict()` → `SceneManager` rebuilds
  `current_room_id` from state → publish `game_loaded` → fade in. Loading
  never replays effects; state is already final.

## 19.3 Integrity & migration

- On load: `schema_version` older than current → run chained migration
  functions (`migrate_1_to_2(dict)`, …) before `from_dict()`. Each bump of
  the state shape (Section 7) MUST ship its migration.
- `content_version` mismatch is tolerated by construction: sparse overlays
  mean removed-content keys are dropped with a logged warning, and new
  content simply has no overlay. Dropped keys are reported, not fatal.
- Corrupt/unparseable save: the slot renders as «Dañada» in the panel and
  is never auto-deleted (the player's data outlives our bugs).
- A save/load round-trip test (save → load → deep-compare state dicts) is
  a mandatory CI test (Section 30) and a demo success criterion (1.7).

## 19.4 Settings are not saves

`user://settings.json` stores volumes, fullscreen, and language
(future) — read at boot, written on change, independent of slots.

## 19.5 Extensibility analysis

- **Demo requirements:** the full mechanism above; demo UI exposes the
  panel from pause and main menu.
- **Future requirements:** cloud sync, save-anywhere-mid-cutscene (not
  planned — skippability makes it unnecessary), cross-version saves over
  long update histories, Steam Cloud.
- **How the architecture supports expansion:** the save is one JSON blob +
  metadata — any sync backend can carry it; migrations are already
  chained; slots are directories, so slot count is a constant.
- **Known limitations:** mid-dialogue/mid-sequence saving is deliberately
  unsupported (matched by genre convention and by skippable sequences);
  saves are not backward-compatible (new game version reads old saves,
  never vice versa — standard and documented).
- **Potential improvements:** rolling autosave history (3 generations);
  an optional effect-log export attached to bug reports alongside the
  save.
