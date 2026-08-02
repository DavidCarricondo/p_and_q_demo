# 21. Demo Narrative & Complete Gameplay Loop

This section is the authoritative design of the demo's content: cast,
places, story beats, and the complete solution path. Sections 22–25 turn
this design into full data specifications (rooms, dialogues, objects,
quests/triggers). Player-facing text here is Spanish; everything else is
English per project policy.

## 21.1 Premise

Friday night. **Dani** got a message from his lifelong friend **Marcos**:
*«Estoy en El Bar. Ven.»* The bar — literally named «El Bar» — appears
shut: metal door closed, half-dead neon reading «E BA». And yet muffled
music thumps from inside, and a bouncer guards the "closed" door with the
conviction of a man defending a state secret. Dani must get inside and find
Marcos. It's a comedy about the mild absurdities of nightlife.

## 21.2 Cast

| ID | Name (ES) | Role | Comic engine |
|----|-----------|------|--------------|
| `pc_player` | **Dani** | Playable character | Dry, self-aware everyman; narrates his own bad decisions |
| `npc_bouncer` | **Gonzalo**, «el Portero» | Blocks the bar door | Deadpan stonewalling («Está cerrado») + secret pride: he designed the party flyers and cannot bear typos being pointed out |
| `npc_drunk` | **Rufino** | Alley regular, knows the password | Tragicomic devotion to a coin he dropped through a grate and named **Herminia** |
| `npc_friend` | **Marcos** | The friend being sought | Turns out to be tonight's DJ («DJ Marquitos»); cannot hear anything over his own music |

## 21.3 Places

| ID | Name (ES) | Purpose |
|----|-----------|---------|
| `room_street` | Calle del Bar | Hub: bar facade, door + peephole, neon, flyer stack, bench (gum), Gonzalo |
| `room_alley` | El callejón | Rufino, grate with Herminia, dumpster (hides the broom stick), graffiti |
| `room_bar_interior` | El Bar (por dentro) | Payoff: party, DJ booth, mixer, Marcos, finale |

