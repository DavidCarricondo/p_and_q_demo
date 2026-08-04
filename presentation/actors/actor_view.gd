class_name ActorView
extends Node2D

## Renders one entity — object or actor — inside a room (Section 10.3).
##
## The view owns no gameplay state: it reads the entity's current state from
## `GameStateService` and reacts to `entity_state_changed`. Position is authored
## at the entity's feet, which is also what depth scaling and Y-sorting use.

const PLACEHOLDER_OBJECT_SIZE: Vector2i = Vector2i(128, 128)
const PLACEHOLDER_ACTOR_SIZE: Vector2i = Vector2i(128, 256)

var entity_id: String = ""
var is_actor: bool = false
var walker: Walker = null

var _definition: EntityDef = null
var _room: RoomDef = null
var _facing: String = Statuses.FACING_RIGHT
var _sprite: Sprite2D = null
var _state_subscription: Callable = Callable()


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


## Reloads the sprite for the entity's current state.
func refresh_texture() -> void:
	if _definition == null:
		return
	var state_id: String = GameStateService.get_entity_state(entity_id)
	var state: StateDef = _definition.get_state(state_id)
	var sprite_name: String = ""
	if state != null:
		sprite_name = state.sprite if state.sprite != "" else state.sprite_anim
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


func _default_facing() -> String:
	if _definition is ActorDef and not (_definition as ActorDef).facings.is_empty():
		return (_definition as ActorDef).facings[0]
	return Statuses.FACING_RIGHT


func _placeholder_size() -> Vector2i:
	return PLACEHOLDER_ACTOR_SIZE if is_actor else PLACEHOLDER_OBJECT_SIZE
