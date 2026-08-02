extends GutTest

## Corpus-level tests over the *real* demo content (Sections 9.4, 30.1).
##
## These are the tests that grow with the content: every room, object and line
## added later is swept by the same checks for free.

var corpus: Corpus = null
var report: ValidationReport = null


func before_all() -> void:
	report = ContentDB.load_corpus()
	corpus = ContentDB.corpus


func test_corpus_validates_without_errors_or_lints() -> void:
	assert_eq(report.errors, [] as Array[String], "schema and cross-reference errors")
	assert_eq(report.warnings, [] as Array[String], "Section 9.4.6 lints")


func test_demo_scope_matches_the_specification() -> void:
	assert_eq(corpus.rooms.size(), 3, "Part V defines three rooms")
	assert_eq(corpus.actors.size(), 4, "Dani, Gonzalo, Rufino, Marcos")
	assert_eq(corpus.items.size(), 5, "Section 24.3 item roster")
	assert_eq(corpus.puzzles.size(), 1)
	assert_eq(corpus.quests.size(), 1)


func test_every_room_is_reachable_from_the_start() -> void:
	var start_room: String = corpus.config.starting_room
	var seen: Dictionary = {start_room: true}
	var frontier: Array[String] = [start_room]
	while not frontier.is_empty():
		var room_id: String = frontier.pop_back()
		for exit_def: ExitDef in (corpus.get_room(room_id) as RoomDef).exits:
			if not seen.has(exit_def.target_room):
				seen[exit_def.target_room] = true
				frontier.append(exit_def.target_room)
		# The bar door is opened by a sequence rather than a polygon exit (22.1).
		for sequence_id: String in corpus.sequences.keys():
			for effect: Variant in (corpus.sequences[sequence_id] as SequenceDef).effects:
				var op: Dictionary = effect
				if String(op.get("op", "")) != Ops.CHANGE_ROOM:
					continue
				var target: String = String(op.get("room_id", ""))
				if not seen.has(target):
					seen[target] = true
					frontier.append(target)
	for room_id: String in corpus.rooms.keys():
		assert_true(seen.has(room_id), "room '%s' is unreachable" % room_id)


func test_every_item_is_obtainable() -> void:
	var granted: Dictionary = {}
	for item_id: String in corpus.config.starting_inventory:
		granted[item_id] = true
	_collect_granted_items(granted)
	for item_id: String in corpus.items.keys():
		assert_true(granted.has(item_id), "item '%s' can never be obtained" % item_id)


## Pillar 2: every object and hotspot answers «Mirar» with authored text.
func test_every_interactable_has_a_custom_look_line() -> void:
	for object_id: String in corpus.objects.keys():
		assert_true(
			_has_look_coverage(corpus.objects[object_id]),
			"object '%s' has no look line" % object_id
		)
	for hotspot_id: String in corpus.hotspots.keys():
		var hotspot: HotspotDef = corpus.hotspots[hotspot_id]
		assert_true(
			hotspot.interactions.has(Verbs.LOOK), "hotspot '%s' has no look rule" % hotspot_id
		)


## Pillar 3: every puzzle step names the clues that foreshadow it (16.4).
func test_every_puzzle_step_declares_clues() -> void:
	for puzzle_id: String in corpus.puzzles.keys():
		var puzzle: PuzzleDef = corpus.puzzles[puzzle_id]
		for step_id: String in puzzle.steps.keys():
			var step: PuzzleStepDef = puzzle.steps[step_id]
			assert_false(step.clue_refs.is_empty(), "step '%s.%s'" % [puzzle_id, step_id])
			for clue: String in step.clue_refs:
				assert_true(
					_key_exists(clue),
					"clue '%s' of '%s.%s' has no text" % [clue, puzzle_id, step_id]
				)


## Section 15.2: an NPC can never be talk-dead.
func test_every_npc_has_an_unconditional_dialogue_binding() -> void:
	for actor_id: String in corpus.actors.keys():
		var actor: ActorDef = corpus.actors[actor_id]
		if actor.kind != "npc":
			continue
		assert_false(actor.dialogues.is_empty(), "npc '%s' has no dialogue" % actor_id)
		var last: Dictionary = actor.dialogues[-1]
		assert_true(
			ContentUtils.as_condition_list(last.get("conditions")).is_empty(),
			"npc '%s' has a conditional last dialogue binding" % actor_id
		)


## Section 14.2.4: every menu keeps one always-available option.
func test_every_choice_menu_has_an_unconditional_option() -> void:
	for dialogue_id: String in corpus.dialogues.keys():
		var dialogue: DialogueDef = corpus.dialogues[dialogue_id]
		for node_id: String in dialogue.nodes.keys():
			var node: DialogueNodeDef = dialogue.nodes[node_id]
			if node.type != Statuses.NODE_CHOICE:
				continue
			var has_open_option: bool = false
			for option: DialogueOptionDef in node.options:
				if option.conditions.is_empty() and not option.once:
					has_open_option = true
			assert_true(has_open_option, "menu '%s.%s' can go empty" % [dialogue_id, node_id])


