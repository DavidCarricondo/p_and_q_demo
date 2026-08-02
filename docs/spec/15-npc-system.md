# 15. NPC System

NPCs are actors (Sections 6.7, 12) with dialogue bindings, reaction
behavior, and future-ready sociability fields. There is deliberately little
"NPC system" code: an NPC is content — states, rules, dialogues, triggers —
running on the same engines as everything else.

## 15.1 NPC definition schema (extends the actor schema, 12.2)

```jsonc
{
  "id": "npc_bouncer",
  "display_name_key": "npc_bouncer.name",          // → "Portero"
  "walk_speed": 200.0,
  "facings": ["left", "right"],
  "animations": { "idle_left": "…", "walk_left": "…", "talk_left": "…", "mirror_left_right": true },

  "initial_state": "guarding",
  "states": {
    "guarding":   { "sprite_anim": "idle_arms_crossed",
                    "examine_key": "npc_bouncer.look.guarding" },
    "distracted": { "sprite_anim": "idle_looking_away",
                    "examine_key": "npc_bouncer.look.distracted",
                    "interaction_set": "distracted_rules" },
    "annoyed":    { "sprite_anim": "idle_glaring",
                    "examine_key": "npc_bouncer.look.annoyed" }
  },

  "capabilities": { "talkable": {} },

  "dialogues": [                                    // talk resolution: first passing entry wins
    { "conditions": [ { "entity_state": "npc_bouncer", "is": "annoyed" } ],
      "dialogue_id": "dlg_bouncer_annoyed" },
    { "dialogue_id": "dlg_bouncer" }                // unconditional fallback (REQUIRED last entry)
  ],

  "interactions": { /* verb rules — push/pull/use on an NPC are prime joke real estate */ },

  "relationships": { "pc_player": ["stranger"] },   // initial relationship tags (15.4)

  "inventory": [],                                  // NPC-held items (future-ready; validated, may be empty)
  "schedule": []                                    // future-ready placeholder (15.6); MUST be [] in demo
}
```

## 15.2 Talk resolution

`talk` verb → walk to the NPC's `walk_to` → evaluate the `dialogues` list
top-down, start the first entry whose conditions pass. The unconditional
last entry is enforced by lint — an NPC can never be talk-dead (Pillar 1).

## 15.3 NPC state changes & scripted behavior

- NPC states change only via `set_entity_state` effects (from dialogue
  options, triggers, puzzle steps) — same as objects. State drives idle
  animation, examine text, interaction set, and dialogue selection: one
  mechanism, four visible consequences (Pillar 4).
- Scripted NPC events (walking off, reacting to the player entering, being
  hit by a thrown flyer) are sequences/triggers using `move_actor`,
  `face_actor`, `say_line`, `play_anim` — nothing NPC-specific.
- Reactive barks: triggers matching events (e.g., `interaction_performed`
  on `obj_bar_door` while the bouncer is `guarding`) with `say_line` —
  NPCs comment on what the player does without a dialogue session.

## 15.4 Relationships

Lightweight and flag-based (no numeric affinity simulation):

- `relationships` seeds per-target **tag lists** into entity vars at new
  game (`npc_bouncer.vars.rel_pc_player = ["stranger"]`).
- Effects add/remove tags via `set_entity_var`; conditions test membership
  with `{ "entity_var": ["npc_bouncer", "rel_pc_player"], "contains": "respects" }`
  (the `contains` leaf operator exists for array vars — addition to the
  D-007 leaf table, recorded in Appendix B).
- Numeric attitudes, when needed, are ordinary int vars
  (`times_annoyed`) — already demonstrated.

## 15.5 NPC inventory (future-ready)

`inventory` lists item IDs the NPC conceptually holds. In the demo it may
seed content (the friend holds the item that ends the quest) but has no
dedicated UI; giving/taking is authored with `use_item` rules + `add_item`/
`remove_item` effects plus an NPC `inventory` mutation op reserved for the
future (`npc_give_item` — NOT implemented in demo; listed in the roadmap).

## 15.6 Schedules (future-ready design, demo-inert)

Reserved schema so future content needs no migration:

```jsonc
"schedule": [ { "at": "22:00", "room": "room_bar_interior", "marker": "mk_bar_stool",
                "state": "drinking" } ]
```

Requires a game clock (`meta.clock`) and a ScheduleSystem issuing
`move_entity`/`set_entity_state` effects — both roadmap items (Section 32).
The demo validator accepts only `[]`, making the field's existence free.

## 15.7 Extensibility analysis

- **Demo requirements:** 2–3 NPCs; the bouncer exercises states +
  conditional dialogue + escalation; the friend exercises quest
  participation + NPC-seeded item; at least one reactive bark trigger.
- **Future requirements:** dozens of NPCs, schedules, relationship arcs,
  NPC-to-NPC scripted scenes, crowds.
- **How the architecture supports expansion:** NPCs are data; every NPC
  behavior reuses the four shared engines (state, interaction, dialogue,
  events). NPC-to-NPC scenes are sequences with two actor IDs — possible
  today.
- **Known limitations:** no autonomous behavior loop (idle fidgets are
  animation-level, not decision-level); relationship tags are per-NPC vars,
  not a queryable global graph (fine until systemic social gameplay is
  wanted).
- **Potential improvements:** the ScheduleSystem (15.6); a bark manager
  with cooldowns to prevent joke fatigue; a relationship debug panel.
