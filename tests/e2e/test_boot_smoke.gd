extends GutTest

## Boot smoke test (Section 30.1, last row): the *real* `main.tscn` boots, a new
## game starts, the room view builds from data, the player character walks, and a
## click-level interaction resolves — with the presentation layer attached.
##
## This is the one suite that exercises L3, so it catches the mistakes headless
## L1 tests structurally cannot: missing scene wiring, node lifecycle, and views
## built from content that validated fine.

var main: Node = null


func before_each() -> void:
	main = load("res://main.tscn").instantiate()
	add_child_autofree(main)
	await wait_frames(2)


## Starts a game and fast-forwards the intro, which is what pressing Esc does
## in game (8.7) — the tests below want free play, not the cutscene.
func _start_and_settle() -> void:
	main.start_new_game()
	await wait_frames(2)
	var guard: int = 0
	while GameStateService.is_input_locked() and guard < 300:
		guard += 1
		GameStateService.interpreter.skip_current_sequence()
		await wait_frames(1)
	await wait_frames(2)


func after_each() -> void:
	SceneManager.detach()
	EventBus.clear()
	await wait_frames(1)


func test_boot_reaches_the_main_menu_with_valid_content() -> void:
	assert_true(ContentDB.is_ready(), "the corpus loaded and validated at boot")
	assert_not_null(main.menu_ui)
	assert_true(main.menu_ui.is_main_menu_open())
	assert_false(main.gameplay_ui.visible, "gameplay UI stays hidden behind the menu")


func test_new_game_builds_the_starting_room_from_data() -> void:
	await _start_and_settle()

	assert_eq(GameStateService.state.current_room_id, "room_street")
	var view: RoomView = SceneManager.current_view
	assert_not_null(view, "SceneManager built a RoomView")
	assert_eq(view.room.id, "room_street")
	assert_true(main.gameplay_ui.visible)


func test_the_room_view_renders_the_entities_placed_in_it() -> void:
	await _start_and_settle()
	var view: RoomView = SceneManager.current_view

	assert_not_null(view.get_entity_view("pc_player"), "the player character is on screen")
	assert_not_null(view.get_entity_view("npc_bouncer"), "Gonzalo guards the door")
	assert_not_null(view.get_entity_view("obj_bar_door"))
	assert_null(view.get_entity_view("npc_drunk"), "Rufino is in the alley, not here")


func test_the_player_character_walks_to_a_clicked_point() -> void:
	await _start_and_settle()
	var view: RoomView = SceneManager.current_view
	var actor: ActorView = view.get_entity_view("pc_player")
	var start: Vector2 = actor.position
	var target: Vector2 = Vector2(start.x + 220.0, start.y + 20.0)

	actor.walk_to(target)
	await wait_seconds(2.5)

	assert_ne(actor.position, start, "the walker moved him")
	assert_almost_eq(actor.position.x, target.x, 40.0, "he arrived near the clicked point")
	assert_false(actor.walker.is_walking(), "and stopped there")


## Depth scaling is what makes the 2D room read as a space (10.4).
func test_actors_scale_with_depth() -> void:
	await _start_and_settle()
	var view: RoomView = SceneManager.current_view
	var actor: ActorView = view.get_entity_view("pc_player")

	actor.place_at(Vector2(960.0, 1050.0), Statuses.FACING_RIGHT)
	var near_scale: float = actor.scale.x
	actor.place_at(Vector2(960.0, 800.0), Statuses.FACING_RIGHT)
	assert_lt(actor.scale.x, near_scale, "further back is smaller")


func test_an_interaction_resolves_and_speaks_through_the_ui() -> void:
	await _start_and_settle()

	GameStateService.perform_intent(Verbs.LOOK, "obj_neon_sign")
	GameStateService.drain()
	await wait_frames(2)

	assert_gt(
		GameStateService.state.get_attempts("obj_neon_sign", Verbs.LOOK),
		0,
		"the attempt counter advanced (11.4.5)"
	)


func test_a_room_transition_rebuilds_the_view() -> void:
	await _start_and_settle()
	SceneManager.go_to_room("room_alley", "entry_from_street")
	await wait_seconds(1.5)

	assert_eq(GameStateService.state.current_room_id, "room_alley")
	assert_eq(SceneManager.current_view.room.id, "room_alley")
	assert_not_null(SceneManager.current_view.get_entity_view("npc_drunk"), "Rufino is here")


func test_the_sentence_line_composes_spanish_from_pattern_keys() -> void:
	await _start_and_settle()

	main.gameplay_ui.sentence_line.compose(Verbs.USE, "item_coin", "npc_drunk")
	assert_eq(main.gameplay_ui.sentence_line.text, "Usar Herminia con Rufino")

	main.gameplay_ui.sentence_line.compose(Verbs.PULL, "", "obj_grate")
	assert_eq(main.gameplay_ui.sentence_line.text, "Tirar de Rejilla")


