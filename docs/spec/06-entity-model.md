# 6. Entity Model

This section defines the shared model for everything the player can see,
touch, carry, or talk to. One uniform anatomy — **definition (L0) + runtime
state overlay (L1)** — covers scene objects, NPCs, the player character, and
inventory items, so every later system (interactions, dialogue, saves) works
on one shape instead of four.

## 6.1 Entity taxonomy

| Kind | ID prefix | Examples («El Bar») | Lives in |
|------|-----------|---------------------|----------|
| **Room** | `room_` | `room_street`, `room_alley`, `room_bar_interior` | Section 10 |
| **Scene object** | `obj_` | `obj_bar_door`, `obj_neon_sign`, `obj_dumpster` | this section |
| **Actor** — player character | `pc_` | `pc_player` | this section + 12 |
| **Actor** — NPC | `npc_` | `npc_bouncer`, `npc_friend` | this section + 15 |
| **Inventory item** | `item_` | `item_coin`, `item_flyer` | this section + 13 |

Non-entity content (dialogues `dlg_`, quests `quest_`, puzzles `puzzle_`,
triggers `trg_`, sounds `sfx_`/`music_`/`amb_`, cursors, entry points) is
defined in its own sections but follows the same ID rules (6.2).

> Demo entity names above are illustrative placeholders; the authoritative
> demo cast is defined in Part V.

## 6.2 Identity rules

- Every entity has a globally unique, immutable **ID**: English,
  `snake_case`, kind-prefixed (`obj_bar_door`). IDs never contain Spanish,
  spaces, or uppercase.
- IDs are the only cross-reference mechanism in data, saves, events, and
  tests. Renaming an ID is a breaking change and requires a migration note.
- `ContentDB` rejects startup on duplicate IDs or dangling references.
- Player-facing names are **not** IDs: each entity has a
  `display_name_key` resolving to Spanish text (e.g., `obj_bar_door.name` →
  «Puerta del bar»). Localization key conventions: Section 20.

## 6.3 Definition vs. runtime state

Two strictly separated halves:

- **Definition (L0, immutable):** everything authorable — states, sprites,
  interaction rules, dialogue references, capability blocks. Loaded once by
  `ContentDB`.
- **Runtime state overlay (L1, mutable, saved):** the minimal facts that can
  change during play. Stored centrally in `GameState` (Section 7), *not* on
  nodes, keyed by entity ID:

| Runtime field | Applies to | Meaning |
|---------------|-----------|---------|
| `state` | all | current named state (see 6.4) |
| `room_id` | actors, objects | where the entity currently is (`null` = nowhere/hidden; `"inventory"` is expressed via inventory list, not here) |
| `position`, `facing` | actors | last known placement in the room |
| `vars` | all | open dictionary of entity-scoped variables (`int`/`bool`/`String`) for counters like "times knocked" |

Entities are **singletons**: exactly one conceptual instance per ID. (See
6.8 Known limitations for the multi-instance consequence.)

## 6.4 Named states

Every entity definition declares a finite set of **named states** (English,
`snake_case`) and an `initial_state`. A state bundles presentation and
behavior overrides:

```jsonc
// Format-agnostic pseudo-data; concrete serialization is Decision D-006 (Section 9).
{
  "id": "obj_bar_door",
  "display_name_key": "obj_bar_door.name",        // → "Puerta del bar"
  "initial_state": "closed",
  "states": {
    "closed": {
      "sprite": "bar_door_closed",
      "examine_key": "obj_bar_door.look.closed",  // → "Cerrada a cal y canto. Pero la música sale por las rendijas…"
      "interaction_set": "closed_rules"
    },
    "open": {
      "sprite": "bar_door_open",
      "examine_key": "obj_bar_door.look.open",
      "interaction_set": "open_rules",
      "on_enter_effects": [ { "op": "play_sfx", "sfx": "sfx_door_creak" } ]
    }
  },
  "capabilities": { "openable": { "starts_locked": true } },
  "interactions": { /* verb rules per interaction_set — schema in Section 11 */ }
}
```

Rules:

- State names are content-facing code, so **English** (`closed`, `open`,
  `taken`, `angry`); the player only ever sees localized text.
- State transitions happen **only** via the `set_entity_state` effect op
  (Section 8) — never by presentation code — and emit
  `entity_state_changed` events.
- A state may declare `on_enter_effects` / `on_exit_effects` (effect lists,
  run through the standard queue).
- Anything not overridden by the current state falls back to the entity's
  top-level defaults.

## 6.5 Capability blocks

Instead of subclass hierarchies, an entity definition opts into
**capability blocks** — declarative bundles that grant default interaction
behavior, all overridable per entity:

| Capability | Grants (defaults) | Notes |
|------------|-------------------|-------|
| `portable` | `pick_up` puts `grants_item_id` into inventory, sets object state to `taken` (hidden); `drop` reverses it in the current room | links a scene object to its inventory-item twin (6.6) |
| `openable` | `open`/`close` toggle `closed`/`open`; optional `starts_locked` + `unlocked_by` (item ID or flag) | locked attempts route to blocked-interaction responses (Section 11) |
| `pushable` | `push`/`pull` play a strain animation and a default flavor line; real movement effects are authored per entity | default is comedic refusal, honoring Pillar 1 |
| `container` | `open` reveals contained item IDs (future-ready; unused in demo unless Part V says otherwise) | |
| `talkable` | `talk` starts `dialogue_id` | NPCs virtually always have it; objects MAY (talking to a door is a joke opportunity) |

Capabilities are sugar: each expands to ordinary interaction rules at
`ContentDB` load time, so the `InteractionResolver` (Section 11) sees one
uniform rule model. Hand-authored rules always override capability defaults.

## 6.6 Scene objects ↔ inventory items

A thing that exists both in the world and in the pocket is **two entities**:
a scene object (`obj_coin_under_grate`) and an item (`item_coin`), linked by
the `portable` capability. Rationale: the two halves have different
presentation (room sprite vs. inventory icon), different interactions
(world verbs vs. combine/use-on), and different lifecycles. Items are
specified fully in Section 13.

## 6.7 Actors

The player character and NPCs share one actor model on top of the common
anatomy: a walk-animation set (idle/walk × facing), `walk_speed`, a
`talk_anim`, and scaling behavior from the room's depth data (Section 10).
The player character is distinguished only by being input-driven; NPCs add
dialogue bindings, relationship flags, movement directives, and
schedule-ready fields (Section 15). Cutscene ops can drive the player
character exactly like any NPC — required for future cinematics.

## 6.8 Extensibility analysis

- **Demo requirements:** ~8–15 objects, 2–3 NPCs, ~4–6 items, each with a
  handful of states; capability defaults keep authoring cheap.
- **Future requirements:** hundreds of entities, richer per-state
  presentation (light layers, particles), NPC inventories, containers.
- **How the architecture supports expansion:** uniform anatomy + capability
  expansion means new content is pure data; new *capabilities* are one
  expansion function each, additive to the loader.
- **Known limitations:** entities are singletons — no "three identical
  mugs" without three IDs. Acceptable for the genre (adventure objects are
  hand-authored anyway); a future `instance_of` template field could add
  stamping without breaking the model. Entity `vars` are untyped by schema —
  discipline comes from naming conventions (Section 27) and tests.
- **Potential improvements:** schema-declared `vars` with types and
  defaults; a `ContentDB` report listing entities lacking custom look lines
  (comedy-coverage linting, per Pillar 2).
