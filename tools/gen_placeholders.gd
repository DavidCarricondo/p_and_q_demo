extends SceneTree

## Placeholder asset generator (Section 29.2):
##
##     godot --headless --script tools/gen_placeholders.gd
##
## Reads the corpus and writes any missing referenced asset at its real path —
## room backgrounds, entity sprites, item icons and silent audio — so content is
## playable the moment it validates and art never blocks design.

const ACTOR_SIZE: Vector2i = Vector2i(128, 256)
const OBJECT_SIZE: Vector2i = Vector2i(128, 128)
const ICON_SIZE: Vector2i = Vector2i(96, 96)
const SILENCE_SEC: float = 1.0
const SAMPLE_RATE: int = 22050

var _written: int = 0
var _skipped: int = 0


func _initialize() -> void:
	var content_db: Node = root.get_node_or_null("ContentDB")
	var report: ValidationReport = content_db.call("load_corpus")
	if report.has_errors():
		printerr("corpus has errors; fix them before generating placeholders")
		quit(1)
		return
	var corpus: Corpus = content_db.get("corpus")

	_generate_rooms(corpus)
	_generate_entity_sprites(corpus)
	_generate_icons(corpus)
	_generate_audio(corpus)

	print("placeholders: %d written, %d already present" % [_written, _skipped])
	quit(0)


func _generate_rooms(corpus: Corpus) -> void:
	for room_id: String in corpus.rooms.keys():
		var room: RoomDef = corpus.rooms[room_id]
		var path: String = room.background
		if path.is_empty():
			path = AssetPaths.room_background(room_id)
		# The painted walkable area is what makes LLM-guessed polygons checkable
		# at a glance (Section 33, risk 1).
		_write_image(
			path,
			PlaceholderArt.room_image(
				room_id, Vector2i(room.size), room.walkable_polygons, room.walkable_holes
			)
		)


## One sprite per declared state, named after the state's `sprite` /
## `sprite_anim` value so final art drops in without touching data.
func _generate_entity_sprites(corpus: Corpus) -> void:
	for source: Dictionary in [corpus.objects, corpus.actors]:
		for entity_id: String in source.keys():
			var entity: EntityDef = source[entity_id]
			var size: Vector2i = ACTOR_SIZE if entity is ActorDef else OBJECT_SIZE
			var names: Dictionary = {}
			for state_id: String in entity.states.keys():
				var state: StateDef = entity.states[state_id]
				var sprite_name: String = state.sprite if state.sprite != "" else state.sprite_anim
				names[sprite_name if sprite_name != "" else "idle"] = true
			if entity is ActorDef:
				for animation: String in (entity as ActorDef).animations.values():
					names[String(animation)] = true
			for sprite_name: String in names.keys():
				_write_image(
					AssetPaths.entity_sprite(entity_id, sprite_name),
					PlaceholderArt.entity_image(entity_id, size, sprite_name)
				)


func _generate_icons(corpus: Corpus) -> void:
	for item_id: String in corpus.items.keys():
		var item: ItemDef = corpus.items[item_id]
		var path: String = item.icon if not item.icon.is_empty() else AssetPaths.item_icon(item_id)
		_write_image(path, PlaceholderArt.icon_image(item_id, ICON_SIZE))


## One second of silence per registered sound, so audio ops are exercised even
## before any real recording exists.
func _generate_audio(corpus: Corpus) -> void:
	for sound_id: String in corpus.sounds.keys():
		_write_silent_wav((corpus.sounds[sound_id] as SoundDef).path)


func _write_image(path: String, image: Image) -> void:
	if FileAccess.file_exists(path):
		_skipped += 1
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	image.save_png(path)
	_written += 1


## Minimal 16-bit mono PCM WAV, written by hand so the generator needs no
## import step of its own.
func _write_silent_wav(path: String) -> void:
	if FileAccess.file_exists(path):
		_skipped += 1
		return
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var samples: int = int(SAMPLE_RATE * SILENCE_SEC)
	var data_size: int = samples * 2
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("cannot write ", path)
		return
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + data_size)
	file.store_buffer("WAVEfmt ".to_ascii_buffer())
	file.store_32(16)
	file.store_16(1)
	file.store_16(1)
	file.store_32(SAMPLE_RATE)
	file.store_32(SAMPLE_RATE * 2)
	file.store_16(2)
	file.store_16(16)
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(data_size)
	for i: int in samples:
		file.store_16(0)
	file.close()
	_written += 1
