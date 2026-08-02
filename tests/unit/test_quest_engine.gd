extends GutTest

## Unit tests for quest stage transitions (Section 17.2).

var harness: FixtureHarness = null


func before_each() -> void:
	harness = FixtureHarness.new()
	harness.setup(ContentDB)


func test_new_game_starts_the_configured_quest() -> void:
	harness.start_new_game()
	assert_eq(harness.queries.get_quest_stage("quest_test"), "stage_one")


func test_start_emits_quest_started_and_runs_stage_effects() -> void:
	harness.install(GameState.new_game(harness.corpus.config))
	harness.run([{"op": Ops.START_QUEST, "quest_id": "quest_test"}])
	assert_eq(harness.queries.get_quest_stage("quest_test"), "stage_one")
	assert_eq(harness.events_named(Events.QUEST_STARTED).size(), 1)
	assert_true(
		harness.state.is_puzzle_tracked("puzzle_test"), "the stage's on_enter started the puzzle"
	)


func test_forward_transition_is_legal() -> void:
	harness.start_new_game()
	harness.run(
		[{"op": Ops.SET_QUEST_STAGE, "quest_id": "quest_test", "stage": "stage_two"}]
	)
	assert_eq(harness.queries.get_quest_stage("quest_test"), "stage_two")
	var changes: Array[Dictionary] = harness.events_named(Events.QUEST_STAGE_CHANGED)
	assert_eq(changes[-1]["old_stage"], "stage_one")
	assert_eq(changes[-1]["new_stage"], "stage_two")


## With `allow_skips: false` only the immediately next stage is reachable.
func test_skipping_a_stage_is_refused() -> void:
	harness.start_new_game()
	harness.run(
		[{"op": Ops.SET_QUEST_STAGE, "quest_id": "quest_test", "stage": "stage_done"}]
	)
	assert_eq(harness.queries.get_quest_stage("quest_test"), "stage_one", "the jump was refused")


func test_backward_transition_is_refused() -> void:
	harness.start_new_game()
	harness.run(
		[{"op": Ops.SET_QUEST_STAGE, "quest_id": "quest_test", "stage": "stage_two"}]
	)
	harness.run(
		[{"op": Ops.SET_QUEST_STAGE, "quest_id": "quest_test", "stage": "stage_one"}]
	)
	assert_eq(harness.queries.get_quest_stage("quest_test"), "stage_two", "progress is monotonic")


func test_terminal_stage_completes_the_quest_and_runs_its_sequence() -> void:
	harness.start_new_game()
	harness.run(
		[{"op": Ops.SET_QUEST_STAGE, "quest_id": "quest_test", "stage": "stage_two"}]
	)
	harness.run(
		[{"op": Ops.SET_QUEST_STAGE, "quest_id": "quest_test", "stage": "stage_done"}]
	)
	assert_eq(harness.events_named(Events.QUEST_COMPLETED).size(), 1)
	assert_true(
		bool(harness.state.get_flag("test.sequence_done")), "the finale sequence ran"
	)


func test_complete_quest_op_jumps_to_the_terminal_stage() -> void:
	harness.start_new_game()
	harness.corpus.get_quest("quest_test").allow_skips = true
	harness.run([{"op": Ops.COMPLETE_QUEST, "quest_id": "quest_test"}])
	assert_eq(harness.queries.get_quest_stage("quest_test"), "stage_done")
	harness.corpus.get_quest("quest_test").allow_skips = false


func test_unknown_quest_is_logged_not_fatal() -> void:
	harness.run(
		[{"op": Ops.SET_QUEST_STAGE, "quest_id": "quest_nope", "stage": "x"}]
	)
	assert_true(harness.interpreter.is_idle())


func test_stage_summary_key_feeds_look_at_self() -> void:
	harness.start_new_game()
	assert_eq(
		harness.quest_engine.get_stage_summary_key("quest_test"), "quest_test.stage_one.summary"
	)
