class_name RoomView
extends Node2D

## Renders one room from its definition and the runtime state (Section 10.3).
##
## There is no per-room script: everything here is generic construction from
## data — background, baked navigation, Y-sorted entity views, and the polygon
## sets used for hotspot picking and region events.

signal region_entered(region_id: String)
signal region_exited(region_id: String)

var room: RoomDef = null
## Entity ID -> ActorView.
var entity_views: Dictionary = {}
var player_view: ActorView = null

var _regions_occupied: Dictionary = {}
var _actor_scene: PackedScene = preload("res://presentation/actors/actor_view.tscn")


func _process(_delta: float) -> void:
	if player_view != null:
		_update_regions(player_view.position)


## Builds the whole room. Called by `SceneManager` once per transition.
func build(room_def: RoomDef) -> void:
	room = room_def
	_build_background()
	_build_navigation()
	_build_entities()


## The topmost interactable under `point`, or `{}` when the point is bare floor.
## Ties break by explicit priority, then by draw order (11.4.1).
func pick(point: Vector2) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for exit_def: ExitDef in room.exits:
		if RoomGeometry.polygon_contains(exit_def.polygon, point):
			candidates.append(
				{"id": exit_def.id, "kind": "exit", "priority": 10, "cursor": exit_def.cursor}
			)
	for hotspot: HotspotDef in room.hotspots:
		if RoomGeometry.polygon_contains(hotspot.polygon, point):
			(
				candidates
				. append(
					{
						"id": hotspot.id,
						"kind": "hotspot",
						"priority": hotspot.priority,
						"cursor": Statuses.CURSOR_DEFAULT,
					}
				)
			)
	for entity_id: String in entity_views.keys():
		var view: ActorView = entity_views[entity_id]
		if view == player_view:
			continue
		if view.get_pick_rect().has_point(point):
			var definition: EntityDef = ContentDB.get_entity(entity_id)
			(
				candidates
				. append(
					{
						"id": entity_id,
						"kind": "entity",
						"priority": definition.priority if definition != null else 0,
						"cursor": Statuses.CURSOR_DEFAULT,
					}
				)
			)
	if candidates.is_empty():
		return {}
	candidates.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool: return int(a["priority"]) > int(b["priority"])
	)
	return candidates[0]


## Marker position in this room, falling back to the room centre.
func get_marker(marker_id: String) -> Vector2:
	return room.markers.get(marker_id, room.size * 0.5)


func get_entity_view(entity_id: String) -> ActorView:
	return entity_views.get(entity_id, null)


func _build_background() -> void:
	var sprite: Sprite2D = %Background
	var path: String = room.background
	if path.is_empty():
		path = AssetPaths.room_background(room.id)
	if ResourceLoader.exists(path):
		sprite.texture = load(path)
	else:
		sprite.texture = PlaceholderArt.room_texture(room.id, Vector2i(room.size))


## Navigation is baked at runtime from the authored polygons — no hand-edited
## navmesh assets (Section 2.4's text-authorable constraint).
func _build_navigation() -> void:
	var region: NavigationRegion2D = %Navigation
	var polygon := NavigationPolygon.new()
	for outline: PackedVector2Array in room.walkable_polygons:
		polygon.add_outline(outline)
	for hole: PackedVector2Array in room.walkable_holes:
		polygon.add_outline(hole)
	for state_hole: PackedVector2Array in _state_nav_holes():
		polygon.add_outline(state_hole)
	NavigationServer2D.bake_from_source_geometry_data(
		polygon, NavigationMeshSourceGeometryData2D.new()
	)
	region.navigation_polygon = polygon


## Dynamic obstacles: a state may contribute a hole while it is active (12.4).
func _state_nav_holes() -> Array[PackedVector2Array]:
	var holes: Array[PackedVector2Array] = []
	for placement: PlacementDef in room.placements:
		var definition: EntityDef = ContentDB.get_entity(placement.entity_id)
		if definition == null:
			continue
		var state: StateDef = definition.get_state(
			GameStateService.get_entity_state(placement.entity_id)
		)
		if state != null and state.has_nav_hole:
			holes.append(state.nav_hole)
	return holes


## Entity views come from the runtime truth, not from the authored placement
## list — an object picked up yesterday stays gone after a load (10.2).
func _build_entities() -> void:
	var container: Node2D = %Entities
	var player_id: String = ContentDB.get_config().player_actor_id
	for entity_id: String in GameStateService.queries.entities_in_room(room.id):
		var view: ActorView = _actor_scene.instantiate()
		container.add_child(view)
		view.position = GameStateService.queries.get_entity_position(entity_id)
		view.setup(entity_id, room)
		entity_views[entity_id] = view
		if entity_id == player_id:
			player_view = view
			if view.walker != null:
				view.walker.navigation_map = (
					(%Navigation as NavigationRegion2D).get_navigation_map()
				)


## Region events drive walk-in triggers (10.2).
func _update_regions(point: Vector2) -> void:
	for region: RegionDef in room.regions:
		var inside: bool = RoomGeometry.polygon_contains(region.polygon, point)
		var was_inside: bool = bool(_regions_occupied.get(region.id, false))
		if inside == was_inside:
			continue
		_regions_occupied[region.id] = inside
		var actor_id: String = ContentDB.get_config().player_actor_id
		if inside:
			region_entered.emit(region.id)
			EventBus.publish(Events.REGION_ENTERED, {"region_id": region.id, "actor_id": actor_id})
		else:
			region_exited.emit(region.id)
			EventBus.publish(Events.REGION_EXITED, {"region_id": region.id, "actor_id": actor_id})
