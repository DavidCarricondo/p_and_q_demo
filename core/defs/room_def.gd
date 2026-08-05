class_name RoomDef
extends RefCounted

## One gameplay location (Section 10.1): background art, walkable space,
## hotspots, placed entities, entries/exits, audio and room-scoped trigger
## sugar. There is no per-room GDScript — room behaviour is triggers + effects.

var id: String = ""
var display_name_key: String = ""
var background: String = ""
var size: Vector2 = Vector2(1920, 1080)
var walkable_polygons: Array[PackedVector2Array] = []
var walkable_holes: Array[PackedVector2Array] = []
var depth_y_top: float = 0.0
var depth_scale_top: float = 1.0
var depth_y_bottom: float = 1080.0
var depth_scale_bottom: float = 1.0
var entries: Array[EntryDef] = []
var exits: Array[ExitDef] = []
var placements: Array[PlacementDef] = []
var hotspots: Array[HotspotDef] = []
var regions: Array[RegionDef] = []
## Marker ID -> Vector2 position (targets for `move_actor`).
var markers: Dictionary = {}
var music_id: String = ""
var ambient_id: String = ""
var on_first_enter: Array = []
var on_enter: Array = []
var on_exit: Array = []


static func from_dict(data: Dictionary) -> RoomDef:
	var room := RoomDef.new()
	room.id = String(data.get("id", ""))
	room.display_name_key = String(data.get("display_name_key", ""))
	room.background = String(data.get("background", ""))
	room.size = ContentUtils.as_vector2(data.get("size"), Vector2(1920, 1080))

	var walkable: Dictionary = ContentUtils.as_dict(data.get("walkable"))
	room.walkable_polygons = ContentUtils.as_polygons(walkable.get("polygons"))
	room.walkable_holes = ContentUtils.as_polygons(walkable.get("holes"))

	var depth: Dictionary = ContentUtils.as_dict(data.get("depth_scale"))
	room.depth_y_top = float(depth.get("y_top", 0.0))
	room.depth_scale_top = float(depth.get("scale_top", 1.0))
	room.depth_y_bottom = float(depth.get("y_bottom", room.size.y))
	room.depth_scale_bottom = float(depth.get("scale_bottom", 1.0))

	for entry: Variant in ContentUtils.as_array(data.get("entries")):
		room.entries.append(EntryDef.from_dict(entry))
	for exit_data: Variant in ContentUtils.as_array(data.get("exits")):
		room.exits.append(ExitDef.from_dict(exit_data))
	for placement: Variant in ContentUtils.as_array(data.get("placements")):
		room.placements.append(PlacementDef.from_dict(placement))
	for hotspot: Variant in ContentUtils.as_array(data.get("hotspots")):
		room.hotspots.append(HotspotDef.from_dict(hotspot, room.id))
	for region: Variant in ContentUtils.as_array(data.get("regions")):
		room.regions.append(RegionDef.from_dict(region))
	for marker: Variant in ContentUtils.as_array(data.get("markers")):
		var marker_dict: Dictionary = marker
		room.markers[String(marker_dict.get("id", ""))] = ContentUtils.as_vector2(
			marker_dict.get("position")
		)

	var audio: Dictionary = ContentUtils.as_dict(data.get("audio"))
	room.music_id = ContentUtils.as_id(audio.get("music"))
	room.ambient_id = ContentUtils.as_id(audio.get("ambient"))

	room.on_first_enter = ContentUtils.as_array(data.get("on_first_enter"))
	room.on_enter = ContentUtils.as_array(data.get("on_enter"))
	room.on_exit = ContentUtils.as_array(data.get("on_exit"))
	return room


## The entry point named `entry_id`, or the first declared entry as a fallback.
func get_entry(entry_id: String) -> EntryDef:
	for entry: EntryDef in entries:
		if entry.id == entry_id:
			return entry
	return entries[0] if not entries.is_empty() else null


func get_exit(exit_id: String) -> ExitDef:
	for exit_def: ExitDef in exits:
		if exit_def.id == exit_id:
			return exit_def
	return null


func get_hotspot(hotspot_id: String) -> HotspotDef:
	for hotspot: HotspotDef in hotspots:
		if hotspot.id == hotspot_id:
			return hotspot
	return null


func get_region(region_id: String) -> RegionDef:
	for region: RegionDef in regions:
		if region.id == region_id:
			return region
	return null


## Authored placement of `entity_id` in this room, or `null`.
func get_placement(entity_id: String) -> PlacementDef:
	for placement: PlacementDef in placements:
		if placement.entity_id == entity_id:
			return placement
	return null


## Depth scale at feet height `y`, linearly interpolated and clamped (10.4).
func scale_at(y: float) -> float:
	if is_equal_approx(depth_y_bottom, depth_y_top):
		return depth_scale_bottom
	var t: float = (y - depth_y_top) / (depth_y_bottom - depth_y_top)
	return lerpf(depth_scale_top, depth_scale_bottom, clampf(t, 0.0, 1.0))
