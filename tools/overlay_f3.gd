class_name DebugOverlay
extends Control

## F3 overlay (Sections 10.6, 29.3): draws walkable polygons and holes, hotspot,
## exit and region shapes, `walk_to` points, markers, entity IDs and states, and
## the pointer's room coordinates for copy-pasting into data.

const COLOR_WALKABLE: Color = Color(0.2, 0.9, 0.4, 0.18)
const COLOR_HOLE: Color = Color(0.9, 0.2, 0.2, 0.25)
const COLOR_HOTSPOT: Color = Color(0.3, 0.6, 1.0, 0.25)
const COLOR_EXIT: Color = Color(1.0, 0.8, 0.2, 0.25)
const COLOR_REGION: Color = Color(0.8, 0.3, 1.0, 0.20)
const COLOR_MARKER: Color = Color(1.0, 1.0, 1.0, 0.9)


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	var view: RoomView = SceneManager.current_view
	if view == null or view.room == null:
		return
	var transform: Transform2D = view.get_global_transform()
	var room: RoomDef = view.room

	for polygon: PackedVector2Array in room.walkable_polygons:
		_draw_polygon(transform * polygon, COLOR_WALKABLE)
	for hole: PackedVector2Array in room.walkable_holes:
		_draw_polygon(transform * hole, COLOR_HOLE)
	for exit_def: ExitDef in room.exits:
		_draw_polygon(transform * exit_def.polygon, COLOR_EXIT)
		_draw_tag(transform * RoomGeometry.polygon_bounds(exit_def.polygon).position, exit_def.id)
	for hotspot: HotspotDef in room.hotspots:
		_draw_polygon(transform * hotspot.polygon, COLOR_HOTSPOT)
		_draw_tag(transform * RoomGeometry.polygon_bounds(hotspot.polygon).position, hotspot.id)
		if hotspot.has_walk_to:
			_draw_point(transform * hotspot.walk_to, COLOR_MARKER)
	for region: RegionDef in room.regions:
		_draw_polygon(transform * region.polygon, COLOR_REGION)
		_draw_tag(transform * RoomGeometry.polygon_bounds(region.polygon).position, region.id)
	for marker_id: String in room.markers.keys():
		var point: Vector2 = transform * (room.markers[marker_id] as Vector2)
		_draw_point(point, COLOR_MARKER)
		_draw_tag(point, marker_id)

	for entity_id: String in view.entity_views.keys():
		var entity_view: ActorView = view.entity_views[entity_id]
		var rect: Rect2 = Rect2(
			transform * entity_view.get_pick_rect().position,
			entity_view.get_pick_rect().size * transform.get_scale()
		)
		draw_rect(rect, Color(1, 1, 1, 0.5), false, 2.0)
		_draw_tag(
			rect.position,
			"%s [%s]" % [entity_id, GameStateService.get_entity_state(entity_id)]
		)

	var mouse: Vector2 = get_viewport().get_mouse_position()
	var room_point: Vector2 = transform.affine_inverse() * mouse
	_draw_tag(
		Vector2(20, 30),
		"room %s · cursor [%d, %d]" % [room.id, int(room_point.x), int(room_point.y)]
	)


func _draw_polygon(points: PackedVector2Array, color: Color) -> void:
	if points.size() < 3:
		return
	draw_colored_polygon(points, color)
	for i: int in points.size():
		draw_line(points[i], points[(i + 1) % points.size()], color.lightened(0.4), 2.0)


func _draw_point(point: Vector2, color: Color) -> void:
	draw_circle(point, 5.0, color)


func _draw_tag(point: Vector2, text: String) -> void:
	var font: Font = ThemeDB.fallback_font
	draw_string(
		font, point + Vector2(4, 16), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE
	)
