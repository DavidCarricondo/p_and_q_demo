# 29. Content Pipeline & Tooling

How content gets authored, validated, and into the game — optimized for a
text-first, LLM-driven workflow where "open the editor and drag things"
is the exception, not the rule.

## 29.1 Authoring workflow (the loop)

1. **Write data**: add/edit JSON under `data/` + Spanish rows in
   `locale/es.csv` (spec section for the domain + Appendix B schema at
   hand).
2. **Validate**: `godot --headless --script tools/validate.gd` — schema,
   cross-reference, and lint report in seconds; fix until clean.
3. **Run**: launch; use debug tools (29.3) to jump straight to the content
   under test.
4. **Test**: unit/content tests locally; the E2E golden path in CI.

Placeholder-first: content is playable the moment step 2 passes, using
generated placeholder assets (29.2) — art never blocks design.

## 29.2 Asset intake & placeholders

- `tools/gen_placeholders.gd` (headless) reads the corpus and generates
  any missing referenced asset: solid-color room backgrounds with painted
  walkable outline and room ID label; labeled boxes for entity sprites
  (sized from a `placeholder_size` field, default 128×256 actors /
  128×128 objects); gray icons with item ID text; 1-second silent audio.
  Generated files land in the real asset paths (26.2 placeholder
  discipline) and are committed.
- Final asset intake = overwrite the file, same name/dimensions; a CI
  check compares dimensions against schema expectations.
- Coordinate authoring aid: the F3 overlay (29.3) is the ground truth for
  fixing LLM-guessed polygon coordinates; expect one polish pass per room.

## 29.3 Debug tooling (demo scope, debug builds only)

- **F3 overlay** (Section 10.6): draws walkable polygons/holes, hotspot
  and region shapes, `walk_to` points, markers, entity IDs, current
  states, and the pointer's room coordinates (for copy-paste into data).
- **Debug console** (backtick key): `tp <room_id> [entry_id]`,
  `flag <name> <value>`, `give <item_id>`, `state <entity_id> <state>`,
  `quest <quest_id> <stage>`, `solve <puzzle_id> <step>`,
  `dlg <dialogue_id>`, `events` (dump ring buffer), `save`/`load <slot>`.
  Console commands go through the standard effect ops — they cannot create
  states normal play couldn't.
- **Effect log**: the Section 8.1 ring buffer, dumped by `events` or on
  any content runtime error.

## 29.4 CI pipeline (per push)

1. `gdformat --check` + `gdlint` + repo lints (27.4).
2. Corpus validation (`validate.gd`) — schemas, references, lints of 9.4.
3. Unit + content tests (headless).
4. E2E golden-path playthrough (headless, intent-driven — Section 30.4).
5. Export smoke build (Linux) on tags; Windows export on release tags.

## 29.5 Localization round-trip

`es.csv` is the master. `tools/loc_report.gd` lists: keys missing from
CSV, CSV rows unused by the corpus, and budget violations (20.4) — run in
CI as part of step 2. Future translators receive the CSV; merge is
column-append (20.1).

## 29.6 Extensibility analysis

- **Demo requirements:** everything above except hot-reload; placeholder
  generator covers 100 % of demo content on day one.
- **Future requirements:** hot-reload on data change (9.6), an in-editor
  content browser, batch-import for commissioned art/audio, VO intake
  (20.5), mod packaging.
- **How the architecture supports expansion:** every tool is a headless
  script over `ContentDB` — new tools are cheap; the validate-first loop
  scales to any corpus size; CSV mastering scales to more languages by
  column.
- **Known limitations:** no visual dialogue/puzzle editors — authoring is
  raw JSON (acceptable for the target workflow; the graphviz export in
  14.4/16.5 mitigates review pain).
- **Potential improvements:** JSON schema files generated from Appendix B
  for editor autocomplete; a web-based dialogue tree viewer reading the
  corpus directly.
