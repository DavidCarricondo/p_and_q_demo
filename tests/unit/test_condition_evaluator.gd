extends GutTest

## Unit tests for the D-007 condition grammar (Sections 9.3, B.12).

var harness: FixtureHarness = null
var evaluator: ConditionEvaluator = null


func before_each() -> void:
	harness = FixtureHarness.new()
	harness.setup(ContentDB)
	evaluator = ConditionEvaluator.new(harness.queries)


func test_absent_conditions_are_always_true() -> void:
	assert_true(evaluator.evaluate_list(null), "missing conditions mean 'always'")
	assert_true(evaluator.evaluate_list([]), "an empty list means 'always'")


func test_flag_leaf_reads_unset_flags_as_false() -> void:
	assert_true(evaluator.evaluate({"flag": "test.started", "is": true}))
	assert_true(evaluator.evaluate({"flag": "test.never_written", "is": false}))
	assert_false(evaluator.evaluate({"flag": "test.never_written", "is": true}))


func test_numeric_comparisons() -> void:
	harness.state.set_flag("test.count", 3)
	assert_true(evaluator.evaluate({"flag": "test.count", "gte": 3}))
	assert_true(evaluator.evaluate({"flag": "test.count", "gt": 2}))
	assert_false(evaluator.evaluate({"flag": "test.count", "lt": 3}))
	assert_true(evaluator.evaluate({"flag": "test.count", "lte": 3}))


func test_unset_numeric_flag_reads_as_zero() -> void:
	assert_true(evaluator.evaluate({"flag": "test.missing_counter", "lt": 1}))
	assert_false(evaluator.evaluate({"flag": "test.missing_counter", "gte": 1}))


func test_has_item_leaf() -> void:
	assert_true(evaluator.evaluate({"has_item": "item_key"}), "starting inventory holds the key")
	assert_false(evaluator.evaluate({"has_item": "item_rope"}))


func test_entity_state_falls_back_to_authored_default() -> void:
	assert_true(evaluator.evaluate({"entity_state": "obj_box", "is": "closed"}))
	harness.state.set_entity_state("obj_box", "open")
	assert_true(evaluator.evaluate({"entity_state": "obj_box", "is": "open"}))


func test_entity_var_and_contains_operator() -> void:
	assert_true(
		evaluator.evaluate({"entity_var": ["npc_guard", "rel_pc_hero"], "contains": "stranger"}),
		"relationship tags are seeded from the actor definition"
	)
	harness.state.set_entity_var("npc_guard", "annoyed", 2)
	assert_true(evaluator.evaluate({"entity_var": ["npc_guard", "annoyed"], "gte": 2}))


func test_room_quest_and_puzzle_leaves() -> void:
	assert_true(evaluator.evaluate({"in_room": "room_a"}))
	harness.state.set_quest_stage("quest_test", "stage_two")
	assert_true(evaluator.evaluate({"quest_stage": "quest_test", "is": "stage_two"}))
	harness.state.set_puzzle_step("puzzle_test", "find_key", Statuses.STEP_DONE)
	assert_true(evaluator.evaluate({"puzzle_step": ["puzzle_test", "find_key"], "is": "done"}))


func test_dialogue_and_attempt_counters() -> void:
	harness.state.increment_node_visits("dlg_guard.intro")
	assert_true(evaluator.evaluate({"node_visits": "dlg_guard.intro", "gte": 1}))
	harness.state.increment_attempts("obj_box", Verbs.OPEN)
	harness.state.increment_attempts("obj_box", Verbs.OPEN)
	assert_true(evaluator.evaluate({"attempts": ["obj_box", "open"], "gte": 2}))


func test_composites_nest_arbitrarily() -> void:
	var condition: Dictionary = {
		"all":
		[
			{"any": [{"has_item": "item_rope"}, {"flag": "test.started", "is": true}]},
			{"not": {"entity_state": "obj_box", "is": "open"}},
		]
	}
	assert_true(evaluator.evaluate(condition))
	harness.state.set_entity_state("obj_box", "open")
	assert_false(evaluator.evaluate(condition), "the 'not' branch now fails")


func test_condition_list_is_implicit_all() -> void:
	assert_true(
		evaluator.evaluate_list([{"has_item": "item_key"}, {"in_room": "room_a"}])
	)
	assert_false(
		evaluator.evaluate_list([{"has_item": "item_key"}, {"in_room": "room_b"}])
	)