Exits: street ⇄ alley (street's right edge); street → bar interior
(conditional door); bar interior → street (door back, unconditional after
entry).

## 21.4 Quest & puzzle skeleton

**Quest `quest_find_friend`** («¿Dónde está Marcos?»):

| Stage | Entered when | Player-facing goal (summary key, ES) |
|-------|--------------|--------------------------------------|
| `reach_bar` | new game (intro trigger) | «He quedado con Marcos en El Bar. Fácil, ¿no?» |
| `get_inside` | first talk with Gonzalo ends | «El bar está "cerrado". La música opina lo contrario. Tengo que entrar.» |
| `find_friend_inside` | `puzzle_enter_bar` solved | «Ya estoy dentro. Ahora, ¿dónde se ha metido Marcos?» |
| `completed` | reunion dialogue with Marcos ends | «Encontré a Marcos. Era el DJ. Claro que era el DJ.» |

**Puzzle `puzzle_enter_bar`** — two parallel branches joining on the door
(topology per Section 16.3):

```
learn_password  ─┐
                 ├─►  open_door  ─►  puzzle solved
distract_bouncer ─┘
```

- `learn_password` — done when flag `street.knows_password` is set (by
  Rufino, in exchange for Herminia).
- `distract_bouncer` — done when `npc_bouncer` state = `distracted`
  (triggered by using the flyer on Gonzalo after hearing him brag).
- `open_door` — done when `obj_bar_door` state = `open` (knock → peephole
  voice asks the password → Dani answers → door opens). Requires both
  branches; partial attempts get branch-specific blocked lines.

The password is **«Croquetas para todos»** — asked by an unseen voice
behind the peephole (`say_line` from `obj_bar_door`; see 21.7 note).

## 21.5 Complete solution path (golden path, binding for the E2E test)

1. **Intro (street).** `seq_intro_street`: Dani walks in; «"Estoy en El
   Bar", dijo. "No tiene pérdida", dijo.»; muffled music sting. Quest
   starts at `reach_bar`.
2. **Talk to Gonzalo.** Learns the bar is «cerrado» (it isn't), hears the
   brag about his «impecables» flyers, and the tip that only **Rufino**
   goes in and out — «ahora está en el callejón, llorándole a una
   rejilla». Stage → `get_inside`; puzzle starts (both root steps active).
3. **Take a flyer** from `obj_flyer_stack` → `item_flyer`. Examining it
   reveals the password requirement *and* three glorious typos
   («SeSión Zecreta…») — clue for both branches.
4. **Look under the bench** → discover and take `item_gum` («Chicle
   fosilizado»).
5. **Alley: talk to Rufino.** He's mourning Herminia (coin visible under
   `obj_grate`); he'll trade the password for her rescue. Direct `pick_up`
   on the grate is blocked («Mi brazo no cabe…») — clue that a tool is
   needed.
6. **Push the dumpster** → reveals `obj_stick` → take `item_stick`.
7. **Combine** `item_stick` + `item_gum` → `item_sticky_stick` («Palo con
   chicle. Tecnología punta.»).
8. **Use sticky stick on grate** → short fishing sequence → `item_coin`
   (Herminia).
9. **Give the coin to Rufino** (`use item_coin` on him) → gratitude scene →
   he reveals «Croquetas para todos» → flag set → `learn_password` done.
10. **Street: use flyer on Gonzalo.** Dani points out «¿"Zecreta"? ¿Con
    zeta?» → Gonzalo panics, storms to the flyer stack → state
    `distracted`; `distract_bouncer` done. A 60 s timer returns him to the
    door (repeatable distraction with escalating lines — no fail state,
    Section 25).
11. **Open the door** while he's away: knock → peephole → «¿Contraseña?» →
    «Croquetas para todos.» → door opens (`open_door` done → puzzle
    solved → stage `find_friend_inside`); Dani enters.
12. **Bar interior.** Party in full swing; Marcos is behind the DJ booth.
    Talking to him yields the can't-hear gag (all-caps misunderstandings).
    **Use the mixer** → needle-scratch, music stops, the crowd's «¡Eeeeh!»,
    `bar.music_playing` = false.
13. **Talk to Marcos** → reunion dialogue («¿¡Es VIERNES!?») → stage
    `completed` → `seq_demo_finale`: music back on, both behind the booth,
    end card **«FIN DE LA DEMO»**.

Estimated first-time duration: 12–18 minutes.

## 21.6 Requirement coverage matrix

Every Section 1.4 system is exercised on the golden path or by authored
optional content:

| Requirement | Where |
|-------------|-------|
| Walk/pathfinding/transitions | throughout; 3 rooms |
| Look everywhere | every object/hotspot has look lines (Section 24) |
| Talk / dialogue trees / conditional dialogue | Gonzalo (brag, escalation), Rufino (pre/post coin), Marcos (music-dependent) |
| Use / open / close | mixer; door; dumpster lid |
| Pick up / drop | flyer, gum, stick (stick is `droppable: true`) |
| Push / pull | dumpster push (real effect); pull + bench push (jokes) |
| Use item on object | sticky stick → grate |
| Use item on NPC | coin → Rufino; flyer → Gonzalo |
| Combine + conditional item behavior | stick+gum; flyer-on-Gonzalo gated on having heard the brag |
| Examine items | all items, with escalating variants |
| Puzzle framework | parallel AND-join puzzle above |
| Quest progression | 4 stages |
| Object/NPC/scene state changes | door, dumpster, Gonzalo, Rufino, music/ambience |
| Triggers / timed events | intro, barks, bouncer-return timer |
| Blocked interactions + feedback | door before conditions; grate by hand |
| Interaction anims & sounds | fishing sequence, door creak, scratch |
| Save/load | any free-play moment on the path |

## 21.7 Design notes & small amendments

- **Speaking objects:** the peephole voice is `say_line` with
  `speaker_id: obj_bar_door`. Amendment to Sections 8.3/14: `speaker_id`
  may be any *placed entity*; actors play talk animations, non-actors just
  position the subtitle. (Recorded here; Appendix B schemas reflect it.)
- **No-fail guarantee check:** the bouncer-return timer never blocks
  progress — distraction is infinitely repeatable with new lines; the
  door, once open, stays open (`Gonzalo` returns to guard an open door and
  pretends nothing happened — one more joke).
- **Optional comedy layer** (not on the golden path, specified in
  Sections 22–24): talking to the door, to the neon, to the dumpster;
  pulling the grate; using the gum on Gonzalo; Rufino's escalating looks;
  the graffiti; the disco ball; the crowd.
- Deviations that later sections discover necessary MUST update this
  section first — 21.5 is the single source of truth for the E2E test.
