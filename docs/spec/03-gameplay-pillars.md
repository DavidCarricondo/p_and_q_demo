# 3. Gameplay Pillars

Pillars are the small set of experience promises every design and
implementation choice must serve. Where Section 2 ranks *engineering* goals,
this section defines what the *player* is promised. Each pillar lists the
concrete, testable implications it imposes on the systems specified later.

## Pillar 1 — «Todo se puede intentar» (You can try anything)

The world invites experimentation. Any verb can be attempted on any visible
hotspot, and the game always answers — never with silence, never with a
generic engine error.

**Implications:**
- The interaction resolver (Section 11) MUST produce a response for every
  verb × target combination: a real effect, a custom Spanish flavor line, or
  a characterful default fallback line — in that priority order.
- Blocked interactions are content opportunities, not failures: the data
  model supports per-object, per-verb, per-state override lines (Section 6).
- There are no dead-end game states and no player deaths: experimentation is
  always safe (Section 2.3).

## Pillar 2 — La comedia es la recompensa (Comedy is the reward)

Humor is the primary payoff for curiosity. Players who poke at everything get
jokes; the writing does the entertaining, the systems just deliver it
reliably.

**Implications:**
- Flavor-line coverage is a *content quality bar*: in the demo, every
  object MUST have at least a custom «mirar» (look) line, and signature
  objects respond distinctively to most verbs (Part V specifies coverage).
- Repeated attempts can escalate: the dialogue/flavor model supports
  sequential variants ("first try", "second try", "n-th try") so jokes can
  build (Sections 6, 14).
- Timing matters: text display duration, character animation beats, and
  sound stingers are data-tunable per line, not hardcoded (Sections 8, 11).

## Pillar 3 — Puzles honestos (Honest puzzles)

Every puzzle is solvable from information visible or learnable inside the
game. Difficulty comes from combining observations, never from pixel hunting
or unforeshadowed logic.

**Implications:**
- Every puzzle step has at least one discoverable clue: a line of dialogue,
  an examine text, or a visible world detail. Part V maps each demo puzzle
  step to its clue(s) explicitly, and this mapping is a required field of
  puzzle data (Section 16) so future content keeps the discipline.
- Hotspots give cursor feedback on hover (Section 11): if it can be
  interacted with, the player can tell.
- Examining things is always productive: «mirar» text may embed hints and is
  re-readable at no cost.

## Pillar 4 — Un mundo que reacciona (A world that reacts)

The world visibly acknowledges progress. Solving a step, learning a fact, or
changing an object's state produces observable change — in dialogue, scene
appearance, NPC behavior, or all three.

**Implications:**
- Object, NPC, and scene state changes (Sections 6, 7, 10, 15) drive
  presentation: sprites, animations, ambient audio, and available dialogue
  all react to state.
- NPCs know what has happened: dialogue conditions (Section 14) reference
  quest and flag state, so conversations never regress to obsolete lines.
- Quest progression (Section 17) is surfaced diegetically (what characters
  say, what the player character mutters) rather than only via UI.

## Pillar 5 — Fricción cero en los controles (Zero-friction controls)

The interface disappears. Moving, looking, talking, and using items are
one-or-two-click actions with immediate feedback; the challenge is always the
puzzle, never the input.

**Implications:**
- Click-to-walk with reliable pathfinding (Section 12); the character never
  gets stuck, and unreachable clicks resolve gracefully (walk to nearest
  reachable point, or a flavor line).
- Cursor and hotspot feedback are instantaneous; interaction latency budget:
  the game reacts (cursor change, highlight, or character turn) within one
  frame of hover/click.
- Common actions get the shortest path (e.g., a default verb per hotspot on
  left click); the full verb set remains available. Exact scheme is Decision
  D-004 in Section 11.
- The player can always keep clicking: input is never locked except during
  explicitly scripted sequences, and even those are skippable where Part V
  says so.

## Anti-pillars

Explicit rejections, to keep future content honest:

- **No moon logic.** If a solution needs outside knowledge or arbitrary
  associations, it violates Pillar 3 and must be redesigned.
- **No punishment for curiosity.** No deaths, no unwinnable states, no
  destroyed key items (Pillar 1).
- **No filler interactivity.** A hotspot with nothing interesting to say
  should not exist; fewer, richer hotspots beat many empty ones (Pillar 2).
- **No UI-only storytelling.** Progress must be readable in the world, not
  only in a quest log (Pillar 4).
