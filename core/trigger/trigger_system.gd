class_name TriggerSystem
extends RefCounted

## Runs content-defined event subscriptions (Section 8.5).
##
## Content never touches the EventBus: it declares triggers, and this system
## matches them against every published event in corpus declaration order — the
## stable, documented, testable ordering.

var queries: StateQueries = null
var corpus: Corpus = null
var context: EffectContext = null


func _init(state_queries: StateQueries, content: Corpus, effect_context: EffectContext) -> void:
	queries = state_queries
	corpus = content
	context = effect_context


## Evaluates every trigger listening for `event_name`.
func on_event(event_name: String, payload: Dictionary) -> void:
	var evaluator := ConditionEvaluator.new(queries)
	for trigger: TriggerDef in corpus.trigger_order:
		if trigger.event != event_name:
			continue
		if not _is_enabled(trigger):
			continue
		if not trigger.matches(payload):
			continue
		if not evaluator.evaluate_list(trigger.conditions):
			continue
		var fired: int = context.state.get_trigger_fired(trigger.id)
		if trigger.fire_limit != TriggerDef.UNLIMITED and fired >= trigger.fire_limit:
			continue
		context.state.set_trigger_fired(trigger.id, fired + 1)
		context.enqueue(trigger.effects, "trigger.%s" % trigger.id)


## Every event name any trigger listens to — the set the service subscribes to.
func subscribed_events() -> Array[String]:
	var names: Array[String] = []
	for trigger: TriggerDef in corpus.trigger_order:
		if not names.has(trigger.event):
			names.append(trigger.event)
	return names


func _is_enabled(trigger: TriggerDef) -> bool:
	return not context.state.is_trigger_disabled(trigger.id, not trigger.enabled)
