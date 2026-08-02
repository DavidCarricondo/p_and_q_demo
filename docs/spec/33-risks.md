# 33. Risks

Ranked by (likelihood × impact) for this project's specific shape: an
LLM-implemented, data-driven adventure with one human product owner.

| # | Risk | Likelihood | Impact | Mitigation |
|---|------|-----------|--------|------------|
| 1 | **Spatial authoring quality** — LLM-guessed coordinates (polygons, `walk_to`, placements) look wrong in practice | High | Medium | F3 overlay + console (29.3) make fixes a copy-paste loop; one budgeted polish pass per room (22); placements are data-only edits |
| 2 | **Comedy quality is subjective** — lines that read funny may play flat; timing is everything in comedy | High | Medium | All timing is data-tunable (Pillar 2); early human playtests of Part V text before Phase 6 lock; variants are cheap to rewrite (locale-only changes) |
| 3 | **Effect-op vocabulary creep** — pressure to add "just one op" until the catalog becomes a programming language | Medium | High | Closed-catalog rule (8.3) + Decision Log gate for every new op; 28.3 cheat-sheet channels needs to content first |
| 4 | **Layer erosion** — presentation code quietly acquiring state or logic (the genre's classic failure) | Medium | High | Conventions 27.2 (layer purity), review checklist, potential import-graph CI test (28.4); headless tests fail fast when logic hides in nodes |
| 5 | **Spec ↔ implementation drift** — the implementer deviates without updating the spec, eroding its authority | Medium | Medium | Spec-first rule (1.8); Phase 8 drift audit (31); deviations require Decision Log entries |
| 6 | **Godot API drift** — pinned 4.x behaviors (navigation, translation) change across upgrades | Low | Medium | Version pinning + deliberate upgrades (4.2); engine touchpoints isolated in L2 adapters (5.1) |
| 7 | **Save-compat negligence** — state shape changes shipped without migrations | Low | High | `schema_version` + mandatory migration per bump (19.3); round-trip tests in CI catch shape breaks immediately |
| 8 | **Scope creep past demo** — “while we're here” features delaying the validation goal | Medium | Medium | Section 1.5 non-scope list; roadmap (32) as the parking lot; demo success criteria (1.7) as the only finish line |
| 9 | **Asset pipeline stall** — final art/audio unavailable | Medium | Low | Placeholder-first discipline (26.2, 29.2); demo is architecture validation, placeholders are acceptable at RC |
| 10 | **Single-stakeholder availability** — decisions gate on one person | Medium | Low | Decision Log batches questions; defaults documented with recommendations so approval is quick |

## Standing risk-review practice

Each phase exit (31) includes a 5-minute risk pass: did any mitigation
fail? Any new risk? Additions land in this table with a dated row.
