extends Node

## Loads, schema-validates and indexes the whole L0 corpus at startup; read-only
## afterwards (Sections 9.5, 9.6).
##
## Loading is deliberately whole-corpus: even a full-game corpus is a few MB, and
## loading it at once is what makes every cross-reference checkable at once.

const DATA_ROOT: String = "res://data"

## Domain subdirectory -> validator + builder, in load order. Rooms come last so
## their hotspot indexes see every entity already loaded.
const DOMAINS: Array[String] = [
	"items", "objects", "actors", "dialogues", "quests", "puzzles", "sequences", "triggers", "rooms"
]

var corpus: Corpus = null
var report: ValidationReport = null

var _refs: ReferenceCollector = null
var _trigger_counter: int = 0


func _ready() -> void:
	# The bootstrap scene drives loading explicitly so it can report failures
	# before any gameplay service touches the corpus (Section 5.5).
	pass


## Loads and validates the corpus at `root`. Returns the report; callers decide
## how fatal errors are surfaced (startup abort in debug, CI failure headless).
func load_corpus(root: String = DATA_ROOT, locale_path: String = "") -> ValidationReport:
	corpus = Corpus.new()
	report = ValidationReport.new()
	_refs = ReferenceCollector.new()
	_trigger_counter = 0

	# Section 5.5 fixes the initialisation order: the localization table is read
	# before any content, so `*_key` validation has something to check against.
	if locale_path.is_empty():
		LocalizationHelper.load_keys()
		corpus.locale_keys = LocalizationHelper.all_keys()
	else:
		corpus.locale_keys = LocalizationHelper.read_keys(locale_path)["keys"]

	_load_game_config(root)
	_load_audio_registry(root)
	_load_default_responses(root)
	for domain: String in DOMAINS:
		_load_domain(root, domain)

	corpus.reindex()
	CapabilityExpander.expand_all(corpus, report)
	CrossReferenceValidator.validate(report, corpus, _refs)
	_check_duplicate_ids()

	if report.has_errors():
		Log.content_error("ContentDB", "corpus validation failed:\n" + report.format_report())
	return report


## True when a corpus is loaded and free of fatal errors.
func is_ready() -> bool:
	return corpus != null and report != null and not report.has_errors()


# --- Domain loading ---------------------------------------------------------


func _load_game_config(root: String) -> void:
	var path: String = "%s/game.json" % root
	var data: Dictionary = _read_json(path)
	if data.is_empty():
		return
	GameConfigValidator.validate(report, _refs, path, data)
	corpus.config = GameConfigDef.from_dict(data)


func _load_audio_registry(root: String) -> void:
	var path: String = "%s/audio/audio_registry.json" % root
	var data: Dictionary = _read_json(path)
	if data.is_empty():
		return
	AudioValidator.validate(report, path, data)
	for sound_id: String in data.keys():
		if sound_id.begins_with("_"):
			continue
		corpus.sounds[sound_id] = SoundDef.from_dict(sound_id, data[sound_id])


func _load_default_responses(root: String) -> void:
	var path: String = "%s/defaults/default_responses.json" % root
	var data: Dictionary = _read_json(path)
	if data.is_empty():
		return
	DefaultsValidator.validate(report, _refs, path, data)
	for key: String in data.keys():
		if key.begins_with("_"):
			continue
		corpus.default_responses[key] = DefaultResponseDef.from_dict(key, data[key])


func _load_domain(root: String, domain: String) -> void:
	var dir_path: String = "%s/%s" % [root, domain]
	for path: String in _list_json_files(dir_path):
		var data: Dictionary = _read_json(path)
		if data.is_empty():
			continue
		var id: String = String(data.get("id", ""))
		var expected_id: String = path.get_file().get_basename()
		if id != expected_id:
			report.error(path, "file name must equal the contained id ('%s')" % id)
		_validate_and_build(domain, path, data)


