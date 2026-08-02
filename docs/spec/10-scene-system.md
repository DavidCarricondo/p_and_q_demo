# 10. Scene System (Rooms)

A **Room** is one gameplay location: background art, walkable space,
hotspots, placed entities, entries/exits, audio, and room-scoped triggers.
Rooms are pure data (D-006 JSON); the engine instantiates a generic
`RoomView` scene and populates it from the definition. There is **no
per-room GDScript file** — room behavior is triggers + effects.

## 10.1 Room definition schema

```jsonc
{
  "id": "room_street",
  "display_name_key": "room_street.name",        // → "Calle del bar" (used by save UI, future map)
  "background": "res://assets/rooms/street/bg.png",

  "size": [1920, 1080],                          // logical canvas, matches background

  "walkable": {
    "polygons": [ [[120, 780], [1800, 780], [1860, 1040], [80, 1040]] ],
    "holes":    [ [[900, 820], [1020, 820], [1020, 900], [900, 900]] ]   // e.g., a lamppost base
  },

  "depth_scale": { "y_top": 700, "scale_top": 0.55, "y_bottom": 1080, "scale_bottom": 1.0 },

  "entries": [
    { "id": "entry_default", "position": [200, 900], "facing": "right" },
    { "id": "entry_from_alley", "position": [1700, 850], "facing": "left" }
  ],

  "exits": [
    {
      "id": "exit_to_alley",
      "polygon": [[1840, 700], [1920, 700], [1920, 1000], [1840, 1000]],
      "target_room": "room_alley",
      "target_entry": "entry_from_street",
      "cursor": "exit_right",
      "conditions": [],                          // optional; failing → blocked feedback (Section 11)
      "blocked_text_key": null
    }
  ],

  "placements": [                                 // initial entity placement (runtime may differ)
    { "entity_id": "obj_bar_door", "position": [960, 760] },
    { "entity_id": "obj_neon_sign", "position": [960, 300] },
    { "entity_id": "npc_bouncer", "position": [1100, 840], "facing": "left" }
  ],

  "hotspots": [                                   // interactable regions with no entity of their own
    {
      "id": "hs_street_window",
      "display_name_key": "hs_street_window.name",
      "polygon": [[300, 500], [460, 500], [460, 660], [300, 660]],
      "interactions": { /* verb rules, same schema as entities — Section 11 */ },
      "walk_to": [380, 830]                       // where the PC stands to interact
    }
  ],

  "regions": [                                    // invisible walk-in areas → events for triggers
    { "id": "rg_near_door", "polygon": [[860, 760], [1060, 760], [1060, 960], [860, 960]] }
  ],

  "markers": [ { "id": "mk_street_center", "position": [960, 880] } ],  // for move_actor ops

  "audio": { "music": "music_street_theme", "ambient": "amb_street_night" },

  "on_first_enter": [],                           // sugar: expands to a fire_limit-1 trigger
  "on_enter": [],                                 // sugar: unlimited trigger on room_entered
  "on_exit": []
}
```

## 10.2 Concepts and rules

- **Hotspots vs. objects.** A scene *object* (Section 6) is an entity with
  states and possibly an item twin; a *hotspot* is scenery with interactions
  but no lifecycle (a window, graffiti, the moon). Both share the same
  interaction-rule schema and both MUST have a `display_name_key` and at
  least a look line (Pillar 2 lint).
- **Every interactable declares `walk_to`** (a point) — the PC walks there
  (and faces the target) before the interaction runs. Entities' `walk_to`
  is part of their placement; a missing `walk_to` means "interact from
  anywhere" (used for the skybox-type jokes: the moon).
- **Exits are hotspots with transition semantics.** Conditional exits (a
  locked door) either run their blocked feedback or, when passable, trigger
  the transition. An exit can also be reached by an effect
  (`change_room`) — e.g., the bouncer throwing the player out.
- **Regions** publish `region_entered` / `region_exited` events (payload:
  `region_id, actor_id`) consumed by triggers; they have no cursor and are
  invisible.
- **Placements are initial only.** Runtime truth for "what is in this room"
  is `GameState` (`entities.<id>.room_id` overlay, falling back to authored
  placement). `RoomView` renders the runtime truth — so an object picked up
  yesterday stays gone after save/load with zero extra logic.

## 10.3 RoomView (L3) construction

`SceneManager.load_room(room_id, entry_id)` instantiates the generic
`RoomView` and, from data:

1. Background `Sprite2D` (z-index base layer).
2. `NavigationRegion2D` baked from `walkable.polygons` minus `holes`
   (runtime baking via `NavigationServer2D`; no hand-edited navmesh assets —
   Section 2.4 text-authorable constraint).
3. A Y-sorted container (`Node2D.y_sort_enabled`) holding entity views:
   each placed object/actor becomes an `EntityView` node (sprite +
   `Area2D` from its current state's sprite/hotspot data).
4. Hotspot/exit/region `Area2D` nodes with their polygons.
5. Audio: `AudioService.set_room_audio(music, ambient)` (crossfades;
   unchanged tracks keep playing across rooms — bar music must not restart
   when stepping outside and back).

## 10.4 Depth scaling

Actor scale is linearly interpolated from `y_top → scale_top` to
`y_bottom → scale_bottom` based on the actor's feet Y. Walk speed is
multiplied by current scale so distant (small) characters do not appear to
glide. Values outside the band clamp. Rooms without perspective use
`scale_top == scale_bottom == 1`.

## 10.5 Transition sequence (binding order)

1. Input soft-locks; `room_exited` publishes.
2. Fade out (0.3 s default; per-exit override allowed later).
3. Old `RoomView` frees; `GameState.current_room_id` updates; PC overlay
   gets the entry position/facing.
4. New `RoomView` builds (10.3); `game_loaded`-style presentation sync.
5. Fade in; `room_entered` publishes (`first_time` computed from a
   `meta`-scoped flag the SceneManager sets); input unlocks after the
   effect queue drains (intro triggers may run first).

## 10.6 Extensibility analysis

- **Demo requirements:** 3 rooms (street, alley, bar interior — final list
  in Part V), single walkable polygon each plus at most one hole, one
  conditional exit (the bar door), regions for at least one walk-in gag.
- **Future requirements:** dozens of rooms, parallax layers, animated
  backgrounds, dynamic obstacles, room variants by time/story phase.
- **How the architecture supports expansion:** rooms are closed data files —
  new rooms touch zero code; room variants are entity states + conditional
  audio/triggers; parallax/animated backgrounds extend the `background`
  field into a layer list (additive schema change, `schema_version` bump).
- **Known limitations:** single navigation polygon set per room (no moving
  platforms/one-way paths — irrelevant to genre); no streaming (whole room
  loads at once — fine at 2D scale); `first_time` semantics rely on the
  flag namespace rather than a dedicated visited-rooms set.
- **Potential improvements:** authored polygon debug overlay (F3 view
  showing walkable/hotspot/region shapes over the running room — high value
  for LLM-authored coordinates); a coordinate-picking helper tool; per-exit
  transition styles (door-open animation into camera).
