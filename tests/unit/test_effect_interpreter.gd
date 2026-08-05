extends GutTest

## Unit tests for the effect interpreter, its op catalog and its queue semantics
## (Sections 8.3, 8.4).

var harness: FixtureHarness = null


func before_each() -> void:
	harness = FixtureHarness.new()
	harness.setup(ContentDB)


func test_set_flag_writes_state_and_emits_event() -> void:
	harness.run([{"op": Ops.SET_FLAG, "name": "test.demo", "value": true}])
	assert_true(bool(harness.state.get_flag("test.demo")))
	var changes: Array[Dictionary] = harness.events_named(Events.FLAG_CHANGED)
	assert_eq(changes.size(), 1)
	assert_eq(changes[0]["name"], "test.demo")
	assert_eq(changes[0]["new"], true)


func test_inc_flag_treats_absent_flags_as_zero() -> void:
	harness.run([{"op": Ops.INC_FLAG, "name": "test.counter", "by": 2}])
	harness.run([{"op": Ops.INC_FLAG, "name": "test.counter"}])
	assert_eq(harness.state.get_flag("test.counter"), 3)


func test_set_entity_state_runs_state_hooks_and_emits() -> void:
	harness.run([{"op": Ops.SET_ENTITY_STATE, "entity_id": "obj_box", "state": "open"}])
	assert_eq(harness.queries.get_entity_state("obj_box"), "open")
	assert_true(
		bool(harness.state.get_flag("test.box_opened")), "the entered state's on_enter_effects ran"
	)
	var changes: Array[Dictionary] = harness.events_named(Events.ENTITY_STATE_CHANGED)
	assert_eq(changes[0]["old"], "closed")
	assert_eq(changes[0]["new"], "open")


func test_unknown_entity_state_is_skipped_not_fatal() -> void:
	harness.run([{"op": Ops.SET_ENTITY_STATE, "entity_id": "obj_box", "state": "nonexistent"}])
	assert_eq(harness.queries.get_entity_state("obj_box"), "closed", "the write was refused")


func test_inventory_ops() -> void:
	harness.run([{"op": Ops.ADD_ITEM, "item_id": "item_rope"}])
	assert_true(harness.state.has_item("item_rope"))
	harness.run([{"op": Ops.REMOVE_ITEM, "item_id": "item_rope"}])
	assert_false(harness.state.has_item("item_rope"))
	assert_eq(harness.events_named(Events.ITEM_ADDED).size(), 1)
	assert_eq(harness.events_named(Events.ITEM_REMOVED).size(), 1)


func test_move_entity_reports_the_room_it_left() -> void:
	harness.run([{"op": Ops.MOVE_ENTITY, "entity_id": "obj_box", "room_id": "room_b"}])
	var moves: Array[Dictionary] = harness.events_named(Events.ENTITY_MOVED)
	assert_eq(moves[0]["from_room"], "room_a")
	assert_eq(moves[0]["to_room"], "room_b")


func test_if_op_inlines_the_taken_branch() -> void:
	(
		harness
		. run(
			[
				{
					"op": Ops.IF,
					"condition": {"flag": "test.started", "is": true},
					"then": [{"op": Ops.SET_FLAG, "name": "test.branch", "value": "then"}],
					"else": [{"op": Ops.SET_FLAG, "name": "test.branch", "value": "else"}],
				}
			]
		)
	)
	assert_eq(harness.state.get_flag("test.branch"), "then")


func test_random_one_of_uses_the_seeded_rng() -> void:
	harness.run([{"op": Ops.RUN_SEQUENCE, "sequence_id": "seq_test"}])
	var first: Variant = harness.state.get_flag("test.random_pick")
	harness.install(GameState.new_game(harness.corpus.config))
	harness.run([{"op": Ops.RUN_SEQUENCE, "sequence_id": "seq_test"}])
	assert_eq(harness.state.get_flag("test.random_pick"), first, "same seed, same pick")