func _validate_and_build(domain: String, path: String, data: Dictionary) -> void:
	match domain:
		"items":
			ItemValidator.validate(report, _refs, path, data)
			var item: ItemDef = ItemDef.from_dict(data)
			corpus.items[item.id] = item
		"objects":
			EntityValidator.validate(report, _refs, path, data)
			var object_def: EntityDef = EntityDef.from_dict(data)
			corpus.objects[object_def.id] = object_def
		"actors":
			ActorValidator.validate(report, _refs, path, data)
			var actor: ActorDef = ActorDef.from_dict(data)
			corpus.actors[actor.id] = actor
		"dialogues":
			DialogueValidator.validate(report, _refs, path, data)
			var dialogue: DialogueDef = DialogueDef.from_dict(data)
			corpus.dialogues[dialogue.id] = dialogue
		"quests":
			QuestValidator.validate(report, _refs, path, data)
			var quest: QuestDef = QuestDef.from_dict(data)
			corpus.quests[quest.id] = quest
		"puzzles":
			PuzzleValidator.validate(report, _refs, path, data)
			var puzzle: PuzzleDef = PuzzleDef.from_dict(data)
			corpus.puzzles[puzzle.id] = puzzle
		"sequences":
			SequenceValidator.validate(report, _refs, path, data)
			var sequence: SequenceDef = SequenceDef.from_dict(data)
			corpus.sequences[sequence.id] = sequence
		"triggers":
			TriggerValidator.validate(report, _refs, path, data)
			var trigger: TriggerDef = TriggerDef.from_dict(data)
			trigger.order = _trigger_counter
			_trigger_counter += 1
			corpus.triggers[trigger.id] = trigger
			corpus.trigger_order.append(trigger)
		"rooms":
			RoomValidator.validate(report, _refs, path, data)
			var room: RoomDef = RoomDef.from_dict(data)
			corpus.rooms[room.id] = room


## IDs are unique across the whole corpus (Section 9.4.5).
func _check_duplicate_ids() -> void:
	var seen: Dictionary = {}
	for id: String in corpus.all_ids():
		if seen.has(id):
			report.error("corpus", "duplicate id '%s' across domains" % id)
		seen[id] = true


# --- File helpers -----------------------------------------------------------


func _list_json_files(dir_path: String) -> Array[String]:
	var files: Array[String] = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return files
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while name != "":
		var full: String = "%s/%s" % [dir_path, name]
		if dir.current_is_dir():
			if not name.begins_with("."):
				files.append_array(_list_json_files(full))
		elif name.ends_with(".json"):
			files.append(full)
		name = dir.get_next()
	dir.list_dir_end()
	files.sort()
	return files


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		report.error(path, "file not found")
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var json := JSON.new()
	var error: int = json.parse(text)
	if error != OK:
		report.error(
			path,
			"JSON parse error at line %d: %s" % [json.get_error_line(), json.get_error_message()]
		)
		return {}
	if not (json.data is Dictionary):
		report.error(path, "top-level JSON value must be an object")
		return {}
	return json.data


# --- Read-only accessors (Section 9.6) --------------------------------------


func get_config() -> GameConfigDef:
	return corpus.config


func get_room(id: String) -> RoomDef:
	return corpus.get_room(id)


func get_entity(id: String) -> EntityDef:
	return corpus.get_entity(id)


func get_actor(id: String) -> ActorDef:
	return corpus.get_actor(id)


func get_item(id: String) -> ItemDef:
	return corpus.get_item(id)


func get_dialogue(id: String) -> DialogueDef:
	return corpus.get_dialogue(id)


func get_quest(id: String) -> QuestDef:
	return corpus.get_quest(id)


func get_puzzle(id: String) -> PuzzleDef:
	return corpus.get_puzzle(id)


func get_sequence(id: String) -> SequenceDef:
	return corpus.get_sequence(id)


func get_sound(id: String) -> SoundDef:
	return corpus.get_sound(id)


func get_hotspot(id: String) -> HotspotDef:
	return corpus.get_hotspot(id)


func get_display_name_key(id: String) -> String:
	return corpus.get_display_name_key(id)


## Localization round-trip report (Section 29.5): rows present in `es.csv` that
## no content references. `ui.*` rows are excluded — presentation code owns
## them, so they have no reference in the corpus by design.
func report_unused_keys() -> ValidationReport:
	var unused := ValidationReport.new()
	if _refs == null:
		return unused
	var used: Dictionary = {}
	for reference: Dictionary in _refs.key_refs:
		var key: String = String(reference["key"])
		used[key] = true
		var variant: int = 1
		while corpus.locale_keys.has("%s.%d" % [key, variant]):
			used["%s.%d" % [key, variant]] = true
			variant += 1
	for key: String in corpus.locale_keys.keys():
		if key.begins_with("ui."):
			continue
		if not used.has(key):
			unused.warn("data/locale/es.csv", "row '%s' is not referenced by any content" % key)
	return unused
