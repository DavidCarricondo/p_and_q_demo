# 32. Future Roadmap & Extensibility Summary

The demo's purpose is to make this table true. For each future feature:
the mechanism already in place, and what remains to build.

| Future feature | Mechanism in place (section) | Remaining work |
|----------------|------------------------------|----------------|
| **Many scenes** | Rooms as closed data files (10); per-room constant costs | Content + art; optional chaptered data subdirs (26.3) |
| **Dozens of NPCs** | NPCs as pure content on shared engines (15) | Content; bark-cooldown manager (15.7) |
| **Hundreds of objects/items** | Uniform entity anatomy + sparse state (6, 7); windowed inventory UI (13.3) | Content; inventory sorting UI |
| **Large branching dialogues** | Flat node maps, stable IDs, conditional starts (14) | Content; optional `return` stack + tree visualizer (14.4) |
| **Complex/parallel puzzles** | Step DAG + condition trees + cross-puzzle refs (16) | Content; puzzle-graph visualizer |
| **Side quests** | Concurrent quest map (17.2.4) | Content; journal UI reading `summary_key`s |
| **Scripted events / cinematics** | Sequences + skip invariant + speaking entities (8.7, 21.7) | `parallel` op for multi-actor choreography (8.8); camera ops |
| **Multiple endings** | Terminal stages + flags + triggers (17.4) | Content; per-ending E2E paths (30.6) |
| **Achievements** | Event bus catalog (8.2) | `AchievementService` subscriber + Steam adapter |
| **Save slots / cloud** | One-blob JSON saves + migrations (19) | Sync backend integration |
| **More languages** | Key-only text, CSV columns, pattern keys (20) | Translation; font QA; language menu |
| **Voice-over** | Stable line keys = VO filenames (20.5) | Recording; `Voice` bus playback in `say_line` |
| **NPC schedules** | Reserved `schedule` field, timers, `meta.clock` plan (15.6) | ScheduleSystem + game clock |
| **Modding** | Inert validated data corpus; overlay-load design (9.7) | Mod loader (overlay corpus), docs, example mod |
| **Multiplayer (speculative)** | Deterministic intent→effect command stream (5.4) | Major: transport, authority model, presentation sync — architecture keeps the door open, no more |
| **New mechanics (minigames)** | Deliberate boundary: new effect op or embedded sub-scene (5.7) | Per-mechanic design + code (by design, not by data) |
| **Touch/controller input** | InputMap actions only (4.8); verb set is radial-mappable (11.7) | Input schemes + UI focus handling |
| **In-editor content tools** | `ContentDB` as single indexed source (9.6) | Browser/editor plugin; hot-reload (9.6) |

## The acceptance exercise (success criterion 1.7.5)

“Add a fourth room with one NPC and one puzzle” must require only:

1. `data/rooms/room_x.json`, `data/actors/npc_y.json`,
   `data/dialogues/dlg_y.json`, `data/puzzles/puzzle_z.json`, optional
   objects/items/triggers — all per Appendix B schemas.
2. An exit added to one existing room's JSON.
3. Locale rows in `es.csv`.
4. Background/sprite assets (or none — placeholder generator covers it).
5. `validate.gd` green.

Zero engine-code changes. This walkthrough is written as
`docs/how-to-add-a-room.md` during Phase 7 and kept current thereafter.

## Priorities after the demo (recommendation)

1. Journal UI + 2–3 side quests (validates quest concurrency with real
   content).
2. `parallel` effect op + camera ops (unlocks real cinematics).
3. Hot-reload + content browser (authoring velocity).
4. Second language (proves the localization pipeline end-to-end).
5. Steam wishlist build: achievements subscriber + cloud saves.
