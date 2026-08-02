# 24. Objects, Items & the Demo Puzzle

Full interaction content for every object, hotspot, and item, plus the
final puzzle data and the global default responses. Unlisted verb × target
pairs fall through to defaults (24.4) — everything below is *authored*
comedy per Pillar 2. Spanish strings are locale values for the keys implied
by Section 20.2.

## 24.1 Street objects

### `obj_bar_door` — «Puerta del bar» (states: `closed` → `open`; `default_verb`: `open`, in `open` state: `close`)

| Verb (state) | Result |
|--------------|--------|
| look (`closed`) | «Cerrada a cal y canto. Pero la música se escapa por las rendijas. Hay una mirilla.» |
| look (`open`) | «Abierta. Ha costado más que una oposición.» |
| **open (`closed`)** | conditions: `street.knows_password` ∧ `npc_bouncer` = `distracted` → `run_sequence seq_password_door` (24.5). **blocked** (Gonzalo watching *or* no password), via `if`: with Gonzalo guarding → Gonzalo (variants sequence): 1 «Está cerrado.» · 2 «Sigue cerrado.» · 3 «Cerradísimo. Récord de cerrado.» ; distracted but no password → Dani: «La mirilla se abre, una voz dice "¿Contraseña?" y se cierra. Ni idea de qué responder.» |
| close (`open`) | Dani: «Ni de broma. Me ha costado media noche abrirla.» |
| talk (`closed`) | Dani: «¿Hola? …La puerta no contesta. La música sí.» |
| push / pull (`closed`) | Dani: «Es de las que se abren con contraseña, no con lumbago.» |
| use (`closed`) | alias of `open` (authored identical rule) |

### `obj_neon_sign` — «Neón del bar» (no `walk_to`)

look (variants cycle): 1 «El neón dice "E BA". Las letras que faltan se
fueron a un bar mejor.» · 2 «"E BA". Casi "EL BAR". La ambición es
importante.» — use: «No llego. Y aunque llegara, la electricidad y yo
tenemos un pasado.»

### `obj_flyer_stack` — «Montón de folletos» (states: `full` → `one_less`)

look: «Un taco de folletos recién impresos. Alguien tenía muchas ganas… y
poco corrector.» — **pick_up (`full`)**: `add_item item_flyer` +
state → `one_less` + Dani: «Me llevo uno. Por informarme, no por el
coleccionismo.» — pick_up (`one_less`): «Con uno basta. El planeta, Dani,
el planeta.»

### `obj_bench` — «Banco» (states: `default` → `gum_spotted` → `gum_taken`)

| Verb (state) | Result |
|--------------|--------|
| look (`default`) | «Un banco público. Ha visto cosas.» + state → `gum_spotted` + Dani: «Espera… hay un chicle fosilizado pegado debajo.» |
| look (`gum_spotted`) | «El banco. Y su chicle. Un ecosistema.» |
| look (`gum_taken`) | «El banco, ya sin chicle. Se le ve más ligero.» |
| **pick_up (`gum_spotted`)** | `add_item item_gum` + state → `gum_taken` + Dani: «Lo cojo. Sí. Estas manos ya no son inocentes.» |
| pick_up (`default`) | «¿El banco? Tengo casa, gracias.» |
| push / pull | «Está atornillado al suelo. El ayuntamiento confía en nadie.» |

### `hs_traspaso_sign` — look only (22.1).

## 24.2 Alley objects

### `obj_dumpster` — «Contenedor» (states: `default` → `moved`; capability `openable`)

