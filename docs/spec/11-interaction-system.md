# 11. Interaction System

The interaction system turns player intent (a verb applied to a target,
optionally with an inventory item) into resolved effects. Its UI is the
classic **9-verb grid + smart left-click** (Decision D-004).

## 11.1 Canonical verb set

Verb IDs are English (used in data, code, saves); labels are Spanish (from
`ui.verb.*` localization keys):

| Verb ID | Label | Sentence pattern (Spanish) |
|---------|-------|----------------------------|
| `look` | Mirar | «Mirar {objeto}» |
| `talk` | Hablar | «Hablar con {objeto}» |
| `use` | Usar | «Usar {objeto}» / «Usar {ítem} con {objeto}» |
| `pick_up` | Coger | «Coger {objeto}» |
| `drop` | Soltar | «Soltar {ítem}» |
| `open` | Abrir | «Abrir {objeto}» |
| `close` | Cerrar | «Cerrar {objeto}» |
| `push` | Empujar | «Empujar {objeto}» |
| `pull` | Tirar | «Tirar de {objeto}» |

`walk` is implicit (clicking walkable ground), not a grid verb. Per-verb
prepositions («con», «a», «de») live in the localization table, not code.

## 11.2 Intent forms

The resolver accepts exactly four intent shapes:

1. `verb + target` — grid verb (or default verb) on an entity/hotspot.
2. `use + item + target` — item selected in inventory, then click target
   (entity, hotspot, **or NPC** — NPCs are ordinary targets; "give X to Y"
   is authored as a `use_item` rule on the NPC).
3. `combine + item + item` — item selected, click another inventory item
   (Section 13).
4. `verb + item` — grid verb on an inventory item (`look` = examine,
   `use` = use alone, `drop` = drop). Nonsensical pairs (e.g., `open` on
   a coin) resolve through default responses — jokes, not errors.

## 11.3 Interaction rule schema

Rules appear on entities, hotspots, exits, and items — one uniform shape.
Within an entity, rules live in named `interaction_set`s selected by the
current state (Section 6.4); `"*"` is the state-independent set consulted
as fallback.

```jsonc
"interactions": {
  "closed_rules": {
    "open": {
      "conditions": [ { "flag": "street.bouncer_distracted", "is": true } ],
      "effects": [
        { "op": "set_entity_state", "entity_id": "obj_bar_door", "state": "open" },
        { "op": "play_sfx", "sfx_id": "sfx_door_creak" }
      ],
      "blocked": {                                   // conditions failed
        "effects": [ { "op": "say_line", "speaker_id": "pc_player",
                       "text_key": "obj_bar_door.open.blocked", "variants": "sequence" } ]
      }
    },
    "knock": null,                                   // (illustrative: unknown verbs are invalid — see validation)
    "use_item": {
      "item_flyer": {
        "effects": [ { "op": "say_line", "speaker_id": "pc_player",
                       "text_key": "obj_bar_door.use_flyer" } ]
      }
    }
  }
},
"default_verb": "open"                                // smart left-click; falls back to "look"
```

Rule fields: `conditions` (D-007 tree, optional), `effects` (required),
`blocked.effects` (optional — used when `conditions` fail), and for
`use_item`: a map of `item_id → rule`. `say_line.variants`
(`sequence | cycle | random`) selects among numbered key variants
(`key.1 … key.n`) using the attempts counter (sequence: advance then hold on
the last — jokes escalate, then land on a topper).

## 11.4 Resolution algorithm (binding)

For intent `(verb, target, item?)`:

1. **Hotspot pick.** Topmost interactable under cursor wins; ties broken by
   explicit `priority: int` (higher wins; default 0), then by draw order.
2. **Approach.** PC pathfinds to the target's `walk_to` (if any) and faces
   the target. If the click point/`walk_to` is unreachable: PC walks to the
   nearest reachable point; if still outside interaction range, resolve the
   verb anyway when the target has no `walk_to`, else play the global
   `unreachable` default response. A new click during approach cancels the
   pending interaction (Pillar 5).
3. **Rule lookup**, first match wins:
   a. current state's `interaction_set` (with `use_item[item_id]` when an
      item is involved) →
   b. entity's `"*"` set →
   c. item-side `use_on[target_id]` rule (items only, Section 13) →
   d. expanded capability defaults (Section 6.5) →
   e. **global default responses** (`data/defaults/default_responses.json`):
      per-verb lists of characterful Spanish fallback lines with variant
      selection — the guaranteed floor under Pillar 1.
4. **Condition check.** Rule conditions pass → run `effects`; fail → run
   `blocked.effects` if present, else the global `blocked` default response.
5. **Bookkeeping.** Increment `interactions.attempts["<target>|<verb>"]`;
   publish `interaction_performed` or `interaction_blocked`.

Validation guarantees (Section 9.4 extension): verb keys in rules must come
from 11.1; `use_item` keys must be item IDs; a target-side and item-side
rule for the same (item, target) pair is a lint error (target side wins).

## 11.5 Interaction animation & sound

- Unless a rule sets `"pc_anim": "none"` or its own value, the PC plays the
  generic `interact` animation as the first implicit effect of any rule
  with real consequences (not for pure `say_line` responses).
- All other animation/sound is ordinary effects — no hidden channels.

## 11.6 Cursor & feedback (contract with Section 18)

- Hovering an interactable: sentence line shows the constructed Spanish
  sentence; the default verb highlights in the grid; cursor keeps its
  standard form (hotspot presence is signaled by the name appearing —
  classic and unambiguous).
- Exits use directional cursor variants (`exit_left`, `exit_right`,
  `exit_up`, `exit_door` — from room data).
- Selected item: cursor carries the item icon; sentence line reads
  «Usar {ítem} con …». Right-click clears the selection.
- All within the one-frame feedback budget (Pillar 5).

## 11.7 Extensibility analysis

- **Demo requirements:** all nine verbs functional; ≥1 authored rule per
  verb somewhere in the demo; global default responses with ≥3 variants per
  verb; one conditional exit; use-item-on-NPC and combine each used once.
- **Future requirements:** new verbs (unlikely, genre-fixed), contextual
  verb subsets per game chapter, gamepad radial mapping of the same verb
  set.
- **How the architecture supports expansion:** the resolver is closed logic
  over open data — new content only adds rules; verb list changes are one
  enum + one grid row + localization keys.
- **Known limitations:** single `default_verb` per entity (not
  state-dependent). If a state needs a different default (open door →
  `close`), the workaround is authoring `default_verb` per state in the
  state block — supported: state block MAY override `default_verb`.
- **Potential improvements:** hover hints after repeated failures (subtle
  hint system reading `attempts`); per-verb cooldown lines to avoid rapid
  spam re-triggering long effects.
