extends GutTest

## Unit tests for the resolution chain of Section 11.4 — including its central
## promise: every intent gets an answer (Pillar 1).

var harness: FixtureHarness = null


func before_each() -> void:
	harness = FixtureHarness.new()
	harness.setup(ContentDB)


func test_state_set_rule_wins_first() -> void:
	var result: InteractionResult = harness.resolver.resolve(Verbs.LOOK, "obj_box")
	assert_eq(result.source, "state_set")
	assert_eq(String(result.effects[0]["text_key"]), "obj_box.look.closed")


func test_state_change_selects_a_different_rule_set() -> void:
	harness.state.set_entity_state("obj_box", "open")
	var result: InteractionResult = harness.resolver.resolve(Verbs.LOOK, "obj_box")
	assert_eq(String(result.effects[0]["text_key"]), "obj_box.look.open")


func test_star_set_is_the_state_independent_fallback() -> void:
	var result: InteractionResult = harness.resolver.resolve(Verbs.PULL, "obj_box")
	assert_eq(result.source, "fallback_set")


func test_failing_conditions_run_the_blocked_branch() -> void:
	var result: InteractionResult = harness.resolver.resolve(Verbs.PUSH, "obj_box")
	assert_true(result.blocked)
	assert_eq(String(result.effects[0]["text_key"]), "obj_box.push.blocked")

	harness.state.set_flag("test.strong", true)
	var passing: InteractionResult = harness.resolver.resolve(Verbs.PUSH, "obj_box")
	assert_false(passing.blocked)


func test_target_side_use_item_rule() -> void:
	var result: InteractionResult = harness.resolver.resolve(Verbs.USE, "obj_box", "item_key")
	assert_eq(result.source, "state_set")
	assert_eq(String(result.effects[0]["op"]), Ops.SET_ENTITY_STATE)


func test_item_side_use_on_rule_and_its_conditions() -> void:
	var blocked: InteractionResult = harness.resolver.resolve(Verbs.USE, "npc_guard", "item_key")
	assert_eq(blocked.source, "item_use_on_blocked")
	harness.state.set_quest_stage("quest_test", "stage_two")
	var allowed: InteractionResult = harness.resolver.resolve(Verbs.USE, "npc_guard", "item_key")
	assert_false(allowed.blocked)


func test_capability_defaults_sit_below_authored_rules() -> void:
	var result: InteractionResult = harness.resolver.resolve(Verbs.PICK_UP, "obj_key_world")
	assert_eq(result.source, "capability")
	assert_eq(String(result.effects[0]["op"]), Ops.ADD_ITEM)


## An NPC's ordered dialogue bindings expand into a conditional effect chain.
func test_talk_on_an_npc_starts_the_first_passing_binding() -> void:
	harness.block_presentation = true
	harness.run(harness.resolver.resolve(Verbs.TALK, "npc_guard").effects)
	assert_eq(harness.dialogue_engine.get_dialogue_id(), "dlg_guard")

	harness.install(GameState.new_game(harness.corpus.config))
	harness.block_presentation = true
	harness.state.set_entity_state("npc_guard", "angry")
	harness.run(harness.resolver.resolve(Verbs.TALK, "npc_guard").effects)
	assert_eq(
		harness.dialogue_engine.get_dialogue_id(),
		"dlg_guard_angry",
		"the state-conditioned binding wins over the unconditional fallback"
	)


func test_examine_key_answers_look_when_no_rule_exists() -> void:
	var result: InteractionResult = harness.resolver.resolve(Verbs.LOOK, "npc_guard")
	assert_eq(result.source, "examine_key")
	assert_eq(String(result.effects[0]["text_key"]), "npc_guard.look.calm")


func test_global_default_is_the_floor_under_everything() -> void:
	var result: InteractionResult = harness.resolver.resolve(Verbs.CLOSE, "npc_guard")
	assert_eq(result.source, "default")
	assert_eq(String(result.effects[0]["text_key"]), "default.close")


