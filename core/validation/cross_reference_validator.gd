class_name CrossReferenceValidator
extends RefCounted

## The whole-corpus pass of Section 9.4: every ID resolves, every `*_key` exists
## in the Spanish table, quest stages and puzzle steps exist, and the
## Section 9.4.6 lints report content that is technically valid but suspicious.


static func validate(
	report: ValidationReport, corpus: Corpus, refs: ReferenceCollector
) -> void:
	_check_id_refs(report, corpus, refs)
	_check_locale_keys(report, corpus, refs)
	_check_quest_stages(report, corpus, refs)
	_check_puzzle_steps(report, corpus, refs)
	_check_dialogue_nodes(report, corpus, refs)
	_check_flags(report, refs)
	_check_combine_registration(report, corpus)
	_check_item_world_twins(report, corpus)
	_check_rule_overlap(report, corpus)
	_check_room_graph(report, corpus)


static func _check_id_refs(
	report: ValidationReport, corpus: Corpus, refs: ReferenceCollector
) -> void:
	for ref: Dictionary in refs.id_refs:
		var id: String = ref["id"]
		var kind: String = ref["kind"]
		var ctx: String = ref["ctx"]
		var exists: bool = false
		match kind:
			ReferenceCollector.KIND_ROOM:
				exists = corpus.rooms.has(id)
			ReferenceCollector.KIND_ENTITY:
				exists = corpus.has_interactable(id)
			ReferenceCollector.KIND_SPEAKER:
				exists = corpus.has_speaker(id)
			ReferenceCollector.KIND_ACTOR:
				exists = corpus.actors.has(id)
			ReferenceCollector.KIND_OBJECT:
				exists = corpus.objects.has(id)
			ReferenceCollector.KIND_ITEM:
				exists = corpus.items.has(id)
			ReferenceCollector.KIND_DIALOGUE:
				exists = corpus.dialogues.has(id)
			ReferenceCollector.KIND_QUEST:
				exists = corpus.quests.has(id)
			ReferenceCollector.KIND_PUZZLE:
				exists = corpus.puzzles.has(id)
			ReferenceCollector.KIND_TRIGGER:
				exists = corpus.triggers.has(id)
			ReferenceCollector.KIND_SEQUENCE:
				exists = corpus.sequences.has(id)
			ReferenceCollector.KIND_SOUND:
				exists = corpus.sounds.has(id)
			ReferenceCollector.KIND_MARKER:
				exists = corpus.markers.has(id)
		if not exists:
			report.error(ctx, "unknown %s id '%s'" % [kind, id])


static func _check_locale_keys(
	report: ValidationReport, corpus: Corpus, refs: ReferenceCollector
) -> void:
	for ref: Dictionary in refs.key_refs:
		var key: String = ref["key"]
		var ctx: String = ref["ctx"]
		var variants: String = String(ref.get("variants", ""))
		var plain: bool = corpus.locale_keys.has(key)
		var numbered: bool = corpus.locale_keys.has("%s.1" % key)
		if variants.is_empty():
			# A key used without variants must exist plainly; existing only in
			# numbered form is a validation error (Section 20.2).
			if not plain:
				if numbered:
					report.error(ctx, "key '%s' exists only in numbered form" % key)
				else:
					report.error(ctx, "missing localization key '%s'" % key)
		else:
			if not numbered and not plain:
				report.error(ctx, "missing localization key '%s' (or '%s.1')" % [key, key])


static func _check_quest_stages(
	report: ValidationReport, corpus: Corpus, refs: ReferenceCollector
) -> void:
	for ref: Dictionary in refs.quest_stage_refs:
		var quest: QuestDef = corpus.get_quest(ref["quest_id"])
		if quest == null:
			continue
		if quest.get_stage(ref["stage"]) == null:
			report.error(
				ref["ctx"], "quest '%s' has no stage '%s'" % [quest.id, ref["stage"]]
			)


static func _check_puzzle_steps(
	report: ValidationReport, corpus: Corpus, refs: ReferenceCollector
) -> void:
	for ref: Dictionary in refs.puzzle_step_refs:
		var puzzle: PuzzleDef = corpus.get_puzzle(ref["puzzle_id"])
		if puzzle == null:
			continue
		if puzzle.get_step(ref["step_id"]) == null:
			report.error(
				ref["ctx"], "puzzle '%s' has no step '%s'" % [puzzle.id, ref["step_id"]]
			)


static func _check_dialogue_nodes(
	report: ValidationReport, corpus: Corpus, refs: ReferenceCollector
) -> void:
	for ref: Dictionary in refs.dialogue_node_refs:
		var dialogue: DialogueDef = corpus.get_dialogue(ref["dialogue_id"])
		if dialogue == null:
			continue
		if dialogue.get_node(ref["node_id"]) == null:
			report.error(
				ref["ctx"], "dialogue '%s' has no node '%s'" % [dialogue.id, ref["node_id"]]
			)


