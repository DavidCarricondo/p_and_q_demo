# 30. Testing Strategy

Testing leans on the architecture's two big gifts: an engine-agnostic L1
(runs headless) and all-content-as-data (validatable corpus). The
framework choice is **Decision D-102** (presented in the review
conversation; recorded in Appendix A).

## 30.1 Test pyramid

| Level | Scope | Runs |
|-------|-------|------|
| **Content validation** | whole corpus vs. schemas, cross-refs, lints (9.4) | every startup (debug), every CI push — it *is* a test suite |
| **L1 unit tests** | `ConditionEvaluator`, `EffectInterpreter` + every op, `InteractionResolver` (priority & fallback chains), `DialogueEngine`, `PuzzleEngine` (DAG topologies of 16.3), `QuestEngine` (transition legality), `GameState` round-trip | headless, milliseconds, on synthetic fixture corpora (`tests/fixtures/`) |
| **Service integration** | ContentDB load of the *real* corpus; SaveService round-trip on real state; SceneManager transition state sequence | headless |
| **E2E golden path** | full demo playthrough per 21.5 | headless, CI |
| **Render smoke** | boot → new game → first room screenshot → one interaction → quit cleanly | windowed CI (xvfb), per release |

## 30.2 Key invariant tests (binding list)

1. **Save/load identity:** at every step of the golden path, save → load →
   deep-equal state dicts (success criterion 1.7.3).
2. **Skip identity:** run each sequence played vs. skipped → identical
   final state (the 8.7 invariant).
3. **Determinism:** golden path executed twice → identical event logs
   (seeded RNG).
4. **No-response-hole scan:** for every entity × verb in the corpus,
   resolver returns a non-empty response chain (Pillar 1, mechanical).
5. **Reachability:** every room reachable from start; every item
   obtainable; every dialogue node reachable (graph walk over data).
6. **Monotonic progress:** no effect sequence discoverable on the golden
   path can regress quest stages or puzzle steps.

## 30.3 Fixtures

Unit tests never depend on demo content (content changes must not break
engine tests): `tests/fixtures/` holds minimal synthetic corpora (two
rooms, one NPC, one puzzle) exercising every schema feature. Demo content
is covered by validation + E2E instead.

## 30.4 E2E mechanics

The E2E runner drives **intents** (Section 5.3) — `intent(verb, target,
item)`, `intent_walk(point)`, dialogue option picks — not synthetic mouse
events, executing the numbered steps of 21.5 with assertions on state
after each step (stage, flags, inventory, room). Blocking ops run with
timers accelerated (time injection per 7.1.5). A separate small input test
covers click → intent translation; UI pixel-perfection is not E2E's job.

## 30.5 Framework — Decision D-102

Candidates: **GUT** (mature, widely known, rich assertions/doubles) vs.
**gdUnit4** (modern, strong CI reporting, scene runner, active
development). Both run headless in CI. Presented for approval in the
review conversation; the suite structure above is framework-agnostic.

## 30.6 Extensibility analysis

- **Demo requirements:** the full pyramid; ~60–100 unit tests, 6
  invariant suites, 1 E2E path.
- **Future requirements:** many quests/puzzles → more golden paths (one
  per ending); performance regression checks; localization QA passes.
- **How the architecture supports expansion:** new content is
  automatically swept by validation, the no-response-hole scan, and
  reachability walks — coverage grows with the corpus for free; new
  endings add E2E paths reusing the same runner.
- **Known limitations:** rendering itself is only smoke-tested (visual
  regressions rely on eyes); walk-mesh edge cases (weird polygon
  authoring) are covered indirectly.
- **Potential improvements:** screenshot-diff tests per room once art
  stabilizes; fuzz tester issuing random valid intents asserting
  invariants 4–6 continuously (a "monkey" that can never crash the game).
