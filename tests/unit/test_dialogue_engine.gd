extends GutTest

## Unit tests for the dialogue engine and the interpreter's dialogue loop
## (Sections 14.1, 14.2).

var harness: FixtureHarness = null


func before_each() -> void:
	harness = FixtureHarness.new()
	harness.setup(ContentDB)
	# Dialogue only advances when presentation reports back, exactly as in game.
	harness.block_presentation = true


func _start(dialogue_id: String) -> void:
	harness.run([{"op": Ops.START_DIALOGUE, "dialogue_id": dialogue_id}])


func _option_ids() -> Array[String]:
	var ids: Array[String] = []
	var beat: DialogueBeat = harness.current_beat()
	if beat == null:
		return ids
	for option: Dictionary in beat.options:
		ids.append(String(option["id"]))
	return ids


func test_conditional_start_picks_the_first_passing_entry() -> void:
	_start("dlg_guard")
	assert_eq(
		harness.current_beat().node_id, "intro", "unmet condition falls through to the default"
	)
	assert_true(bool(harness.state.get_flag("test.met_guard")), "the node's effects ran")

	harness.install(GameState.new_game(harness.corpus.config))
	harness.block_presentation = true
	harness.state.set_flag("test.met_guard", true)
	_start("dlg_guard")
	assert_eq(harness.current_beat().node_id, "again")


## Section 14.2.2: node effects run before the line is presented.
func test_node_effects_precede_the_line() -> void:
	_start("dlg_guard")
	var flag_index: int = -1
	var line_index: int = -1
	for index: int in harness.events.size():
		if String(harness.events[index]["name"]) == Events.FLAG_CHANGED:
			flag_index = index
		elif String(harness.events[index]["name"]) == Events.DIALOGUE_LINE_SHOWN and line_index < 0:
			line_index = index
	assert_gt(line_index, flag_index, "the flag was written before the line was shown")


func test_line_advances_to_the_choice_menu() -> void:
	_start("dlg_guard")
	harness.advance_line()
	var beat: DialogueBeat = harness.current_beat()
	assert_eq(beat.kind, DialogueBeat.KIND_CHOICE)
	assert_eq(beat.options.size(), 2, "the item-gated option is hidden")


func test_once_options_disappear_after_being_taken() -> void:
	_start("dlg_guard")
	harness.advance_line()
	harness.choose("opt_once")
	harness.advance_line()  # the "mild" reaction line, back to the menu
	assert_does_not_have(_option_ids(), "opt_once")
	assert_has(_option_ids(), "opt_bye", "the farewell is always available (14.2.4 lint)")


func test_branch_routes_on_the_escalating_counter() -> void:
	_start("dlg_guard")
	harness.advance_line()
	harness.choose("opt_once")
	assert_eq(harness.current_beat().node_id, "mild", "one annoyance is not enough")

	harness.install(GameState.new_game(harness.corpus.config))
	harness.block_presentation = true
	harness.state.set_entity_var("npc_guard", "annoyed", 5)
	_start("dlg_guard")
	harness.advance_line()
	harness.choose("opt_once")
	assert_eq(harness.current_beat().node_id, "fed_up", "the threshold case wins now")


func test_farewell_ends_the_session() -> void:
	_start("dlg_guard")
	harness.advance_line()
	harness.choose("opt_bye")
	assert_false(harness.dialogue_engine.is_active())
	assert_eq(harness.events_named(Events.DIALOGUE_ENDED).size(), 1)
	assert_true(harness.interpreter.is_idle(), "the queue drained after the session")


func test_gated_option_appears_once_its_condition_passes() -> void:
	harness.state.add_item("item_grapple")
	_start("dlg_guard")
	harness.advance_line()
	assert_has(_option_ids(), "opt_gated")


func test_visit_counters_drive_line_variants() -> void:
	var seen: Array[String] = []
	for visit: int in 4:
		harness.install(GameState.new_game(harness.corpus.config))
		harness.block_presentation = true
		for previous: int in visit:
			harness.state.increment_node_visits("dlg_guard.intro")
		_start("dlg_guard")
		seen.append(harness.current_beat().text_key)
	assert_eq(
		seen,
		[
			"dlg_guard.intro.1",
			"dlg_guard.intro.2",
			"dlg_guard.intro.3",
			"dlg_guard.intro.3",
		],
		"the sequence escalates, then holds on the topper"
	)


func test_dialogue_effects_change_entity_state_through_the_queue() -> void:
	harness.state.set_entity_var("npc_guard", "annoyed", 1)
	_start("dlg_guard")
	harness.advance_line()
	harness.choose("opt_once")
	assert_eq(harness.current_beat().node_id, "fed_up")
	harness.advance_line()
	assert_eq(harness.queries.get_entity_state("npc_guard"), "angry")
	assert_false(harness.dialogue_engine.is_active(), "fed_up ends the session")


func test_unknown_dialogue_is_skipped_with_a_warning() -> void:
	_start("dlg_nonexistent")
	assert_false(harness.dialogue_engine.is_active())
	assert_true(harness.interpreter.is_idle(), "the queue drained instead of hanging")


## The engine must never spin when presentation declines a menu (5.6).
func test_untaken_choice_menu_closes_the_session_instead_of_hanging() -> void:
	_start("dlg_guard")
	harness.advance_line()
	harness.block_presentation = false
	harness.choose("opt_once")
	assert_false(harness.dialogue_engine.is_active())
	assert_true(harness.interpreter.is_idle())
