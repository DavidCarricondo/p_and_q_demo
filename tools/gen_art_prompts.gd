extends SceneTree

## Art prompt and manifest generator (Section 29.2; method in docs/art-bible.md):
##
##     godot --headless --script tools/gen_art_prompts.gd
##
## The corpus decides *which* assets exist — exactly the same walk as
## `gen_placeholders.gd`, so the two can never disagree. `art/style.json` holds
## the house style and `art/descriptions.json` what each asset shows. Output is
## `art/prompts.md` (copy-paste briefs, one per sheet) and `art/manifest.json`
## (the slicing and dimension contract read by `import_art.gd` and
## `check_assets.gd`).
##
## Nothing here is «El Bar»-specific: another adventure swaps the two input
## files plus its own `data/`, and this same command prints its prompts.

const STYLE_PATH: String = "res://art/style.json"
const DESCRIPTIONS_PATH: String = "res://art/descriptions.json"
const PROMPTS_PATH: String = "res://art/prompts.md"
const MANIFEST_PATH: String = "res://art/manifest.json"
const SHEETS_DIR: String = "art/in/sheets"
const SINGLES_DIR: String = "art/in/single"
const MISC_GROUP: String = "misc"
const MAX_COLUMNS: int = 3
## Sprite names that read as "the neutral one" and so lead their sheet.
const LEADING_SPRITES: Array[String] = ["idle", "default", "full", "closed"]

var _style: Dictionary = {}
var _descriptions: Dictionary = {}
var _notes: Array[String] = []


func _initialize() -> void:
	var content_db: Node = root.get_node_or_null("ContentDB")
	if content_db == null:
		printerr("ContentDB autoload is missing; run with the project's project.godot")
		quit(2)
		return
	var report: ValidationReport = content_db.call("load_corpus")
	if report.has_errors():
		printerr("corpus has errors; fix them before generating art prompts")
		quit(1)
		return
	var corpus: Corpus = content_db.get("corpus")

	_style = _read_json(STYLE_PATH)
	_descriptions = _read_json(DESCRIPTIONS_PATH)
	if _style.is_empty() or _descriptions.is_empty():
		printerr("art/style.json and art/descriptions.json are both required")
		quit(1)
		return

	var sheets: Array[Dictionary] = []
	sheets.append_array(_build_room_sheets(corpus))
	sheets.append_array(_build_actor_sheets(corpus))
	sheets.append_array(_build_object_sheets(corpus))
	sheets.append_array(_build_item_sheets(corpus))

	_write_manifest(sheets)
	_write_prompts(sheets, corpus)

	var cells: int = 0
	for sheet: Dictionary in sheets:
		cells += (sheet["cells"] as Array).size()
	print("art: %d sheets covering %d assets" % [sheets.size(), cells])
	for note: String in _notes:
		print("  note: ", note)
	print("wrote ", PROMPTS_PATH, " and ", MANIFEST_PATH)
	quit(0)


# --- Sheet construction -----------------------------------------------------


## One background per room. Backgrounds are never gridded: the plate *is* the
## asset, at exactly the room's authored size.
func _build_room_sheets(corpus: Corpus) -> Array[Dictionary]:
	var sheets: Array[Dictionary] = []
	for room_id: String in _sorted(corpus.rooms.keys()):
		var room: RoomDef = corpus.rooms[room_id]
		var target: String = room.background
		if target.is_empty():
			target = AssetPaths.room_background(room_id)
		var sheet_id: String = "bg_%s" % room_id
		var cell: Dictionary = _make_cell(sheet_id, 0, room_id, target, "cover", "none", false)
		cell["box"] = [int(room.size.x), int(room.size.y)]
		(
			sheets
			. append(
				{
					"id": sheet_id,
					"kind": "background",
					"subject": room_id,
					"columns": 1,
					"rows": 1,
					"cells": [cell],
				}
			)
		)
	return sheets


