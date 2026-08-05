extends SceneTree

## Asset contract check — the dimension gate promised in Section 29.2:
##
##     godot --headless --script tools/check_assets.gd -- [--strict] [--manifest <path>]
##
## Errors are things that would render wrong: a missing file, a background that
## no longer matches its room's authored size, a sprite the wrong height, an
## asset the manifest has never heard of. Warnings are things that only *look*
## wrong: loose crops, sprites floating above their own baseline, artwork whose
## feet are not where `ActorView` will assume they are.
##
## Placeholders are counted, never failed: art must not block design (29.2).
## `--strict` promotes warnings to failures for a final art pass.

const MANIFEST_PATH: String = "res://art/manifest.json"
const ALPHA_FLOOR: int = 8
const CROP_SLACK: int = 2
## How far the artwork's contact point may sit from the sprite's centre.
const FEET_SLACK: float = 0.03
const GROUND_BAND: float = 0.05

var _errors: Array[String] = []
var _warnings: Array[String] = []
var _placeholders: Array[String] = []
var _final: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var strict: bool = args.has("--strict")
	var manifest_path: String = MANIFEST_PATH
	var flag: int = args.find("--manifest")
	if flag >= 0 and flag + 1 < args.size():
		manifest_path = args[flag + 1]

	var content_db: Node = root.get_node_or_null("ContentDB")
	if content_db == null:
		printerr("ContentDB autoload is missing; run with the project's project.godot")
		quit(2)
		return
	var report: ValidationReport = content_db.call("load_corpus")
	if report.has_errors():
		printerr("corpus has errors; fix them before checking assets")
		quit(1)
		return
	var corpus: Corpus = content_db.get("corpus")

	var expected: Dictionary = _expected_from_corpus(corpus)
	var cells: Dictionary = _cells_by_target(_read_json(manifest_path))
	for target: String in expected.keys():
		if not cells.has(target):
			_errors.append(
				(
					(
						"%s is referenced by the corpus but missing from the manifest — re-run "
						% target.trim_prefix("res://")
					)
					+ "tools/gen_art_prompts.gd"
				)
			)
	for target: String in cells.keys():
		_check(target, cells[target], expected.get(target, {}))

	_print_report()
	var failed: bool = not _errors.is_empty() or (strict and not _warnings.is_empty())
	quit(1 if failed else 0)


func _check(target: String, cell: Dictionary, source: Dictionary) -> void:
	var name: String = target.trim_prefix("res://")
	if not FileAccess.file_exists(target):
		_errors.append("%s is missing" % name)
		return
	var image := Image.new()
	# Read the source PNG rather than the imported texture: this tool checks what
	# the artist delivered, not what Godot cached from it.
	if image.load_png_from_buffer(FileAccess.get_file_as_bytes(target)) != OK:
		_errors.append("%s cannot be read as a PNG" % name)
		return
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)

	# A placeholder is by definition not the delivered size or shape; counting it
	# is the whole report, warning about it is noise.
	if _is_placeholder(image, source):
		_placeholders.append(name)
		return
	_final += 1

	var box := Vector2i(int((cell["box"] as Array)[0]), int((cell["box"] as Array)[1]))
	var size: Vector2i = image.get_size()
	var fit: String = String(cell["fit"])
	match fit:
		"cover":
			if size != box:
				_errors.append(
					"%s is %d×%d; its room declares %d×%d" % [name, size.x, size.y, box.x, box.y]
				)
		"height":
			if size.y != box.y:
				_errors.append(
					(
						"%s is %d px tall; actor sprites must be %d so they share a scale"
						% [name, size.y, box.y]
					)
				)
		_:
			if String(cell["anchor"]) == "center" and size != box:
				_errors.append(
					(
						"%s is %d×%d; icons must be exactly %d×%d"
						% [name, size.x, size.y, box.x, box.y]
					)
				)
			elif String(cell["anchor"]) != "center" and (size.x > box.x or size.y > box.y):
				_warnings.append(
					(
						"%s is %d×%d, larger than its declared %d×%d box"
						% [name, size.x, size.y, box.x, box.y]
					)
				)

	if bool(cell["matte"]):
		_check_shape(name, image, String(cell["anchor"]))


