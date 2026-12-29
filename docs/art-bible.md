# The art pipeline — placeholders to final art

Section 29.2 promises that final art intake is *"overwrite the file, same
name"*: the engine resolves every asset through a naming convention
(`presentation/asset_paths.gd`), so no data file ever mentions a picture. This
document is the other half of that promise — how the picture gets made.

The pipeline is deliberately **content-driven, not game-driven**. The corpus
under `data/` decides *which* assets exist; two files under `art/` decide what
they look like. A different adventure swaps those two files and its own `data/`,
and every command below works unchanged.

```
data/**.json ─┐
              ├─► gen_art_prompts.gd ─► art/prompts.md   ─► (an image model)
art/style.json│                         art/manifest.json          │
art/descriptions.json                            │                │
                                                 ▼                ▼
                              check_assets.gd ◄── assets/** ◄── import_art.gd ◄── art/in/
```

## 1. The contract the engine imposes

These are not style preferences. They come from the rendering code, and art that
breaks them renders wrong.

| Rule | Why | Where |
|---|---|---|
| A room background is **exactly** the room's `size` | `Background` is `centered = false` at the origin, so every authored polygon, marker and `walk_to` coordinate is in background pixels | `presentation/rooms/room_view.tscn` |
| Sprites are anchored **bottom-centre**, on the artwork's contact point | the sprite is drawn at `(-w/2, -h)` from the entity's authored position | `presentation/actors/actor_view.gd:65` |
| Pixel size **is** on-screen size | nothing normalises a texture; a 512-tall actor renders twice as big as a 256-tall one, then depth scaling shrinks both | `actor_view.gd:70` |
| Crop tight; empty margin stays clickable | the pick rectangle is the whole texture, transparency included | `actor_view.gd:116` |
| One PNG per state — **no animation** | `sprite_anim` resolves to a single file; `walk`, `talk`, `flickering` are one frame each | `actor_view.gd:58` |
| An **action covers the state pose** while it runs | walking, talking and reaching draw the actor's `walk` / `talk` / `interact` frame; the state's own pose returns underneath when the action ends | `actor_view.gd` (`_current_sprite_name`) |
| Mirrored actors must be drawn **facing left** | `mirror_left_right` flips the left-facing sprite for the right-facing direction | `core/defs/actor_def.gd` |

Two consequences worth stating out loud:

- **Actor height is fixed** (512 px by default) so every character shares a
  scale. Width is free — it is whatever the tight crop gives.
- **Object size is a design decision, not a constant.** The 256×256 placeholder
  is a stand-in; a dumpster on a 1920-wide canvas wants ~600×400. Set the real
  size in `art/descriptions.json` and expect one polish pass on the room's
  `walk_to` points afterwards, with the F3 overlay (Section 29.3).

## 2. The loop

```bash
# 1. describe the art (edit art/style.json + art/descriptions.json)
# 2. turn the corpus into briefs
godot --headless --script tools/gen_art_prompts.gd

# 3. generate images from art/prompts.md, save them under art/in/sheets/

# 4. slice, matte, anchor and install them
godot --headless --script tools/import_art.gd
godot --headless --import

# 5. see what is still placeholder and what breaks the contract
godot --headless --script tools/check_assets.gd
```

`import_art.gd` takes `--dry-run` (report without writing), `--sheet <id>` (one
sheet) and `--manifest <path>`. `check_assets.gd` takes `--strict` (promote
warnings to failures) for a final art pass.

## 3. Generate in sheets, not in files

The hard problem with AI art is not quality, it is **consistency**: 22 sprites
of 4 characters generated separately are 22 different people. So the generator
never asks for a single sprite. It asks for one image per subject:

- **one plate per room** — backgrounds first, they fix the palette everything
  else is lit by;
- **one character sheet per actor** — every pose in a single generation, which
  is what keeps one face across six states;
- **one prop sheet per room** — all that room's objects and state variants,
  under that room's lamp;
- **one icon sheet** — all inventory items, because they are compared against
  each other in the inventory strip.

Each sheet is a grid on a flat `#FF00FF` backdrop. `import_art.gd` slices on the
grid, flood-fills the backdrop away from the cell edges (flood-fill, not colour
match, so a magenta prop stays magenta), erodes one pixel of colour fringe,
crops to the artwork, scales it, and centres it on its contact point.

**When a cell comes out wrong**, do not regenerate the sheet. Generate that one
subject on the same flat backdrop and drop it in `art/in/single/<cell_id>.png`
— singles win over their sheet cell. Cell IDs are listed in `art/prompts.md`.

## 4. The two input files

### `art/style.json` — the house style

