class_name GameState
extends RefCounted

## The single authoritative record of everything mutable in a playthrough
## (Section 7). If a fact can change during play and must survive a save/load,
## it lives here — nowhere else.
##
## Only the `EffectInterpreter` writes to this object; everything else reads
## through the typed queries below (7.4). The shape is plain data at all times,
## so `to_dict()` / `from_dict()` round-trip at any frame boundary.

const SCHEMA_VERSION: int = 1

var meta: Dictionary = {
	"schema_version": SCHEMA_VERSION,
	"content_version": "demo",
	"playtime_sec": 0.0,
}
var current_room_id: String = ""
## Sparse entity overlay: an entry exists only once an entity deviates from its
## authored defaults (7.2).
var entities: Dictionary = {}
var inventory: Array[String] = []
var flags: Dictionary = {}
var quests: Dictionary = {}
var puzzles: Dictionary = {}
var dialogue: Dictionary = {"node_visits": {}, "choices_taken": {}}
var triggers: Dictionary = {}
var timers: Dictionary = {}
var interactions: Dictionary = {"attempts": {}}


## Builds the minimal state of a new game from the L0 configuration (7.5).
static func new_game(config: GameConfigDef, content_version: String = "demo") -> GameState:
	var state := GameState.new()
	state.meta = {
		"schema_version": SCHEMA_VERSION,
		"content_version": content_version,
		"playtime_sec": 0.0,
	}
	if config == null:
		return state
	state.current_room_id = config.starting_room
	for item_id: String in config.starting_inventory:
		state.inventory.append(item_id)
	for flag_name: String in config.initial_flags.keys():
		state.flags[flag_name] = config.initial_flags[flag_name]
	return state


# --- Query API (Section 7.4) ------------------------------------------------


## Current state of `id`: the overlay value, or the authored `initial_state`.
func get_entity_state(id: String, default_state: String = "") -> String:
	var overlay: Dictionary = entities.get(id, {})
	return String(overlay.get("state", default_state))


func get_entity_var(id: String, key: String, default_value: Variant = null) -> Variant:
	var overlay: Dictionary = entities.get(id, {})
	var vars_dict: Dictionary = overlay.get("vars", {})
	return vars_dict.get(key, default_value)


## The room `id` is currently in. Returns "" when the entity is nowhere (hidden)
## and `fallback` when the entity has no overlay entry at all.
func get_entity_room(id: String, fallback: String = "") -> String:
	var overlay: Dictionary = entities.get(id, {})
	if not overlay.has("room_id"):
		return fallback
	var room_id: Variant = overlay["room_id"]
	return "" if room_id == null else String(room_id)


func has_entity_overlay(id: String) -> bool:
	return entities.has(id)


func has_item(item_id: String) -> bool:
	return inventory.has(item_id)


func get_flag(name: String, default_value: Variant = false) -> Variant:
	return flags.get(name, default_value)


func get_quest_stage(quest_id: String) -> String:
	var quest: Dictionary = quests.get(quest_id, {})
	return String(quest.get("stage", ""))


func get_quest_var(quest_id: String, key: String, default_value: Variant = null) -> Variant:
	var quest: Dictionary = quests.get(quest_id, {})
	var vars_dict: Dictionary = quest.get("vars", {})
	return vars_dict.get(key, default_value)


func get_puzzle_step(puzzle_id: String, step_id: String) -> String:
	var puzzle: Dictionary = puzzles.get(puzzle_id, {})
	var steps: Dictionary = puzzle.get("steps", {})
	return String(steps.get(step_id, Statuses.STEP_INACTIVE))


func is_puzzle_tracked(puzzle_id: String) -> bool:
	return puzzles.has(puzzle_id)


func is_puzzle_solved(puzzle_id: String) -> bool:
	var puzzle: Dictionary = puzzles.get(puzzle_id, {})
	return bool(puzzle.get("solved", false))


func get_node_visits(dialogue_node_id: String) -> int:
	return int((dialogue["node_visits"] as Dictionary).get(dialogue_node_id, 0))


func get_choices_taken(option_counter_key: String) -> int:
	return int((dialogue["choices_taken"] as Dictionary).get(option_counter_key, 0))


func get_attempts(entity_id: String, verb: String) -> int:
	return int((interactions["attempts"] as Dictionary).get("%s|%s" % [entity_id, verb], 0))


func get_trigger_fired(trigger_id: String) -> int:
	var trigger: Dictionary = triggers.get(trigger_id, {})
	return int(trigger.get("fired", 0))


func is_trigger_disabled(trigger_id: String, default_disabled: bool = false) -> bool:
	var trigger: Dictionary = triggers.get(trigger_id, {})
	return bool(trigger.get("disabled", default_disabled))


func get_playtime() -> float:
	return float(meta.get("playtime_sec", 0.0))


# --- Mutations (called only by the EffectInterpreter, Section 7.1.4) --------


func set_flag(name: String, value: Variant) -> void:
	flags[name] = value


func set_entity_state(id: String, state: String) -> void:
	_entity_overlay(id)["state"] = state


func set_entity_var(id: String, key: String, value: Variant) -> void:
	var overlay: Dictionary = _entity_overlay(id)
	if not overlay.has("vars"):
		overlay["vars"] = {}
	(overlay["vars"] as Dictionary)[key] = value


func set_entity_room(id: String, room_id: Variant) -> void:
	_entity_overlay(id)["room_id"] = room_id


func set_entity_position(id: String, position: Vector2) -> void:
	_entity_overlay(id)["position"] = [position.x, position.y]


