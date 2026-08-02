extends GutTest

## Unit tests for the state model of Section 7: sparse overlays, flag policy and
## the serialization round-trip that save/load depends on (19.3, 30.2.1).

var harness: FixtureHarness = null


func before_each() -> void:
	harness = FixtureHarness.new()
	harness.setup(ContentDB)


func test_new_game_applies_the_content_config() -> void:
	var state: GameState = GameState.new_game(harness.corpus.config)
	assert_eq(state.current_room_id, "room_a")
	assert_eq(state.inventory, ["item_key"] as Array[String])
	assert_eq(state.get_flag("test.started"), true)
	assert_eq(
		state.get_quest_stage("quest_test"),
		"",
		"quests start through the engine so their on_enter effects run (7.5)"
	)


## Section 7.2: an overlay entry exists only once an entity deviates.
func test_entity_overlay_is_sparse() -> void:
	assert_false(
		harness.state.has_entity_overlay("obj_box"), "untouched entities carry no overlay"
	)
	assert_eq(harness.queries.get_entity_state("obj_box"), "closed", "read falls through to L0")
	harness.state.set_entity_state("obj_box", "open")
	assert_true(harness.state.has_entity_overlay("obj_box"))


func test_relationship_tags_are_seeded_from_the_actor_definition() -> void:
	assert_eq(
		harness.queries.get_entity_var("npc_guard", "rel_pc_hero"), ["stranger"] as Array
	)


func test_flag_defaults() -> void:
	assert_eq(harness.state.get_flag("test.absent"), false, "booleans default to false")
	assert_eq(harness.state.get_flag("test.absent", 0), 0, "callers may ask for a numeric default")


func test_counters_start_at_zero_and_increment() -> void:
	assert_eq(harness.state.get_attempts("obj_box", Verbs.OPEN), 0)
	assert_eq(harness.state.increment_attempts("obj_box", Verbs.OPEN), 1)
	assert_eq(harness.state.increment_node_visits("dlg_guard.intro"), 1)
	assert_eq(harness.state.increment_choices_taken("dlg_guard.menu.opt_once"), 1)


func test_inventory_order_is_stable() -> void:
	harness.state.add_item("item_rope")
	harness.state.add_item("item_grapple")
	assert_eq(harness.state.inventory, ["item_key", "item_rope", "item_grapple"] as Array[String])
	harness.state.remove_item("item_rope")
	assert_eq(harness.state.inventory, ["item_key", "item_grapple"] as Array[String])


func test_adding_a_held_item_twice_is_a_no_op() -> void:
	harness.state.add_item("item_key")
	assert_eq(harness.state.inventory.count("item_key"), 1)


## Success criterion 1.7.3 / invariant 30.2.1.
func test_round_trip_is_lossless() -> void:
	harness.state.set_entity_state("obj_box", "open")
	harness.state.set_entity_var("npc_guard", "annoyed", 2)
	harness.state.set_entity_position("pc_hero", Vector2(640, 900))
	harness.state.set_entity_facing("pc_hero", Statuses.FACING_LEFT)
	harness.state.add_item("item_rope")
	harness.state.set_flag("test.deep", "value")
	harness.state.set_quest_stage("quest_test", "stage_two")
	harness.state.set_puzzle_step("puzzle_test", "find_key", Statuses.STEP_DONE)
	harness.state.mark_puzzle_solved("puzzle_test")
	harness.state.increment_node_visits("dlg_guard.intro")
	harness.state.increment_attempts("obj_box", Verbs.PUSH)
	harness.state.set_trigger_fired("trg_region", 3)
	harness.state.set_trigger_disabled("trg_first_enter", true)
	harness.state.set_timer("timer_test", 12.5)
	harness.state.add_playtime(42.0)

	var snapshot: Dictionary = harness.state.to_dict()
	var restored: GameState = GameState.from_dict(snapshot)
	assert_eq_deep(restored.to_dict(), snapshot)


func test_round_trip_survives_json_encoding() -> void:
	harness.state.set_entity_position("pc_hero", Vector2(123, 456))
	harness.state.set_flag("test.n", 7)
	var encoded: String = JSON.stringify(harness.state.to_dict())
	var decoded: Variant = JSON.parse_string(encoded)
	var restored: GameState = GameState.from_dict(decoded)
	assert_eq(restored.get_entity_position("pc_hero"), Vector2(123, 456))
	assert_eq(restored.get_flag("test.n"), 7)
	assert_eq(restored.current_room_id, harness.state.current_room_id)


func test_restored_state_drives_identical_queries() -> void:
	harness.state.set_entity_state("obj_box", "open")
	harness.state.add_item("item_rope")
	var restored: GameState = harness.state.duplicate_state()
	var queries := StateQueries.new(restored, harness.corpus)
	assert_eq(queries.get_entity_state("obj_box"), "open")
	assert_true(queries.has_item("item_rope"))


func test_from_dict_tolerates_missing_sections() -> void:
	var state: GameState = GameState.from_dict({"current_room_id": "room_b"})
	assert_eq(state.current_room_id, "room_b")
	assert_eq(state.get_attempts("obj_box", Verbs.LOOK), 0)
	assert_eq(state.get_node_visits("dlg_guard.intro"), 0)
	assert_eq(state.meta["schema_version"], GameState.SCHEMA_VERSION)


## Sparse overlays make saves forward-tolerant (7.2, 19.3).
func test_unknown_entities_in_an_old_save_do_not_break_reads() -> void:
	var snapshot: Dictionary = harness.state.to_dict()
	snapshot["entities"]["obj_removed_in_a_patch"] = {"state": "gone"}
	var restored: GameState = GameState.from_dict(snapshot)
	var queries := StateQueries.new(restored, harness.corpus)
	assert_eq(queries.get_entity_state("obj_box"), "closed")
	assert_eq(queries.get_entity_state("obj_removed_in_a_patch"), "gone")
