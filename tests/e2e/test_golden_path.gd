extends GutTest

## The scripted playthrough of Section 21.5, driven by intents rather than
## synthetic mouse events (Section 30.4).
##
## Assertions after each numbered step check stage, flags, inventory and room —
## and every step is followed by a save/load round-trip, which is invariant
## 30.2.1 and success criterion 1.7.3 in one pass.

var runner: E2ERunner = null


func before_each() -> void:
	runner = E2ERunner.new()
	runner.start(ContentDB)


func after_each() -> void:
	runner.teardown()


## Save → load → deep-compare, at the point the golden path has reached.
func _assert_round_trip(step: String) -> void:
	var before: Dictionary = runner.state().to_dict()
	runner.reload_from(before)
	assert_eq_deep(runner.state().to_dict(), before)
	assert_eq(runner.state().current_room_id, String(before["current_room_id"]), step)


func test_step_1_intro_sequence_sets_the_scene() -> void:
	assert_eq(runner.state().current_room_id, "room_street")
	assert_eq(runner.stage(), "reach_bar")
	assert_true(runner.spoken().has("seq_intro_street.line1"), "the intro sequence played")
	_assert_round_trip("after the intro")


func test_step_2_talking_to_gonzalo_opens_the_quest() -> void:
	runner.talk_through("npc_bouncer", ["opt_music", "opt_flyers", "opt_rufino", "opt_bye"])
	assert_eq(runner.stage(), "get_inside", "the intro line advanced the quest")
	assert_true(bool(runner.flag("street.heard_brag")), "the brag was heard")
	assert_eq(
		runner.puzzle_step("distract_bouncer"),
		Statuses.STEP_ACTIVE,
		"the stage's on_enter started the puzzle"
	)
	_assert_round_trip("after meeting Gonzalo")


func test_steps_3_and_4_collect_the_street_items() -> void:
	runner.talk_through("npc_bouncer", ["opt_flyers", "opt_bye"])
	runner.intent(Verbs.PICK_UP, "obj_flyer_stack")
	assert_true(runner.has_item("item_flyer"))
	assert_eq(runner.entity_state("obj_flyer_stack"), "one_less")

	runner.intent(Verbs.LOOK, "obj_bench")
	assert_eq(runner.entity_state("obj_bench"), "gum_spotted", "looking revealed the gum")
	runner.intent(Verbs.PICK_UP, "obj_bench")
	assert_true(runner.has_item("item_gum"))
	_assert_round_trip("after the flyer and the gum")


func test_steps_5_to_8_fish_herminia_out_of_the_grate() -> void:
	runner.play_to_alley()

	var blocked: InteractionResult = runner.intent(Verbs.PICK_UP, "obj_grate")
	assert_true(blocked.blocked, "the bare-handed attempt is refused, with a clue")

	runner.intent(Verbs.PUSH, "obj_dumpster")
	assert_eq(runner.entity_state("obj_dumpster"), "moved")
	assert_eq(runner.entity_room("obj_stick"), "room_alley", "the stick was revealed")
	runner.intent(Verbs.PICK_UP, "obj_stick")
	assert_true(runner.has_item("item_stick"))

	runner.combine("item_stick", "item_gum")
	assert_true(runner.has_item("item_sticky_stick"))
	assert_false(runner.has_item("item_stick"))
	assert_false(runner.has_item("item_gum"))

	runner.intent(Verbs.USE, "obj_grate", "item_sticky_stick")
	assert_true(runner.has_item("item_coin"), "the fishing sequence granted Herminia")
	assert_eq(runner.entity_state("obj_grate"), "coin_taken")
	_assert_round_trip("after the fishing sequence")


func test_step_9_giving_the_coin_reveals_the_password() -> void:
	runner.play_to_coin()
	runner.intent(Verbs.USE, "npc_drunk", "item_coin")
	runner.finish_dialogue()

	assert_true(bool(runner.flag("street.knows_password")))
	assert_false(runner.has_item("item_coin"), "Herminia went home")
	assert_eq(runner.entity_state("npc_drunk"), "happy")
	assert_eq(runner.puzzle_step("learn_password"), Statuses.STEP_DONE, "the branch closed")
	_assert_round_trip("after the password")