| Verb (state) | Result |
|--------------|--------|
| look (`default`) | «Un contenedor con carácter. Está un poco torcido, como escondiendo algo.» |
| look (`moved`) | «Movido. Detrás había un palo de escoba. La calle provee.» |
| **push (`default`)** | `play_anim pc_player anim_push (wait)` + `sfx_dumpster_drag` + state → `moved` + `move_entity obj_stick room_alley [560,860]` + Dani: «Uf. ¿Qué guardan aquí, yunques?» |
| push (`moved`) | «Ya está todo lo movido que va a estar sin grúa.» |
| pull | «Prefiero empujar. Tirar implica abrazarlo, y no estamos tan unidos.» |
| open | `sfx_dumpster_lid` + «Huele a viernes por la noche. Cierro.» (auto-close gag: state unchanged) |

### `obj_stick` — «Palo de escoba» (hidden until dumpster push)

look: «Un palo de escoba, jubilado.» — **pick_up**: `add_item item_stick`
(twin; `droppable: true`) + Dani: «Nunca sabes cuándo vas a necesitar un
palo. Hoy, por ejemplo.»

### `obj_grate` — «Rejilla» (states: `coin_below` → `coin_taken`)

| Verb (state) | Result |
|--------------|--------|
| look (`coin_below`) | «Una rejilla. Abajo brilla una moneda… y cosas que prefiero no identificar.» |
| look (`coin_taken`) | «La rejilla, ya sin Herminia. Le queda lo no identificable.» |
| pick_up / use (`coin_below`) | blocked — Dani: «Mi brazo no cabe. Y aunque cupiera, no pienso meterlo ahí.» |
| **use_item `item_sticky_stick`** (`coin_below`) | `run_sequence seq_fishing` (24.5) |
| use_item `item_stick` | Dani: «El palo entra, pero la moneda resbala. Necesito que se le pegue.» *(honest micro-clue)* |
| pull | «Tiro. La rejilla gana. Dos a cero.» |

### `hs_graffiti` — look only (22.2, variants).

## 24.3 Bar-interior objects & items

### `obj_mixer` — «Mesa de mezclas» (states follow flag `bar.music_playing`)

- look (music on): «Botones, luces y un cartel escrito a mano: "NO TOCAR".
  O sea, una invitación.»
- **use (music on):** `sfx_needle_scratch` + `set_flag bar.music_playing
  false` + `set_ambient amb_bar_no_music` + `stop_music` + crowd bark
  (`hs_crowd` speaker): «¡Eeeeh!» + Dani: «Perdón. Emergencia social.»
- use (music off): `play_music music_bar_party` + `set_flag
  bar.music_playing true` + Dani: «Y música otra vez. Nadie ha muerto.»
- `obj_dj_booth` look: «La cabina del DJ. Pegatinas, cables y una lata de
  bebida energética del tamaño de un niño.»

### Items (schema 13.1)

| Item | Name | Examine (variants) | Rules |
|------|------|--------------------|-------|
| `item_flyer` | «Folleto» | 1: «"SeSión Zecreta esta noche en EL BAR. Solo entrarás si sabes la contraseña. No se admiten guiris ni gaviotas." Tres faltas en dos líneas.» 2: «Cuanto más lo leo, más faltas encuentro. Es un pozo sin fondo.» | **use_on `npc_bouncer`**: conditions `street.heard_brag` → `run_sequence seq_distract_bouncer`; blocked → Dani: «Antes debería sondearle un poco. A los artistas hay que conocerlos.» |
| `item_gum` | «Chicle fosilizado» | 1: «Un chicle con más años que yo. Aún… ¿pega?» 2: «No pienso investigar su sabor original.» | use_alone → «Ni loco me lo meto en la boca. …¿O sí? No. NO.» |
| `item_stick` | «Palo de escoba» | «Metro y medio de posibilidades.» | `droppable: true` (drop devuelve `obj_stick` a la sala actual — exercises 13.2 Drop) |
| `item_sticky_stick` | «Palo con chicle» | «Palo con chicle en la punta. Tecnología punta.» | **use_on `obj_grate`** (24.2); use_on `npc_bouncer` → «Seguro que acabaría pegado a MÍ el resto de la noche.» |
| `item_coin` | «Herminia» | 1: «Una moneda antigua. ¿Por qué sé su nombre? ¿Por qué la sujeto con cariño?» | **use_on `npc_drunk`** → `start_dialogue dlg_drunk_grateful`; use_alone → «No es mía. Es de un señor que llora en un callejón. La vida es rara.» |

