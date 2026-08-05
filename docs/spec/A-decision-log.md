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
| D-008 | 2026-08-03 | Framing screens (premise & end card) | **Dedicated full-screen story cards** driven by presentation, not by content effects | Narrator toasts only (status quo); an in-engine cutscene room | ✅ Approved |
| D-101 | 2026-08-02 | Exact pinned Godot 4.x version | **4.7.1-stable** | 4.6.3, 4.5.2 (older stables) | ✅ Approved |
| D-102 | 2026-08-02 | Testing framework | **GUT** | gdUnit4 | ✅ Approved |
| D-103 | 2026-08-02 | Definition classes live in `core/defs/` | **New `core/defs/` subdirectory** | Definitions inside `services/`; raw dictionaries | ✅ Approved |
| D-104 | 2026-08-02 | Trigger declaration order | **Corpus load order (ID-sorted per domain)** | Explicit `order` field per trigger | ✅ Approved |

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

## D-008 — Framing screens (premise & end card)

**Context.** Playtesting showed two gaps at the demo's edges: a new player
lands in `room_street` without knowing who Marcos is or why the bar matters,
and completing `quest_find_friend` returned straight to free play, so the
demo had no perceptible ending.

**Chosen: a reusable `StoryCard` presentation node** (`presentation/ui/story_card.gd`)
shown at two moments: after «Nueva partida» (before the starting room loads)
and on the `quest_completed` event, once the effect queue has drained so the
finale sequence plays out first. All text lives behind `ui.premise.*` /
`ui.end.*` localization keys.

**Rationale.** Framing screens are presentation, not gameplay: they mutate no
state, so they need no new effect op and cannot break the skip invariant
(8.7). Reacting to `quest_completed` rather than hard-coding the demo's quest
ID keeps the mechanism content-agnostic — any future quest with a
`terminal: true` stage gets the same treatment. The end card offers «Seguir
de fiesta», preserving the post-finale sandbox of 25.4.

**Consequences.**
- Section 25.4's `seq_demo_finale` drops its two `show_text` end-card toasts;
  the in-world beats (music, lines, crowd cheer) are unchanged and the card
  now carries the closure. `show_text` remains in the op catalog for narrator
  gags.
- Section 21.5 step 13 ends on the end card rather than on toasts.
- The E2E golden path asserts quest completion, which is unaffected: the card
  is presentation and never blocks the effect queue.

## D-102 — Testing framework

**Chosen: GUT.** Rationale: largest body of community material and LLM
training-data familiarity (a stated project goal, Section 2.1 §3), mature
assertions and doubles, proven headless CI usage. Rejected: gdUnit4
(excellent and Godot-4-native, but familiarity weighed heavier; the suite
design in Section 30 is framework-agnostic, so migration remains possible).

## D-101 — Exact pinned Godot version

**Chosen: Godot 4.7.1-stable** (`a13da4feb`), the latest stable 4.x at
implementation start (2026-08-02), per the version policy of Section 4.2.

**Consequences.** `project.godot` declares `config/features = ("4.7", "GL
Compatibility")`; CI and the README use the same build. Upgrades to a newer
minor are deliberate maintenance tasks, never done mid-feature.

**Notes for future upgrades.** Two 4.7 behaviours the implementation depends
on: the `String()` constructor accepts only string-like values (use `str()`
for numbers), and CSV translations are referenced through their imported
`.es.translation` path rather than the source `.csv`.

## D-103 — Definition classes live in `core/defs/`

**Context.** Section 9.2 requires `ContentDB` to convert every parsed file
into a typed, read-only definition so raw dictionaries never leak past the
loader. Section 26.1 lists `core/` subdirectories by responsibility but names
no home for those definition classes.

**Chosen:** one `core/defs/` subdirectory holding the definition classes
(`RoomDef`, `EntityDef`, `ActorDef`, `ItemDef`, `DialogueDef`, …) plus the
shared `ContentUtils` conversions. They are plain `RefCounted` data holders
with `from_dict` builders, so they belong to L1 with the rest of the
engine-agnostic core.

**Rejected.** Putting them in `services/` (L2) would make L1 depend on a
higher layer; keeping raw dictionaries would violate 9.2.

**Consequences.** Section 26.1's tree gains one directory. Condition trees and
effect lists deliberately remain plain validated data — they are the content
language the interpreter reads, not records with fixed fields.

## D-104 — Trigger declaration order

**Context.** Section 8.5 makes evaluation order among simultaneously-matching
triggers "their declaration order in data", but Section 9.1 puts one trigger
per file, so there is no single declaration list to read.

**Chosen:** the corpus load order — files are listed and loaded ID-sorted
within each domain, and `Corpus.trigger_order` preserves that sequence. The
order is therefore stable, documented, greppable and testable, exactly the
properties 8.5 asks for.

**Rejected.** An explicit `order: int` field per trigger — more authoring
ceremony, and a second thing to keep consistent when triggers are added.

**Consequences.** Content authors who need a specific relative order between
two triggers reacting to the same event choose IDs that sort accordingly, and
say so in the `_note`. No demo trigger depends on this today: the demo's
same-event triggers are mutually exclusive by condition.
