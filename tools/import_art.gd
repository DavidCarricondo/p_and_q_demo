extends SceneTree

## Art intake: generated sheets in, engine-legal assets out (Section 29.2).
##
##     godot --headless --script tools/import_art.gd -- \
##         [--sheet <id>] [--dry-run] [--manifest <path>]
##
## Reads `art/manifest.json`, then for every cell it can find a source for:
## keys out the flat backdrop, crops to the artwork, scales it to the size the
## room canvas expects, anchors it the way `ActorView` reads it (feet on the
## bottom edge, horizontally centred on the feet — see `actor_view.gd`), and
## writes it to its real asset path, overwriting the placeholder.
##
## Sources, in precedence order:
##   `art/in/single/<cell_id>.png`  — one asset, regenerated on its own
##   `art/in/sheets/<sheet_id>.png` — the whole sheet, sliced on the grid
##
## Nothing is generated here and nothing is «El Bar»-specific: this is the
## mechanical half of the pipeline described in docs/art-bible.md.

const MANIFEST_PATH: String = "res://art/manifest.json"
const ALPHA_FLOOR: int = 8
## Share of a sprite's height that counts as "the feet" when centring it.
const GROUND_BAND: float = 0.05

var _dry_run: bool = false
var _only_sheet: String = ""
var _written: int = 0
var _missing: int = 0
var _failed: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_dry_run = args.has("--dry-run")
	var sheet_flag: int = args.find("--sheet")
	if sheet_flag >= 0 and sheet_flag + 1 < args.size():
		_only_sheet = args[sheet_flag + 1]
	var manifest_path: String = MANIFEST_PATH
	var manifest_flag: int = args.find("--manifest")
	if manifest_flag >= 0 and manifest_flag + 1 < args.size():
		manifest_path = args[manifest_flag + 1]

	var manifest: Dictionary = _read_json(manifest_path)
	if manifest.is_empty():
		printerr("no manifest; run tools/gen_art_prompts.gd first")
		quit(2)
		return

	var config: Dictionary = manifest.get("sheet", {})
	var key: Color = Color.html(String(config.get("background_hex", "#FF00FF")))
	var tolerance: float = float(config.get("tolerance", 0.2))
	var erode: int = int(config.get("erode_px", 1))
	var max_pad: float = float(config.get("max_pad_ratio", 1.7))
	var sheets_dir: String = _resolve_dir(String(manifest.get("sheets_dir", "art/in/sheets")))
	var singles_dir: String = _resolve_dir(String(manifest.get("singles_dir", "art/in/single")))

	for sheet: Dictionary in manifest.get("sheets", []):
		var sheet_id: String = String(sheet["id"])
		if not _only_sheet.is_empty() and sheet_id != _only_sheet:
			continue
		var sheet_image: Image = _load_image("%s/%s.png" % [sheets_dir, sheet_id])
		var columns: int = int(sheet["columns"])
		var rows: int = int(sheet["rows"])
		for cell: Dictionary in sheet["cells"]:
			var source: Image = _load_image("%s/%s.png" % [singles_dir, cell["cell_id"]])
			var origin: String = "single"
			if source == null and sheet_image != null:
				source = _cell_region(sheet_image, columns, rows, int(cell["index"]))
				origin = "%s cell %d" % [sheet_id, int(cell["index"]) + 1]
			if source == null:
				_missing += 1
				continue
			_import_cell(cell, source, origin, key, tolerance, erode, max_pad)

	print(
		(
			"art import: %d written, %d without a source yet, %d failed%s"
			% [_written, _missing, _failed, " (dry run)" if _dry_run else ""]
		)
	)
	if _written > 0 and not _dry_run:
		# The game loads `.godot/imported/*.ctex`, never the PNG: without this the
		# new art sits on disk while the old placeholder keeps rendering.
		print("")
		print("NEXT: godot --headless --import")
		print("      until you do, the game still renders the previously imported art")
	quit(1 if _failed > 0 else 0)


