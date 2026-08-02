# 9. Data-Driven Content Architecture

This section defines how all L0 content is organized, referenced, validated,
and loaded. Two format decisions are recorded here: **D-006** (serialization
format) and **D-007** (condition grammar).

## 9.1 Content corpus

All game content lives under `data/`, one domain per subdirectory, one
entity/definition per file (small files diff well and suit LLM authoring):

```
data/
  game.<ext>                # global config: starting room/entry, starting inventory, defaults
  rooms/room_street.<ext>
  objects/obj_bar_door.<ext>
  actors/pc_player.<ext>
  actors/npc_bouncer.<ext>
  items/item_coin.<ext>
  dialogues/dlg_bouncer.<ext>
  quests/quest_find_friend.<ext>
  puzzles/puzzle_enter_bar.<ext>
  triggers/trg_street_first_enter.<ext>
  sequences/seq_intro_street.<ext>
  defaults/default_responses.<ext>   # per-verb fallback flavor lines (Section 11)
  audio/audio_registry.<ext>         # sound ID → asset path + bus
  locale/es.csv                      # localization table (Section 20)
```

`<ext>` is fixed by D-006 below. File name always equals the contained ID.

## 9.2 Decision D-006 — serialization format

**Approved: JSON** (Appendix A, D-006). `<ext>` is `.json` throughout.
Rules:

- UTF-8, two-space indent, keys in the order given by Appendix B schemas
  (deterministic formatting keeps diffs clean).
- Comments are not part of JSON; authoring guidance lives in Appendix B and
  in optional `"_note"` string fields, which validators ignore.
- `ContentDB` parses each file and immediately converts it into a typed,
  read-only in-memory definition; raw dictionaries never leak past the
  loader.
- Rejected alternatives (Godot `.tres` Resources; hybrid) and rationale are
  recorded in Appendix A.

## 9.3 Decision D-007 — condition grammar

Conditions appear in interaction rules, dialogue options, triggers, puzzle
steps, and `if` ops. **Approved grammar (Appendix A, D-007): a structured
tree**, not a string DSL — schema-validatable, unambiguous, and trivially
evaluated. Leaf conditions map 1:1 to the `GameStateService` query API
(Section 7.4):

```jsonc
// Leaves
{ "flag": "street.knows_password", "is": true }
{ "flag": "bar.patience", "gte": 3 }                  // gte | lte | gt | lt | is
{ "has_item": "item_coin" }
{ "entity_state": "obj_bar_door", "is": "closed" }
{ "entity_var": ["npc_bouncer", "times_annoyed"], "gte": 2 }
{ "entity_var": ["npc_bouncer", "rel_pc_player"], "contains": "respects" }   // array vars (Section 15.4)
{ "in_room": "room_street" }
{ "quest_stage": "quest_find_friend", "is": "get_inside" }
{ "puzzle_step": ["puzzle_enter_bar", "learn_password"], "is": "done" }
{ "node_visits": "dlg_bouncer.intro", "gte": 1 }
{ "attempts": ["obj_bar_door", "open"], "gte": 3 }

// Composites (arbitrarily nested)
{ "all": [c1, c2, …] }    // logical AND
{ "any": [c1, c2, …] }    // logical OR
{ "not": c }
```

An empty/absent `conditions` field means *always true*. A `conditions`
array at any call site is implicitly `all`.

## 9.4 Reference integrity rules

`ContentDB` enforces these at load (startup and CI); any violation is fatal
with `file / id / field` in the message:

1. Every ID referenced anywhere (`entity_id`, `item_id`, `dialogue_id`,
   `room_id`, `sfx_id`, …) exists in the corpus.
2. Every field named `*_key` exists in the Spanish localization table.
3. Every sprite/animation/marker/entry referenced by a room or actor exists
   in the corresponding asset or room definition.
4. Effect ops and event names come from the closed catalogs (Section 8);
   condition leaves from the grammar above.
5. IDs are unique across the whole corpus and match their file names and
   kind prefixes (Section 6.2).
6. **Lints (warnings, CI-fatal):** flags read but never written; dialogue
   nodes unreachable from their tree root; objects lacking a custom look
   line (Pillar 2 coverage); puzzle steps with an empty `clue_refs` list
   (Pillar 3 honesty).

## 9.5 Schemas and validation implementation

- Each content domain has an explicit schema (required/optional fields,
  types, enums) written as a GDScript validator module under
  `core/validation/`, one file per domain, plus the cross-reference pass.
  (JSON Schema files would duplicate this; a single implementation in the
  language that also loads the data keeps validator and loader in lockstep.)
- Appendix B mirrors every schema in human-readable form and is the
  normative reference for authors; validators MUST match Appendix B.
- Validation runs: (a) at every game startup in debug builds, (b) headless
  via CI (`godot --headless --script validate.gd`), (c) optionally skipped
  in release builds for load time — content shipped is content validated.

## 9.6 ContentDB

- Loads the entire corpus at startup into immutable, typed in-memory
  definitions indexed by ID (`get_object(id)`, `get_room(id)`, … — one
  getter per domain, all returning read-only structures).
- Expands capability blocks into interaction rules at load (Section 6.5).
- Total corpus size even for the full game (hundreds of entities) is
  trivially small (< a few MB); whole-corpus loading is deliberate — no
  streaming complexity, and every cross-reference is checkable at once.
- **Hot-reload (dev convenience, future):** re-run load + validation on file
  change; feasible because definitions are immutable and state is separate.

## 9.7 Extensibility analysis

- **Demo requirements:** the corpus above with ~30–40 small files; all six
  lint rules active.
- **Future requirements:** hundreds of files (layout already scales — flat
  per-domain directories with prefixed names sort and search well),
  modding, localization to more languages.
- **How the architecture supports expansion:** one-file-per-ID means merge
  conflicts are rare and diffs reviewable; schemas + lints keep quality
  mechanical as authors multiply; a mod is an overlay corpus loaded after
  the base with the same validation (roadmap, Section 32).
- **Known limitations:** whole-corpus load precludes lazy content DLC-style
  packaging (irrelevant at this genre's scale); one-file-per-ID makes bulk
  refactors (renaming a flag across 50 files) a scripted search-replace —
  mitigated by everything being plain text.
- **Potential improvements:** a `contentdb report` CLI (entity counts,
  coverage stats, orphan detection); ID autocompletion via a generated
  index file for editor tooling.
