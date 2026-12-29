extends Node

## Loads and unloads rooms, runs transitions, and drives actors on behalf of the
## effect queue (Sections 10.5, 12.3).

signal room_built(room_id: String)

const FADE_SEC: float = 0.3
## How long one `play_anim` beat holds its sprite before the state pose returns.
const ANIM_SEC: float = 0.4
const OPS: Array[String] = [
	Ops.CHANGE_ROOM, Ops.MOVE_ACTOR, Ops.FACE_ACTOR, Ops.PLAY_ANIM, Ops.WAIT
]

var current_view: RoomView = null

var _container: Node = null
var _fade_rect: ColorRect = null
var _room_scene: PackedScene = preload("res://presentation/rooms/room_view.tscn")
var _pending_completion: bool = false


## The gameplay scene hands the manager the nodes it may fill (Section 4.4).
func attach(container: Node, fade_rect: ColorRect) -> void:
	_container = container
	_fade_rect = fade_rect
	GameStateService.register_presenter(OPS, handle_op)


## Drops the world: frees the current view and forgets the container. Used when
## returning to the main menu and between tests.
func detach() -> void:
	_free_current_view()
	_container = null
	_fade_rect = null
	_pending_completion = false


## Enters `room_id` through `entry_id` by enqueuing the ordinary effect op, so
## new games, loads and in-world transitions all take the same path.
func go_to_room(room_id: String, entry_id: String) -> void:
	GameStateService.enqueue_effects(
		[{"op": Ops.CHANGE_ROOM, "room_id": room_id, "entry_id": entry_id}], "scene_manager.goto"
	)


## Rebuilds the current room without a transition (used after loading a save).
func rebuild_current_room() -> void:
	var room: RoomDef = ContentDB.get_room(GameStateService.get_current_room())
	if room == null:
		return
	_free_current_view()
	_build_view(room)
	if _fade_rect != null:
		_fade_rect.color.a = 0.0


func handle_op(op: Dictionary, blocking: bool, skipping: bool) -> bool:
	match String(op.get("op", "")):
		Ops.CHANGE_ROOM:
			_change_room(op)
			return true
		Ops.MOVE_ACTOR:
			return _move_actor(op, blocking, skipping)
		Ops.FACE_ACTOR:
			_face_actor(op)
			return false
		Ops.PLAY_ANIM:
			return _play_anim(op, blocking, skipping)
		Ops.WAIT:
			return _wait(op, blocking, skipping)
	return false


# --- Transition (binding order of Section 10.5) -----------------------------


func _change_room(op: Dictionary) -> void:
	_pending_completion = true
	_run_transition(op)


func _run_transition(op: Dictionary) -> void:
	var room_id: String = String(op.get("room_id", ""))
	var entry_id: String = String(op.get("entry_id", ""))
	var from_room: String = String(op.get("from_room", ""))
	var room: RoomDef = ContentDB.get_room(room_id)
	if room == null:
		_complete()
		return

	if not from_room.is_empty():
		EventBus.publish(Events.ROOM_EXITED, {"room_id": from_room})
	_fade(1.0)
	await _fade_finished()

	_free_current_view()
	_build_view(room)

	_fade(0.0)
	await _fade_finished()

	(
		EventBus
		. publish(
			Events.ROOM_ENTERED,
			{
				"room_id": room_id,
				"entry_id": entry_id,
				"first_time": bool(op.get("first_time", false)),
			}
		)
	)
	_complete()


func _build_view(room: RoomDef) -> void:
	current_view = _room_scene.instantiate()
	# The room canvas is authored at 1920×1080 but is drawn above the bottom bar
	# (18.1), so it is fitted into the room viewport. Every authored coordinate
	# stays visible, and screen→room picking inverts this same transform.
	current_view.scale = Vector2.ONE * UiTheme.room_scale()
	current_view.position = UiTheme.room_offset()
	if _container != null:
		_container.add_child(current_view)
	current_view.build(room)
	AudioService.set_room_audio(room.music_id, room.ambient_id)
	room_built.emit(room.id)


func _free_current_view() -> void:
	if current_view == null:
		return
	current_view.queue_free()
	current_view = null


func _fade(alpha: float) -> void:
	if _fade_rect == null:
		return
	var tween: Tween = create_tween()
	tween.tween_property(_fade_rect, "color:a", alpha, FADE_SEC)


func _fade_finished() -> void:
	if _fade_rect == null:
		return
	await get_tree().create_timer(FADE_SEC).timeout


# --- Actor ops --------------------------------------------------------------


## Pathfinds like a player walk. Offscreen actors are refused and logged: moving
## an actor outside the rendered room is expressed as `move_entity` (12.3).
func _move_actor(op: Dictionary, blocking: bool, skipping: bool) -> bool:
	var actor_id: String = String(op.get("actor_id", ""))
	var view: ActorView = _find_view(actor_id)
	if view == null or view.walker == null:
		Log.runtime_warning("SceneManager", "move_actor: '%s' is not in this room" % actor_id)
		return false
	var target: Vector2 = (
		current_view.get_marker(String(op["marker_id"]))
		if op.has("marker_id")
		else ContentUtils.as_vector2(op.get("position"))
	)
	if skipping or not blocking:
		view.walker.snap_to(target)
		return false
	_pending_completion = true
	view.walker.arrived.connect(_complete, CONNECT_ONE_SHOT)
	view.walker.walk_to(target)
	return true


func _face_actor(op: Dictionary) -> void:
	var view: ActorView = _find_view(String(op.get("actor_id", "")))
	if view == null:
		return
	if op.has("direction"):
		view.set_facing(String(op["direction"]))
		return
	var target_view: ActorView = _find_view(String(op.get("target_id", "")))
	if target_view != null:
		view.face_point(target_view.position)


## Animation playback is a presentation concern: the view shows the named
## animation for a beat and falls back to its state pose (12.2). A skipped
## sequence draws nothing but still honours the blocking contract.
func _play_anim(op: Dictionary, blocking: bool, skipping: bool) -> bool:
	var view: ActorView = _find_view(String(op.get("entity_id", "")))
	if view != null and not skipping:
		view.play_action(String(op.get("anim", "")), ANIM_SEC)
	if not blocking or skipping:
		return false
	_pending_completion = true
	_wait_seconds(ANIM_SEC)
	return true


func _wait(op: Dictionary, blocking: bool, skipping: bool) -> bool:
	if not blocking or skipping:
		return false
	_pending_completion = true
	_wait_seconds(float(op.get("seconds", 0.0)))
	return true


func _wait_seconds(seconds: float) -> void:
	await get_tree().create_timer(maxf(seconds, 0.01)).timeout
	_complete()


func _find_view(entity_id: String) -> ActorView:
	if current_view == null:
		return null
	return current_view.get_entity_view(entity_id)


func _complete() -> void:
	if not _pending_completion:
		return
	_pending_completion = false
	GameStateService.interpreter.complete_blocking()