## Lint 9.4.6: a flag that is read by a condition but never written by any
## effect is almost always a typo.
static func _check_flags(report: ValidationReport, refs: ReferenceCollector) -> void:
	var written: Dictionary = {}
	for ref: Dictionary in refs.flag_writes:
		written[ref["name"]] = true
	var reported: Dictionary = {}
	for ref: Dictionary in refs.flag_reads:
		var name: String = ref["name"]
		if written.has(name) or reported.has(name):
			continue
		reported[name] = true
		report.warn(ref["ctx"], "flag '%s' is read but never written (9.4.6)" % name)


## Combine rules are registered on exactly one item of the pair (13.1 lint).
static func _check_combine_registration(report: ValidationReport, corpus: Corpus) -> void:
	for item_id: String in corpus.items.keys():
		var item: ItemDef = corpus.items[item_id]
		for other_id: String in item.combine.keys():
			var other: ItemDef = corpus.get_item(other_id)
			if other != null and other.combine.has(item_id):
				report.error(
					"items/%s" % item_id,
					"combine with '%s' is registered on both items (13.1)" % other_id
				)


## `portable` objects and their item twins must point at each other.
static func _check_item_world_twins(report: ValidationReport, corpus: Corpus) -> void:
	for object_id: String in corpus.objects.keys():
		var object_def: EntityDef = corpus.objects[object_id]
		if not object_def.capabilities.has("portable"):
			continue
		var grants: String = String(
			(object_def.capabilities["portable"] as Dictionary).get("grants_item_id", "")
		)
		var item: ItemDef = corpus.get_item(grants)
		if item == null:
			continue
		if item.world_object != "" and item.world_object != object_id:
			report.error(
				"objects/%s" % object_id,
				"portable grants '%s', whose world_object is '%s'" % [grants, item.world_object]
			)


## Lint 11.4: a target-side and item-side rule for the same (item, target) pair
## is ambiguous; the target side wins, so the item-side rule is dead content.
static func _check_rule_overlap(report: ValidationReport, corpus: Corpus) -> void:
	for item_id: String in corpus.items.keys():
		var item: ItemDef = corpus.items[item_id]
		for target_id: String in item.use_on.keys():
			var target: EntityDef = corpus.get_entity(target_id)
			if target == null:
				continue
			for set_name: String in target.interactions.keys():
				var verb_map: Dictionary = target.interactions[set_name]
				if not verb_map.has(Verbs.USE_ITEM):
					continue
				var container: InteractionRule = verb_map[Verbs.USE_ITEM]
				if container.use_item.has(item_id):
					report.warn(
						"items/%s" % item_id,
						(
							"use_on '%s' is shadowed by that entity's use_item rule in set '%s'"
							% [target_id, set_name]
						)
					)


## Invariant 30.2.5: every room must be reachable from the starting room.
static func _check_room_graph(report: ValidationReport, corpus: Corpus) -> void:
	if corpus.config == null or corpus.rooms.is_empty():
		return
	var reachable: Dictionary = {}
	var frontier: Array[String] = [corpus.config.starting_room]
	while not frontier.is_empty():
		var room_id: String = frontier.pop_back()
		if reachable.has(room_id) or not corpus.rooms.has(room_id):
			continue
		reachable[room_id] = true
		var room: RoomDef = corpus.rooms[room_id]
		for exit_def: ExitDef in room.exits:
			frontier.append(exit_def.target_room)
		for target_room: String in _rooms_named_by_effects(room, corpus):
			frontier.append(target_room)
	for room_id: String in corpus.rooms.keys():
		if not reachable.has(room_id):
			report.warn(
				"rooms/%s" % room_id,
				"room is not reachable from the starting room by exits or change_room effects"
			)


## Rooms reachable from `room` through `change_room` effects anywhere in the
## corpus — scripted transitions (Section 22.1's door) count as edges too.
static func _rooms_named_by_effects(_room: RoomDef, corpus: Corpus) -> Array[String]:
	var targets: Array[String] = []
	for sequence_id: String in corpus.sequences.keys():
		var sequence: SequenceDef = corpus.sequences[sequence_id]
		_collect_change_rooms(sequence.effects, targets)
	return targets


static func _collect_change_rooms(effects: Array, targets: Array[String]) -> void:
	for effect: Variant in effects:
		if not (effect is Dictionary):
			continue
		var effect_dict: Dictionary = effect
		if String(effect_dict.get("op", "")) == Ops.CHANGE_ROOM:
			targets.append(String(effect_dict.get("room_id", "")))
		for nested: String in ["then", "else"]:
			if effect_dict.has(nested):
				_collect_change_rooms(ContentUtils.as_array(effect_dict[nested]), targets)
		if effect_dict.has("lists"):
			for sub_list: Variant in ContentUtils.as_array(effect_dict["lists"]):
				_collect_change_rooms(ContentUtils.as_array(sub_list), targets)