func _import_cell(
	cell: Dictionary,
	source: Image,
	origin: String,
	key: Color,
	tolerance: float,
	erode: int,
	max_pad: float
) -> void:
	var target: String = String(cell["target"])
	var box: Vector2i = Vector2i(int((cell["box"] as Array)[0]), int((cell["box"] as Array)[1]))
	var fit: String = String(cell["fit"])
	var image: Image = source.duplicate()
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)

	var raw: Vector2i = image.get_size()
	if bool(cell["matte"]) and not _has_transparency(image):
		image = _key_out(image, key, tolerance)
		for pass_index: int in maxi(erode, 0):
			image = _erode_alpha(image)

	if fit == "cover":
		image = _cover(image, box)
	else:
		var bounds: Rect2i = _artwork_bounds(image)
		if bounds.size.x <= 0 or bounds.size.y <= 0:
			printerr("%s: nothing but background in %s" % [target, origin])
			_failed += 1
			return
		image = image.get_region(bounds)
		image = _scale(image, box, fit, int(cell.get("margin", 0)))
		image = _anchor(image, String(cell["anchor"]), box, max_pad)

	print(
		(
			"  %s  %d×%d  ← %s (%d×%d)"
			% [
				target.trim_prefix("res://"),
				image.get_width(),
				image.get_height(),
				origin,
				raw.x,
				raw.y,
			]
		)
	)
	if _dry_run:
		_written += 1
		return
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	if image.save_png(target) != OK:
		printerr("cannot write ", target)
		_failed += 1
		return
	_written += 1


# --- Image operations -------------------------------------------------------


func _cell_region(sheet: Image, columns: int, rows: int, index: int) -> Image:
	var width: int = sheet.get_width() / columns
	var height: int = sheet.get_height() / rows
	var column: int = index % columns
	var row: int = index / columns
	return sheet.get_region(Rect2i(column * width, row * height, width, height))


## Flood-fills the flat backdrop away from the cell's edges. Flooding rather
## than matching every pixel of that colour keeps a magenta prop magenta.
func _key_out(image: Image, key: Color, tolerance: float) -> Image:
	var width: int = image.get_width()
	var height: int = image.get_height()
	var data: PackedByteArray = image.get_data()
	var count: int = width * height
	var limit: int = int(clampf(tolerance, 0.0, 1.0) * 255.0)
	var key_r: int = int(key.r * 255.0)
	var key_g: int = int(key.g * 255.0)
	var key_b: int = int(key.b * 255.0)

	var backdrop: PackedByteArray = PackedByteArray()
	backdrop.resize(count)
	backdrop.fill(0)
	var queue: PackedInt32Array = PackedInt32Array()
	for x: int in width:
		_seed(data, backdrop, queue, x, key_r, key_g, key_b, limit)
		_seed(data, backdrop, queue, (height - 1) * width + x, key_r, key_g, key_b, limit)
	for y: int in height:
		_seed(data, backdrop, queue, y * width, key_r, key_g, key_b, limit)
		_seed(data, backdrop, queue, y * width + width - 1, key_r, key_g, key_b, limit)

	var head: int = 0
	while head < queue.size():
		var index: int = queue[head]
		head += 1
		var x: int = index % width
		var y: int = index / width
		if x > 0:
			_seed(data, backdrop, queue, index - 1, key_r, key_g, key_b, limit)
		if x < width - 1:
			_seed(data, backdrop, queue, index + 1, key_r, key_g, key_b, limit)
		if y > 0:
			_seed(data, backdrop, queue, index - width, key_r, key_g, key_b, limit)
		if y < height - 1:
			_seed(data, backdrop, queue, index + width, key_r, key_g, key_b, limit)

	for index: int in count:
		if backdrop[index] == 1:
			data[index * 4 + 3] = 0
	return Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, data)


func _seed(
	data: PackedByteArray,
	backdrop: PackedByteArray,
	queue: PackedInt32Array,
	index: int,
	key_r: int,
	key_g: int,
	key_b: int,
	limit: int
) -> void:
	if backdrop[index] == 1:
		return
	var offset: int = index * 4
	if (
		absi(data[offset] - key_r) > limit
		or absi(data[offset + 1] - key_g) > limit
		or absi(data[offset + 2] - key_b) > limit
	):
		return
	backdrop[index] = 1
	queue.append(index)


## Shaves one pixel off the alpha edge, which is where the backdrop's colour
## bleeds into the artwork. The image border is never eroded: a pose that
## touches its cell edge would lose its feet.
func _erode_alpha(image: Image) -> Image:
	var width: int = image.get_width()
	var height: int = image.get_height()
	var data: PackedByteArray = image.get_data()
	var doomed: PackedInt32Array = PackedInt32Array()
	for y: int in range(1, height - 1):
		for x: int in range(1, width - 1):
			var index: int = y * width + x
			if data[index * 4 + 3] == 0:
				continue
			if (
				data[(index - 1) * 4 + 3] == 0
				or data[(index + 1) * 4 + 3] == 0
				or data[(index - width) * 4 + 3] == 0
				or data[(index + width) * 4 + 3] == 0
			):
				doomed.append(index)
	for index: int in doomed:
		data[index * 4 + 3] = 0
	return Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, data)


