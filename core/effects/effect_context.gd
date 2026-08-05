class_name EffectContext
extends RefCounted

## Everything an op needs in order to do its one job: the state it writes, the
## corpus it reads, and the two ways it talks to the rest of the game — publish
## an event, or enqueue more effects (Section 8.4).
##
## Ops never see the scene tree, the EventBus or any service: those arrive as
## plain callables wired by `GameStateService`, which is what keeps L1 headless.

var state: GameState = null
var queries: StateQueries = null
var corpus: Corpus = null
var rng: RandomNumberGenerator = null
## `func(event_name: String, payload: Dictionary) -> void`
var publisher: Callable = Callable()
## `func(ops: Array, label: String) -> void`
var enqueuer: Callable = Callable()


func _init(
	game_state: GameState,
	state_queries: StateQueries,
	content: Corpus,
	random: RandomNumberGenerator
) -> void:
	state = game_state
	queries = state_queries
	corpus = content
	rng = random


func publish(event_name: String, payload: Dictionary) -> void:
	Log.trace("event", "%s %s" % [event_name, str(payload)])
	if publisher.is_valid():
		publisher.call(event_name, payload)


func enqueue(ops: Array, label: String) -> void:
	if enqueuer.is_valid():
		enqueuer.call(ops, label)


## Runtime problems are logged with context and skipped — never fatal (5.6).
func warn(message: String) -> void:
	Log.runtime_warning("EffectInterpreter", message)