## One character sheet per actor: every pose in a single generation is what
## keeps a face consistent across states.
func _build_actor_sheets(corpus: Corpus) -> Array[Dictionary]:
	var sheets: Array[Dictionary] = []
	var height: int = int(_sizes().get("actor_height", 256))
	for actor_id: String in _sorted(corpus.actors.keys()):
		var actor: ActorDef = corpus.actors[actor_id]
		var names: Array[String] = _sprite_names(actor)
		var sheet_id: String = "actor_%s" % actor_id
		var cells: Array[Dictionary] = []
		for index: int in names.size():
			var cell: Dictionary = _make_cell(
				sheet_id,
				index,
				names[index],
				AssetPaths.entity_sprite(actor_id, names[index]),
				"height",
				"feet",
				true
			)
			cell["box"] = [0, height]
			cells.append(cell)
		sheets.append(_gridded(sheet_id, "actor", actor_id, cells))
	return sheets


## Objects are grouped into one prop sheet per room, so a room's props are lit
## by the same lamp. An unplaced object falls back to its `sheet_group`.
func _build_object_sheets(corpus: Corpus) -> Array[Dictionary]:
	var groups: Dictionary = {}
	for object_id: String in _sorted(corpus.objects.keys()):
		var group: String = String(_entity_description(object_id).get("sheet_group", ""))
		if group.is_empty():
			group = _room_of(object_id, corpus)
		if group.is_empty():
			group = MISC_GROUP
			_notes.append("%s is placed in no room; its prompt lands in props_misc" % object_id)
		if not groups.has(group):
			groups[group] = [] as Array[String]
		(groups[group] as Array).append(object_id)

	var default_box: Array = _sizes().get("object_box", [128, 128])
	var sheets: Array[Dictionary] = []
	for group: String in _sorted(groups.keys()):
		var sheet_id: String = "props_%s" % group
		var cells: Array[Dictionary] = []
		for object_id: String in groups[group]:
			var description: Dictionary = _entity_description(object_id)
			var box: Array = description.get("box", default_box)
			for sprite_name: String in _sprite_names(corpus.objects[object_id]):
				var label: String = "%s.%s" % [object_id, sprite_name]
				var cell: Dictionary = _make_cell(
					sheet_id,
					cells.size(),
					label,
					AssetPaths.entity_sprite(object_id, sprite_name),
					"contain",
					"feet",
					true
				)
				cell["box"] = [int(box[0]), int(box[1])]
				cells.append(cell)
		sheets.append(_gridded(sheet_id, "object", group, cells))
	return sheets


## All inventory icons on one sheet: they are compared against each other in the
## inventory strip, so they must be generated against each other.
func _build_item_sheets(corpus: Corpus) -> Array[Dictionary]:
	if corpus.items.is_empty():
		return []
	var box: Array = _sizes().get("icon_box", [96, 96])
	var margin: int = int(_sizes().get("icon_margin", 6))
	var cells: Array[Dictionary] = []
	for item_id: String in _sorted(corpus.items.keys()):
		var item: ItemDef = corpus.items[item_id]
		var target: String = (
			item.icon if not item.icon.is_empty() else AssetPaths.item_icon(item_id)
		)
		var cell: Dictionary = _make_cell(
			"items", cells.size(), item_id, target, "contain", "center", true
		)
		cell["box"] = [int(box[0]), int(box[1])]
		cell["margin"] = margin
		cells.append(cell)
	return [_gridded("items", "item", "items", cells)]


func _make_cell(
	sheet_id: String,
	index: int,
	label: String,
	target: String,
	fit: String,
	anchor: String,
	matte: bool
) -> Dictionary:
	return {
		"cell_id": "%s__%s" % [sheet_id, _sanitize(label)],
		"index": index,
		"label": label,
		"target": target,
		"fit": fit,
		"anchor": anchor,
		"matte": matte,
		"margin": 0,
		"box": [0, 0],
	}


func _gridded(
	sheet_id: String, kind: String, subject: String, cells: Array[Dictionary]
) -> Dictionary:
	var columns: int = _columns_for(cells.size())
	var rows: int = int(ceil(float(cells.size()) / float(columns)))
	return {
		"id": sheet_id,
		"kind": kind,
		"subject": subject,
		"columns": columns,
		"rows": rows,
		"cells": cells,
	}


## The widest grid that leaves at most one empty slot: image models hold a
## layout far better when the grid is full than when it is ragged.
func _columns_for(count: int) -> int:
	for columns: int in range(mini(count, MAX_COLUMNS), 1, -1):
		if int(ceil(float(count) / float(columns))) * columns - count <= 1:
			return columns
	return 1


