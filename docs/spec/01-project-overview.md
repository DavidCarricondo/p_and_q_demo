# 1. Project Overview

## 1.1 Purpose of this document set

This specification defines a small but architecturally complete **2D Point &
Click Adventure Game demo** to be implemented in **Godot 4.x with GDScript**
(Decision D-001). It is written for an LLM-driven implementation workflow:
every system is described explicitly enough to be built without guessing, and
all content is expressed as structured data wherever reasonable.

Two language rules apply throughout the project:

| Layer | Language |
|-------|----------|
| Specification, architecture, code, identifiers, comments, file names, schemas | **English** |
| Everything a player can read or hear: dialogue, UI text, object/NPC names, descriptions, item names | **Spanish** |

Spanish text is never hardcoded at call sites; it is always referenced through
localization keys (Section 20), even though Spanish is the only shipped
language of the demo.

## 1.2 Product summary

- **Working title:** **«El Bar»** (Decision D-003).
- **Premise:** The player arrives to meet a friend at a pub — but the pub is
  apparently closed. Music and noise leak from inside. The player must figure
  out how to get in and find the friend.
- **Tone:** Comedy. Humor is delivered through dialogue, item descriptions,
  and especially through flavor responses to blocked or absurd interactions.
- **Genre:** Classic 2D point & click adventure (in the tradition of LucasArts
  / Sierra verb-driven adventures).
- **Perspective:** 2D side-view scenes with a background image, walkable
  areas, and depth-scaled characters.
- **Players:** Single player.
- **Input:** Mouse-first (left click = context/interact, right click or verb
  UI = alternative verbs), keyboard shortcuts secondary. Touch is a future
  consideration, not a demo requirement.
- **Session length of demo:** roughly 10–20 minutes for a first-time player.

## 1.3 What the demo is — and is not

The demo is a **vertical slice of systems, not of content**. Its purpose is to
validate that the architecture can carry a full commercial-scale adventure
game. It intentionally contains minimal content:

| Content type | Demo quantity | Full game order of magnitude |
|--------------|---------------|------------------------------|
| Scenes | 2–3 | dozens |
| Playable characters | 1 | 1 (possibly more) |
| NPCs | 2–3 | dozens |
| Interactive scene objects | ~8–15 | hundreds |
| Inventory items | ~4–6 | hundreds |
| Puzzles | 1 (multi-step) | many, interlinked |
| Quests | 1 main quest | main + side quests |
| Complete gameplay loops | 1 (start → puzzle → resolution) | full narrative arcs, multiple endings |

The demo is **not** the final game, **not** a content preview, and **not**
throwaway code: every system built for it is the production system.

## 1.4 Systems the demo must prove

The demo is considered architecturally successful only if all of the
following are implemented as **generic, data-driven systems** exercised by the
demo content (not as demo-specific code):

1. **Movement & scenes** — click-to-walk with pathfinding over walkable
   areas, depth scaling, scene transitions via exits/entry points.
2. **Interaction model** — the full classic verb set (look, talk, use, pick
   up, drop, open, close, push, pull), interaction priorities, blocked
   interactions with feedback, cursor feedback, interaction animations and
   sounds.
3. **Inventory** — add, remove, examine, use item, use item on object, use
   item on NPC, combine items, conditional item behavior.
4. **Dialogue** — data-driven dialogue trees with conditions and effects
   (flags, quest updates, item grants).
5. **NPCs** — state machines, conditional dialogue, movement, scripted
   events, relationship flags; schedule- and NPC-inventory-ready.
6. **Puzzle framework** — generic puzzle state machine; the demo uses one
   simple multi-step puzzle defined purely in data.
7. **Quest system** — one quest with visible progression driven by events.
8. **Event system** — decoupled event bus carrying object, scene, dialogue,
   quest, timed and scripted events; foundation for future cutscenes.
9. **Game state** — a single authoritative state model (scene, object, NPC,
   inventory, quest, dialogue and global flags) that can be serialized.
10. **Save/load-ready state** — full state round-trip (serialize →
    deserialize → identical gameplay state), even if the demo UI exposes only
    a minimal save/load entry point.
11. **Localization-ready content** — all player-facing text behind string
    keys, shipped in Spanish.

## 1.5 Out of scope for the demo

Explicitly excluded (but architecturally anticipated — see Section 32):

- Multiple endings, branching main narrative.
- Cinematic cutscene sequences (the event system must support them later).
- Achievements, Steam integration.
- NPC schedules running in real time (data model prepared, logic deferred).
- Multiplayer of any kind.
- Modding tools (data-driven design keeps the door open).
- Additional languages beyond Spanish (keys make this a content task later).
- Controller/touch input.
- Options/settings menus beyond the minimum (volume, quit).

## 1.6 Target platform & runtime

- **Engine:** Godot 4.x — latest stable 4.x at implementation start; the
  chosen minor version MUST be pinned in `project.godot` and recorded in the
  Decision Log before coding begins.
- **Demo target platforms:** Windows and Linux desktop (macOS export
  expected to work but not a validation target).
- **Resolution baseline:** 1920×1080 backgrounds, engine-scaled; final pixel
  density is an art decision that does not affect architecture.

## 1.7 Success criteria

The demo is "done" when:

1. A player can complete the full gameplay loop in Spanish without hints
   beyond in-game feedback, from launch to quest resolution.
2. Every interactive element in the demo is defined in data files; adding a
   new object, NPC line, or puzzle step requires **no engine-code changes**.
3. Game state survives a save/load round-trip at any point in the loop.
4. The automated test suite (Section 30) passes: schema validation of all
   content data, unit tests of core systems, and at least one scripted
   end-to-end playthrough of the demo loop.
5. A written walkthrough of "how to add a fourth scene with one NPC and one
   puzzle" (Section 32) requires only new data files plus assets.

## 1.8 Stakeholders & workflow

- **Product owner / designer:** the human stakeholder (approves all `D-NNN`
  decisions).
- **Implementer:** an LLM coding agent following this specification.
- **Process:** spec-first; sections of this document are approved
  incrementally before implementation starts. Ambiguities discovered during
  implementation MUST be resolved by adding a Decision Log entry, not by
  silent choices.