func test_run_sequence_brackets_the_list_with_events() -> void:
	harness.run([{"op": Ops.RUN_SEQUENCE, "sequence_id": "seq_test"}])
	assert_eq(harness.events_named(Events.SEQUENCE_STARTED).size(), 1)
	assert_eq(harness.events_named(Events.SEQUENCE_ENDED).size(), 1)
	assert_true(bool(harness.state.get_flag("test.sequence_done")))


func test_blocking_op_suspends_until_presentation_reports_back() -> void:
	harness.block_presentation = true
	(
		harness
		. run(
			[
				{"op": Ops.SAY_LINE, "speaker_id": "pc_hero", "text_key": "seq_test.line1"},
				{"op": Ops.SET_FLAG, "name": "test.after_line", "value": true},
			]
		)
	)
	assert_true(harness.interpreter.is_waiting(), "the list is suspended on say_line")
	assert_false(bool(harness.state.get_flag("test.after_line")))
	harness.interpreter.complete_blocking()
	assert_true(bool(harness.state.get_flag("test.after_line")), "the list resumed")
	assert_true(harness.interpreter.is_idle())


## Section 8.4.3: effects enqueued by a subscriber are appended, never nested.
func test_enqueued_effects_run_flat_and_in_order() -> void:
	(
		harness
		. run(
			[
				{"op": Ops.SET_FLAG, "name": "test.order", "value": "first"},
				{"op": Ops.RUN_SEQUENCE, "sequence_id": "seq_test_flags"},
				{"op": Ops.SET_FLAG, "name": "test.order", "value": "last"},
			]
		)
	)
	assert_eq(harness.state.get_flag("test.order"), "last")
	assert_true(bool(harness.state.get_flag("test.strong")), "the sequence ran in between")


## Section 8.7: skipping fast-forwards presentation but leaves state identical.
func test_skip_invariant_holds() -> void:
	harness.block_presentation = true
	harness.run([{"op": Ops.RUN_SEQUENCE, "sequence_id": "seq_test"}])
	while not harness.interpreter.is_idle():
		harness.interpreter.complete_blocking()
	var played: Dictionary = harness.state.to_dict()

	harness.install(GameState.new_game(harness.corpus.config))
	harness.block_presentation = true
	harness.run([{"op": Ops.RUN_SEQUENCE, "sequence_id": "seq_test"}])
	harness.interpreter.skip_current_sequence()
	while not harness.interpreter.is_idle():
		harness.interpreter.complete_blocking()
	var skipped: Dictionary = harness.state.to_dict()

	assert_eq_deep(skipped["flags"], played["flags"])


func test_text_variants_use_the_frame_counter() -> void:
	for counter: int in 4:
		(
			harness
			. run(
				[
					{
						"op": Ops.SAY_LINE,
						"speaker_id": "npc_guard",
						"text_key": "dlg_guard.intro",
						"variants": Statuses.VARIANTS_SEQUENCE,
					}
				],
				{"variant_counter": counter}
			)
		)
	assert_eq(
		harness.spoken_keys(),
		[
			"dlg_guard.intro.1",
			"dlg_guard.intro.2",
			"dlg_guard.intro.3",
			"dlg_guard.intro.3",
		],
		"sequence advances, then holds on the topper"
	)


func test_change_room_writes_state_before_presenting() -> void:
	harness.block_presentation = true
	harness.run([{"op": Ops.CHANGE_ROOM, "room_id": "room_b", "entry_id": "entry_from_a"}])
	assert_eq(harness.state.current_room_id, "room_b")
	assert_eq(harness.queries.get_entity_position("pc_hero"), Vector2(300, 900))
	var requests: Array[Dictionary] = harness.presented_ops(Ops.CHANGE_ROOM)
	assert_eq(requests.size(), 1)
	assert_true(bool(requests[0]["first_time"]), "room_b had never been visited")
