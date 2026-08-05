class_name EntityDef
extends RefCounted

## Common anatomy of every scene object and actor (Section 6).
##
## The definition half is immutable; everything that changes during play lives
## in `GameState` keyed by this entity's ID (Section 6.3).

const FALLBACK_SET: String = "*"

var id: String = ""
var display_name_key: String = ""
var initial_state: String = ""
## State id -> StateDef.
var states: Dictionary = {}
## Interaction set name -> { verb -> InteractionRule }.
var interactions: Dictionary = {}
var default_verb: String = Verbs.LOOK
var priority: int = 0
## Raw capability block as authored; expanded into rules at load (Section 6.5).
var capabilities: Dictionary = {}
## Kind marker: "object", "pc" or "npc" — derived from the ID prefix (6.1).
var kind: String = "object"


## Populates the shared entity fields from validated data.
func _read_common(data: Dictionary) -> void:
	id = String(data.get("id", ""))
	display_name_key = String(data.get("display_name_key", ""))
	initial_state = String(data.get("initial_state", ""))
	default_verb = String(data.get("default_verb", Verbs.LOOK))
	priority = int(data.get("priority", 0))
	capabilities = ContentUtils.as_dict(data.get("capabilities"))
	states = {}
	var raw_states: Dictionary = ContentUtils.as_dict(data.get("states"))
	for state_id: String in raw_states.keys():
		states[state_id] = StateDef.from_dict(state_id, raw_states[state_id])
	interactions = InteractionSetBuilder.build(ContentUtils.as_dict(data.get("interactions")), id)


static func from_dict(data: Dictionary) -> EntityDef:
	var entity := EntityDef.new()
	entity._read_common(data)
	entity.kind = "object"
	return entity


## The state definition for `state_id`, or `null` when the state is unknown.
func get_state(state_id: String) -> StateDef:
	return states.get(state_id, null)


## Verb rules that apply in `state_id`: the state's own `interaction_set` when
## it declares one, otherwise the shared `"*"` set.
func get_interaction_set(state_id: String) -> Dictionary:
	var state: StateDef = get_state(state_id)
	if state != null and state.interaction_set != "":
		return interactions.get(state.interaction_set, {})
	return {}


## The `"*"` fallback set consulted after the state-specific one (11.4.3b).
func get_fallback_set() -> Dictionary:
	return interactions.get(FALLBACK_SET, {})


## The default verb for `state_id`, honouring per-state overrides (11.7).
func get_default_verb(state_id: String) -> String:
	var state: StateDef = get_state(state_id)
	if state != null and state.default_verb != "":
		return state.default_verb
	return default_verb


## Examine key for `state_id`, falling back to `<id>.look` by convention.
func get_examine_key(state_id: String) -> String:
	var state: StateDef = get_state(state_id)
	if state != null and state.examine_key != "":
		return state.examine_key
	return ""
