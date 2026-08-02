# Point & Click Adventure — Technical & Functional Specification

**Status:** In progress — sections are written and approved incrementally.
**Spec language:** English. **All player-facing game content:** Spanish.
**Engine (Decision D-001):** Godot 4.x + GDScript.

This document set is written to be consumed by an LLM implementing the project
with minimal ambiguity. Each file is one section of the approved table of
contents. Sections marked ✅ are approved; 🟡 drafted awaiting approval; ⬜ not
yet written.

## Table of Contents

### Part I — Foundations
| # | Section | File | Status |
|---|---------|------|--------|
| 1 | Project Overview | `01-project-overview.md` | ✅ |
| 2 | Design Goals, Non-Goals & Constraints | `02-design-goals.md` | ✅ |
| 3 | Gameplay Pillars | `03-gameplay-pillars.md` | ✅ |
| 4 | Technology Stack & Target Platforms | `04-technology-stack.md` | ✅ |

### Part II — Architecture
| # | Section | File | Status |
|---|---------|------|--------|
| 5 | Architecture Overview | `05-architecture-overview.md` | ✅ |
| 6 | Entity Model | `06-entity-model.md` | ✅ |
| 7 | Game State Model | `07-game-state-model.md` | ✅ |
| 8 | Event & Scripting System | `08-event-scripting.md` | ✅ |
| 9 | Data-Driven Content Architecture | `09-data-architecture.md` | ✅ |

### Part III — Gameplay Systems
| # | Section | File | Status |
|---|---------|------|--------|
| 10 | Scene System | `10-scene-system.md` | ✅ |
| 11 | Interaction System | `11-interaction-system.md` | ✅ |
| 12 | Character & Movement System | `12-movement-system.md` | ✅ |
| 13 | Inventory System | `13-inventory-system.md` | ✅ |
| 14 | Dialogue System | `14-dialogue-system.md` | ✅ |
| 15 | NPC System | `15-npc-system.md` | ✅ |
| 16 | Puzzle Framework | `16-puzzle-framework.md` | ✅ |
| 17 | Quest System | `17-quest-system.md` | ✅ |
| 18 | UI System | `18-ui-system.md` | ✅ |

### Part IV — Persistence & Localization
| # | Section | File | Status |
|---|---------|------|--------|
| 19 | Save/Load Strategy | `19-save-load.md` | 🟡 |
| 20 | Localization Strategy | `20-localization.md` | 🟡 |

### Part V — Demo Content Specification (player-facing content in Spanish)
| # | Section | File | Status |
|---|---------|------|--------|
| 21 | Demo Narrative & Complete Gameplay Loop | `21-demo-narrative.md` | 🟡 |
| 22 | Scene Definitions | `22-demo-scenes.md` | 🟡 |
| 23 | NPCs & Dialogue Content | `23-demo-npcs-dialogue.md` | 🟡 |
| 24 | Objects, Items & the Demo Puzzle | `24-demo-objects-items.md` | 🟡 |
| 25 | Quest, Trigger & Event Definitions | `25-demo-quests-triggers.md` | 🟡 |

### Part VI — Engineering Practices
| # | Section | File | Status |
|---|---------|------|--------|
| 26 | Folder Structure & Asset Organization | `26-folder-structure.md` | 🟡 |
| 27 | Naming & Coding Conventions | `27-conventions.md` | 🟡 |
| 28 | Recommended Design Patterns | `28-design-patterns.md` | 🟡 |
| 29 | Content Pipeline & Tooling | `29-content-pipeline.md` | 🟡 |
| 30 | Testing Strategy | `30-testing.md` | 🟡 |

### Part VII — Planning
| # | Section | File | Status |
|---|---------|------|--------|
| 31 | Development Phases | `31-development-phases.md` | 🟡 |
| 32 | Future Roadmap & Extensibility Summary | `32-roadmap.md` | 🟡 |
| 33 | Risks | `33-risks.md` | 🟡 |
| 34 | Open Questions | `34-open-questions.md` | 🟡 |

### Appendices
| # | Section | File | Status |
|---|---------|------|--------|
| A | Decision Log | `A-decision-log.md` | ✅ (living document) |
| B | Consolidated Data Schema Reference | `B-schema-reference.md` | 🟡 |
| C | Glossary (EN ↔ ES) | `C-glossary.md` | 🟡 |

## Document conventions

- **MUST / SHOULD / MAY** are used in the RFC 2119 sense.
- Every gameplay-system section (Part III) ends with a mandatory
  **Extensibility Analysis** subsection: *Demo requirements · Future
  requirements · How the architecture supports expansion · Known limitations ·
  Potential improvements*.
- Identifiers, code, file paths, and schemas are always in English. Any string
  a player can read is Spanish and referenced by a localization key.
- Architectural choices are never silently made; each is recorded as `D-NNN`
  in `A-decision-log.md` after explicit approval.