func test_every_dialogue_node_is_reachable_from_its_start() -> void:
	for dialogue_id: String in corpus.dialogues.keys():
		var dialogue: DialogueDef = corpus.dialogues[dialogue_id]
		var seen: Dictionary = {}
		var frontier: Array[String] = []
		if not dialogue.start_node.is_empty():
			frontier.append(dialogue.start_node)
		for start_case: Dictionary in dialogue.start_cases:
			frontier.append(String(start_case.get("node", "")))
		while not frontier.is_empty():
			var node_id: String = frontier.pop_back()
			if node_id.is_empty() or node_id == Statuses.NODE_END or seen.has(node_id):
				continue
			seen[node_id] = true
			var node: DialogueNodeDef = dialogue.get_node(node_id)
			if node == null:
				continue
			frontier.append(node.next)
			for option: DialogueOptionDef in node.options:
				frontier.append(option.next)
			for case_data: Dictionary in node.cases:
				frontier.append(String(case_data.get("next", "")))
		for node_id: String in dialogue.nodes.keys():
			assert_true(seen.has(node_id), "node '%s.%s' is unreachable" % [dialogue_id, node_id])


## Section 20.4: subtitle and option lines stay inside the layout budgets.
func test_spanish_text_respects_the_length_budgets() -> void:
	var over_budget: Array[String] = []
	for key: String in corpus.locale_keys.keys():
		var text: String = String(corpus.locale_keys[key])
		var budget: int = 90
		if key.begins_with("ui.toast."):
			budget = 40
		elif key.contains(".opt_"):
			budget = 60
		if text.length() > budget:
			over_budget.append("%s (%d > %d)" % [key, text.length(), budget])
	assert_eq(over_budget, [] as Array[String])


func test_every_locale_row_is_used_by_the_corpus() -> void:
	var loc_report: ValidationReport = ContentDB.report_unused_keys()
	assert_eq(loc_report.warnings, [] as Array[String], "orphan rows in es.csv")


func test_all_content_ids_are_english_snake_case() -> void:
	var pattern := RegEx.create_from_string("^[a-z][a-z0-9_]*$")
	for source: Dictionary in [
		corpus.rooms,
		corpus.objects,
		corpus.actors,
		corpus.items,
		corpus.dialogues,
		corpus.quests,
		corpus.puzzles,
		corpus.triggers,
		corpus.sequences,
	]:
		for id: String in source.keys():
			assert_not_null(pattern.search(id), "id '%s' breaks the naming rules (6.2)" % id)


func _has_look_coverage(entity: EntityDef) -> bool:
	for state_id: String in entity.states.keys():
		if (entity.states[state_id] as StateDef).examine_key.is_empty():
			return false
	return true


func _key_exists(key: String) -> bool:
	return corpus.locale_keys.has(key) or corpus.locale_keys.has("%s.1" % key)


func _collect_granted_items(granted: Dictionary) -> void:
	var sources: Array = []
	for source_dict: Dictionary in [corpus.objects, corpus.actors]:
		for entity_id: String in source_dict.keys():
			var entity: EntityDef = source_dict[entity_id]
			for capability: String in entity.capabilities.keys():
				if capability == "portable":
					granted[String((entity.capabilities[capability] as Dictionary).get("grants_item_id", ""))] = true
			for set_name: String in entity.interactions.keys():
				sources.append(entity.interactions[set_name])
	for hotspot_id: String in corpus.hotspots.keys():
		sources.append((corpus.hotspots[hotspot_id] as HotspotDef).interactions)
	for rule_set: Dictionary in sources:
		for verb: String in rule_set.keys():
			var rule: InteractionRule = rule_set[verb]
			_scan_effects(rule.effects, granted)
			_scan_effects(rule.blocked_effects, granted)
			for item_id: String in rule.use_item.keys():
				_scan_effects((rule.use_item[item_id] as InteractionRule).effects, granted)
	for sequence_id: String in corpus.sequences.keys():
		_scan_effects((corpus.sequences[sequence_id] as SequenceDef).effects, granted)
	for dialogue_id: String in corpus.dialogues.keys():
		var dialogue: DialogueDef = corpus.dialogues[dialogue_id]
		for node_id: String in dialogue.nodes.keys():
			var node: DialogueNodeDef = dialogue.nodes[node_id]
			_scan_effects(node.effects, granted)
			for option: DialogueOptionDef in node.options:
				_scan_effects(option.effects, granted)
	for item_id: String in corpus.items.keys():
		var item: ItemDef = corpus.items[item_id]
		for other_id: String in item.combine.keys():
			granted[String((item.combine[other_id] as Dictionary).get("result", ""))] = true


func _scan_effects(effects: Array, granted: Dictionary) -> void:
	for effect: Variant in effects:
		if not (effect is Dictionary):
			continue
		var op: Dictionary = effect
		match String(op.get("op", "")):
			Ops.ADD_ITEM:
				granted[String(op.get("item_id", ""))] = true
			Ops.IF:
				_scan_effects(ContentUtils.as_array(op.get("then")), granted)
				_scan_effects(ContentUtils.as_array(op.get("else")), granted)
			Ops.RANDOM_ONE_OF:
				for branch: Variant in ContentUtils.as_array(op.get("lists")):
					_scan_effects(ContentUtils.as_array(branch), granted)
