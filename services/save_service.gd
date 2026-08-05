extends Node

## Serializes and restores the game (Section 19).
##
## Saving is architecturally trivial by design: `GameState` is the complete
## mutable truth, so a save is `to_dict()` plus metadata. Loading never replays
## effects — the state it restores is already final.

const SAVE_ROOT: String = "user://saves"
const AUTO_SLOT: String = "auto"
const MANUAL_SLOTS: int = 8
const AUTOSAVE_DEBOUNCE_SEC: float = 30.0
const THUMB_SIZE: Vector2i = Vector2i(480, 270)
const GAME_VERSION: String = "0.1.0"

## Debounce window in seconds; overridable so tests can exercise both sides of
## it without waiting half a minute.
var autosave_debounce_sec: float = AUTOSAVE_DEBOUNCE_SEC

var _last_autosave_msec: int = -1000000


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_ROOT)
	# Autosave points of Section 19.2; `autosave` itself enforces the debounce
	# and refuses to write while the effect queue is busy.
	EventBus.subscribe(Events.QUEST_STAGE_CHANGED, func(_p: Dictionary) -> void: autosave())
	EventBus.subscribe(Events.ROOM_ENTERED, func(_p: Dictionary) -> void: autosave())


## Writes the live state to `slot` ("auto" or "1".."8"). Returns true on success.
func save(slot: String, thumbnail: Image = null) -> bool:
	if GameStateService.state == null:
		return false
	var dir: String = _slot_dir(slot)
	DirAccess.make_dir_recursive_absolute(dir)
	var payload: Dictionary = {
		"meta_save": _build_meta(slot),
		"state": GameStateService.state.to_dict(),
	}
	var file: FileAccess = FileAccess.open("%s/state.json" % dir, FileAccess.WRITE)
	if file == null:
		Log.runtime_warning("SaveService", "cannot write slot '%s'" % slot)
		return false
	file.store_string(JSON.stringify(payload, "  "))
	file.close()
	if thumbnail != null:
		thumbnail.resize(THUMB_SIZE.x, THUMB_SIZE.y)
		thumbnail.save_png("%s/thumb.png" % dir)
	Log.trace("save", "wrote slot %s" % slot)
	return true


## Restores `slot` into the live game. Presentation refreshes on `game_loaded`.
func load_slot(slot: String) -> bool:
	var payload: Dictionary = read_slot(slot)
	if payload.is_empty():
		return false
	var state_dict: Dictionary = payload.get("state", {})
	state_dict = migrate(state_dict)
	GameStateService.install_state(GameState.from_dict(state_dict))
	EventBus.publish(Events.GAME_LOADED, {"slot": slot})
	return true


## Reads a slot without installing it (save panel, integrity checks).
func read_slot(slot: String) -> Dictionary:
	var path: String = "%s/state.json" % _slot_dir(slot)
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		Log.runtime_warning("SaveService", "slot '%s' is corrupt" % slot)
		return {}
	if not (json.data is Dictionary):
		return {}
	return json.data


## Slot descriptors for the save/load panel (Section 18.4). Corrupt slots are
## reported, never deleted — the player's data outlives our bugs (19.3).
func list_slots() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	var names: Array[String] = [AUTO_SLOT]
	for i: int in range(1, MANUAL_SLOTS + 1):
		names.append(str(i))
	for slot: String in names:
		var entry: Dictionary = {"slot": slot, "exists": false, "corrupt": false}
		var path: String = "%s/state.json" % _slot_dir(slot)
		if FileAccess.file_exists(path):
			entry["exists"] = true
			var payload: Dictionary = read_slot(slot)
			if payload.is_empty() or not payload.has("meta_save"):
				entry["corrupt"] = true
			else:
				entry["meta"] = payload["meta_save"]
				entry["thumb_path"] = "%s/thumb.png" % _slot_dir(slot)
		slots.append(entry)
	return slots


func has_any_save() -> bool:
	for slot: Dictionary in list_slots():
		if bool(slot["exists"]) and not bool(slot["corrupt"]):
			return true
	return false


## Autosave on quest-stage change and room entry, debounced (19.2).
func autosave() -> void:
	if not GameStateService.can_save():
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_autosave_msec < int(autosave_debounce_sec * 1000.0):
		return
	_last_autosave_msec = now
	save(AUTO_SLOT)


## Chained state-shape migrations (19.3). Each `schema_version` bump ships one.
func migrate(state_dict: Dictionary) -> Dictionary:
	var meta: Dictionary = state_dict.get("meta", {})
	var version: int = int(meta.get("schema_version", 1))
	while version < GameState.SCHEMA_VERSION:
		match version:
			_:
				Log.runtime_warning("SaveService", "no migration from schema_version %d" % version)
				break
		version += 1
	return state_dict


## Absolute path of a slot's state file — used by the save panel and by tests.
func state_path(slot: String) -> String:
	return "%s/state.json" % _slot_dir(slot)


## Removes a slot at the player's explicit request. Nothing else ever deletes
## saves: corrupt slots are reported and kept (19.3).
func delete_slot(slot: String) -> void:
	var dir: String = _slot_dir(slot)
	for file_name: String in ["state.json", "thumb.png"]:
		var path: String = "%s/%s" % [dir, file_name]
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	if DirAccess.dir_exists_absolute(dir):
		DirAccess.remove_absolute(dir)


func _slot_dir(slot: String) -> String:
	return "%s/slot_%s" % [SAVE_ROOT, slot]


func _build_meta(slot: String) -> Dictionary:
	var room: RoomDef = ContentDB.get_room(GameStateService.get_current_room())
	return {
		"slot": slot,
		"timestamp_iso": Time.get_datetime_string_from_system(true),
		"playtime_sec": GameStateService.state.get_playtime(),
		"room_display_name": LocalizationHelper.t(room.display_name_key) if room != null else "",
		"schema_version": GameState.SCHEMA_VERSION,
		"content_version": String(GameStateService.state.meta.get("content_version", "demo")),
		"game_version": GAME_VERSION,
	}