## Shape rules that come straight from how `ActorView` draws a sprite: the pick
## rectangle is the whole texture, and the anchor is the bottom centre.
func _check_shape(name: String, image: Image, anchor: String) -> void:
	var width: int = image.get_width()
	var height: int = image.get_height()
	var data: PackedByteArray = image.get_data()
	var opaque: int = 0
	var min_x: int = width
	var max_x: int = -1
	var min_y: int = height
	var max_y: int = -1
	for y: int in height:
		for x: int in width:
			if data[(y * width + x) * 4 + 3] < ALPHA_FLOOR:
				continue
			opaque += 1
			min_x = mini(min_x, x)
			max_x = maxi(max_x, x)
			min_y = mini(min_y, y)
			max_y = maxi(max_y, y)
	if max_x < 0:
		_errors.append("%s is fully transparent" % name)
		return
	if opaque == width * height:
		_warnings.append("%s has no transparency at all — was the backdrop keyed out?" % name)
		return
	if anchor == "center":
		return
	# Only *both* side margins being loose is a crop mistake: centring artwork on
	# its feet legitimately pads one side, and that padding is not removable.
	var loose: bool = mini(min_x, width - 1 - max_x) > CROP_SLACK
	loose = loose or min_y > CROP_SLACK or max_y < height - 1 - CROP_SLACK
	if loose:
		_warnings.append(
			(
				(
					"%s is loosely cropped (artwork %d,%d–%d,%d in %d×%d) — the empty margin stays "
					% [name, min_x, min_y, max_x, max_y, width, height]
				)
				+ "clickable"
			)
		)
	if anchor != "feet":
		return
	if max_y < height - 1 - CROP_SLACK:
		_warnings.append("%s floats above its own baseline; it will hover over the floor" % name)
	var band: int = maxi(int(round(float(height) * GROUND_BAND)), 1)
	var total: int = 0
	var sum_x: int = 0
	for y: int in range(height - band, height):
		for x: int in width:
			if data[(y * width + x) * 4 + 3] >= ALPHA_FLOOR:
				total += 1
				sum_x += x
	if total == 0:
		return
	var feet_x: float = float(sum_x) / float(total)
	if absf(feet_x - float(width) * 0.5) > float(width) * FEET_SLACK:
		_warnings.append(
			(
				"%s stands on x=%d of %d; it will look offset from where it is placed"
				% [name, int(feet_x), width]
			)
		)


## True when the file is still the generated placeholder for this asset — the
## same image `gen_placeholders.gd` writes, regenerated at the file's own size.
func _is_placeholder(image: Image, source: Dictionary) -> bool:
	if source.is_empty():
		return false
	var size: Vector2i = image.get_size()
	var reference: Image = null
	match String(source["kind"]):
		"room":
			var room: RoomDef = source["room"]
			reference = PlaceholderArt.room_image(
				room.id, size, room.walkable_polygons, room.walkable_holes
			)
		"item":
			reference = PlaceholderArt.icon_image(String(source["id"]), size)
		_:
			reference = PlaceholderArt.entity_image(
				String(source["id"]), size, String(source["sprite"])
			)
	return reference.get_data() == image.get_data()


## Every asset the corpus references, by path — the same walk as
## `gen_placeholders.gd`, so neither tool can drift from the content.
func _expected_from_corpus(corpus: Corpus) -> Dictionary:
	var expected: Dictionary = {}
	for room_id: String in corpus.rooms.keys():
		var room: RoomDef = corpus.rooms[room_id]
		var path: String = room.background
		if path.is_empty():
			path = AssetPaths.room_background(room_id)
		expected[path] = {"kind": "room", "id": room_id, "room": room}
	for domain: Dictionary in [corpus.objects, corpus.actors]:
		for entity_id: String in domain.keys():
			var entity: EntityDef = domain[entity_id]
			for sprite_name: String in _sprite_names(entity):
				expected[AssetPaths.entity_sprite(entity_id, sprite_name)] = {
					"kind": "entity", "id": entity_id, "sprite": sprite_name
				}
	for item_id: String in corpus.items.keys():
		var item: ItemDef = corpus.items[item_id]
		var icon: String = item.icon if not item.icon.is_empty() else AssetPaths.item_icon(item_id)
		expected[icon] = {"kind": "item", "id": item_id}
	return expected


func _sprite_names(entity: EntityDef) -> Array[String]:
	var names: Dictionary = {}
	for state_id: String in entity.states.keys():
		var state: StateDef = entity.states[state_id]
		var sprite_name: String = state.sprite if state.sprite != "" else state.sprite_anim
		names[sprite_name if sprite_name != "" else "idle"] = true
	if entity is ActorDef:
		for animation: String in (entity as ActorDef).animations.values():
			names[String(animation)] = true
	var out: Array[String] = []
	for name: String in names.keys():
		out.append(name)
	return out


func _cells_by_target(manifest: Dictionary) -> Dictionary:
	var cells: Dictionary = {}
	for sheet: Dictionary in manifest.get("sheets", []):
		for cell: Dictionary in sheet["cells"]:
			cells[String(cell["target"])] = cell
	return cells


func _print_report() -> void:
	for message: String in _errors:
		print("ERROR   ", message)
	for message: String in _warnings:
		print("WARN    ", message)
	var total: int = _final + _placeholders.size()
	print(
		(
			"art coverage: %d of %d assets are final, %d still placeholder"
			% [_final, total, _placeholders.size()]
		)
	)
	print("ASSETS FAILED" if not _errors.is_empty() else "ASSETS OK")


func _read_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		printerr("no manifest at ", path, "; run tools/gen_art_prompts.gd first")
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}
