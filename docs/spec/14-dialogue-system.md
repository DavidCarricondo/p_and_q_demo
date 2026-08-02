# 14. Dialogue System

Dialogues are data-defined trees walked by the `DialogueEngine` (L1) and
presented by the `DialogueService` + UI (L2/L3). Everything dynamic —
option availability, branching, side effects, memory of what was said —
flows through conditions (D-007), effects (Section 8.3), and the dialogue
counters in `GameState` (Section 7.2).

## 14.1 Dialogue definition schema

```jsonc
{
  "id": "dlg_bouncer",
  "start": "intro",                       // or a list of conditional entry points, first match wins:
  // "start": [ { "conditions": [ ... ], "node": "after_bribe" }, { "node": "intro" } ]

  "nodes": {
    "intro": {
      "type": "line",
      "speaker": "npc_bouncer",
      "text_key": "dlg_bouncer.intro",    // .1/.2/… variants + "variants" mode, as in say_line
      "variants": "sequence",             // keyed to node_visits
      "effects": [],                      // run when the node is entered
      "next": "menu"
    },

    "menu": {
      "type": "choice",
      "options": [
        {
          "id": "opt_pass",
          "text_key": "dlg_bouncer.menu.opt_pass",
          "conditions": [ { "flag": "street.knows_password", "is": false } ],
          "once": false,                  // true → hidden after being chosen
          "next": "ask_pass"
        },
        {
          "id": "opt_joke",
          "text_key": "dlg_bouncer.menu.opt_joke",
          "once": true,
          "effects": [ { "op": "inc_entity_var", "entity_id": "npc_bouncer",
                         "key": "times_annoyed" } ],
          "next": "joke_reaction"
        },
        { "id": "opt_bye", "text_key": "dlg_bouncer.menu.opt_bye", "next": "@end" }
      ]
    },

    "joke_reaction": {
      "type": "branch",                   // silent router: first passing case wins
      "cases": [
        { "conditions": [ { "entity_var": ["npc_bouncer", "times_annoyed"], "gte": 3 } ],
          "next": "fed_up" },
        { "next": "mild_reaction" }       // unconditional default case
      ]
    },

    "fed_up": {
      "type": "line",
      "speaker": "npc_bouncer",
      "text_key": "dlg_bouncer.fed_up",
      "effects": [ { "op": "set_entity_state", "entity_id": "npc_bouncer", "state": "annoyed" } ],
      "next": "@end"
    }
  }
}
```

**Node types (closed set):** `line` (one speaker utterance; `next` required),
`choice` (player options; ≥1 option must always pass conditions — lint),
`branch` (invisible conditional router), and the pseudo-target `"@end"`.
Sub-dialogues: a `line`/`branch` may instead specify
`"next_dialogue": "dlg_other"` (tail-call; no return stack in v1).

## 14.2 Engine semantics (binding)

1. `start_dialogue` effect → `DialogueService` opens a session:
   `dialogue_started`, input mode switches to dialogue UI, speakers face
   each other (`face_actor` implicit).
2. Entering a node: increment `node_visits`, run node `effects` (through
   the standard queue — a dialogue can hand out items, change states,
   even `change_room`, which force-ends the session cleanly), then present.
3. `line`: text shows with the speaker's talk animation; advance on click /
   `skip_line`; auto-advance timeout is a per-line optional
   `"duration_sec"` (default: reading-speed formula ~ 0.09 s/char,
   min 1.6 s, only when `"auto": true`).
4. `choice`: options filtered by `conditions` and `once` (via
   `choices_taken`); chosen option increments `choices_taken`, runs its
   `effects`, then goes to `next`. Exhausted/failing options are hidden
   (never greyed — hiding keeps menus clean; a lint enforces one always-
   available option per menu, conventionally a farewell).
5. `"@end"`: `dialogue_ended`, input returns to free play, pending effect
   queue drains first.
6. Dialogue text keys support the same `.n` variants + `variants` mode as
   `say_line`, keyed to `node_visits` — repeated conversations stay funny
   («¿Otra vez tú?»).

## 14.3 Conditional dialogue patterns (authoring guidance)

- **Progress-aware greetings:** conditional `start` list (schema above) —
  the NPC opens differently after key events (Pillar 4: no regressed
  lines).
- **Knowledge gating:** options conditioned on flags/quest stages —
  the player can only ask about what the character could know.
- **Escalation:** entity vars incremented by options + `branch` thresholds
  (the bouncer's patience) — the demo's signature comedic device.
- **One-shot gags:** `once: true` options.

## 14.4 Extensibility analysis

- **Demo requirements:** 2–3 dialogue trees (bouncer, friend, +1), each
  ≤ ~20 nodes; every node type and every pattern in 14.3 used at least
  once.
- **Future requirements:** large branching trees (hundreds of nodes),
  barks (one-liners outside sessions — already covered by `say_line`),
  voice-over, portraits, localization to more languages.
- **How the architecture supports expansion:** trees are flat node maps —
  size is unbounded; stable `dlg.node` IDs give VO files and translators a
  permanent address; `speaker` is any actor ID, so multi-NPC scenes work
  today.
- **Known limitations:** no return-stack for sub-dialogues (tail-call
  only) — nested topic menus are authored as explicit `next` back-edges;
  no mid-line interruption system (genre-atypical anyway).
- **Potential improvements:** a `"return"` pseudo-target with a call
  stack if topic-menu authoring gets heavy; a graphviz export of trees
  from `ContentDB` for design review; per-speaker text colors already
  planned in Section 18.
