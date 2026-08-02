# 13. Inventory System

The inventory holds item entities (Section 6.1). All behavior — using,
combining, examining, conditional responses — is authored in item data and
resolved through the standard interaction pipeline (Section 11); the
inventory itself is just the ordered `GameState.inventory` list plus UI.

## 13.1 Item definition schema

```jsonc
{
  "id": "item_coin",
  "display_name_key": "item_coin.name",            // → "Moneda dudosa"
  "icon": "res://assets/items/coin.png",           // 96×96 inventory icon
  "examine_key": "item_coin.look",                 // supports .1/.2/… variants
  "droppable": false,                              // default false; true enables "Soltar"
  "world_object": "obj_coin_under_grate",          // portable twin (Section 6.6); null if scripted-only

  "use_alone": {                                   // "Usar" with no target
    "effects": [ { "op": "say_line", "speaker_id": "pc_player",
                   "text_key": "item_coin.use_alone" } ]
  },

  "use_on": {                                      // item-side rules (resolver step 3c)
    "npc_bouncer": {
      "conditions": [ { "quest_stage": "quest_find_friend", "is": "get_inside" } ],
      "effects": [ { "op": "start_dialogue", "dialogue_id": "dlg_bouncer_bribe" } ],
      "blocked": { "effects": [ { "op": "say_line", "speaker_id": "pc_player",
                                  "text_key": "item_coin.use_on.npc_bouncer.blocked" } ] }
    }
  },

  "combine": {                                     // registered on ONE item of the pair (lint: duplicates)
    "item_flyer": {
      "result": "item_flyer_cone",                 // both inputs removed, result added
      "effects": [ { "op": "say_line", "speaker_id": "pc_player",
                     "text_key": "item_coin.combine.item_flyer" } ]
    }
  }
}
```

Rules are the Section 11.3 shape; `conditions`/`blocked` work identically —
**conditional item behavior** is just conditions on these rules.

## 13.2 Operations

| Operation | Path |
|-----------|------|
| **Add** | `add_item` effect (from `pick_up` capability, dialogue rewards, scripts). Emits `item_added`; UI plays a brief highlight. |
| **Remove** | `remove_item` effect (consumed, given away, combined). Emits `item_removed`. |
| **Examine** | `look` verb on an item slot → `say_line` with `examine_key` (variants supported — re-examining can escalate jokes, Pillar 2). |
| **Use alone** | `use` verb on an item slot → `use_alone` rule, else default response («No sé usar esto así, sin más.» — from `default_responses`). |
| **Use on world/NPC** | Select item (click it with `use`, or left-click = select) → cursor carries icon → click target → resolver (Section 11.4) with target-side `use_item` first, item-side `use_on` second, default response floor last. |
| **Combine** | With item selected, click another inventory item. Combine rules are looked up on either item (validated single-registration). No rule → default response (comedy floor). Result: inputs removed, `result` added, `items_combined` emitted. |
| **Drop** | `drop` verb, only if `droppable`. Spawns/moves the `world_object` twin to the PC's position in the current room (`move_entity` + state restore). Non-droppable items get a flavor refusal (authored or default). |

Selection rules: one item selected at most; right-click or Esc clears;
selection auto-clears after any resolved intent.

## 13.3 UI contract (details in Section 18)

- Persistent inventory strip in the bottom bar (right of the verb grid):
  8 visible slots, scroll arrows appear beyond 8 (architecture assumes
  hundreds — the strip is a window over the ordered list, never a cap).
- New-item feedback: slot flash + `sfx_item_get`.
- Hovering a slot shows the item name in the sentence line.

## 13.4 Extensibility analysis

- **Demo requirements:** 4–6 items; ≥1 combine pair; ≥1 use-on-object, ≥1
  use-on-NPC, ≥1 droppable item, conditional behavior on ≥1 rule (final
  list in Part V).
- **Future requirements:** hundreds of items, item categories/sorting,
  multi-step combine chains, NPC-held items visible in dialogue.
- **How the architecture supports expansion:** items are closed data files;
  combine chains are just results that themselves have combine rules; the
  ordered-list + windowed-UI model scales without change.
- **Known limitations:** no item quantities (singleton rule, Section 6.3) —
  «tres monedas» would be three IDs or a counter var on one item, chosen
  per case; no item weight/capacity concepts (genre-alien, not planned).
- **Potential improvements:** an inventory sort/pin UI once counts grow; a
  "recently used" affordance; combine-hint sparkle after N failed combine
  attempts (reads `attempts`, honors Pillar 3 without hand-holding).
