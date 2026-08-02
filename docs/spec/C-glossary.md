# Appendix C — Glossary (EN ↔ ES)

Mapping between English technical terms (spec, code, data) and Spanish
player-facing terms (UI, content). Binding for consistency in `es.csv`.

## C.1 Verbs (Section 11.1)
| Verb ID | UI label | Sentence pattern |
|---------|----------|------------------|
| `look` | Mirar | Mirar {a} |
| `talk` | Hablar | Hablar con {a} |
| `use` | Usar | Usar {a} · Usar {a} con {b} |
| `pick_up` | Coger | Coger {a} |
| `drop` | Soltar | Soltar {a} |
| `open` | Abrir | Abrir {a} |
| `close` | Cerrar | Cerrar {a} |
| `push` | Empujar | Empujar {a} |
| `pull` | Tirar | Tirar de {a} |

## C.2 System terms
| English (spec/code) | Spanish (player-facing) |
|---------------------|-------------------------|
| Room | (localización; nunca visible como término — se usan nombres propios: «Calle del Bar») |
| Inventory | Inventario |
| Save / Load | Guardar / Cargar |
| New game / Continue / Quit | Nueva partida / Continuar / Salir |
| Options | Opciones |
| Music / Ambient / Sound effects | Música / Ambiente / Efectos |
| Fullscreen | Pantalla completa |
| Autosave slot | Automático |
| Corrupted save | Dañada |
| Saved/Loaded toast | «Partida guardada» / «Partida cargada» |
| End card | «FIN DE LA DEMO» |

## C.3 Demo cast & places
| ID | Display name (ES) |
|----|-------------------|
| `pc_player` | Dani |
| `npc_bouncer` | Portero *(Gonzalo — name revealed only in dialogue/graffiti)* |
| `npc_drunk` | Rufino |
| `npc_friend` | Marcos |
| `room_street` | Calle del Bar |
| `room_alley` | El callejón |
| `room_bar_interior` | El Bar (por dentro) |
| `item_coin` | Herminia |
| password | «Croquetas para todos» |

## C.4 Authoring reminders
- English: IDs, states, flags, schema fields, comments, `_note`s.
- Spanish: exclusively values in `es.csv` (27.4); accents and «¿¡» always
  correct except quarantined intentional typos (20.4).
- The word *escena* is avoided in UI text (ambiguous with cinematic
  scenes); locations are always named.
