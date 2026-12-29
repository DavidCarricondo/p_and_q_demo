class_name Walker
extends Node

## Click-to-walk movement for every actor (Section 12).
##
## One implementation serves the player character and NPCs: the `move_actor` op
## drives NPCs and cutscene movement through this exact code path. The walkable
## polygon set *is* the collision model, so no physics bodies are involved.

signal arrived
signal path_cancelled

const ARRIVAL_TOLERANCE: float = 4.0

var actor: ActorView = null
var definition: ActorDef = null
var room: RoomDef = null
## Navigation map RID of the room, supplied by the RoomView once baked.
var navigation_map: RID = RID()

var _path: PackedVector2Array = PackedVector2Array()
var _path_index: int = 0
var _walking: bool = false


func setup(actor_view: ActorView, actor_def: ActorDef, room_def: RoomDef) -> void:
	actor = actor_view
	definition = actor_def
	room = room_def


func _process(delta: float) -> void:
	if not _walking:
		return
	_step(delta)


## Walks to `point`, replacing any path in flight — input is never dead while
## walking (12.1.3).
func walk_to(point: Vector2) -> void:
	var destination: Vector2 = _reachable_point(point)
	_path = _compute_path(actor.position, destination)
	_path_index = 0
	if _path.size() <= 1 and actor.position.distance_to(destination) <= ARRIVAL_TOLERANCE:
		_finish()
		return
	_walking = true
	actor.set_action(Statuses.ANIM_WALK)


## Aborts the current walk without emitting `arrived` (a new click, 11.4.2).
func cancel() -> void:
	if not _walking:
		return
	_walking = false
	_path = PackedVector2Array()
	actor.set_action("")
	path_cancelled.emit()


## Teleports the actor, used by entry placement and by skipped sequences (8.7).
func snap_to(point: Vector2) -> void:
	_walking = false
	_path = PackedVector2Array()
	actor.set_action("")
	actor.position = point
	actor.apply_depth_scale()
	_write_back_position()


func is_walking() -> bool:
	return _walking


func _step(delta: float) -> void:
	if _path_index >= _path.size():
		_finish()
		return
	var target: Vector2 = _path[_path_index]
	var to_target: Vector2 = target - actor.position
	# Walk speed follows depth scale so distant characters do not glide (10.4).
	var speed: float = definition.walk_speed * room.scale_at(actor.position.y)
	var travel: float = speed * delta
	if to_target.length() <= maxf(travel, ARRIVAL_TOLERANCE):
		actor.position = target
		_path_index += 1
		if _path_index >= _path.size():
			_finish()
			return
		to_target = _path[_path_index] - actor.position
	else:
		actor.position += to_target.normalized() * travel
	actor.apply_depth_scale()
	if to_target.length() > 0.0:
		actor.face_point(actor.position + to_target)


func _finish() -> void:
	_walking = false
	_path = PackedVector2Array()
	actor.set_action("")
	_write_back_position()
	arrived.emit()


## Position and facing truth is written back to `GameState` at walk end and room
## transitions — sufficient granularity for saves (12.2).
func _write_back_position() -> void:
	GameStateService.state.set_entity_position(actor.entity_id, actor.position)
	GameStateService.state.set_entity_facing(actor.entity_id, actor.get_facing())


## The navigation map lives in global space (the region sits inside the
## viewport-scaled RoomView), while the walker thinks in room coordinates —
## every server query converts on the way in and out.
func _compute_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	if navigation_map.is_valid():
		var to_map: Transform2D = actor.get_parent().get_global_transform()
		var to_room: Transform2D = to_map.affine_inverse()
		var path: PackedVector2Array = NavigationServer2D.map_get_path(
			navigation_map, to_map * from, to_map * to, true
		)
		if path.size() > 1:
			var local := PackedVector2Array()
			for point: Vector2 in path:
				local.append(to_room * point)
			return local
	return PackedVector2Array([from, to])


## Clicks outside the walkable area path to the nearest reachable point, with no
## complaint line — only interactions get flavour (12.1.2).
func _reachable_point(point: Vector2) -> Vector2:
	if RoomGeometry.is_inside_walkable(room, point):
		return point
	if navigation_map.is_valid():
		var to_map: Transform2D = actor.get_parent().get_global_transform()
		var closest: Vector2 = NavigationServer2D.map_get_closest_point(
			navigation_map, to_map * point
		)
		if closest != Vector2.ZERO:
			return to_map.affine_inverse() * closest
	return RoomGeometry.closest_walkable_point(room, point)
