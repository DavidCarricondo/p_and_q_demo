class_name RoomValidator
extends RefCounted

## Validates one room file against Appendix B.2 / Section 10.1.

const FIELDS: Array[String] = [
	"id",
	"display_name_key",
	"background",
	"size",
	"walkable",
	"depth_scale",
	"entries",
	"exits",
	"placements",
	"hotspots",
	"regions",
	"markers",
	"audio",
	"on_first_enter",
	"on_enter",
	"on_exit",
]
const ENTRY_FIELDS: Array[String] = ["id", "position", "facing"]
const EXIT_FIELDS: Array[String] = [
	"id", "polygon", "target_room", "target_entry", "cursor", "conditions", "blocked_text_key",
	"walk_to"
]
const PLACEMENT_FIELDS: Array[String] = ["entity_id", "position", "facing", "walk_to"]
const HOTSPOT_FIELDS: Array[String] = [
	"id", "display_name_key", "polygon", "interactions", "walk_to", "priority", "default_verb"
]
const REGION_FIELDS: Array[String] = ["id", "polygon"]
const MARKER_FIELDS: Array[String] = ["id", "position"]
const DEPTH_FIELDS: Array[String] = ["y_top", "scale_top", "y_bottom", "scale_bottom"]
const WALKABLE_FIELDS: Array[String] = ["polygons", "holes"]
const AUDIO_FIELDS: Array[String] = ["music", "ambient"]


static func validate(
	report: ValidationReport, refs: ReferenceCollector, file_path: String, data: Dictionary
) -> void:
	var ctx: String = file_path
	Schema.check_fields(report, ctx, data, FIELDS)
	var id: String = Schema.require_string(report, ctx, data, "id")
	Schema.check_id(report, ctx, id, Statuses.PREFIX_ROOM)
	ctx = "%s [%s]" % [file_path, id]

	refs.add_key(Schema.require_string(report, ctx, data, "display_name_key"), ctx)
	Schema.require_string(report, ctx, data, "background")
	if data.has("size"):
		Schema.check_point(report, ctx, data["size"], "size")
	else:
		report.error(ctx, "missing required field 'size'")

	_validate_walkable(report, ctx, data)
	_validate_depth(report, ctx, data)
	_validate_entries(report, ctx, data)
	_validate_exits(report, refs, ctx, data)
	_validate_placements(report, refs, ctx, data)
	_validate_hotspots(report, refs, ctx, data)
	_validate_regions(report, ctx, data)
	_validate_markers(report, ctx, data)

	var audio: Dictionary = Schema.optional_dict(report, ctx, data, "audio")
	Schema.check_fields(report, ctx + ".audio", audio, AUDIO_FIELDS)
	for field: String in AUDIO_FIELDS:
		if audio.get(field) != null:
			refs.add_id(ReferenceCollector.KIND_SOUND, String(audio[field]), ctx + ".audio")

	for hook: String in ["on_first_enter", "on_enter", "on_exit"]:
		EffectValidator.validate_list(
			report, refs, "%s.%s" % [ctx, hook], data.get(hook)
		)


static func _validate_walkable(report: ValidationReport, ctx: String, data: Dictionary) -> void:
	var walkable: Dictionary = Schema.require_dict(report, ctx, data, "walkable")
	Schema.check_fields(report, ctx + ".walkable", walkable, WALKABLE_FIELDS)
	var polygons: Array = Schema.require_array(report, ctx + ".walkable", walkable, "polygons")
	if polygons.is_empty():
		report.error(ctx + ".walkable", "'polygons' needs at least one polygon")
	for polygon: Variant in polygons:
		Schema.check_polygon(report, ctx + ".walkable", polygon, "polygons")
	for hole: Variant in Schema.optional_array(report, ctx + ".walkable", walkable, "holes"):
		Schema.check_polygon(report, ctx + ".walkable", hole, "holes")


