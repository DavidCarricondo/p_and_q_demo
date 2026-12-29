class_name ActorView
extends Node2D

## Renders one entity — object or actor — inside a room (Section 10.3).
##
## The view owns no gameplay state: it reads the entity's current state from
## `GameStateService` and reacts to `entity_state_changed`. Position is authored
## at the entity's feet, which is also what depth scaling and Y-sorting use.

const PLACEHOLDER_OBJECT_SIZE: Vector2i = Vector2i(256, 256)
const PLACEHOLDER_ACTOR_SIZE: Vector2i = Vector2i(256, 512)

var entity_id: String = ""
var is_actor: bool = false
var walker: Walker = null

var _definition: EntityDef = null
var _room: RoomDef = null
var _facing: String = Statuses.FACING_RIGHT
var _sprite: Sprite2D = null
var _state_subscription: Callable = Callable()
## Animation slot covering the state pose while it lasts — "walk" while the
## walker runs, "talk" while a line is on screen, a `play_anim` name for a beat
## (12.2, 11.5). Empty means the entity shows its state's own pose.
var _action: String = ""
## Seconds left of a timed action; 0 while a held action or no action runs.
var _action_seconds_left: float = 0.0


## Only timed actions need a frame: the countdown that returns the entity to its
## state pose. Held actions are cleared by whoever set them.
func _process(delta: float) -> void:
	_action_seconds_left -= delta
	if _action_seconds_left <= 0.0:
		set_action("")


func _exit_tree() -> void:
	if _state_subscription.is_valid():
		EventBus.unsubscribe(Events.ENTITY_STATE_CHANGED, _state_subscription)


## Builds the view for `id` inside `room`.
func setup(id: String, room: RoomDef) -> void:
	entity_id = id
	_room = room
	_definition = ContentDB.get_entity(id)
	is_actor = _definition is ActorDef
	_sprite = %Sprite
	set_process(false)
	if is_actor:
		walker = Walker.new()
		walker.setup(self, _definition as ActorDef, room)
		add_child(walker)
	_facing = GameStateService.state.get_entity_facing(id, _default_facing())
	refresh_texture()
	apply_depth_scale()
	_state_subscription = EventBus.subscribe_filtered(
		Events.ENTITY_STATE_CHANGED,
		{"entity_id": id},
		func(_p: Dictionary) -> void: refresh_texture()
	)


## Holds `slot` until it is cleared with an empty string — walking and talking
## last exactly as long as the thing that caused them.
func set_action(slot: String) -> void:
	_action_seconds_left = 0.0
	set_process(false)
	if slot == _action:
		return
	_action = slot
	refresh_texture()


## Shows `anim` for `seconds` and then falls back to the state pose: the
## `play_anim` op and the implicit interact reach of 11.5.
func play_action(anim: String, seconds: float) -> void:
	set_action(anim)
	if anim.is_empty():
		return
	_action_seconds_left = maxf(seconds, 0.01)
	set_process(true)


## Reloads the sprite for what the entity is doing right now.
func refresh_texture() -> void:
	if _definition == null:
		return
	var sprite_name: String = _current_sprite_name()
	var path: String = AssetPaths.entity_sprite(entity_id, sprite_name)
	if ResourceLoader.exists(path):
		_sprite.texture = load(path)
	else:
		_sprite.texture = PlaceholderArt.entity_texture(entity_id, _placeholder_size(), sprite_name)
	# Anchor at the feet: sprites grow upward from the authored position.
	_sprite.position = Vector2(-_sprite.texture.get_width() * 0.5, -_sprite.texture.get_height())
	_sprite.flip_h = is_actor and (_definition as ActorDef).is_mirrored_for(_facing)


## Depth scaling from the room's band (Section 10.4).
func apply_depth_scale() -> void:
	if _room == null:
		return
	var factor: float = _room.scale_at(position.y)
	scale = Vector2(factor, factor)


func set_facing(facing: String) -> void:
	if facing == _facing:
		return
	_facing = facing
	GameStateService.state.set_entity_facing(entity_id, facing)
	refresh_texture()


## Walks to `point` through the walker, if this view has one (12.1).
func walk_to(point: Vector2) -> void:
	if walker != null:
		walker.walk_to(point)


## Places the actor immediately, as an entry point or a skipped sequence does.
func place_at(point: Vector2, facing: String = "") -> void:
	if walker != null:
		walker.snap_to(point)
	else:
		position = point
		apply_depth_scale()
	if not facing.is_empty():
		set_facing(facing)


func get_facing() -> String:
	return _facing


## Turns towards a point in room coordinates.
func face_point(point: Vector2) -> void:
	var delta: Vector2 = point - position
	if absf(delta.x) >= absf(delta.y):
		set_facing(Statuses.FACING_RIGHT if delta.x > 0.0 else Statuses.FACING_LEFT)
	else:
		set_facing(Statuses.FACING_DOWN if delta.y > 0.0 else Statuses.FACING_UP)


## Screen-space rectangle used for hotspot picking (11.4.1).
func get_pick_rect() -> Rect2:
	if _sprite == null or _sprite.texture == null:
		return Rect2(position, Vector2.ZERO)
	var size: Vector2 = _sprite.texture.get_size() * scale
	return Rect2(position - Vector2(size.x * 0.5, size.y), size)


## The sprite to draw right now: the running action when there is one, the
## current state's pose otherwise — both resolved through the actor's animation
## table, so each facing can name its own drawing (12.2).
func _current_sprite_name() -> String:
	var state: StateDef = _definition.get_state(GameStateService.get_entity_state(entity_id))
	var state_sprite: String = ""
	if state != null:
		state_sprite = state.sprite if state.sprite != "" else state.sprite_anim
	var actor: ActorDef = _definition as ActorDef
	if actor == null:
		return state_sprite
	if not _action.is_empty():
		var action_sprite: String = actor.get_animation(_action, _facing)
		# A `play_anim` op may also name a sprite the table does not declare.
		return action_sprite if action_sprite != "" else _action
	# The state names the idle pose. Looking that name up as a slot is what lets
	# an actor with no special pose still turn — `idle` becomes `idle_up` — while
	# a state that names a pose of its own (`idle_arms_crossed`) keeps it.
	var posed: String = actor.get_animation(
		state_sprite if not state_sprite.is_empty() else Statuses.ANIM_IDLE, _facing
	)
	return posed if not posed.is_empty() else state_sprite


func _default_facing() -> String:
	if _definition is ActorDef and not (_definition as ActorDef).facings.is_empty():
		return (_definition as ActorDef).facings[0]
	return Statuses.FACING_RIGHT


func _placeholder_size() -> Vector2i:
	return PLACEHOLDER_ACTOR_SIZE if is_actor else PLACEHOLDER_OBJECT_SIZE
