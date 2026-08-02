# Appendix A — Decision Log

Every architectural or design decision with long-term consequences is recorded
here after explicit stakeholder approval. Decisions are numbered `D-NNN` and
never deleted; a superseded decision is marked as such and linked to its
replacement.

| ID | Date | Decision | Chosen option | Alternatives considered | Status |
|----|------|----------|---------------|-------------------------|--------|
| D-001 | 2026-08-01 | Game engine / technology stack | **Godot 4.x + GDScript** | TypeScript + Phaser 3; Unity + C#; adventure-specific engines (AGS, PowerQuest, Escoria) | ✅ Approved |
| D-002 | 2026-08-01 | Specification location & format | **One Markdown file per section under `docs/spec/`** | Single `SPEC.md`; chat-only | ✅ Approved |
| D-003 | 2026-08-01 | Demo premise & working title | **«El Bar»** — comedic premise supplied by the product owner | «El Faro» (coastal mystery); «La Botica» (apothecary); «Expediente nocturno» (noir) | ✅ Approved |
| D-004 | 2026-08-01 | Verb-interface scheme | **Classic 9-verb grid + smart left-click default** | Verb coin (radial); two-click smart cursor | ✅ Approved |
| D-005 | 2026-08-01 | Godot renderer profile | **Compatibility (OpenGL)** | Forward+ (Vulkan); Mobile | ✅ Approved |
| D-006 | 2026-08-01 | Content data serialization format | **JSON, one file per ID, thin typed loading layer** | Godot `.tres` custom Resources; hybrid JSON+`.tres` | ✅ Approved |
| D-007 | 2026-08-01 | Condition grammar in content data | **Structured condition tree (nested data)** | String DSL with parser | ✅ Approved |
| D-101 | — | Exact pinned Godot 4.x version | *Pending — at implementation start* | — | ⏳ Reserved |
| D-102 | 2026-08-02 | Testing framework | **GUT** | gdUnit4 | ✅ Approved |

## D-001 — Game engine / technology stack

**Context.** The project will be implemented almost entirely through
AI-assisted coding and must scale from a small demo to a commercial-style
adventure game.

**Chosen: Godot 4.x + GDScript.**

**Rationale.**
- Text-based scene/resource formats (`.tscn`, `.tres`) and plain-text
  GDScript are directly authorable by an LLM.
- Built-in 2D navigation (pathfinding), animation, audio buses, input
  handling, and localization (CSV / gettext) cover most genre needs without
  third-party dependencies.
- Free and open source; clear path to commercial desktop distribution and
  Steam integration.

**Rejected alternatives.**
- *TypeScript + Phaser 3* — fastest pure-code iteration loop, but the entire
  adventure framework would be built from scratch and desktop distribution
  requires wrapping.
- *Unity + C#* — editor-dependent workflows and opaque serialized assets fit
  AI-driven development poorly; licensing overhead.
- *Adventure-specific engines* — niche scripting ecosystems that LLMs handle
  poorly; limited extensibility beyond genre conventions.

**Consequences.** All architecture sections use Godot terminology (nodes,
scenes, resources, signals, autoloads). Custom game data is still kept
engine-agnostic where reasonable (see Section 9) to preserve portability of
content.

## D-002 — Specification location & format

**Chosen:** one numbered Markdown file per section in `docs/spec/`, indexed by
`00-index.md`, versioned in git alongside the future implementation.

## D-003 — Demo premise & working title

**Chosen: «El Bar»** (product owner's own premise, replacing the proposed
alternatives). The player must find a friend who is inside a pub that is
apparently closed — yet noise and music leak from inside. The player has to
figure out how to get in and locate the friend. The tone is distinctly
**comedic**.

**Consequences.**
- All illustrative examples in Sections 2–20 use «El Bar» entities.
- The comedic tone becomes a design pillar (Section 3): systems must support
  humor (e.g., flavor responses for blocked/absurd interactions are content,
  not error messages).
- Scene lineup, NPCs, objects, the puzzle, and all Spanish text are fully
  specified in Part V (Sections 21–25).

## D-004 — Verb-interface scheme

**Chosen: classic verb grid + smart left-click.** A bottom-bar panel with
nine Spanish verbs (Mirar, Hablar, Usar, Coger, Soltar, Abrir, Cerrar,
Empujar, Tirar); left-clicking a hotspot runs its highlighted default verb
directly. Rationale: every verb is always attemptable on everything (Pillar
1's literal embodiment and the largest comedy surface), genre-authentic for
the tone, and the simplest deterministic implementation. Rejected: verb coin
(filters verbs per target, shrinking the joke surface; more UX work),
two-click smart cursor (removes explicit verb play entirely).

## D-005 — Godot renderer profile

**Chosen: Compatibility (OpenGL).** Widest hardware reach, enables web
export for shareable demo builds, and fully covers the 2D feature set this
project uses. Forward+ was rejected because its exclusive features are
overwhelmingly 3D-oriented and it forfeits web export. Switching later is a
project-settings change plus visual QA; no gameplay architecture depends on
this choice.

## D-006 — Content data serialization format

**Chosen: JSON** (`.json`, one file per ID under `data/`, loaded through a
thin typed layer in `ContentDB`). Rationale: best LLM authoring and diff
ergonomics, engine-agnostic longevity across Godot upgrades, mechanical
external validation, natural modding path. Rejected: `.tres` custom
Resources (inspector editing not needed in a text-first workflow; noisier
syntax; version-sensitive), hybrid (two pipelines).

## D-007 — Condition grammar

**Chosen: structured condition tree** — nested data composites
(`all`/`any`/`not`) over typed leaves mapping 1:1 to the `GameStateService`
query API (Section 9.3). Rejected: string DSL (parser surface, late error
detection, weaker schema validation).

## D-102 — Testing framework

**Chosen: GUT.** Rationale: largest body of community material and LLM
training-data familiarity (a stated project goal, Section 2.1 §3), mature
assertions and doubles, proven headless CI usage. Rejected: gdUnit4
(excellent and Godot-4-native, but familiarity weighed heavier; the suite
design in Section 30 is framework-agnostic, so migration remains possible).
