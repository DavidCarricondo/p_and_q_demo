class_name FixtureHarness
extends RefCounted

## Builds a headless slice of the game over the synthetic fixture corpus
## (Section 30.3), so L1 unit tests never depend on demo content.
##
## The harness wires exactly what `GameStateService` wires at runtime — state,
## queries, interpreter, engines — but records events into a list instead of
## publishing them to the live bus, which makes assertions on ordering trivial.

const CORPUS_ROOT: String = "res://tests/fixtures/corpus"
const CORPUS_LOCALE: String = "res://tests/fixtures/corpus/locale/es.csv"
const RNG_SEED: int = 4242

var corpus: Corpus = null
var report: ValidationReport = null
var state: GameState = null
var queries: StateQueries = null
var context: EffectContext = null
var dialogue_context: EffectContext = null
var interpreter: EffectInterpreter = null
var resolver: InteractionResolver = null
var quest_engine: QuestEngine = null
var puzzle_engine: PuzzleEngine = null
var dialogue_engine: DialogueEngine = null
var trigger_system: TriggerSystem = null

## Every event published, in order: [{ name, payload }].
var events: Array[Dictionary] = []
## Every presentation op received, in order.
var presented: Array[Dictionary] = []
## When true, blocking ops report that they will complete later.
var block_presentation: bool = false

var _engine_subscriptions: bool = false


## Loads the fixture corpus and builds a bare new-game state. Tests that need
## the configured opening quest running call `start_new_game()` themselves.
func setup(content_db: Node) -> void:
	report = content_db.call("load_corpus", CORPUS_ROOT, CORPUS_LOCALE)
	corpus = content_db.get("corpus")
	install(GameState.new_game(corpus.config))


## Mirrors `GameStateService.new_game`: a fresh state, then the configured
## opening quest started through the standard effect path so its `on_enter`
## effects run (Section 7.5).
func start_new_game() -> void:
	install(GameState.new_game(corpus.config))
	if corpus.config.initial_quest_id.is_empty():
		return
	run(
		[
			{
				"op": Ops.SET_QUEST_STAGE,
				"quest_id": corpus.config.initial_quest_id,
				"stage": corpus.config.initial_quest_stage,
			}
		]
	)


## Rebuilds every engine around `new_state` (also used to test load round-trips).
func install(new_state: GameState) -> void:
	state = new_state
	events.clear()
	presented.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = RNG_SEED
	queries = StateQueries.new(state, corpus)
	context = EffectContext.new(state, queries, corpus, rng)
	context.publisher = _publish
	interpreter = EffectInterpreter.new(context)
	interpreter.presentation = _present
	resolver = InteractionResolver.new(queries, corpus)
	quest_engine = QuestEngine.new(queries, corpus, context)
	puzzle_engine = PuzzleEngine.new(queries, corpus, context)
	trigger_system = TriggerSystem.new(queries, corpus, context)
	interpreter.quest_engine = quest_engine
	interpreter.puzzle_engine = puzzle_engine
	dialogue_context = EffectContext.new(state, queries, corpus, rng)
	dialogue_context.publisher = _publish
	dialogue_context.enqueuer = interpreter.enqueue_inline
	dialogue_engine = DialogueEngine.new(queries, corpus, dialogue_context)
	interpreter.dialogue_engine = dialogue_engine


## Runs an effect list to completion (or until it blocks).
func run(effects: Array, context_data: Dictionary = {}) -> void:
	interpreter.enqueue(effects, "test", context_data)
	interpreter.advance()


## Resolves and runs an intent exactly as `GameStateService` would.
func intent(verb: String, target_id: String, item_id: String = "") -> InteractionResult:
	var result: InteractionResult = resolver.resolve(verb, target_id, item_id)
	state.increment_attempts(target_id, verb)
	_publish(
		Events.INTERACTION_BLOCKED if result.blocked else Events.INTERACTION_PERFORMED,
		{"verb": verb, "target_id": target_id, "item_id": item_id}
	)
	run(
		result.queued_effects(corpus.config.player_actor_id),
		{"variant_counter": result.variant_counter}
	)
	return result


## Acknowledges the line currently on screen, mirroring `DialogueService.advance`.
func advance_line() -> void:
	dialogue_engine.advance_to_next()
	interpreter.complete_blocking()


## Picks a menu option, mirroring `DialogueService.choose`.
func choose(option_id: String) -> void:
	dialogue_engine.choose(option_id)
	interpreter.complete_blocking()


## The beat presentation is currently showing, or `null`.
func current_beat() -> DialogueBeat:
	for index: int in range(presented.size() - 1, -1, -1):
		var op: Dictionary = presented[index]
		if String(op.get("op", "")) == EffectInterpreter.OP_DIALOGUE_BEAT:
			return op["beat"]
	return null


## Event names published so far, for order assertions.
func event_names() -> Array[String]:
	var names: Array[String] = []
	for event: Dictionary in events:
		names.append(String(event["name"]))
	return names


func events_named(event_name: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for event: Dictionary in events:
		if String(event["name"]) == event_name:
			found.append(event["payload"])
	return found


## Presentation ops of one kind, in order.
func presented_ops(op_name: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for op: Dictionary in presented:
		if String(op.get("op", "")) == op_name:
			found.append(op)
	return found


## Text keys of the lines presentation was asked to show.
func spoken_keys() -> Array[String]:
	var keys: Array[String] = []
	for op: Dictionary in presented:
		if String(op.get("op", "")) == Ops.SAY_LINE:
			keys.append(String(op.get("text_key", "")))
	return keys


## Subscribes the engines to the harness's own event list, mirroring the
## subscriptions `GameStateService` makes at startup.
func subscribe_engines() -> void:
	_engine_subscriptions = true


func _publish(event_name: String, payload: Dictionary) -> void:
	events.append({"name": event_name, "payload": payload.duplicate(true)})
	if not _engine_subscriptions:
		return
	puzzle_engine.on_event(event_name, payload)
	trigger_system.on_event(event_name, payload)


func _present(op: Dictionary, blocking: bool, _skipping: bool) -> bool:
	presented.append(op.duplicate(true))
	return blocking and block_presentation