**Combine (registered on `item_stick`):** `item_stick` + `item_gum` →
`item_sticky_stick`, Dani: «Ingeniería española. Que tiemble la NASA.»

## 24.4 Global default responses (`data/defaults/default_responses.json`)

Three variants per verb, `variants: random`, speaker `pc_player`:

- **look:** «Pues eso. Lo que parece.» / «Visto. Siguiente misterio.» /
  «Fascinante no es. Pero real, mucho.»
- **talk:** «Hola… No, nada. Ya estoy hablando con cosas.» / «Prefiero
  guardarme el monólogo.» / «No parece muy conversador.»
- **use:** «No sabría ni por dónde empezar.» / «Seguro que hay un vídeo
  explicando cómo se usa esto. Yo no lo he visto.» / «Mejor no.»
- **pick_up:** «No me cabe en los bolsillos. Ni en la vida.» / «¿Y luego
  qué, lo presento en casa?» / «Ahí está bien.»
- **drop:** «Aquí no. Está feo.» / «Mejor me lo quedo.» / «¿Soltarlo? Con
  lo que me ha costado.»
- **open:** «No se abre. O no quiere.» / «Cerrado para mí. Como tantas
  cosas.» / «Si tuviera bisagras, otro gallo cantaría.»
- **close:** «Ya está todo lo cerrado que puede estar.» / «Cerrar por
  cerrar no es un plan.» / «No veo qué cerrar aquí.»
- **push:** «Empujo. El universo ni se inmuta.» / «Fijo que pesa más que
  yo.» / «Mis brazos han dicho que no.»
- **pull:** «Tiro… y nada. Como mi equipo en liga.» / «No hay de dónde
  agarrar con dignidad.» / «Tirar de esto no me va a dar la felicidad.»
- **blocked** (generic): «Ahora mismo, imposible.» / «Algo me dice que aún
  no.» / «Buena idea. Mal momento.»
- **unreachable:** «No llego. Y saltar de madrugada, como que no.»

## 24.5 Final puzzle data — `puzzle_enter_bar`

As designed in Sections 16.1/21.4, with final clue mapping:

| Step | `done_when` | `clue_refs` |
|------|-------------|-------------|
| `learn_password` | flag `street.knows_password` = true | `item_flyer.look.1` (password exists) · `dlg_bouncer.rufino_tip` (who knows it) · `obj_bar_door.open.blocked_no_pass` (voice asks for it) |
| `distract_bouncer` | `npc_bouncer` state = `distracted` | `dlg_bouncer.brag` (his pride) · `item_flyer.look.1` (the typos) · `dlg_bouncer.pass_wall` (he's the real obstacle) |
| `open_door` (depends on both) | `obj_bar_door` state = `open` | `obj_bar_door.look.closed` (the peephole) |

`on_done` for `learn_password`: Dani: «"Croquetas para todos". Lo repetiré
en bajito para no perderlo.» — `solved_when`: `open_door` done —
`on_solved`: `set_quest_stage quest_find_friend find_friend_inside`.

Sequences referenced above (`seq_password_door`, `seq_fishing`,
`seq_distract_bouncer`) are specified in Section 25.4.

## 24.6 Coverage check

All Section 13.4/11.7 demo minimums are met: combine ✔ (stick+gum),
use-on-object ✔ (sticky stick→grate), use-on-NPC ✔ (coin→Rufino,
flyer→Gonzalo), droppable ✔ (stick), conditional item behavior ✔ (flyer
gated on `street.heard_brag`), every authored verb appears with a real or
comedic response, and every object has custom look lines (Pillar 2 lint
green by construction).
