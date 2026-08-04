class_name StateQueries
extends RefCounted

## The read side of the game state (Section 7.4): a `GameState` overlay resolved
## against the authored `Corpus` defaults.
##
## Everything that reads gameplay facts — conditions, UI, tests, the engines —
## goes through this object, so "overlay or authored default" is decided in
## exactly one place.

var state: GameState = null
var corpus: Corpus = null


func _init(game_state: GameState, content: Corpus) -> void:
	state = game_state
	corpus = content


## Current named state of an entity, falling back to its `initial_state`.
func get_entity_state(id: String) -> String:
	var entity: EntityDef = corpus.get_entity(id)
	var default_state: String = entity.initial_state if entity != null else ""
	return state.get_entity_state(id, default_state)


func get_entity_var(id: String, key: String, default_value: Variant = null) -> Variant:
	var value: Variant = state.get_entity_var(id, key, null)
	if value != null:
		return value
	# Relationship tags are seeded from the actor definition on first read (15.4).
	var actor: ActorDef = corpus.get_actor(id)
	if actor != null and key.begins_with("rel_"):
		var target_id: String = key.substr(4)
		if actor.relationships.has(target_id):
			return (actor.relationships[target_id] as Array).duplicate()
	return default_value


## The room an entity is in: overlay first, then its authored placement.
func get_entity_room(id: String) -> String:
	if state.has_entity_overlay(id) and (state.entities[id] as Dictionary).has("room_id"):
		return state.get_entity_room(id)
	for room_id: String in corpus.rooms.keys():
		var room: RoomDef = corpus.rooms[room_id]
		if room.get_placement(id) != null:
			return room_id
	return ""


## Where an entity stands: overlay position, else its authored placement.
func get_entity_position(id: String) -> Vector2:
	if state.has_entity_position(id):
		return state.get_entity_position(id)
	var room_id: String = get_entity_room(id)
	if room_id.is_empty():
		return Vector2.ZERO
	var placement: PlacementDef = (corpus.rooms[room_id] as RoomDef).get_placement(id)
	return placement.position if placement != null else Vector2.ZERO


## The point the player walks to before interacting with `id`, if any.
func get_walk_to(id: String) -> Dictionary:
	var hotspot: HotspotDef = corpus.get_hotspot(id)
	if hotspot != null:
		return {"has": hotspot.has_walk_to, "value": hotspot.walk_to}
	if corpus.exits.has(id):
		var exit_def: ExitDef = corpus.exits[id]
		return {"has": exit_def.has_walk_to, "value": exit_def.walk_to}
	var room_id: String = get_entity_room(id)
	if not room_id.is_empty():
		var placement: PlacementDef = (corpus.rooms[room_id] as RoomDef).get_placement(id)
		if placement != null and placement.has_walk_to:
			return {"has": true, "value": placement.walk_to}
		# An entity revealed or dropped mid-play has no authored placement; the
		# player walks to where it landed rather than interacting from anywhere
		# (10.2 reserves "no walk_to" for placed scenery like the moon).
		if placement == null and corpus.objects.has(id):
			return {"has": true, "value": get_entity_position(id)}
	return {"has": false, "value": Vector2.ZERO}


func has_item(item_id: String) -> bool:
	return state.has_item(item_id)


func get_flag(name: String, default_value: Variant = false) -> Variant:
	return state.get_flag(name, default_value)


func get_quest_stage(quest_id: String) -> String:
	return state.get_quest_stage(quest_id)


func get_puzzle_step(puzzle_id: String, step_id: String) -> String:
	return state.get_puzzle_step(puzzle_id, step_id)


func get_node_visits(dialogue_node_id: String) -> int:
	return state.get_node_visits(dialogue_node_id)


func get_attempts(entity_id: String, verb: String) -> int:
	return state.get_attempts(entity_id, verb)


func get_current_room() -> String:
	return state.current_room_id


## The interactables currently present in `room_id` (runtime truth, 10.2).
func entities_in_room(room_id: String) -> Array[String]:
	var present: Array[String] = []
	for id: String in corpus.objects.keys():
		if get_entity_room(id) == room_id:
			present.append(id)
	for id: String in corpus.actors.keys():
		if get_entity_room(id) == room_id:
			present.append(id)
	present.sort()
	return present


## The examine key for an entity's current state, or "" when it has none.
func get_examine_key(id: String) -> String:
	var entity: EntityDef = corpus.get_entity(id)
	if entity == null:
		var item: ItemDef = corpus.get_item(id)
		return item.examine_key if item != null else ""
	return entity.get_examine_key(get_entity_state(id))