## Pillar 1, mechanically: no verb × target pair may resolve to silence.
func test_no_response_holes_in_the_fixture_corpus() -> void:
	var targets: Array[String] = []
	targets.append_array(harness.corpus.objects.keys())
	targets.append_array(harness.corpus.actors.keys())
	targets.append_array(harness.corpus.hotspots.keys())
	targets.append_array(harness.corpus.items.keys())
	for target_id: String in targets:
		for verb: String in Verbs.ALL:
			var result: InteractionResult = harness.resolver.resolve(verb, target_id)
			assert_false(
				result.effects.is_empty(), "%s × %s produced no response" % [verb, target_id]
			)


func test_combine_removes_both_inputs_and_grants_the_result() -> void:
	harness.state.add_item("item_rope")
	var result: InteractionResult = harness.resolver.resolve_combine("item_rope", "item_key")
	harness.run(result.effects)
	assert_false(harness.state.has_item("item_key"))
	assert_false(harness.state.has_item("item_rope"))
	assert_true(harness.state.has_item("item_grapple"))


func test_combine_without_a_rule_falls_back_to_a_default_line() -> void:
	harness.state.add_item("item_grapple")
	var result: InteractionResult = harness.resolver.resolve_combine("item_grapple", "item_key")
	assert_eq(result.source, "default")


func test_conditional_exit_transitions_or_explains_itself() -> void:
	var allowed: InteractionResult = harness.resolver.resolve_exit("exit_to_b")
	assert_eq(String(allowed.effects[0]["op"]), Ops.CHANGE_ROOM)

	harness.state.remove_item("item_key")
	var blocked: InteractionResult = harness.resolver.resolve_exit("exit_to_b")
	assert_true(blocked.blocked)
	assert_eq(String(blocked.effects[0]["text_key"]), "room_a.exit.blocked")


func test_dropping_returns_the_world_twin_to_the_current_room() -> void:
	var result: InteractionResult = harness.resolver.resolve(Verbs.DROP, "item_key")
	harness.run(result.effects)
	assert_false(harness.state.has_item("item_key"))
	assert_eq(harness.queries.get_entity_room("obj_key_world"), "room_a")


func test_non_droppable_items_fall_through_to_the_default_line() -> void:
	harness.state.add_item("item_rope")
	var result: InteractionResult = harness.resolver.resolve(Verbs.DROP, "item_rope")
	assert_eq(result.source, "default")


## The implicit reach of 11.5: the PC animates for what it acts on, and only for
## what it acts on — a look line moves nobody.
func test_a_rule_with_consequences_queues_the_interact_reach() -> void:
	var result: InteractionResult = harness.resolver.resolve(Verbs.USE, "obj_box", "item_key")
	var queued: Array = result.queued_effects("pc_hero")

	assert_eq(String(queued[0]["op"]), Ops.PLAY_ANIM, "the reach runs first")
	assert_eq(String(queued[0]["entity_id"]), "pc_hero")
	assert_eq(String(queued[0]["anim"]), Statuses.ANIM_INTERACT)
	assert_eq(queued.slice(1), result.effects, "the rule's own effects follow, untouched")


func test_a_talking_rule_queues_no_animation() -> void:
	var result: InteractionResult = harness.resolver.resolve(Verbs.LOOK, "obj_box")
	assert_eq(result.queued_effects("pc_hero"), result.effects)


func test_pc_anim_names_another_animation_or_opts_out() -> void:
	var result: InteractionResult = harness.resolver.resolve(Verbs.USE, "obj_box", "item_key")

	result.pc_anim = "hug_coin"
	assert_eq(String(result.queued_effects("pc_hero")[0]["anim"]), "hug_coin")

	result.pc_anim = Statuses.PC_ANIM_NONE
	assert_eq(result.queued_effects("pc_hero"), result.effects)