## Every sprite an entity can display: one per state, plus every animation an
## actor names. Identical to the walk in `gen_placeholders.gd`, ordered so the
## neutral pose leads the sheet.
func _sprite_names(entity: EntityDef) -> Array[String]:
	var seen: Dictionary = {}
	for state_id: String in entity.states.keys():
		var state: StateDef = entity.states[state_id]
		var sprite_name: String = state.sprite if state.sprite != "" else state.sprite_anim
		seen[sprite_name if sprite_name != "" else "idle"] = true
	if entity is ActorDef:
		for animation: String in (entity as ActorDef).animations.values():
			seen[String(animation)] = true
	var names: Array[String] = _sorted(seen.keys())
	for leading: String in LEADING_SPRITES:
		if names.has(leading):
			names.erase(leading)
			names.push_front(leading)
	return names


func _room_of(entity_id: String, corpus: Corpus) -> String:
	for room_id: String in _sorted(corpus.rooms.keys()):
		if (corpus.rooms[room_id] as RoomDef).get_placement(entity_id) != null:
			return room_id
	return ""


# --- Prompt writing ---------------------------------------------------------


func _write_prompts(sheets: Array[Dictionary], corpus: Corpus) -> void:
	var out: Array[String] = []
	out.append(_prompt_preamble(sheets))
	for sheet: Dictionary in sheets:
		out.append(_sheet_section(sheet, corpus))
	_write_text(PROMPTS_PATH, "\n".join(out))


func _prompt_preamble(sheets: Array[Dictionary]) -> String:
	var cells: int = 0
	for sheet: Dictionary in sheets:
		cells += (sheet["cells"] as Array).size()
	return (
		"# Art prompts — %s\n\n" % String(_style.get("style_id", "unnamed"))
		+ (
			"Generated by `tools/gen_art_prompts.gd` from the corpus, `art/style.json` and\n"
			+ "`art/descriptions.json`. **Do not edit by hand** — edit those and re-run.\n\n"
		)
		+ "%d sheets covering %d assets.\n\n" % [sheets.size(), cells]
		+ "## How to use\n\n"
		+ "1. Generate one image per section below, in order (backgrounds first: they set the palette).\n"
		+ (
			"2. Save it as `%s/<sheet id>.png`, then run\n   `godot --headless --script tools/import_art.gd`.\n"
			% SHEETS_DIR
		)
		+ (
			"3. To redo a single asset, generate just that one on the same flat background and save it\n"
			+ "   as `%s/<cell id>.png` — single files win over their sheet cell.\n" % SINGLES_DIR
		)
		+ (
			"4. `godot --headless --script tools/check_assets.gd` reports what is still placeholder\n"
			+ "   and what breaks the engine's contract.\n\n"
		)
		+ "---\n"
	)


func _sheet_section(sheet: Dictionary, corpus: Corpus) -> String:
	var cells: Array = sheet["cells"]
	var kind: String = String(sheet["kind"])
	var subject: String = String(sheet["subject"])
	var lines: Array[String] = []
	lines.append("\n## `%s` — %s\n" % [sheet["id"], _title_for(kind, subject)])
	lines.append("Save as `%s/%s.png`." % [SHEETS_DIR, sheet["id"]])
	if kind != "background":
		lines.append(
			"Layout: %d × %d grid, %d cells used." % [sheet["columns"], sheet["rows"], cells.size()]
		)
	lines.append("")
	lines.append("| Cell | Subject | Output file | Size |")
	lines.append("|---|---|---|---|")
	for cell: Dictionary in cells:
		var box: Array = cell["box"]
		var size_text: String = "%d × %d exact" % [box[0], box[1]]
		if String(cell["fit"]) == "height":
			size_text = "%d px tall, width free" % int(box[1])
		elif String(cell["fit"]) == "contain" and String(cell["anchor"]) != "center":
			size_text = "fits %d × %d" % [box[0], box[1]]
		(
			lines
			. append(
				(
					"| %d | `%s` | `%s` | %s |"
					% [
						int(cell["index"]) + 1,
						cell["label"],
						String(cell["target"]).trim_prefix("res://"),
						size_text,
					]
				)
			)
		)
	lines.append("")
	lines.append("```text")
	lines.append(_prompt_for(sheet, corpus))
	lines.append("```")
	return "\n".join(lines)


