# 28. Recommended Design Patterns

The architecture already commits to specific patterns; this section names
them, maps them to modules, and — equally important — lists the patterns
deliberately avoided. The implementer should recognize these shapes and not
"improve" them into something else.

## 28.1 Patterns in use

| Pattern | Where | Why here |
|---------|-------|----------|
| **Command** | Effect ops (Section 8.3) | Consequences as serializable objects → queues, logs, replay, save-safety |
| **Interpreter** | `EffectInterpreter`, `ConditionEvaluator` | Content is a small declarative language; code evaluates it |
| **Publish/Subscribe (Observer)** | `EventBus` | Decouples all systems; enables additive features (achievements = new subscriber) |
| **State** | Entity named states (6.4), quest stages, puzzle steps | Explicit, data-declared state machines with per-state behavior |
| **Facade** | L2 services over L1 engines | One narrow surface per subsystem for L3 and tests |
| **Adapter** | services binding core to Godot (audio, nav, translation) | Keeps L1 engine-agnostic (Section 2.2) |
| **Repository** | `ContentDB` | Single indexed, validated source of definitions |
| **Singleton** | Autoload services only (4.4) | Godot-idiomatic service locator; strictly capped list |
| **Template data (flyweight-ish)** | Definition + sparse runtime overlay (6.3/7.2) | Hundreds of entities share immutable definitions; state stores diffs |
| **Strategy (data-selected)** | Variant selection (`sequence/cycle/random`), dialogue `start` lists | Behavior chosen by data field, not subclassing |
| **Null Object** | Default responses (11.4e) | The guaranteed-response floor is content, not a code branch |

## 28.2 Patterns deliberately avoided

| Avoided | Instead | Reason |
|---------|---------|--------|
| Deep inheritance for entity kinds | Capability blocks (6.5) | Composition scales across hundreds of hybrid objects |
| ECS frameworks | Plain definitions + one state store | Genre needs don't justify the machinery; determinism is easier |
| Node-resident gameplay state | Central `GameState` | Save/load and headless tests (2.2) |
| Ad-hoc signals between gameplay systems | EventBus catalog | Signal spaghetti is untestable and unloggable |
| Coroutine-driven cutscenes (`await` chains in scripts) | Effect queue + blocking ops | Serializable, skippable, deterministic (8.7) |
| String-parsed scripting DSL | Structured data (D-007) | Validation over cleverness |
| God-object "GameManager" | Split services with single duties (5.2) | The classic adventure-game failure mode |

## 28.3 Idioms for common tasks (implementer cheat-sheet)

- *New consequence type needed?* → new effect op: `core/effects/ops/`,
  register in the op table + Section 8.3 + Appendix B, add a unit test.
- *New reaction to something happening?* → subscriber (engine feature) or
  trigger (content). Prefer content.
- *New entity behavior shared by several objects?* → capability block +
  loader expansion, not a subclass.
- *A system needs data from another system?* → read `GameStateService`
  queries or subscribe to events; never call the other system directly.
- *Presentation needs gameplay info?* → query + events only; if a query is
  missing, add it to 7.4's list (spec first).

## 28.4 Extensibility analysis

- **How this supports expansion:** each pattern was chosen for its
  additive extension shape (new op, new subscriber, new capability, new
  data). Features land without modifying existing modules — the
  open-closed principle applied at the system level.
- **Known limitations:** pattern discipline is convention-enforced;
  the biggest regression risks are ad-hoc awaits in presentation leaking
  into logic, and services growing god-object gravity. Reviews should
  watch exactly those two.
- **Potential improvements:** architectural fitness tests (import-graph
  assertions in CI) codifying 28.2's prohibitions.
