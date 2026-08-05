extends GutTest

## Unit tests for the puzzle DAG evaluator, covering the topologies of
## Section 16.3 and the lifecycle rules of 16.2.

var harness: FixtureHarness = null


func before_each() -> void:
	harness = FixtureHarness.new()
	harness.setup(ContentDB)
	harness.subscribe_engines()


func _step(step_id: String) -> String:
	return harness.queries.get_puzzle_step("puzzle_test", step_id)


func test_start_activates_root_steps_only() -> void:
	harness.state.remove_item("item_key")
	harness.puzzle_engine.start("puzzle_test")
	assert_eq(_step("find_key"), Statuses.STEP_ACTIVE)
	assert_eq(_step("open_box"), Statuses.STEP_ACTIVE)
	assert_eq(_step("finish"), Statuses.STEP_INACTIVE, "its prerequisites are unmet")


## A step whose `done_when` already holds completes as soon as it activates.
func test_declarative_completion_on_start() -> void:
	harness.puzzle_engine.start("puzzle_test")
	assert_eq(_step("find_key"), Statuses.STEP_DONE, "the key is in the starting inventory")


func test_declarative_completion_reacts_to_events() -> void:
	harness.state.remove_item("item_key")
	harness.puzzle_engine.start("puzzle_test")
	assert_eq(_step("find_key"), Statuses.STEP_ACTIVE)
	harness.run([{"op": Ops.ADD_ITEM, "item_id": "item_key"}])
	assert_eq(_step("find_key"), Statuses.STEP_DONE, "item_added re-evaluated the step")


func test_and_join_activates_only_when_both_parents_are_done() -> void:
	harness.state.remove_item("item_key")
	harness.puzzle_engine.start("puzzle_test")
	harness.run([{"op": Ops.SET_ENTITY_STATE, "entity_id": "obj_box", "state": "open"}])
	assert_eq(_step("open_box"), Statuses.STEP_DONE)
	assert_eq(_step("finish"), Statuses.STEP_INACTIVE, "one parent is still open")

	harness.run([{"op": Ops.ADD_ITEM, "item_id": "item_key"}])
	assert_eq(_step("finish"), Statuses.STEP_ACTIVE, "the AND-join opened")


func test_on_done_effects_run_through_the_queue() -> void:
	harness.puzzle_engine.start("puzzle_test")
	harness.interpreter.advance()
	assert_true(bool(harness.state.get_flag("test.step_find_key")))


func test_imperative_completion_path() -> void:
	harness.state.remove_item("item_key")
	harness.puzzle_engine.start("puzzle_test")
	(
		harness
		. run(
			[
				{
					"op": Ops.SET_PUZZLE_STEP,
					"puzzle_id": "puzzle_test",
					"step_id": "find_key",
					"status": Statuses.STEP_DONE,
				}
			]
		)
	)
	assert_eq(_step("find_key"), Statuses.STEP_DONE)


## Section 16.2.5: `done` is final, keeping saves monotonic and honest.
func test_steps_never_regress() -> void:
	harness.puzzle_engine.start("puzzle_test")
	(
		harness
		. run(
			[
				{
					"op": Ops.SET_PUZZLE_STEP,
					"puzzle_id": "puzzle_test",
					"step_id": "find_key",
					"status": Statuses.STEP_ACTIVE,
				}
			]
		)
	)
	assert_eq(_step("find_key"), Statuses.STEP_DONE, "the regression was refused")


func test_step_changes_emit_events() -> void:
	harness.puzzle_engine.start("puzzle_test")
	var changes: Array[Dictionary] = harness.events_named(Events.PUZZLE_STEP_CHANGED)
	assert_gt(changes.size(), 1)
	assert_eq(changes[0]["puzzle_id"], "puzzle_test")


func test_solved_fires_once_and_chains_into_the_quest() -> void:
	harness.puzzle_engine.start("puzzle_test")
	harness.run([{"op": Ops.SET_ENTITY_STATE, "entity_id": "obj_box", "state": "open"}])
	harness.run([{"op": Ops.SET_FLAG, "name": "test.finished", "value": true}])

	assert_eq(_step("finish"), Statuses.STEP_DONE)
	assert_eq(harness.events_named(Events.PUZZLE_SOLVED).size(), 1)
	assert_eq(
		harness.queries.get_quest_stage("quest_test"), "stage_two", "on_solved advanced the quest"
	)

	harness.run([{"op": Ops.SET_FLAG, "name": "test.finished", "value": true}])
	assert_eq(harness.events_named(Events.PUZZLE_SOLVED).size(), 1, "solved is latched")


func test_untracked_puzzles_are_inert() -> void:
	harness.run([{"op": Ops.ADD_ITEM, "item_id": "item_rope"}])
	assert_eq(_step("find_key"), Statuses.STEP_INACTIVE, "nothing runs before start_puzzle")


## The engine subscribes narrowly instead of polling (16.2.2).
func test_subscriptions_are_derived_from_the_conditions() -> void:
	var events: Array[String] = harness.puzzle_engine.subscribed_events()
	assert_has(events, Events.ITEM_ADDED)
	assert_has(events, Events.ENTITY_STATE_CHANGED)
	assert_has(events, Events.FLAG_CHANGED)
	assert_does_not_have(events, Events.ROOM_ENTERED, "no puzzle condition reads the room")
