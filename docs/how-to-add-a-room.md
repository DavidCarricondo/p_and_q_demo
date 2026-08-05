# How to add a room — the acceptance exercise

Success criterion 1.7.5 asks that adding *a fourth room with one NPC and one
puzzle* require **only new data files plus assets — zero engine-code changes**.
This walkthrough is that proof, written against the shipping implementation.

Everything below happens under `data/` and `assets/`. Nothing under `core/`,
`services/` or `presentation/` is touched.

## 0. Before you start

Keep two things at hand: the schema tables in `docs/spec/B-schema-reference.md`
and the validator, which is the fastest teacher in the project:

```bash
godot --headless --script tools/validate.gd
```

It reports `file / id / field` for every violation, and treats the Section 9.4.6
lints as failures too. Run it after every step below.

## 1. The room — `data/rooms/room_backroom.json`

```json
{
  "id": "room_backroom",
  "display_name_key": "room_backroom.name",
  "background": "res://assets/rooms/room_backroom/bg.png",
  "size": [1920, 1080],
  "walkable": { "polygons": [[[140, 820], [1780, 820], [1820, 1050], [100, 1050]]], "holes": [] },
  "depth_scale": { "y_top": 780, "scale_top": 0.7, "y_bottom": 1080, "scale_bottom": 1.0 },
  "entries": [{ "id": "entry_from_bar", "position": [220, 940], "facing": "right" }],
  "exits": [
    {
      "id": "exit_to_bar",
      "polygon": [[100, 780], [200, 780], [200, 1010], [100, 1010]],
      "target_room": "room_bar_interior",
      "target_entry": "entry_from_backroom",
      "cursor": "exit_left"
    }
  ],
  "placements": [{ "entity_id": "npc_cook", "position": [1200, 900], "walk_to": [1120, 930] }],
  "hotspots": [],
  "regions": [],
  "markers": [{ "id": "mk_backroom_center", "position": [960, 940] }],
  "audio": { "music": null, "ambient": "amb_bar_crowd" }
}
```

Coordinates are guesses until you check them: run the game, press **F3**, and the
overlay draws walkable polygons, hotspots, regions, `walk_to` points and the
pointer's room coordinates for copy-paste. Budget one polish pass per room
(Section 33, risk 1).

## 2. Connect it — one edit to an existing room

Add the matching exit and entry to `data/rooms/room_bar_interior.json`:

```json
{ "id": "entry_from_backroom", "position": [1500, 950], "facing": "left" }
```

```json
{
  "id": "exit_to_backroom",
  "polygon": [[1660, 800], [1780, 800], [1780, 1010], [1660, 1010]],
  "target_room": "room_backroom",
  "target_entry": "entry_from_bar",
  "cursor": "exit_right"
}
```

## 3. The NPC — `data/actors/npc_cook.json`

```json
{
  "id": "npc_cook",
  "display_name_key": "npc_cook.name",
  "initial_state": "frying",
  "states": {
    "frying": { "sprite_anim": "idle", "examine_key": "npc_cook.look.frying" },
    "proud": { "sprite_anim": "idle", "examine_key": "npc_cook.look.proud" }
  },
  "capabilities": { "talkable": {} },
  "walk_speed": 190.0,
  "facings": ["left", "right"],
  "animations": { "idle_left": "idle", "walk_left": "walk", "talk_left": "talk", "mirror_left_right": true },
  "text_color": "#FFD37F",
  "default_verb": "talk",
  "dialogues": [{ "dialogue_id": "dlg_cook" }],
  "relationships": { "pc_player": ["stranger"] },
  "inventory": [],
  "schedule": []
}
```

Two rules the validator enforces: the **last** dialogue binding must be
unconditional (15.2 — an NPC can never be talk-dead), and every state needs an
`examine_key` (Pillar 2 coverage).

## 4. The dialogue — `data/dialogues/dlg_cook.json`

```json
{
  "id": "dlg_cook",
  "start": "intro",
  "nodes": {
    "intro": { "type": "line", "speaker": "npc_cook", "variants": "sequence", "next": "menu" },
    "menu": {
      "type": "choice",
      "options": [
        { "id": "opt_croquetas", "once": true, "next": "croquetas" },
        { "id": "opt_bye", "next": "@end" }
      ]
    },
    "croquetas": {
      "type": "line",
      "speaker": "npc_cook",
      "effects": [{ "op": "set_flag", "name": "bar.knows_recipe", "value": true }],
      "next": "menu"
    }
  }
}
```

Every menu keeps one always-available option (14.2.4 lint) — conventionally the
farewell.

## 5. The puzzle — `data/puzzles/puzzle_croquetas.json`

```json
{
  "id": "puzzle_croquetas",
  "steps": {
    "learn_recipe": {
      "depends_on": [],
      "done_when": [{ "flag": "bar.knows_recipe", "is": true }],
      "clue_refs": ["npc_cook.look.frying", "dlg_cook.croquetas"],
      "on_done": []
    },
    "serve_them": {
      "depends_on": ["learn_recipe"],
      "done_when": [{ "entity_state": "npc_cook", "is": "proud" }],
      "clue_refs": ["dlg_cook.croquetas"],
      "on_done": []
    }
  },
  "solved_when": [{ "puzzle_step": ["puzzle_croquetas", "serve_them"], "is": "done" }],
  "on_solved": [{ "op": "show_text", "text_key": "puzzle_croquetas.solved" }]
}
```

`clue_refs` is required and non-empty: it names the lines that foreshadow each
step, so "where's the clue?" stays a mechanical question (16.4).

Start it from somewhere — a trigger, a quest stage's `on_enter`, or a dialogue
effect — with `{ "op": "start_puzzle", "puzzle_id": "puzzle_croquetas" }`.

## 6. The Spanish — rows in `data/locale/es.csv`

```csv
room_backroom.name,"La trastienda"
npc_cook.name,"Cocinero"
npc_cook.look.frying,"Fríe croquetas con la concentración de un cirujano."
npc_cook.look.proud,"Ha alcanzado la paz. Y las croquetas también."
dlg_cook.intro.1,"Aquí no se puede estar. Bueno. Quédate, pero no toques nada."
dlg_cook.menu.opt_croquetas,"¿Croquetas para todos?"
dlg_cook.menu.opt_bye,"Sigo mi camino."
dlg_cook.croquetas,"Esa contraseña la inventé yo. Y nadie me lo agradece."
puzzle_croquetas.solved,"Croquetas servidas. El mundo es un lugar mejor."
```

Budgets (20.4): subtitle lines ≤ 90 characters, option labels ≤ 60, toasts ≤ 40.
`tools/loc_report.gd` lists violations, unused rows and missing keys.

## 7. The assets — or none at all

```bash
godot --headless --script tools/gen_placeholders.gd
```

This reads the corpus and writes any missing referenced asset at its real path:
a labelled background, entity sprites, item icons, silent audio. Final art later
overwrites the same filenames, so swapping it never touches data.

## 8. Verify

```bash
godot --headless --script tools/validate.gd     # schemas, cross-refs, lints
godot --headless --script tools/loc_report.gd   # localization round-trip
godot --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

The corpus tests sweep new content automatically: reachability, look-line
coverage, clue coverage, farewell options, dialogue-node reachability and text
budgets all now include your room. Then play it — `F3` for the geometry overlay,
the backtick console for `tp room_backroom`, `flag`, `give`, `state` and `quest`.

## What you did not have to touch

No new script, no new scene, no autoload, no change to the resolver, the effect
catalog, the engines or the UI. That is the architecture's actual claim, and
this file is where it gets checked.
