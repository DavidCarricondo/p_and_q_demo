class_name CapabilityExpander
extends RefCounted

## Expands capability blocks into ordinary interaction rules at load time
## (Section 6.5), so the `InteractionResolver` sees one uniform rule model.
##
## Expanded rules live in their own synthetic set, consulted after the entity's
## authored sets — hand-authored rules therefore always win (11.4.3d).

const CAPABILITY_SET: String = "__capabilities__"


## Expands every entity in the corpus.
static func expand_all(corpus: Corpus, report: ValidationReport) -> void:
	for object_id: String in corpus.objects.keys():
		_expand_entity(corpus.objects[object_id], corpus, report)
	for actor_id: String in corpus.actors.keys():
		_expand_actor(corpus.actors[actor_id], corpus, report)


static func _expand_entity(entity: EntityDef, corpus: Corpus, report: ValidationReport) -> void:
	var rules: Dictionary = {}
	for capability: String in entity.capabilities.keys():
		var block: Dictionary = entity.capabilities[capability]
		match capability:
			"portable":
				_expand_portable(entity, block, rules)
			"openable":
				_expand_openable(entity, block, rules, report)
			"pushable":
				_expand_pushable(entity, corpus, rules)
			"container":
				_expand_container(entity, block, rules)
			"talkable":
				_expand_talkable(entity, block, rules)
	if not rules.is_empty():
		entity.interactions[CAPABILITY_SET] = rules


static func _expand_actor(actor: ActorDef, corpus: Corpus, report: ValidationReport) -> void:
	_expand_entity(actor, corpus, report)
	if actor.kind != "npc" or actor.dialogues.is_empty():
		return
	var rules: Dictionary = actor.interactions.get(CAPABILITY_SET, {})
	if not rules.has(Verbs.TALK):
		rules[Verbs.TALK] = InteractionRule.from_effects(
			_dialogue_binding_effects(actor.dialogues, 0), "%s.talk" % actor.id
		)
	actor.interactions[CAPABILITY_SET] = rules


## Turns the ordered dialogue bindings of an NPC into a nested `if` chain, so
## "first passing binding wins" (15.2) needs no resolver special case.
static func _dialogue_binding_effects(bindings: Array, index: int) -> Array:
	if index >= bindings.size():
		return []
	var binding: Dictionary = bindings[index]
	var start: Array = [
		{"op": Ops.START_DIALOGUE, "dialogue_id": String(binding.get("dialogue_id", ""))}
	]
	var conditions: Array = ContentUtils.as_condition_list(binding.get("conditions"))
	if conditions.is_empty():
		return start
	return [
		{
			"op": Ops.IF,
			"condition": {"all": conditions},
			"then": start,
			"else": _dialogue_binding_effects(bindings, index + 1),
		}
	]


## `pick_up` grants the item twin and hides the world object (6.5).
static func _expand_portable(entity: EntityDef, block: Dictionary, rules: Dictionary) -> void:
	var item_id: String = String(block.get("grants_item_id", ""))
	var effects: Array = [{"op": Ops.ADD_ITEM, "item_id": item_id}]
	if entity.states.has("taken"):
		effects.append({"op": Ops.SET_ENTITY_STATE, "entity_id": entity.id, "state": "taken"})
	else:
		effects.append({"op": Ops.MOVE_ENTITY, "entity_id": entity.id, "room_id": null})
	rules[Verbs.PICK_UP] = InteractionRule.from_effects(
		effects, "%s.capability.portable" % entity.id
	)


## `open`/`close` toggle the `closed`/`open` states; a locked object gates
## `open` behind its `unlocked_by` item or flag.
static func _expand_openable(
	entity: EntityDef, block: Dictionary, rules: Dictionary, report: ValidationReport
) -> void:
	if not (entity.states.has("open") and entity.states.has("closed")):
		report.error(
			"objects/%s" % entity.id,
			"the 'openable' capability requires both 'open' and 'closed' states"
		)
		return
	var open_rule := InteractionRule.from_effects(
		[{"op": Ops.SET_ENTITY_STATE, "entity_id": entity.id, "state": "open"}],
		"%s.capability.openable" % entity.id
	)
	if bool(block.get("starts_locked", false)):
		var unlocked_by: String = String(block.get("unlocked_by", ""))
		if unlocked_by.begins_with(Statuses.PREFIX_ITEM):
			open_rule.conditions = [{"has_item": unlocked_by}]
		elif not unlocked_by.is_empty():
			open_rule.conditions = [{"flag": unlocked_by, "is": true}]
	rules[Verbs.OPEN] = open_rule
	rules[Verbs.CLOSE] = InteractionRule.from_effects(
		[{"op": Ops.SET_ENTITY_STATE, "entity_id": entity.id, "state": "closed"}],
		"%s.capability.openable" % entity.id
	)


## `push`/`pull` play a strain animation and land on the global flavour line —
## a comedic refusal by default, honouring Pillar 1.
static func _expand_pushable(entity: EntityDef, corpus: Corpus, rules: Dictionary) -> void:
	for verb: String in [Verbs.PUSH, Verbs.PULL]:
		var response: DefaultResponseDef = corpus.get_default_response(verb)
		if response == null:
			continue
		rules[verb] = (
			InteractionRule
			. from_effects(
				[
					{
						"op": Ops.PLAY_ANIM,
						"entity_id": "pc_player",
						"anim": "interact",
						"wait": true
					},
					{
						"op": Ops.SAY_LINE,
						"speaker_id": "pc_player",
						"text_key": response.text_key,
						"variants": response.variants,
					},
				],
				"%s.capability.pushable" % entity.id
			)
		)


## `open` reveals the contained items (future-ready; unused by the demo).
static func _expand_container(entity: EntityDef, block: Dictionary, rules: Dictionary) -> void:
	var effects: Array = []
	for item_id: Variant in ContentUtils.as_array(block.get("items")):
		effects.append({"op": Ops.ADD_ITEM, "item_id": String(item_id)})
	if entity.states.has("open"):
		effects.push_front({"op": Ops.SET_ENTITY_STATE, "entity_id": entity.id, "state": "open"})
	if not effects.is_empty():
		rules[Verbs.OPEN] = InteractionRule.from_effects(
			effects, "%s.capability.container" % entity.id
		)


## `talk` on a non-NPC entity starts the declared dialogue (talking to a door is
## a joke opportunity, Section 6.5).
static func _expand_talkable(entity: EntityDef, block: Dictionary, rules: Dictionary) -> void:
	var dialogue_id: String = String(block.get("dialogue_id", ""))
	if dialogue_id.is_empty():
		return
	rules[Verbs.TALK] = InteractionRule.from_effects(
		[{"op": Ops.START_DIALOGUE, "dialogue_id": dialogue_id}],
		"%s.capability.talkable" % entity.id
	)