static func _validate_depth(report: ValidationReport, ctx: String, data: Dictionary) -> void:
	if not data.has("depth_scale"):
		return
	var depth: Dictionary = Schema.optional_dict(report, ctx, data, "depth_scale")
	Schema.check_fields(report, ctx + ".depth_scale", depth, DEPTH_FIELDS)
	for field: String in DEPTH_FIELDS:
		if not depth.has(field):
			report.error(ctx + ".depth_scale", "missing field '%s'" % field)
		else:
			Schema.optional_number(report, ctx + ".depth_scale", depth, field)


static func _validate_entries(report: ValidationReport, ctx: String, data: Dictionary) -> void:
	var entries: Array = Schema.require_array(report, ctx, data, "entries")
	if entries.is_empty():
		report.error(ctx, "'entries' needs at least one entry point")
	var seen: Array[String] = []
	for entry: Variant in entries:
		if not (entry is Dictionary):
			report.error(ctx + ".entries", "entry must be an object")
			continue
		var entry_dict: Dictionary = entry
		var entry_ctx: String = "%s.entries" % ctx
		Schema.check_fields(report, entry_ctx, entry_dict, ENTRY_FIELDS)
		var entry_id: String = Schema.require_string(report, entry_ctx, entry_dict, "id")
		Schema.check_id(report, entry_ctx, entry_id, Statuses.PREFIX_ENTRY)
		if seen.has(entry_id):
			report.error(entry_ctx, "duplicate entry id '%s'" % entry_id)
		seen.append(entry_id)
		Schema.check_point(report, entry_ctx, entry_dict.get("position"), "position")
		Schema.check_enum(
			report,
			entry_ctx,
			Schema.optional_string(report, entry_ctx, entry_dict, "facing", "right"),
			Statuses.FACING_ALL,
			"facing"
		)


static func _validate_exits(
	report: ValidationReport, refs: ReferenceCollector, ctx: String, data: Dictionary
) -> void:
	for exit_data: Variant in Schema.optional_array(report, ctx, data, "exits"):
		if not (exit_data is Dictionary):
			report.error(ctx + ".exits", "exit must be an object")
			continue
		var exit_dict: Dictionary = exit_data
		var exit_ctx: String = "%s.exits" % ctx
		Schema.check_fields(report, exit_ctx, exit_dict, EXIT_FIELDS)
		var exit_id: String = Schema.require_string(report, exit_ctx, exit_dict, "id")
		Schema.check_id(report, exit_ctx, exit_id, Statuses.PREFIX_EXIT)
		exit_ctx = "%s.%s" % [exit_ctx, exit_id]
		Schema.check_polygon(report, exit_ctx, exit_dict.get("polygon"), "polygon")
		refs.add_id(
			ReferenceCollector.KIND_ROOM,
			Schema.require_string(report, exit_ctx, exit_dict, "target_room"),
			exit_ctx
		)
		Schema.require_string(report, exit_ctx, exit_dict, "target_entry")
		if exit_dict.has("cursor"):
			Schema.check_enum(
				report, exit_ctx, String(exit_dict["cursor"]), Statuses.CURSOR_ALL, "cursor"
			)
		ConditionValidator.validate_list(
			report, refs, exit_ctx + ".conditions", exit_dict.get("conditions")
		)
		if exit_dict.get("blocked_text_key") != null:
			refs.add_key(String(exit_dict["blocked_text_key"]), exit_ctx)
		if exit_dict.has("walk_to"):
			Schema.check_point(report, exit_ctx, exit_dict["walk_to"], "walk_to")


