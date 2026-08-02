# 12. Character & Movement System

Movement covers click-to-walk, pathfinding, facing, depth scaling, and the
actor animation contract. One walker implementation serves the player
character and every NPC (`move_actor` op drives NPCs and cutscene movement
through the identical code path).

## 12.1 Click-to-walk

1. Left-click on walkable ground (no hotspot picked) → intent `walk(point)`.
2. `NavigationServer2D` computes a path inside the room's baked walkable
   region (Section 10.3). Click outside the walkable area → path to the
   **nearest reachable point** (Godot's closest-point query); no complaint
   line for plain walking (Pillar 5 — only *interactions* get flavor).
3. A new walk/interaction click at any time replaces the current path
   immediately — input is never dead while walking.
4. Arrival tolerance: 4 px. On arrival with a pending interaction, the
   interaction fires (Section 11.4 step 2).

## 12.2 Actor model (presentation contract)

Every actor (`pc_*`, `npc_*`) provides in its definition:

```jsonc
{
  "id": "pc_player",
  "display_name_key": "pc_player.name",
  "walk_speed": 260.0,                  // px/s at scale 1.0; multiplied by depth scale
  "facings": ["left", "right", "up", "down"],
  "animations": {
    "idle_left": "anim_idle_left",      // idle_* and walk_* REQUIRED per declared facing
    "walk_left": "anim_walk_left",
    "talk_left": "anim_talk_left",      // talk_* required for speakers
    "interact":  "anim_interact",       // generic reach (Section 11.5)
    "...": "..."
  },
  "portrait": null                      // reserved for future dialogue portraits
}
```

- **Facing** is one of the four cardinal directions, chosen from path
  direction while walking and from the interaction target when arriving.
  Left/right MAY be one mirrored sprite set (an `"mirror_left_right": true`
  flag on the animation block).
- **Depth scaling** (Section 10.4) applies to sprite scale and
  `walk_speed` continuously along the path.
- `ActorView` (L3) owns tweens/animation playback only; position and
  facing truth is written back to `GameState` (entity overlay) at walk end
  and room transitions — sufficient granularity for saves (saving mid-walk
  stores the last settled position; acceptable and deterministic).

## 12.3 NPC movement

- NPCs move only when directed: `move_actor` effects (from triggers,
  dialogues, sequences). There is no autonomous wandering in the demo.
- The walker refuses (logs, skips op) if the NPC's current room ≠ the room
  being rendered — offscreen movement is instead expressed as
  `move_entity` (instant relocation), keeping offscreen simulation trivial.
- Future schedules (Section 15.6) will layer a directive queue on the same
  primitives (`move_entity` between rooms; `move_actor` within the visible
  room).

## 12.4 Collision & obstacles

- The walkable polygon set *is* the collision model — actors cannot leave
  it, so no physics bodies are needed for movement.
- Actor-vs-actor: actors do **not** collide (classic genre behavior;
  prevents NPC bodies from soft-locking narrow rooms). Social blocking
  («el portero no te deja pasar») is authored as conditional exits or
  region triggers, not physics.
- Dynamic obstacles (an object that starts blocking a path) are expressed
  as walkable `holes` toggled with the owning entity's state — the
  navigation region rebakes on `entity_state_changed` for entities that
  declare a `nav_hole` block (rebake is cheap at this scale).

## 12.5 Scene-transition movement

Clicking an exit = interaction on the exit hotspot: walk to its `walk_to`,
then the `SceneManager` transition (Section 10.5). Arriving through an
entry places the actor at the entry position/facing before fade-in — the
player never sees a teleport.

## 12.6 Extensibility analysis

- **Demo requirements:** PC walking in 3 rooms; ≥1 scripted NPC walk; one
  state-dependent nav hole is OPTIONAL (only if Part V's puzzle uses one).
- **Future requirements:** crowds/schedules, followers, running
  (double-click), touch input.
- **How the architecture supports expansion:** one walker + effect-driven
  directives means schedules/followers are new *issuers* of existing ops;
  double-click-to-run is an input-layer multiplier on `walk_speed`.
- **Known limitations:** four-facing sprites (no 8-way or true-perspective
  rotation — a content choice, not architectural); no local avoidance
  (actors overlap when paths cross — accepted genre convention).
- **Potential improvements:** footstep SFX tied to walk-cycle frames via
  animation events; per-room surface types (wood/asphalt) selecting
  footstep sets; camera follow for rooms wider than the canvas (room
  `size[0] > 1920` triggers a scrolling camera — schema already permits it).