func _prompt_for(sheet: Dictionary, corpus: Corpus) -> String:
	match String(sheet["kind"]):
		"background":
			return _room_prompt(sheet, corpus)
		"actor":
			return _actor_prompt(sheet, corpus)
		"item":
			return _item_prompt(sheet)
		_:
			return _object_prompt(sheet)


func _room_prompt(sheet: Dictionary, corpus: Corpus) -> String:
	var room_id: String = String(sheet["subject"])
	var room: RoomDef = corpus.rooms[room_id]
	var description: Dictionary = _room_description(room_id)
	var box: Array = (sheet["cells"][0] as Dictionary)["box"]
	var excluded: Array[String] = []
	for placement: PlacementDef in room.placements:
		excluded.append(_name_of(placement.entity_id))
	var parts: Array[String] = []
	parts.append(_header())
	parts.append(
		(
			'Wide establishing background plate for "%s" (%s). %s'
			% [_name_of(room_id), room_id, description.get("brief", "TODO: describe this room.")]
		)
	)
	if description.has("palette"):
		parts.append("Lighting and palette: %s." % description["palette"])
	var empty_stage: String = "Empty stage: no characters and no free-standing props anywhere in the frame."
	if description.has("notes"):
		empty_stage += " " + String(description["notes"])
	if not excluded.is_empty():
		empty_stage += " Specifically do not draw: %s." % ", ".join(excluded)
	parts.append(empty_stage)
	(
		parts
		. append(
			(
				"Composition: %s, resized on import to exactly %d×%d pixels, so frame it for that shape. %s"
				% [
					String(_sheet_config().get("resolution_hint_background", "16:9")),
					int(box[0]),
					int(box[1]),
					_floor_band(room),
				]
			)
		)
	)
	parts.append(_avoid(_sheet_allows_text(sheet)))
	return "\n\n".join(parts)


func _actor_prompt(sheet: Dictionary, corpus: Corpus) -> String:
	var actor_id: String = String(sheet["subject"])
	var actor: ActorDef = corpus.actors[actor_id]
	var description: Dictionary = _entity_description(actor_id)
	var parts: Array[String] = []
	parts.append(_header())
	(
		parts
		. append(
			(
				"Character sheet for %s (%s). %s"
				% [
					_name_of(actor_id),
					actor_id,
					description.get("brief", "TODO: describe this character."),
				]
			)
		)
	)
	parts.append(_pose_list(sheet, description.get("sprites", {}), "pose"))
	(
		parts
		. append(
			(
				"Consistency matters more than any single pose: the same face, hair, clothes, colours "
				+ "and body proportions in every cell; the same camera height and the same character "
				+ "scale in every cell; every pose full body from head to feet, standing on an invisible "
				+ "ground line at the bottom of its own cell, with clear empty margin so no two poses touch."
			)
		)
	)
	if actor.mirror_left_right:
		(
			parts
			. append(
				(
					"Every pose faces LEFT unless its own line says otherwise — the engine mirrors these "
					+ "sprites horizontally for the right-facing direction, so keep costume details "
					+ "roughly symmetrical and avoid text or logos on the clothing."
				)
			)
		)
	parts.append(_backdrop_rule())
	parts.append(_avoid(_sheet_allows_text(sheet)))
	return "\n\n".join(parts)


func _object_prompt(sheet: Dictionary) -> String:
	var group: String = String(sheet["subject"])
	var parts: Array[String] = []
	parts.append(_header())
	var room_line: String = 'Prop sheet for the props of "%s".' % _name_of(group)
	var room_description: Dictionary = _room_description(group)
	if room_description.has("palette"):
		room_line += (
			" They all live in that room, so light them for: %s." % room_description["palette"]
		)
	parts.append(room_line)
	parts.append(_object_pose_list(sheet))
	(
		parts
		. append(
			(
				"Every prop complete and isolated, resting on an invisible ground line at the bottom of "
				+ "its own cell, same painting style and same light direction across all cells. Where two "
				+ "cells are variants of one prop, keep them pixel-for-pixel the same object apart from "
				+ "the described difference — the game swaps between them in place."
			)
		)
	)
	parts.append(_backdrop_rule())
	parts.append(_avoid(_sheet_allows_text(sheet)))
	return "\n\n".join(parts)


