class_name InteractionResolver
extends RefCounted

## Turns an intent — (verb, target, optional item) — into the effect list that
## answers it (Section 11.4).
##
## The resolver is pure: it reads state and content and returns a decision. The
## guarantee it upholds is Pillar 1: **every** intent produces a non-empty
## response, because the global default responses sit under everything else.

var queries: StateQueries = null
var corpus: Corpus = null


func _init(state_queries: StateQueries, content: Corpus) -> void:
	queries = state_queries
	corpus = content


## Resolves `verb` on `target_id`, optionally with `item_id` in hand.
func resolve(verb: String, target_id: String, item_id: String = "") -> InteractionResult:
	var counter: int = queries.get_attempts(target_id, verb)
	var result: InteractionResult = _resolve_rule(verb, target_id, item_id)
	result.variant_counter = counter
	return result


## Resolves an inventory combine intent (Section 13.2). Combine rules are
## registered on one item of the pair, so both orders are checked.
func resolve_combine(item_a: String, item_b: String) -> InteractionResult:
	for pair: Array in [[item_a, item_b], [item_b, item_a]]:
		var first: ItemDef = corpus.get_item(pair[0])
		if first == null or not first.combine.has(pair[1]):
			continue
		var entry: Dictionary = first.combine[pair[1]]
		var effects: Array = [
			{"op": Ops.REMOVE_ITEM, "item_id": pair[0], "reason": Statuses.REASON_COMBINED},
			{"op": Ops.REMOVE_ITEM, "item_id": pair[1], "reason": Statuses.REASON_COMBINED},
			{
				"op": Ops.ADD_ITEM,
				"item_id": String(entry.get("result", "")),
				"source": Statuses.SOURCE_COMBINE,
			},
		]
		effects.append_array(ContentUtils.as_array(entry.get("effects")))
		return InteractionResult.make(effects, "combine")
	return _default_result(Verbs.USE)


## Resolves clicking an exit (Section 10.2): a transition when its conditions
## pass, its blocked feedback otherwise.
func resolve_exit(exit_id: String) -> InteractionResult:
	var exit_def: ExitDef = corpus.exits.get(exit_id, null)
	if exit_def == null:
		return _default_result(Verbs.USE)
	var evaluator := ConditionEvaluator.new(queries)
	var result: InteractionResult = null
	if evaluator.evaluate_list(exit_def.conditions):
		result = (
			InteractionResult
			. make(
				[
					{
						"op": Ops.CHANGE_ROOM,
						"room_id": exit_def.target_room,
						"entry_id": exit_def.target_entry,
					}
				],
				"exit"
			)
		)
	elif not exit_def.blocked_text_key.is_empty():
		result = InteractionResult.make(
			[_say(exit_def.blocked_text_key, "", "")], "exit_blocked", true
		)
	else:
		result = _default_result(Verbs.DEFAULT_BLOCKED)
		result.blocked = true
	result.exit_id = exit_id
	return result


## The response used when the player character cannot reach a target (11.4.2).
func unreachable_response() -> InteractionResult:
	return _default_result(Verbs.DEFAULT_UNREACHABLE)


# --- Resolution chain -------------------------------------------------------


func _resolve_rule(verb: String, target_id: String, item_id: String) -> InteractionResult:
	if corpus.exits.has(target_id):
		return resolve_exit(target_id)

	var rule_lookup: Dictionary = _find_rule(verb, target_id, item_id)
	if not rule_lookup.is_empty():
		return _apply_rule(rule_lookup["rule"], String(rule_lookup["source"]), verb)

	# Items in the inventory answer look/use/drop from their own definition.
	if corpus.items.has(target_id) and item_id.is_empty():
		var item_result: InteractionResult = _resolve_item_verb(verb, corpus.items[target_id])
		if item_result != null:
			return item_result

	# `look` falls back to the current state's examine line before the global
	# default: examining things is always productive (Pillar 3).
	if verb == Verbs.LOOK and item_id.is_empty():
		var examine_key: String = queries.get_examine_key(target_id)
		if not examine_key.is_empty():
			return InteractionResult.make(
				[_say(examine_key, "", Statuses.VARIANTS_SEQUENCE)], "examine_key"
			)

	return _default_result(verb)