| Field | Purpose |
|---|---|
| `style_sentence` | pasted at the head of every prompt; the single biggest lever on coherence |
| `negative` / `text_negative` | appended to every prompt; `text_negative` is dropped for sheets that declare `allow_text` |
| `camera` | framing constant, keeps eye level consistent between rooms and sprites |
| `sheet.background_hex`, `tolerance`, `erode_px` | the matting contract — change the colour here and the prompts follow |
| `sheet.max_pad_ratio` | caps how far a wildly asymmetric pose may be padded to centre its feet |
| `sizes.actor_height`, `object_box`, `icon_box` | the default dimensions; `object_box` is only a fallback |

### `art/descriptions.json` — what each thing shows

Keyed by the IDs in `data/`. Every field is optional; anything missing becomes a
visible `TODO:` in the prompt and a note on the generator's output, so gaps are
loud rather than silent.

```jsonc
{
  "rooms": {
    "room_x": {
      "name": "…",        // used in prompts and headings
      "brief": "…",       // what the plate shows
      "palette": "…",     // reused to light that room's prop sheet
      "notes": "…",       // what to leave out because it is a separate sprite
      "allow_text": true  // drop the "no text" negative for this sheet
    }
  },
  "entities": {
    "obj_x": {
      "name": "…", "brief": "…",
      "box": [600, 400],           // on-canvas size; overrides sizes.object_box
      "sheet_group": "room_alley", // which prop sheet, for objects placed nowhere
      "sprites": { "<sprite name>": "how this variant differs" }
    }
  },
  "items": { "item_x": { "name": "…", "brief": "…" } }
}
```

The `sprites` keys are **sprite names**, not state IDs — the same names the
files are called, collected from every state's `sprite`/`sprite_anim` plus every
animation an actor declares. Run `gen_art_prompts.gd` once and read
`art/prompts.md`: it lists the exact keys each entity needs.

Prompts are English even though the game is Spanish. Player-facing text belongs
in `data/locale/es.csv` (Section 20.1); these are instructions to a tool.

## 5. Choosing a model

Any image model works — the pipeline only cares about the flat backdrop and the
grid. What matters is **reference-image conditioning**, so a redone pose can be
locked to the sheet you already accepted.

- Models with strong reference/character-consistency editing are the best fit;
  generate the character sheet once, then feed it back as the reference for
  every fix.
- Models that emit **true transparent PNGs** skip the matting step entirely —
  `import_art.gd` detects existing alpha and leaves it alone.
- A local Stable Diffusion / Flux setup with a per-character LoRA gives the
  tightest consistency of all, at the cost of a day of setup.

Whatever you pick, generate **backgrounds first**: every later prompt quotes the
room palette they establish.

## 6. Reusing this for another adventure

1. Write the new corpus under `data/` as usual and get `validate.gd` green.
2. `godot --headless --script tools/gen_placeholders.gd` — playable immediately,
   in placeholder art.
3. Copy `art/style.json` and rewrite `style_sentence`, `negative` and `sizes`.
4. Replace `art/descriptions.json` with the new IDs. Run
   `gen_art_prompts.gd` — it will name every ID it has no description for.
5. Run the loop in §2.

No tool is edited at any point. The three scripts read the corpus, so new rooms,
new NPCs and new states appear in the prompts by themselves.

## 7. Reading the check report

| Message | Meaning |
|---|---|
| `… is missing from the manifest` | the corpus grew; re-run `gen_art_prompts.gd` |
| `… is N px tall; actor sprites must be M` | this character will not share the cast's scale |
| `… is A×B; its room declares C×D` | the background no longer matches its authored coordinates |
| `has no transparency at all` | the backdrop was not keyed out — wrong colour, or too tight a `tolerance` |
| `is loosely cropped` | empty margin on both sides or above/below: the sprite has invisible clickable area |
| `floats above its own baseline` | the artwork does not reach the bottom edge; it will hover over the floor |
| `stands on x=… of …` | the contact point is off-centre, so the sprite will not sit where it is placed |

`art coverage: N of M assets are final` is the progress bar. Placeholders never
fail the build (Section 29.2); `--strict` fails on warnings when you want a
final pass to be clean.

## 8. Not covered here

- **Animation.** Multi-frame sprites need an engine change (`AnimatedSprite2D`
  plus a strip import convention) before any art is worth making. Static first.
- **Cursors.** `assets/cursors/<form>.png` is read by
  `presentation/cursor/cursor_manager.gd` and no file has ever been generated;
  the nine forms are listed in `core/statuses.gd`.
- **Portraits.** `ActorDef.portrait` exists and the demo UI does not use it.
- **Audio.** Every file under `assets/audio/` is one second of silence written
  by `gen_placeholders.gd`. Same problem, different pipeline.