func _item_prompt(sheet: Dictionary) -> String:
	var parts: Array[String] = []
	parts.append(_header())
	parts.append("Inventory icon sheet: small hand-painted objects on a neutral field.")
	var lines: Array[String] = []
	var cells: Array = sheet["cells"]
	for cell: Dictionary in cells:
		var item_id: String = String(cell["label"])
		var description: Dictionary = _item_description(item_id)
		(
			lines
			. append(
				(
					"%d. %s — %s"
					% [
						int(cell["index"]) + 1,
						_name_of(item_id),
						description.get("brief", "TODO: describe this item."),
					]
				)
			)
		)
	parts.append(_grid_intro(sheet, "objects") + "\n" + "\n".join(lines))
	parts.append(
		(
			"Each icon must stay readable shrunk to 96×96 and again to 48×48 pixels: chunky "
			+ "silhouette, high contrast against transparency, no thin lines, no fine detail, no "
			+ "internal text. Each object at a slight three-quarter angle, centred in its cell and "
			+ "filling most of it, all icons at a consistent apparent size and light direction."
		)
	)
	parts.append(_backdrop_rule())
	parts.append(_avoid(_sheet_allows_text(sheet)))
	return "\n\n".join(parts)


func _pose_list(sheet: Dictionary, sprites: Dictionary, noun: String) -> String:
	var lines: Array[String] = []
	var cells: Array = sheet["cells"]
	for cell: Dictionary in cells:
		var label: String = String(cell["label"])
		var brief: String = String(sprites.get(label, "TODO: describe this %s." % noun))
		lines.append("%d. %s — %s" % [int(cell["index"]) + 1, label, brief])
	return _grid_intro(sheet, noun + "s") + "\n" + "\n".join(lines)


## Each prop is briefed once and each cell then says only how that cell differs:
## repeating a full prop brief per variant is what makes a model redesign it.
func _object_pose_list(sheet: Dictionary) -> String:
	var cells: Array = sheet["cells"]
	var described: Array[String] = []
	var briefs: Array[String] = []
	var lines: Array[String] = []
	for cell: Dictionary in cells:
		var parts: PackedStringArray = String(cell["label"]).split(".")
		var object_id: String = parts[0]
		var sprite_name: String = parts[1] if parts.size() > 1 else "default"
		var description: Dictionary = _entity_description(object_id)
		var box: Array = cell["box"]
		if not described.has(object_id):
			described.append(object_id)
			(
				briefs
				. append(
					(
						"- %s, about %d×%d px on the room canvas: %s"
						% [
							_name_of(object_id),
							int(box[0]),
							int(box[1]),
							description.get("brief", "TODO: describe this prop."),
						]
					)
				)
			)
		var sprites: Dictionary = description.get("sprites", {})
		(
			lines
			. append(
				(
					'%d. %s, variant "%s" — %s'
					% [
						int(cell["index"]) + 1,
						_name_of(object_id),
						sprite_name,
						sprites.get(sprite_name, "TODO: describe this variant."),
					]
				)
			)
		)
	return (
		"The props, described once each:\n%s\n\n%s\n%s"
		% ["\n".join(briefs), _grid_intro(sheet, "props"), "\n".join(lines)]
	)


func _grid_intro(sheet: Dictionary, noun: String) -> String:
	var cells: Array = sheet["cells"]
	var slots: int = int(sheet["columns"]) * int(sheet["rows"])
	var intro: String = (
		(
			"One single image containing exactly %d %s in a %d × %d grid, evenly spaced, read left to "
			% [cells.size(), noun, sheet["columns"], sheet["rows"]]
		)
		+ "right then top to bottom:"
	)
	var spare: int = slots - cells.size()
	if spare == 1:
		intro += " Leave the last cell of the grid completely empty."
	elif spare > 1:
		intro += " Leave the last %d cells of the grid completely empty." % spare
	return intro


func _header() -> String:
	return "%s. %s." % [_style.get("style_sentence", ""), _style.get("camera", "")]


func _backdrop_rule() -> String:
	return (
		(
			"Flat solid %s background across the whole image, nothing else: no scenery, no ground "
			% String(_sheet_config().get("background_hex", "#FF00FF"))
		)
		+ "shadow, no reflections on the backdrop, no grid lines, no frames, no separators between "
		+ (
			"cells. Output %s."
			% String(_sheet_config().get("resolution_hint_sheet", "at high resolution"))
		)
	)