## Walks the four authored layers of Section 11.4.3 in order.
func _find_rule(verb: String, target_id: String, item_id: String) -> Dictionary:
	var lookup_verb: String = Verbs.USE_ITEM if not item_id.is_empty() else verb
	var entity: EntityDef = corpus.get_entity(target_id)

	if entity != null:
		var state_id: String = queries.get_entity_state(target_id)
		var candidate: InteractionRule = _pick(
			entity.get_interaction_set(state_id), lookup_verb, item_id
		)
		if candidate != null:
			return {"rule": candidate, "source": "state_set"}
		candidate = _pick(entity.get_fallback_set(), lookup_verb, item_id)
		if candidate != null:
			return {"rule": candidate, "source": "fallback_set"}

	var hotspot: HotspotDef = corpus.get_hotspot(target_id)
	if hotspot != null:
		var hotspot_rule: InteractionRule = _pick(hotspot.interactions, lookup_verb, item_id)
		if hotspot_rule != null:
			return {"rule": hotspot_rule, "source": "hotspot"}

	if not item_id.is_empty():
		var item: ItemDef = corpus.get_item(item_id)
		if item != null and item.use_on.has(target_id):
			return {"rule": item.use_on[target_id] as InteractionRule, "source": "item_use_on"}

	if entity != null:
		var capability_rule: InteractionRule = _pick(
			entity.interactions.get(CapabilityExpander.CAPABILITY_SET, {}), lookup_verb, item_id
		)
		if capability_rule != null:
			return {"rule": capability_rule, "source": "capability"}

	return {}


## Picks a rule out of a verb map, descending into `use_item` when an item is
## involved.
func _pick(verb_map: Dictionary, verb: String, item_id: String) -> InteractionRule:
	if not verb_map.has(verb):
		return null
	var rule: InteractionRule = verb_map[verb]
	if verb != Verbs.USE_ITEM:
		return rule
	return rule.use_item.get(item_id, null)


## Runs a rule's conditions and returns its effects or its blocked branch.
func _apply_rule(rule: InteractionRule, source: String, _verb: String) -> InteractionResult:
	var evaluator := ConditionEvaluator.new(queries)
	if evaluator.evaluate_list(rule.conditions):
		var result: InteractionResult = InteractionResult.make(rule.effects, source)
		result.pc_anim = rule.pc_anim
		return result
	if rule.has_blocked:
		return InteractionResult.make(rule.blocked_effects, source + "_blocked", true)
	var fallback: InteractionResult = _default_result(Verbs.DEFAULT_BLOCKED)
	fallback.blocked = true
	return fallback


## `look` / `use` / `drop` applied to an inventory item (11.2 form 4).
func _resolve_item_verb(verb: String, item: ItemDef) -> InteractionResult:
	match verb:
		Verbs.LOOK:
			return InteractionResult.make(
				[_say(item.examine_key, "", Statuses.VARIANTS_SEQUENCE)], "item_examine"
			)
		Verbs.USE:
			if item.use_alone != null:
				return _apply_rule(item.use_alone, "item_use_alone", verb)
		Verbs.DROP:
			if not item.droppable:
				return null
			var effects: Array = [
				{"op": Ops.REMOVE_ITEM, "item_id": item.id, "reason": Statuses.REASON_DROPPED}
			]
			if not item.world_object.is_empty():
				(
					effects
					. append(
						{
							"op": Ops.MOVE_ENTITY,
							"entity_id": item.world_object,
							"room_id": queries.get_current_room(),
							"position": _player_position_array(),
						}
					)
				)
				var world: EntityDef = corpus.get_entity(item.world_object)
				if world != null and world.states.has(world.initial_state):
					(
						effects
						. append(
							{
								"op": Ops.SET_ENTITY_STATE,
								"entity_id": item.world_object,
								"state": world.initial_state,
							}
						)
					)
			return InteractionResult.make(effects, "item_drop")
	return null


## The Pillar 1 floor: a characterful line for any verb, always available.
func _default_result(key: String) -> InteractionResult:
	var response: DefaultResponseDef = corpus.get_default_response(key)
	if response == null:
		return InteractionResult.make([], "default_missing")
	return InteractionResult.make(
		[_say(response.text_key, response.speaker_id, response.variants)], "default"
	)


func _say(text_key: String, speaker_id: String, variants: String) -> Dictionary:
	var effect: Dictionary = {
		"op": Ops.SAY_LINE,
		"speaker_id": speaker_id if not speaker_id.is_empty() else corpus.config.player_actor_id,
		"text_key": text_key,
	}
	if not variants.is_empty():
		effect["variants"] = variants
	return effect


func _player_position_array() -> Array:
	var position: Vector2 = queries.get_entity_position(corpus.config.player_actor_id)
	return [position.x, position.y]
