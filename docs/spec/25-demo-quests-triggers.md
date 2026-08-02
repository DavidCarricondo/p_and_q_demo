# 25. Quest, Trigger & Event Definitions (Demo)

Final data for the quest, all triggers, timers, sequences, and the
authoritative flag registry. Together with Sections 22–24 this completes
the demo corpus.

## 25.1 `quest_find_friend` (final)

Per Section 17.1 schema; summaries (Dani's voice, used by look-at-self):

| Stage | `summary_key` value | `on_enter` |
|-------|--------------------|------------|
| `reach_bar` | «He quedado con Marcos en El Bar. Fácil, ¿no?» | — |
| `get_inside` | «El bar está "cerrado". La música opina lo contrario. Tengo que entrar.» | `start_puzzle puzzle_enter_bar` |
| `find_friend_inside` | «Ya estoy dentro. Ahora, ¿dónde se ha metido Marcos?» | — |
| `completed` (terminal) | «Encontré a Marcos. Era el DJ. Claro que era el DJ.» | `run_sequence seq_demo_finale` |

`allow_skips: false`. Advancement points: `reach_bar → get_inside` in
`dlg_bouncer.intro` (23.2); `get_inside → find_friend_inside` by
`puzzle.on_solved` (24.5); `→ completed` in `dlg_marcos_reunion` (23.7).

## 25.2 Timers

| Timer | Started by | Duration | On elapse |
|-------|-----------|----------|-----------|
| `timer_bouncer_returns` | `seq_distract_bouncer` | 60 s | `trg_bouncer_returns` |

## 25.3 Triggers

| ID | `on` / `match` | Conditions | Effects | Limit |
|----|----------------|------------|---------|-------|
| `trg_street_first_enter` | `room_entered` `room_street, first_time` | — | `run_sequence seq_intro_street` | 1 |
| `trg_near_door_bark` | `region_entered` `rg_near_door, pc_player` | quest = `reach_bar` | Gonzalo: «Está cerrado.» *(pre-empts the joke before the first talk)* | 1 |
| `trg_bouncer_returns` | `timer_elapsed` `timer_bouncer_returns` | `npc_bouncer` = `distracted` | `move_actor npc_bouncer mk_door_post` (if street is current room; else `move_entity`), `set_entity_state npc_bouncer guarding`, Gonzalo (variants sequence): 1 «Errata. Una errata la tiene cualquiera.» · 2 «He vuelto. La puerta y yo tenemos un compromiso.» | ∞ |
| `trg_bar_first_enter` | `room_entered` `room_bar_interior, first_time` | — | `play_music music_bar_party`, Dani: «…Cerrado. Ya. Cerradísimo.» | 1 |
| `trg_bar_music_state` | `room_entered` `room_bar_interior` | `bar.music_playing` = false | `stop_music`, `set_ambient amb_bar_no_music` *(keeps audio consistent on re-entry after the mixer gag)* | ∞ |
| `trg_open_door_guarded` | `entity_state_changed` `obj_bar_door → open` | — | `disable_trigger trg_near_door_bark`, `cancel_timer timer_bouncer_returns` *(door stays open; Gonzalo's return joke shifts to `dlg_bouncer_after`)* | 1 |

Declaration order above is the evaluation order (8.5).

## 25.4 Sequences

**`seq_intro_street`** (`locks_input`, `skippable`): fade-in already done
by SceneManager → `move_actor pc_player mk_street_center` → Dani:
«"Estoy en El Bar", dijo.» → «"No tiene pérdida", dijo.» →
`play_sfx sfx_muffled_beat` → Dani (mirando la puerta): «La música se oye.
La puerta, cerrada. Empezamos bien.»

**`seq_distract_bouncer`** (`locks_input`, `skippable`) — from
`item_flyer` use_on `npc_bouncer` (24.3): Dani: «Perdona… ¿"SeSión
Zecreta"? ¿"Zecreta"? ¿Con zeta?» → Gonzalo: «¿¿CÓMO?? Imposible. Yo lo
repasé tod… ¡¿ZETA?!» → `move_actor npc_bouncer mk_flyer_stack` →
`set_entity_state npc_bouncer distracted` → `start_timer
timer_bouncer_returns 60` → Dani (bajito): «Los artistas. Tan sensibles.»
*Repeatable:* the rule re-runs whole; line variants (sequence) escalate —
2nd: Dani: «¿Y "áhi"? ¿"Áhi" lleva tilde?» Gonzalo: «¡¿DÓNDE?!» · 3rd:
Gonzalo: «(yendo solo hacia los folletos) Esto ya es acoso tipográfico.»

**`seq_password_door`** (`locks_input`, `skippable`) — from
`obj_bar_door.open` (24.1): `play_sfx sfx_knock` → mirilla: `play_sfx
sfx_peephole` → **La Puerta** (speaker `obj_bar_door`, subtitle
`#C9A0FF`): «¿Contraseña?» → Dani: «Croquetas para todos.» → pause 0.8 s →
La Puerta: «…Pasa. Y ni una palabra al portero, que no está en la lista.»
→ `sfx_door_creak` + `set_entity_state obj_bar_door open` →
`change_room room_bar_interior entry_from_street`.

**`seq_fishing`** (`locks_input`, `skippable`) — from sticky stick on
grate (24.2): `play_anim pc_player anim_crouch_fish (wait)` + `sfx_grate_
fishing` → Dani: «Ven aquí… ven con papá…» → `play_sfx sfx_coin_pickup` →
`add_item item_coin` + `set_entity_state obj_grate coin_taken` → Dani:
«Te tengo. Hola, Herminia. Sí, sé tu nombre. Yo también me lo hago
mirar.»

**`seq_demo_finale`** (`locks_input`, `skippable`) — on quest completion:
`play_music music_bar_party` + `set_flag bar.music_playing true` →
`move_actor pc_player mk_booth_side` → Marcos: «¡DJ MARQUITOS Y SU MEJOR
AMIGO!» → Dani: «No me presentes así.» → crowd: «¡EEEEH!» →
`play_sfx sfx_record_rewind` → `show_text` **«FIN DE LA DEMO»** →
`show_text` «El Bar nunca estuvo cerrado. Gracias por jugar.» — input
returns; free play continues (sandbox after finale, no fail states to
protect).

## 25.5 Flag registry (authoritative)

| Flag | Type | Written by | Read by |
|------|------|-----------|---------|
| `street.heard_brag` | bool | `dlg_bouncer.brag` | `item_flyer.use_on.npc_bouncer` conditions |
| `street.knows_password` | bool | `dlg_drunk_grateful.reveal_3` | door rule, `learn_password.done_when`, `dlg_bouncer.opt_password` |
| `bar.music_playing` | bool | mixer rules, `seq_demo_finale` (init `true` via `game.json` initial flags) | Marcos dialogue binding, `trg_bar_music_state`, mixer rules |
| `meta.intro_seen` | bool | *(reserved; intro uses trigger fire-limit instead)* | — |

Entity vars in play: `npc_bouncer.times_annoyed` (reserved for the
annoyance escalation), attempt counters per Section 7.2 (automatic).

## 25.6 `game.json` (demo values)

`starting_room: room_street`, `starting_entry: entry_default`,
`starting_inventory: []`, `initial_flags: { "bar.music_playing": true }`,
`initial_quest: quest_find_friend @ reach_bar`, `pinned_locale: es`.

## 25.7 Consistency check

Golden path 21.5 ↔ this data: every step's preconditions are producible in
order; the E2E runner (30.4) asserts stage/flag/inventory after steps 1,
2, 9, 10, 11, 13. No trigger can fire into a contradictory state
(`trg_open_door_guarded` cancels the return timer; music triggers are
idempotent). Monotonicity holds: no effect above regresses any stage or
step (30.2.6).
