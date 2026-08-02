# 34. Open Questions

Questions that do **not** block demo implementation but must be answered
before (or during) specific future milestones. Each becomes a Decision Log
entry when resolved.

| # | Question | Blocks | Notes |
|---|----------|--------|-------|
| Q1 | **Final game title** — «El Bar» is the demo/working title; the full game may need a marketable name | Marketing, store pages | Zero technical impact (title is a locale string + project setting) |
| Q2 | **Art style & final resolution density** — painted vs. pixel-art vs. flat vector; affects asset commissioning only | Phase 6+ final art | Architecture is art-agnostic (1.6); placeholder demo ships regardless |
| Q3 | **Exact Godot minor version** (reserved D-101) | Phase 0 | Decide at implementation start: latest stable 4.x |
| Q4 | **Hotspot-highlight key** (hold-to-reveal interactables, 18.6) | Full-game UX pass | Modern accessibility vs. classic discovery trade-off; player-testing question |
| Q5 | **Full-game narrative** — what story grows out of the demo's night? Is Gonzalo's «GONZO ESTUVO AQUÍ» graffiti a thread? | Full-game greenlight | The demo deliberately plants expandable hooks (Rufino's exorcism story, the SE TRASPASA sign) |
| Q6 | **PC identity options** — is Dani fixed, or should the full game offer name/gender selection? | Full-game dialogue authoring | Affects Spanish gender agreement across all PC lines — decide *before* mass content authoring; keys can carry `.m/.f` variants if needed |
| Q7 | **Voice-over scope** — full VO, partial (barks only), or none | VO milestone (20.5) | Pipeline is ready either way |
| Q8 | **Distribution targets** — Steam only? itch.io? Web demo build (enabled by D-005 Compatibility)? | RC packaging | Web build is free marketing for a demo; recommended |
| Q9 | **Accessibility scope beyond minimums** (2.4) — text size options, colorblind QA, input remapping UI | Full-game production | InputMap + key-based text make all of these tractable later |
| Q10 | **Mod support commitment** — “reasonable” per the brief; overlay-corpus design exists (32), but is it a promise? | Post-demo roadmap | Affects save compat expectations and validation hardening |

## Resolved-question hygiene

When a question is answered: move it to Appendix A as a decision, delete
the row here, and update any section the answer touches. This file should
trend toward empty.
