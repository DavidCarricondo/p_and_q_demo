# 18. UI System

All UI is presentation (L3): it renders state, forwards intents, and owns
zero gameplay logic. Every visible string comes from `ui.*` localization
keys (Spanish). Layout targets the fixed 1920×1080 canvas (Section 4.7).

## 18.1 Screen layout (gameplay)

```
+----------------------------------------------------------+
|                                                          |
|                     Room viewport                        |
|                    (1920 × ~860 px)                      |
|                                                          |
+----------------------------------------------------------+
|  Sentence line («Usar moneda con portero»)     ~40 px    |
+---------------------------+------------------------------+
|  Verb grid (3 × 3)        |  Inventory strip (8 slots)   |
|  Mirar  Coger   Usar      |  [i][i][i][i][i][i][i][i] ◄► |
|  Hablar Abrir   Empujar   |   icons 96×96, scroll arrows |
|  Soltar Cerrar  Tirar     |            ~180 px           |
+---------------------------+------------------------------+
```

- **Verb grid (D-004):** nine buttons, Spanish labels (`ui.verb.*`).
  Clicking a verb arms it (highlighted) for the next target click.
  Hovering a target highlights that target's `default_verb` in the grid;
  plain left-click uses it. Right-click always disarms (verb → none,
  item selection cleared).
- **Sentence line:** live construction from armed verb/item + hovered
  target name, using the preposition patterns of Section 11.1. Also the
  home of hover names — there are no floating tooltips over the room.
- **Inventory strip:** Section 13.3 contract. Slot hover shows the name in
  the sentence line; verbs work on slots (look/use/drop); click selects
  for use/combine.

## 18.2 Cursor

- Forms: `default` arrow, directional exit arrows (`exit_left`/`right`/
  `up`/`door`), `item` (carries the 48×48 item icon), `wait` (during
  blocking sequences), `dialogue` (in sessions).
- The cursor never changes shape over ordinary hotspots (names in the
  sentence line do the signaling — classic, and keeps pixel-identification
  honest per Pillar 3's no-pixel-hunting via clear naming).

## 18.3 Dialogue UI

- NPC/PC lines render as outlined text centered above the speaker's head
  (subtitle style), one line at a time, in the speaker's `text_color`
  (a per-actor presentation field; defaults: PC white, NPCs from a fixed
  palette — recorded per actor in Part V).
- Choice menus replace the verb grid/inventory area with a vertical list
  of options (max 5 visible, scroll beyond); hover highlights; number keys
  1–5 select.
- Click / `skip_line` advances a showing line (Pillar 5: text is never
  unskippable).

## 18.4 Menus & overlays

- **Main menu:** «Nueva partida», «Continuar» (visible only when a save
  exists), «Opciones», «Salir». Title art + music.
- **Pause (Esc in free play):** «Continuar», «Guardar», «Cargar»,
  «Opciones», «Salir al menú». Gameplay (timers, queue) halts while open.
- **Options:** three volume sliders (Música/Ambiente/Efectos → the audio
  buses) + «Pantalla completa». Persisted outside saves (Section 19).
- **Save/Load panel:** slot list per Section 19 (thumbnail, room name,
  timestamp, playtime).
- Toasts (`show_text` op): brief centered fade-out text, queued, for
  narrator gags and system notices.

## 18.5 Feedback inventory (binding checklist)

| Moment | Feedback |
|--------|----------|
| Hover interactable | name in sentence line + default verb highlight |
| Click walk | short click marker at destination |
| Blocked interaction | authored/default line (voice of the PC) — never a UI error sound |
| Item added | slot flash + `sfx_item_get` |
| Quest stage change | authored beat (17.3) — UI adds nothing by default |
| Puzzle solved | authored `on_solved` effects |
| Saving/loading | toast «Partida guardada» / «Partida cargada» |

## 18.6 Extensibility analysis

- **Demo requirements:** everything above except scroll cases that demo
  content can't reach (inventory > 8 is architecture-tested via debug
  command, not content).
- **Future requirements:** journal screen, achievements popup, chapter
  title cards, portraits in dialogue, controller navigation, accessibility
  settings (text size, speed).
- **How the architecture supports expansion:** UI is stateless over
  `GameState` + events — new screens are new subscribers; the fixed canvas
  and key-driven text mean new languages/screens don't touch logic.
- **Known limitations:** fixed 16:9 canvas letterboxes ultrawide; subtitle-
  above-head placement needs a clamping rule at screen edges (clamp into
  viewport, specified here as binding).
- **Potential improvements:** hotspot-highlight key (hold Space flashes
  all interactables — a modern affordance worth a future decision, as it
  trades against classic discovery); dyslexia-friendly font option.