func _avoid(allows_text: bool) -> String:
	var avoid: String = String(_style.get("negative", ""))
	if not allows_text:
		avoid += ", " + String(_style.get("text_negative", "text"))
	return "Do not include: %s." % avoid


## The walkable band, restated as a share of the image, because a plate whose
## floor does not line up with the authored polygons is unusable (Section 22).
func _floor_band(room: RoomDef) -> String:
	if room.walkable_polygons.is_empty() or room.size.y <= 0.0:
		return ""
	var top: float = INF
	var bottom: float = -INF
	for polygon: PackedVector2Array in room.walkable_polygons:
		for point: Vector2 in polygon:
			top = minf(top, point.y)
			bottom = maxf(bottom, point.y)
	return (
		"The floor the characters walk on must be an unobstructed band spanning the full width "
		+ (
			"between %d%% and %d%% of the image height, with nothing standing on it."
			% [int(top / room.size.y * 100.0), int(bottom / room.size.y * 100.0)]
		)
	)


# --- Manifest ---------------------------------------------------------------


func _write_manifest(sheets: Array[Dictionary]) -> void:
	var manifest: Dictionary = {
		"_note": "Generated by tools/gen_art_prompts.gd — do not edit by hand.",
		"style_id": _style.get("style_id", ""),
		"sheet": _sheet_config(),
		"sheets_dir": SHEETS_DIR,
		"singles_dir": SINGLES_DIR,
		"sheets": sheets,
	}
	_write_text(MANIFEST_PATH, JSON.stringify(manifest, "\t") + "\n")


# --- Lookups and small helpers ----------------------------------------------


func _sizes() -> Dictionary:
	return _style.get("sizes", {})


func _sheet_config() -> Dictionary:
	return _style.get("sheet", {})


func _room_description(room_id: String) -> Dictionary:
	return (_descriptions.get("rooms", {}) as Dictionary).get(room_id, {})


func _entity_description(entity_id: String) -> Dictionary:
	return (_descriptions.get("entities", {}) as Dictionary).get(entity_id, {})


func _item_description(item_id: String) -> Dictionary:
	return (_descriptions.get("items", {}) as Dictionary).get(item_id, {})


func _description_of(id: String) -> Dictionary:
	for source: String in ["rooms", "entities", "items"]:
		var domain: Dictionary = _descriptions.get(source, {})
		if domain.has(id):
			return domain[id]
	return {}


func _name_of(id: String) -> String:
	var description: Dictionary = _description_of(id)
	if description.has("name"):
		return String(description["name"])
	if not description.is_empty() or id == MISC_GROUP:
		return id
	_notes.append("no description for %s — its prompt will contain a TODO" % id)
	return id


func _title_for(kind: String, subject: String) -> String:
	match kind:
		"background":
			return "background · %s" % _name_of(subject)
		"actor":
			return "character sheet · %s" % _name_of(subject)
		"item":
			return "inventory icons"
		_:
			return "props · %s" % _name_of(subject)


## True when any cell on the sheet is allowed to carry legible text, so the
## "no text" negative is dropped for the whole sheet.
func _sheet_allows_text(sheet: Dictionary) -> bool:
	if String(sheet["kind"]) == "background":
		return bool(_room_description(String(sheet["subject"])).get("allow_text", false))
	var cells: Array = sheet["cells"]
	for cell: Dictionary in cells:
		var id: String = String(cell["label"]).split(".")[0]
		if bool(_description_of(id).get("allow_text", false)):
			return true
	return false


func _sorted(keys: Array) -> Array[String]:
	var out: Array[String] = []
	for key: Variant in keys:
		out.append(String(key))
	out.sort()
	return out


func _sanitize(text: String) -> String:
	var out: String = ""
	for index: int in text.length():
		var character: String = text[index].to_lower()
		out += character if character.is_valid_identifier() or character.is_valid_int() else "_"
	return out


func _read_json(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		printerr("cannot read ", path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		printerr(path, " is not a JSON object")
		return {}
	return parsed


func _write_text(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("cannot write ", path)
		return
	file.store_string(text)
	file.close()
