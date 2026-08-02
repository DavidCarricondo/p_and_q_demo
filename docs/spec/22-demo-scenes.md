# 22. Scene Definitions (Demo Rooms)

Full data specification of the three demo rooms per the Section 10.1
schema. Coordinates target the 1920×1080 canvas and are **initial authored
values** — expect one polish pass with the F3 overlay (29.2). Spanish
strings shown inline here are the values of the indicated localization
keys; the implementer extracts them to `locale/es.csv`.

## 22.1 `room_street` — «Calle del Bar»

**Art direction.** Night. Narrow street; the bar facade fills the center —
metal door, dead-ish neon «E BA» above it, a taped-up stack of flyers by
the entrance, a lonely bench on the left. Warm light leaks under the door;
everything else is sodium-lamp orange. Comic detail budget: a «SE TRASPASA»
sign that has clearly been there for years.

| Field | Value |
|-------|-------|
| `background` | `assets/rooms/room_street/bg.png` |
| `walkable.polygons` | `[[80,790],[1840,790],[1900,1050],[40,1050]]` |
| `walkable.holes` | `[[600,800],[760,800],[760,900],[600,900]]` (bench base) |
| `depth_scale` | `y_top 720, scale_top 0.6, y_bottom 1080, scale_bottom 1.0` |
| `audio` | `music: null`, `ambient: amb_street_night` (distant muffled beat + city) |

**Entries:** `entry_default [180,920] facing right` (new game),
`entry_from_alley [1780,880] facing left`, `entry_from_bar [980,830]
facing down`.

**Exits:**
- `exit_to_alley` — polygon `[[1850,720],[1920,720],[1920,1010],[1850,1010]]`,
  → `room_alley` / `entry_from_street`, cursor `exit_right`.
- `exit_into_bar` — the door itself; not a polygon exit but the
  `change_room` effect inside `seq_password_door` (Section 25.4). The door
  entity owns all gating; keeping the exit scripted avoids duplicated
  conditions.

**Placements** (positions are feet/anchor points):

| Entity | Position | `walk_to` | Notes |
|--------|----------|-----------|-------|
| `obj_bar_door` | `[980,760]` | `[980,840]` | closed/open states (Section 24.1) |
| `obj_neon_sign` | `[980,300]` | *(none — interact from anywhere)* | flicker loop anim |
| `obj_flyer_stack` | `[1180,720]` | `[1180,850]` | source of `item_flyer` |
| `obj_bench` | `[660,780]` | `[700,910]` | hides `item_gum` (state-driven, 24.1) |
| `npc_bouncer` | `[1080,850]` | `[1010,880]` | `guarding` by the door |

**Hotspots:** `hs_traspaso_sign` — polygon around the sign
`[[380,420],[560,420],[560,520],[380,520]]`, `walk_to [470,830]`; look:
«"SE TRASPASA". El cartel es más viejo que yo. Nadie traspasa nada aquí.»

**Regions:** `rg_near_door` `[[880,780],[1180,780],[1180,980],[880,980]]`
— first-approach bark trigger (Section 25.3).