func _has_transparency(image: Image) -> bool:
	var data: PackedByteArray = image.get_data()
	var count: int = image.get_width() * image.get_height()
	for index: int in count:
		if data[index * 4 + 3] < 255:
			return true
	return false


func _artwork_bounds(image: Image) -> Rect2i:
	var width: int = image.get_width()
	var height: int = image.get_height()
	var data: PackedByteArray = image.get_data()
	var min_x: int = width
	var min_y: int = height
	var max_x: int = -1
	var max_y: int = -1
	for y: int in height:
		for x: int in width:
			if data[(y * width + x) * 4 + 3] < ALPHA_FLOOR:
				continue
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	if max_x < 0:
		return Rect2i()
	return Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)


## Fills `box` exactly, cropping the overflowing axis — backgrounds must match
## the room's authored size or every polygon coordinate lies.
func _cover(image: Image, box: Vector2i) -> Image:
	var width: int = image.get_width()
	var height: int = image.get_height()
	var wanted: float = float(box.x) / float(box.y)
	var have: float = float(width) / float(height)
	var region := Rect2i(0, 0, width, height)
	if have > wanted:
		region.size.x = int(round(float(height) * wanted))
		region.position.x = (width - region.size.x) / 2
	elif have < wanted:
		region.size.y = int(round(float(width) / wanted))
		region.position.y = (height - region.size.y) / 2
	var cropped: Image = image.get_region(region)
	cropped.resize(box.x, box.y, Image.INTERPOLATE_LANCZOS)
	return cropped


func _scale(image: Image, box: Vector2i, fit: String, margin: int) -> Image:
	var width: float = float(image.get_width())
	var height: float = float(image.get_height())
	var factor: float = 1.0
	if fit == "height":
		factor = float(box.y) / height
	else:
		var inner_x: float = float(maxi(box.x - margin * 2, 1))
		var inner_y: float = float(maxi(box.y - margin * 2, 1))
		factor = minf(inner_x / width, inner_y / height)
	var scaled: Image = image.duplicate()
	scaled.resize(
		maxi(int(round(width * factor)), 1),
		maxi(int(round(height * factor)), 1),
		Image.INTERPOLATE_LANCZOS
	)
	return scaled


## `ActorView` draws every entity at `(-width/2, -height)` from its authored
## position, so the artwork's contact point must be the bottom edge and its
## horizontal centre must be where the thing actually stands.
func _anchor(image: Image, anchor: String, box: Vector2i, max_pad: float) -> Image:
	match anchor:
		"feet":
			return _centre_on_feet(image, max_pad)
		"center":
			var canvas: Image = Image.create(box.x, box.y, false, Image.FORMAT_RGBA8)
			(
				canvas
				. blit_rect(
					image,
					Rect2i(Vector2i.ZERO, image.get_size()),
					Vector2i(
						(box.x - image.get_width()) / 2,
						(box.y - image.get_height()) / 2,
					)
				)
			)
			return canvas
		_:
			return image


func _centre_on_feet(image: Image, max_pad: float) -> Image:
	var width: int = image.get_width()
	var height: int = image.get_height()
	var data: PackedByteArray = image.get_data()
	var band: int = maxi(int(round(float(height) * GROUND_BAND)), 1)
	var total: int = 0
	var sum_x: int = 0
	for y: int in range(height - band, height):
		for x: int in width:
			if data[(y * width + x) * 4 + 3] >= ALPHA_FLOOR:
				total += 1
				sum_x += x
	if total == 0:
		return image
	var feet_x: float = float(sum_x) / float(total) + 0.5
	var half: float = maxf(feet_x, float(width) - feet_x)
	half = minf(half, float(width) * maxf(max_pad, 1.0) * 0.5)
	var padded_width: int = maxi(int(round(half * 2.0)), width)
	if padded_width == width:
		return image
	var offset: int = clampi(int(round(half - feet_x)), 0, padded_width - width)
	var canvas: Image = Image.create(padded_width, height, false, Image.FORMAT_RGBA8)
	canvas.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(offset, 0))
	return canvas


# --- IO ---------------------------------------------------------------------


## Manifest directories are project-relative by default, but an absolute path is
## honoured so a shared art folder can live outside the game repo.
func _resolve_dir(path: String) -> String:
	if path.begins_with("/") or path.contains("://"):
		return path
	return "res://%s" % path


func _load_image(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var image: Image = Image.load_from_file(path)
	if image == null:
		printerr("cannot read image ", path)
		_failed += 1
	return image


func _read_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}