func test_step_10_the_flyer_distracts_gonzalo() -> void:
	runner.play_to_password()
	runner.go_to_street()

	runner.intent(Verbs.USE, "npc_bouncer", "item_flyer")
	assert_eq(runner.entity_state("npc_bouncer"), "distracted")
	assert_eq(runner.puzzle_step("distract_bouncer"), Statuses.STEP_DONE)
	assert_eq(
		runner.puzzle_step("open_door"),
		Statuses.STEP_ACTIVE,
		"both parents are done, so the AND-join opened"
	)
	assert_true(runner.state().timers.has("timer_bouncer_returns"), "he will come back")
	_assert_round_trip("after the distraction")


func test_step_11_the_password_opens_the_door() -> void:
	runner.play_to_distraction()

	runner.intent(Verbs.OPEN, "obj_bar_door")
	assert_eq(runner.entity_state("obj_bar_door"), "open")
	assert_eq(runner.state().current_room_id, "room_bar_interior")
	assert_eq(runner.stage(), "find_friend_inside", "the puzzle chained into the quest")
	assert_true(runner.state().is_puzzle_solved("puzzle_enter_bar"))
	assert_false(
		runner.state().timers.has("timer_bouncer_returns"),
		"trg_open_door_guarded cancelled the return timer"
	)
	_assert_round_trip("inside the bar")


func test_steps_12_and_13_the_reunion_completes_the_demo() -> void:
	runner.play_to_bar()

	runner.intent(Verbs.TALK, "npc_friend")
	runner.finish_dialogue()
	assert_true(
		runner.spoken().has("dlg_marcos_cant_hear.dani_4"),
		"the can't-hear gag pointed at the mixer"
	)
	assert_eq(runner.stage(), "find_friend_inside", "shouting alone does not finish the demo")

	runner.intent(Verbs.USE, "obj_mixer")
	assert_false(bool(runner.flag("bar.music_playing")), "the needle scratched")

	runner.intent(Verbs.TALK, "npc_friend")
	runner.finish_dialogue()
	assert_eq(runner.stage(), "completed")
	assert_true(runner.spoken().has("seq_demo_finale.marcos"), "DJ Marquitos took his bow")
	# The end card itself is presentation (D-008): it reacts to this event
	# without touching state, so the golden path asserts the event, not a toast.
	assert_true(runner.event_log().has(Events.QUEST_COMPLETED), "the end card's cue fired")
	_assert_round_trip("after the finale")


## Pillar 1 / anti-pillar: the finale leaves a playable sandbox, not a dead end.
func test_the_world_is_still_playable_after_the_finale() -> void:
	runner.play_to_end()
	var result: InteractionResult = runner.intent(Verbs.LOOK, "hs_disco_ball")
	assert_false(result.effects.is_empty())
	assert_true(runner.can_save(), "the queue drained; the game is savable again")


## Invariant 30.2.3: the same intents produce the same events, twice.
func test_the_golden_path_is_deterministic() -> void:
	runner.play_to_end()
	var first_log: Array[String] = runner.event_log()
	var first_state: Dictionary = runner.state().to_dict()

	runner.teardown()
	runner = E2ERunner.new()
	runner.start(ContentDB)
	runner.play_to_end()

	assert_eq(runner.event_log(), first_log, "identical event sequences")
	assert_eq_deep(runner.state().to_dict(), first_state)


## Invariant 30.2.2: skipping every sequence lands on the same state.
func test_skipping_every_sequence_reaches_the_same_state() -> void:
	runner.play_to_end()
	var played: Dictionary = runner.state().to_dict()

	runner.teardown()
	runner = E2ERunner.new()
	runner.skip_sequences = true
	runner.start(ContentDB)
	runner.play_to_end()

	assert_eq_deep(runner.state().to_dict(), played)


## Invariant 30.2.6: nothing on the golden path walks progress backwards.
func test_progress_never_regresses() -> void:
	runner.play_to_end()
	assert_eq(runner.regressions(), [] as Array[String])