func get_entity_position(id: String, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	var overlay: Dictionary = entities.get(id, {})
	if not overlay.has("position"):
		return fallback
	return ContentUtils.as_vector2(overlay["position"], fallback)


func has_entity_position(id: String) -> bool:
	return (entities.get(id, {}) as Dictionary).has("position")


func set_entity_facing(id: String, facing: String) -> void:
	_entity_overlay(id)["facing"] = facing


func get_entity_facing(id: String, fallback: String = Statuses.FACING_RIGHT) -> String:
	var overlay: Dictionary = entities.get(id, {})
	return String(overlay.get("facing", fallback))


func add_item(item_id: String) -> void:
	if not inventory.has(item_id):
		inventory.append(item_id)


func remove_item(item_id: String) -> void:
	inventory.erase(item_id)


func set_quest_stage(quest_id: String, stage: String) -> void:
	if not quests.has(quest_id):
		quests[quest_id] = {"stage": stage, "vars": {}}
	else:
		(quests[quest_id] as Dictionary)["stage"] = stage


func set_quest_var(quest_id: String, key: String, value: Variant) -> void:
	if not quests.has(quest_id):
		quests[quest_id] = {"stage": "", "vars": {}}
	((quests[quest_id] as Dictionary)["vars"] as Dictionary)[key] = value


func set_puzzle_step(puzzle_id: String, step_id: String, status: String) -> void:
	if not puzzles.has(puzzle_id):
		puzzles[puzzle_id] = {"steps": {}}
	var puzzle: Dictionary = puzzles[puzzle_id]
	if not puzzle.has("steps"):
		puzzle["steps"] = {}
	(puzzle["steps"] as Dictionary)[step_id] = status


func mark_puzzle_solved(puzzle_id: String) -> void:
	if not puzzles.has(puzzle_id):
		puzzles[puzzle_id] = {"steps": {}}
	(puzzles[puzzle_id] as Dictionary)["solved"] = true


func increment_node_visits(dialogue_node_id: String) -> int:
	var visits: Dictionary = dialogue["node_visits"]
	var value: int = int(visits.get(dialogue_node_id, 0)) + 1
	visits[dialogue_node_id] = value
	return value


func increment_choices_taken(option_counter_key: String) -> int:
	var taken: Dictionary = dialogue["choices_taken"]
	var value: int = int(taken.get(option_counter_key, 0)) + 1
	taken[option_counter_key] = value
	return value


func increment_attempts(entity_id: String, verb: String) -> int:
	var attempts: Dictionary = interactions["attempts"]
	var key: String = "%s|%s" % [entity_id, verb]
	var value: int = int(attempts.get(key, 0)) + 1
	attempts[key] = value
	return value


func set_trigger_fired(trigger_id: String, count: int) -> void:
	_trigger_entry(trigger_id)["fired"] = count


func set_trigger_disabled(trigger_id: String, disabled: bool) -> void:
	_trigger_entry(trigger_id)["disabled"] = disabled


func set_timer(timer_id: String, remaining_sec: float) -> void:
	timers[timer_id] = {"remaining_sec": remaining_sec}


func cancel_timer(timer_id: String) -> void:
	timers.erase(timer_id)


func add_playtime(delta: float) -> void:
	meta["playtime_sec"] = get_playtime() + delta


func _entity_overlay(id: String) -> Dictionary:
	if not entities.has(id):
		entities[id] = {}
	return entities[id]


func _trigger_entry(trigger_id: String) -> Dictionary:
	if not triggers.has(trigger_id):
		triggers[trigger_id] = {}
	return triggers[trigger_id]


# --- Serialization (Sections 7.5, 19) ---------------------------------------


## Plain-data snapshot; the exact shape documented in Section 7.2.
func to_dict() -> Dictionary:
	return {
		"meta": meta.duplicate(true),
		"current_room_id": current_room_id,
		"entities": entities.duplicate(true),
		"inventory": Array(inventory.duplicate()),
		"flags": flags.duplicate(true),
		"quests": quests.duplicate(true),
		"puzzles": puzzles.duplicate(true),
		"dialogue": dialogue.duplicate(true),
		"triggers": triggers.duplicate(true),
		"timers": timers.duplicate(true),
		"interactions": interactions.duplicate(true),
	}


## Rebuilds a state from a snapshot. Missing keys take their empty defaults, so
## saves written by older content versions still load (19.3).
static func from_dict(data: Dictionary) -> GameState:
	var state := GameState.new()
	state.meta = (data.get("meta", {}) as Dictionary).duplicate(true)
	if not state.meta.has("schema_version"):
		state.meta["schema_version"] = SCHEMA_VERSION
	state.current_room_id = String(data.get("current_room_id", ""))
	state.entities = (data.get("entities", {}) as Dictionary).duplicate(true)
	state.inventory = []
	for item_id: Variant in ContentUtils.as_array(data.get("inventory")):
		state.inventory.append(String(item_id))
	state.flags = (data.get("flags", {}) as Dictionary).duplicate(true)
	state.quests = (data.get("quests", {}) as Dictionary).duplicate(true)
	state.puzzles = (data.get("puzzles", {}) as Dictionary).duplicate(true)
	state.dialogue = (data.get("dialogue", {}) as Dictionary).duplicate(true)
	if not state.dialogue.has("node_visits"):
		state.dialogue["node_visits"] = {}
	if not state.dialogue.has("choices_taken"):
		state.dialogue["choices_taken"] = {}
	state.triggers = (data.get("triggers", {}) as Dictionary).duplicate(true)
	state.timers = (data.get("timers", {}) as Dictionary).duplicate(true)
	state.interactions = (data.get("interactions", {}) as Dictionary).duplicate(true)
	if not state.interactions.has("attempts"):
		state.interactions["attempts"] = {}
	return state


## Deep copy, used by tests and by the save round-trip assertions.
func duplicate_state() -> GameState:
	return GameState.from_dict(to_dict())
