class_name StateOps
extends RefCounted

## The state-mutating half of the effect catalog (Section 8.3, "State ops").
##
## Every function here performs one write on `GameState` and publishes the
## matching event, which is what lets quests, puzzles, triggers and presentation
## react without polling.


static func set_flag(ctx: EffectContext, effect: Dictionary) -> void:
	var name: String = String(effect["name"])
	var old: Variant = ctx.state.get_flag(name, null)
	var value: Variant = effect["value"]
	ctx.state.set_flag(name, value)
	ctx.publish(Events.FLAG_CHANGED, {"name": name, "old": old, "new": value})


static func inc_flag(ctx: EffectContext, effect: Dictionary) -> void:
	var name: String = String(effect["name"])
	var old: Variant = ctx.state.get_flag(name, 0)
	var by: float = float(effect.get("by", 1))
	var value: Variant = _to_number(old) + by
	if is_equal_approx(value, roundf(value)):
		value = int(value)
	ctx.state.set_flag(name, value)
	ctx.publish(Events.FLAG_CHANGED, {"name": name, "old": old, "new": value})


static func set_entity_state(ctx: EffectContext, effect: Dictionary) -> void:
	var entity_id: String = String(effect["entity_id"])
	var entity: EntityDef = ctx.corpus.get_entity(entity_id)
	if entity == null:
		ctx.warn("set_entity_state: unknown entity '%s'" % entity_id)
		return
	var new_state: String = String(effect["state"])
	if entity.get_state(new_state) == null:
		ctx.warn("set_entity_state: '%s' has no state '%s'" % [entity_id, new_state])
		return
	var old_state: String = ctx.queries.get_entity_state(entity_id)
	if old_state == new_state:
		return

	# The exiting state's hooks run first, then the entering state's (6.4).
	var old_def: StateDef = entity.get_state(old_state)
	if old_def != null and not old_def.on_exit_effects.is_empty():
		ctx.enqueue(old_def.on_exit_effects, "%s.%s.on_exit" % [entity_id, old_state])
	ctx.state.set_entity_state(entity_id, new_state)
	ctx.publish(
		Events.ENTITY_STATE_CHANGED, {"entity_id": entity_id, "old": old_state, "new": new_state}
	)
	var new_def: StateDef = entity.get_state(new_state)
	if new_def != null and not new_def.on_enter_effects.is_empty():
		ctx.enqueue(new_def.on_enter_effects, "%s.%s.on_enter" % [entity_id, new_state])


static func set_entity_var(ctx: EffectContext, effect: Dictionary) -> void:
	var entity_id: String = String(effect["entity_id"])
	var key: String = String(effect["key"])
	var old: Variant = ctx.queries.get_entity_var(entity_id, key, null)
	ctx.state.set_entity_var(entity_id, key, effect["value"])
	ctx.publish(
		Events.ENTITY_VAR_CHANGED,
		{"entity_id": entity_id, "key": key, "old": old, "new": effect["value"]}
	)


static func inc_entity_var(ctx: EffectContext, effect: Dictionary) -> void:
	var entity_id: String = String(effect["entity_id"])
	var key: String = String(effect["key"])
	var old: Variant = ctx.queries.get_entity_var(entity_id, key, 0)
	var value: Variant = _to_number(old) + float(effect.get("by", 1))
	if is_equal_approx(value, roundf(value)):
		value = int(value)
	ctx.state.set_entity_var(entity_id, key, value)
	ctx.publish(
		Events.ENTITY_VAR_CHANGED, {"entity_id": entity_id, "key": key, "old": old, "new": value}
	)


static func move_entity(ctx: EffectContext, effect: Dictionary) -> void:
	var entity_id: String = String(effect["entity_id"])
	var from_room: String = ctx.queries.get_entity_room(entity_id)
	var to_room: Variant = effect["room_id"]
	ctx.state.set_entity_room(entity_id, to_room)
	if effect.has("position"):
		ctx.state.set_entity_position(entity_id, ContentUtils.as_vector2(effect["position"]))
	if effect.has("facing"):
		ctx.state.set_entity_facing(entity_id, String(effect["facing"]))
	(
		ctx
		. publish(
			Events.ENTITY_MOVED,
			{
				"entity_id": entity_id,
				"from_room": from_room,
				"to_room": "" if to_room == null else String(to_room),
			}
		)
	)


static func add_item(ctx: EffectContext, effect: Dictionary) -> void:
	var item_id: String = String(effect["item_id"])
	if ctx.state.has_item(item_id):
		ctx.warn("add_item: '%s' is already in the inventory" % item_id)
		return
	ctx.state.add_item(item_id)
	ctx.publish(
		Events.ITEM_ADDED,
		{"item_id": item_id, "source": String(effect.get("source", Statuses.SOURCE_WORLD))}
	)


static func remove_item(ctx: EffectContext, effect: Dictionary) -> void:
	var item_id: String = String(effect["item_id"])
	if not ctx.state.has_item(item_id):
		ctx.warn("remove_item: '%s' is not in the inventory" % item_id)
		return
	ctx.state.remove_item(item_id)
	ctx.publish(
		Events.ITEM_REMOVED,
		{"item_id": item_id, "reason": String(effect.get("reason", Statuses.REASON_SCRIPT))}
	)


static func _to_number(value: Variant) -> float:
	if value is bool:
		return 1.0 if value else 0.0
	if value is int or value is float:
		return float(value)
	return 0.0
