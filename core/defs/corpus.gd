class_name Corpus
extends RefCounted

## The whole validated content corpus in memory (Section 9.6), indexed by ID.
##
## `ContentDB` (L2) owns one `Corpus` and exposes it read-only; the core engines
## and the validators work against this object, which keeps them free of any
## Godot file or node dependency.

var config: GameConfigDef = null
## ID -> definition, one map per domain.
var rooms: Dictionary = {}
var objects: Dictionary = {}
var actors: Dictionary = {}
var items: Dictionary = {}
var dialogues: Dictionary = {}
var quests: Dictionary = {}
var puzzles: Dictionary = {}
var triggers: Dictionary = {}
var sequences: Dictionary = {}
var sounds: Dictionary = {}
## Verb / "blocked" / "unreachable" -> DefaultResponseDef.
var default_responses: Dictionary = {}
## Triggers in corpus declaration order — the documented evaluation order (8.5).
var trigger_order: Array[TriggerDef] = []
## Derived indexes, filled by `reindex()`.
var hotspots: Dictionary = {}  ## hotspot ID -> HotspotDef
var exits: Dictionary = {}  ## exit ID -> ExitDef
var markers: Dictionary = {}  ## marker ID -> room ID
var regions: Dictionary = {}  ## region ID -> room ID
## Localization keys present in `es.csv`.
var locale_keys: Dictionary = {}


## Rebuilds the derived room-scoped indexes. Called once after loading.
func reindex() -> void:
	hotspots.clear()
	exits.clear()
	markers.clear()
	regions.clear()
	for room_id: String in rooms.keys():
		var room: RoomDef = rooms[room_id]
		for hotspot: HotspotDef in room.hotspots:
			hotspots[hotspot.id] = hotspot
		for exit_def: ExitDef in room.exits:
			exits[exit_def.id] = exit_def
		for marker_id: String in room.markers.keys():
			markers[marker_id] = room_id
		for region: RegionDef in room.regions:
			regions[region.id] = room_id
	trigger_order.sort_custom(func(a: TriggerDef, b: TriggerDef) -> bool: return a.order < b.order)


## An object or actor definition, or `null`.
func get_entity(id: String) -> EntityDef:
	if objects.has(id):
		return objects[id]
	return actors.get(id, null)


func has_entity(id: String) -> bool:
	return objects.has(id) or actors.has(id)


## Anything the player can point at: entity, hotspot or item.
func has_interactable(id: String) -> bool:
	return has_entity(id) or hotspots.has(id) or items.has(id)


## Anything that may speak a line (Section 21.7: any placed entity).
func has_speaker(id: String) -> bool:
	return has_interactable(id)


func get_room(id: String) -> RoomDef:
	return rooms.get(id, null)


func get_actor(id: String) -> ActorDef:
	return actors.get(id, null)


func get_item(id: String) -> ItemDef:
	return items.get(id, null)


func get_dialogue(id: String) -> DialogueDef:
	return dialogues.get(id, null)


func get_quest(id: String) -> QuestDef:
	return quests.get(id, null)


func get_puzzle(id: String) -> PuzzleDef:
	return puzzles.get(id, null)


func get_sequence(id: String) -> SequenceDef:
	return sequences.get(id, null)


func get_sound(id: String) -> SoundDef:
	return sounds.get(id, null)


func get_hotspot(id: String) -> HotspotDef:
	return hotspots.get(id, null)


func get_default_response(key: String) -> DefaultResponseDef:
	return default_responses.get(key, null)


## The localization key holding an interactable's Spanish display name.
func get_display_name_key(id: String) -> String:
	var entity: EntityDef = get_entity(id)
	if entity != null:
		return entity.display_name_key
	if hotspots.has(id):
		return (hotspots[id] as HotspotDef).display_name_key
	if items.has(id):
		return (items[id] as ItemDef).display_name_key
	if rooms.has(id):
		return (rooms[id] as RoomDef).display_name_key
	return ""


## The room a marker belongs to, or "" when unknown.
func get_marker_room(marker_id: String) -> String:
	return String(markers.get(marker_id, ""))


## Marker position, or `Vector2.ZERO` when unknown.
func get_marker_position(marker_id: String) -> Vector2:
	var room_id: String = get_marker_room(marker_id)
	if room_id.is_empty():
		return Vector2.ZERO
	return (rooms[room_id] as RoomDef).markers.get(marker_id, Vector2.ZERO)


## Every ID in the corpus, used for duplicate detection and debug tooling.
func all_ids() -> Array[String]:
	var ids: Array[String] = []
	for source: Dictionary in [
		rooms, objects, actors, items, dialogues, quests, puzzles, triggers, sequences, hotspots
	]:
		for id: String in source.keys():
			ids.append(id)
	return ids