**Markers:** `mk_street_center [960,900]`, `mk_flyer_stack [1180,860]`
(Gonzalo's distracted spot), `mk_door_post [1080,850]` (his guard spot).

## 22.2 `room_alley` — «El callejón»

**Art direction.** Darker, bluer; a dumpster against the left wall, a
floor grate center-right with a faint golden glint beneath, layered
graffiti, one flickering fluorescent tube. Rufino sits on a crate by the
grate. A cat silhouette crosses the far wall occasionally (ambient loop,
not interactive — deliberate: one decoy silhouette, zero empty hotspots).

| Field | Value |
|-------|-------|
| `background` | `assets/rooms/room_alley/bg.png` |
| `walkable.polygons` | `[[140,800],[1780,800],[1820,1050],[100,1050]]` |
| `walkable.holes` | `[]` |
| `depth_scale` | `y_top 740, scale_top 0.7, y_bottom 1080, scale_bottom 1.0` |
| `audio` | `music: null`, `ambient: amb_alley` (drips, distant party, occasional cat) |

**Entries:** `entry_from_street [160,900] facing right`.

**Exits:** `exit_to_street` — polygon
`[[100,720],[170,720],[170,1010],[100,1010]]`, → `room_street` /
`entry_from_alley`, cursor `exit_left`.

**Placements:**

| Entity | Position | `walk_to` | Notes |
|--------|----------|-----------|-------|
| `obj_dumpster` | `[380,760]` | `[520,900]` | `default` / `moved` states |
| `obj_stick` | *(unplaced — `room_id: null`)* | `[560,910]` | revealed at `[560,860]` by dumpster push |
| `obj_grate` | `[1150,940]` | `[1150,980]` | Herminia glints below |
| `npc_drunk` | `[1320,880]` | `[1250,910]` | Rufino on his crate |

**Hotspots:** `hs_graffiti` — `[[700,380],[1080,380],[1080,640],[700,640]]`,
`walk_to [890,850]`; look variants: «"GONZO ESTUVO AQUÍ". ¿Gonzo? ¿El
portero se llama Gonzalo…? Nah.» / «Debajo pone "Y VOLVERÁ". Amenaza o
promesa, según el día.»

**Markers:** `mk_grate [1150,980]`, `mk_crate [1320,910]`.

## 22.3 `room_bar_interior` — «El Bar (por dentro)»

**Art direction.** The payoff contrast: color explosion — disco ball,
string lights, a modest but enthusiastic crowd, and a DJ booth (two
speakers, a laptop with stickers) on a low stage at right. Marcos behind
it, headphones half-on. The door back to the street is at the lower left.

| Field | Value |
|-------|-------|
| `background` | `assets/rooms/room_bar_interior/bg.png` |
| `walkable.polygons` | `[[120,820],[1560,820],[1620,1050],[80,1050]]` (crowd area is a hole) |
| `walkable.holes` | `[[620,830],[1060,830],[1060,980],[620,980]]` (dance floor crowd) |
| `depth_scale` | `y_top 760, scale_top 0.75, y_bottom 1080, scale_bottom 1.0` |
| `audio` | `music: music_bar_party` (when `bar.music_playing`), `ambient: amb_bar_crowd` — switching authored via triggers (25.3), giving the scene-state change its audible payoff |

**Entries:** `entry_from_street [200,920] facing right`.

**Exits:** `exit_to_street` — polygon
`[[80,760],[190,760],[190,1010],[80,1010]]`, → `room_street` /
`entry_from_bar`, cursor `exit_door`, unconditional.

**Placements:**

| Entity | Position | `walk_to` | Notes |
|--------|----------|-----------|-------|
| `obj_dj_booth` | `[1420,800]` | `[1300,900]` | stage-right booth |
| `obj_mixer` | `[1400,750]` | `[1300,900]` | on the booth; music toggle |
| `npc_friend` | `[1460,780]` | `[1330,890]` | Marcos behind the booth |

**Hotspots:** `hs_crowd` — dance-floor polygon (same as the hole),
`walk_to [560,950]`; look: «Gente bailando como si mañana no hubiera
lunes. Lo hay.»; talk: «"¡EH!" No es una conversación, pero es lo que
hay.» `hs_disco_ball` — `[[820,180],[960,180],[960,320],[820,320]]`, no
`walk_to`; look: «La bola de discoteca. El sol de los interiores.»

**Markers:** `mk_booth_side [1330,890]`, `mk_dance_floor [560,950]`.

## 22.4 Extensibility notes

Adding a fourth room is the Section 1.7.5 acceptance exercise: one JSON
file per this chapter's pattern + a background asset + locale rows; no
code. Room-count scaling concerns (navigation rebake cost, audio
crossfades, trigger volume) are all per-room constant — nothing here grows
super-linearly.
