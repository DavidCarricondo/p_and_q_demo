# «El Bar» — point & click adventure demo

A 2D point & click adventure demo in the LucasArts tradition: nine verbs, an
inventory, dialogue trees, one multi-step puzzle, and a bouncer who insists a
very loud bar is closed. Everything the player reads is **Spanish**; everything
else — code, IDs, schemas, comments — is English.

The demo is a **vertical slice of systems, not of content** (Section 1.3): every
system here is built for the full game's scale and exercised by tiny demo
content. The complete specification lives in [`docs/spec/`](docs/spec/), and it
is the source of truth — this README only says how to run things.

## Requirements

- **Godot 4.7.1-stable** (Decision D-101), Compatibility renderer (D-005).
- No runtime dependencies. [GUT 9.7.1](https://github.com/bitwes/Gut) is
  vendored in `addons/gut/` as the only dev-time dependency (D-102).

## Run it

```bash
godot --path .                  # editor
godot --path . --headless       # boots to the main menu, no window
```

«Nueva partida» starts the demo in the street. Left-click walks and runs the
highlighted verb; right-click clears the armed verb or the carried item. `Esc`
skips a sequence, then opens the pause menu; `I` toggles the inventory; `.`
skips a dialogue line. In debug builds `F3` draws the geometry overlay and the
backtick key opens the debug console.

## Verify it

```bash
# Content: schemas, cross-references and the Section 9.4.6 lints
godot --headless --script tools/validate.gd

# Localization round-trip: missing keys, unused rows, length budgets
godot --headless --script tools/loc_report.gd

# Placeholder assets for anything the corpus references but does not have yet
godot --headless --script tools/gen_placeholders.gd

# The whole test pyramid (Section 30)
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

The suite covers the L1 engines on a synthetic fixture corpus, the demo corpus
itself (reachability, comedy coverage, clue coverage, text budgets), persistence
through real files, the scripted golden path of Section 21.5 with a save/load
round-trip after every step, plus the determinism and skip invariants — and a
boot smoke test that drives the real `main.tscn`.

## Layout

| Path | Layer | What lives there |
|------|-------|------------------|
| `data/` | L0 | The content corpus: rooms, objects, actors, items, dialogues, quests, puzzles, triggers, sequences, `locale/es.csv` |
| `core/` | L1 | Engine-agnostic domain: state, conditions, effects, interaction, dialogue, puzzle, quest, triggers, validation, definitions |
| `services/` | L2 | Autoload singletons bridging core to the running game |
| `presentation/` | L3 | Room and actor views, the walker, and all UI |
| `assets/` | — | Backgrounds, sprites, icons, audio, fonts (placeholders until final art) |
| `tests/` | — | `unit/`, `content/`, `e2e/`, plus `fixtures/` |
| `tools/` | — | Headless validation, placeholder generation, localization report, debug overlay and console |

Dependencies run one way only: L3 sends *intents* to L2, which calls L1, which
mutates the single `GameState` and publishes events; presentation reacts to
those events and never touches state directly.

## Adding content

Adding a room, an NPC and a puzzle is data plus assets, with no engine-code
changes — that claim is walked through end to end in
[`docs/how-to-add-a-room.md`](docs/how-to-add-a-room.md).

## Conventions

English `snake_case` IDs with kind prefixes (`obj_`, `npc_`, `dlg_`, …), static
typing everywhere GDScript expresses it, two-space JSON, and no Spanish outside
`data/locale/es.csv`. The full rules are in Section 27; `gdformat`/`gdlint`
(gdtoolkit) enforce the mechanical half.