static func _validate_placements(
	report: ValidationReport, refs: ReferenceCollector, ctx: String, data: Dictionary
) -> void:
	for placement: Variant in Schema.optional_array(report, ctx, data, "placements"):
		if not (placement is Dictionary):
			report.error(ctx + ".placements", "placement must be an object")
			continue
		var placement_dict: Dictionary = placement
		var placement_ctx: String = "%s.placements" % ctx
		Schema.check_fields(report, placement_ctx, placement_dict, PLACEMENT_FIELDS)
		refs.add_id(
			ReferenceCollector.KIND_ENTITY,
			Schema.require_string(report, placement_ctx, placement_dict, "entity_id"),
			placement_ctx
		)
		Schema.check_point(report, placement_ctx, placement_dict.get("position"), "position")
		if placement_dict.has("walk_to"):
			Schema.check_point(report, placement_ctx, placement_dict["walk_to"], "walk_to")
		if placement_dict.has("facing"):
			Schema.check_enum(
				report,
				placement_ctx,
				String(placement_dict["facing"]),
				Statuses.FACING_ALL,
				"facing"
			)


static func _validate_hotspots(
	report: ValidationReport, refs: ReferenceCollector, ctx: String, data: Dictionary
) -> void:
	for hotspot: Variant in Schema.optional_array(report, ctx, data, "hotspots"):
		if not (hotspot is Dictionary):
			report.error(ctx + ".hotspots", "hotspot must be an object")
			continue
		var hotspot_dict: Dictionary = hotspot
		var hotspot_ctx: String = "%s.hotspots" % ctx
		Schema.check_fields(report, hotspot_ctx, hotspot_dict, HOTSPOT_FIELDS)
		var hotspot_id: String = Schema.require_string(report, hotspot_ctx, hotspot_dict, "id")
		Schema.check_id(report, hotspot_ctx, hotspot_id, Statuses.PREFIX_HOTSPOT)
		hotspot_ctx = "%s.%s" % [hotspot_ctx, hotspot_id]
		refs.add_key(
			Schema.require_string(report, hotspot_ctx, hotspot_dict, "display_name_key"),
			hotspot_ctx
		)
		Schema.check_polygon(report, hotspot_ctx, hotspot_dict.get("polygon"), "polygon")
		if hotspot_dict.has("walk_to"):
			Schema.check_point(report, hotspot_ctx, hotspot_dict["walk_to"], "walk_to")
		if hotspot_dict.has("default_verb"):
			Schema.check_enum(
				report,
				hotspot_ctx,
				String(hotspot_dict["default_verb"]),
				Verbs.ALL,
				"default_verb"
			)
		var interactions: Dictionary = Schema.require_dict(
			report, hotspot_ctx, hotspot_dict, "interactions"
		)
		InteractionValidator.validate_verb_map(report, refs, hotspot_ctx, interactions)
		if not interactions.has(Verbs.LOOK):
			report.warn(hotspot_ctx, "hotspot has no custom 'look' line (Pillar 2 coverage)")


static func _validate_regions(report: ValidationReport, ctx: String, data: Dictionary) -> void:
	for region: Variant in Schema.optional_array(report, ctx, data, "regions"):
		if not (region is Dictionary):
			report.error(ctx + ".regions", "region must be an object")
			continue
		var region_dict: Dictionary = region
		var region_ctx: String = "%s.regions" % ctx
		Schema.check_fields(report, region_ctx, region_dict, REGION_FIELDS)
		Schema.check_id(
			report,
			region_ctx,
			Schema.require_string(report, region_ctx, region_dict, "id"),
			Statuses.PREFIX_REGION
		)
		Schema.check_polygon(report, region_ctx, region_dict.get("polygon"), "polygon")


static func _validate_markers(report: ValidationReport, ctx: String, data: Dictionary) -> void:
	for marker: Variant in Schema.optional_array(report, ctx, data, "markers"):
		if not (marker is Dictionary):
			report.error(ctx + ".markers", "marker must be an object")
			continue
		var marker_dict: Dictionary = marker
		var marker_ctx: String = "%s.markers" % ctx
		Schema.check_fields(report, marker_ctx, marker_dict, MARKER_FIELDS)
		Schema.check_id(
			report,
			marker_ctx,
			Schema.require_string(report, marker_ctx, marker_dict, "id"),
			Statuses.PREFIX_MARKER
		)
		Schema.check_point(report, marker_ctx, marker_dict.get("position"), "position")