## Section 29.3: the debug tools draw over a live room and drive real effects.
func test_debug_overlay_and_console_operate_on_the_live_game() -> void:
	await _start_and_settle()
	var tools: DebugTools = main.get_node_or_null("DebugTools")
	assert_not_null(tools, "debug tooling is installed in debug builds")

	tools.get_overlay().visible = true
	await wait_frames(2)
	assert_true(tools.get_overlay().visible, "the F3 overlay drew without erroring")

	tools.get_console().run_command("give item_flyer")
	GameStateService.drain()
	assert_true(GameStateService.queries.has_item("item_flyer"))

	tools.get_console().run_command("flag street.heard_brag true")
	GameStateService.drain()
	assert_true(bool(GameStateService.queries.get_flag("street.heard_brag")))

	tools.get_console().run_command("state obj_bench gum_spotted")
	GameStateService.drain()
	assert_eq(GameStateService.queries.get_entity_state("obj_bench"), "gum_spotted")


## Free play with no cutscene line left on screen: the sprite assertions below
## are then about what the test itself does, not about the intro.
func _start_idle() -> void:
	await _start_and_settle()
	main.gameplay_ui.subtitles.dismiss()
	await wait_frames(2)


## The sprite an entity shows on screen, as an asset path.
func _sprite_path(view: ActorView) -> String:
	var sprite: Sprite2D = view.get_node("Sprite") as Sprite2D
	return sprite.texture.resource_path


## Section 12.2: what an actor is doing is drawn, not just tracked. The pose
## comes back to the state's own when the action ends.
func test_walking_and_talking_swap_the_actors_sprite() -> void:
	await _start_idle()
	var actor: ActorView = SceneManager.current_view.get_entity_view("pc_player")
	var idle: String = _sprite_path(actor)

	actor.walk_to(actor.position + Vector2(220.0, 20.0))
	assert_eq(_sprite_path(actor), "res://assets/sprites/pc_player/walk.png", "he walks")
	await wait_seconds(2.5)
	assert_eq(_sprite_path(actor), idle, "and stands again where he stopped")

	GameStateService.perform_intent(Verbs.LOOK, "obj_neon_sign")
	GameStateService.drain()
	await wait_frames(2)
	assert_eq(_sprite_path(actor), "res://assets/sprites/pc_player/talk.png", "he speaks")

	main.gameplay_ui.subtitles.dismiss()
	await wait_frames(2)
	assert_eq(_sprite_path(actor), idle, "and shuts up when the line goes")


## The interact reach of 11.5 is implicit: no rule asks for it.
func test_an_interaction_with_consequences_plays_the_reach() -> void:
	await _start_idle()
	var actor: ActorView = SceneManager.current_view.get_entity_view("pc_player")

	GameStateService.perform_intent(Verbs.PICK_UP, "obj_flyer_stack")
	GameStateService.drain()
	await wait_frames(2)

	assert_eq(_sprite_path(actor), "res://assets/sprites/pc_player/interact.png", "he reaches")
	assert_true(GameStateService.is_input_locked(), "and the consequences wait for the reach")

	await wait_seconds(SceneManager.ANIM_SEC + 0.3)
	assert_ne(_sprite_path(actor), "res://assets/sprites/pc_player/interact.png", "one beat only")
	assert_true(GameStateService.queries.has_item("item_flyer"), "then the flyer is his")


## A facing may name its own drawing; the rest are mirrored (12.2).
func test_facing_picks_the_drawing_and_the_mirror() -> void:
	await _start_idle()
	var actor: ActorView = SceneManager.current_view.get_entity_view("pc_player")
	var sprite: Sprite2D = actor.get_node("Sprite") as Sprite2D

	actor.set_facing(Statuses.FACING_UP)
	assert_eq(_sprite_path(actor), "res://assets/sprites/pc_player/idle_up.png", "his back to us")
	assert_false(sprite.flip_h)

	actor.set_facing(Statuses.FACING_RIGHT)
	assert_eq(_sprite_path(actor), "res://assets/sprites/pc_player/idle.png")
	assert_true(sprite.flip_h, "the left-facing drawing, mirrored")


## An NPC state names a pose of its own, and keeps it across the swap (10.2).
func test_an_npc_shows_the_pose_of_its_state() -> void:
	await _start_idle()
	var bouncer: ActorView = SceneManager.current_view.get_entity_view("npc_bouncer")
	assert_eq(_sprite_path(bouncer), "res://assets/sprites/npc_bouncer/idle_arms_crossed.png")

	GameStateService.enqueue_effects(
		[{"op": Ops.SET_ENTITY_STATE, "entity_id": "npc_bouncer", "state": "distracted"}], "test"
	)
	GameStateService.drain()
	await wait_frames(2)

	assert_eq(_sprite_path(bouncer), "res://assets/sprites/npc_bouncer/idle_looking_away.png")
