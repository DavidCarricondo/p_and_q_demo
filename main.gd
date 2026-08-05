extends Node

## Bootstrap (Section 4.4/5.5): load configuration, initialise services, validate
## all content, then hand control to the game-flow controller.
##
## Content errors are fatal here by design — a malformed data file is a startup
## error with a precise message, never a runtime surprise mid-game (2.2).

var gameplay_ui: GameplayUi = null
var menu_ui: MenuUi = null
var story_card: StoryCard = null

var _content_ok: bool = false
## Set when the demo quest completes; the end card waits for the finale
## sequence to settle before appearing (D-008).
var _end_pending: bool = false
var _end_shown: bool = false


func _ready() -> void:
	var report: ValidationReport = ContentDB.load_corpus()
	_content_ok = not report.has_errors()
	if not _content_ok:
		_show_content_failure(report)
		return

	SettingsStore.load_settings()
	gameplay_ui = GameplayUi.new()
	%GameUi.add_child(gameplay_ui)
	menu_ui = MenuUi.new()
	%Menus.add_child(menu_ui)
	story_card = StoryCard.new()
	%Menus.add_child(story_card)
	SceneManager.attach(%World, %FadeRect)
	DebugTools.install(self, %Menus)

	menu_ui.new_game_requested.connect(show_premise)
	menu_ui.continue_requested.connect(continue_game)
	menu_ui.resume_requested.connect(_on_resume)
	menu_ui.quit_requested.connect(_on_quit)
	EventBus.subscribe(Events.QUEST_COMPLETED, _on_quest_completed)
	menu_ui.show_main_menu()
	gameplay_ui.visible = false


func _process(_delta: float) -> void:
	if not _end_pending or GameStateService.interpreter == null:
		return
	# The end card enters only once the finale sequence and its dialogue have
	# fully played out — never over a running cutscene.
	if GameStateService.is_input_locked():
		return
	_end_pending = false
	_show_end_card()


func _unhandled_input(event: InputEvent) -> void:
	if not _content_ok or not event.is_action_pressed("menu"):
		return
	if menu_ui.is_main_menu_open() or story_card.visible:
		return
	get_viewport().set_input_as_handled()
	if GameStateService.interpreter != null and not GameStateService.interpreter.is_idle():
		# Esc first fast-forwards a skippable sequence (8.7), only then pauses.
		GameStateService.interpreter.skip_current_sequence()
		return
	_toggle_pause()


## «Nueva partida» first states the premise (D-008); the game starts from its
## button so nobody lands in the street wondering who Marcos is.
func show_premise() -> void:
	menu_ui.hide_all()
	story_card.show_card(
		"ui.premise.title",
		["ui.premise.line1", "ui.premise.line2", "ui.premise.line3"],
		[{"text_key": "ui.premise.start", "action": start_new_game}]
	)


## New game: build initial state, then load the starting room at its entry.
func start_new_game() -> void:
	_end_pending = false
	_end_shown = false
	GameStateService.new_game()
	gameplay_ui.visible = true
	menu_ui.hide_all()
	GameStateService.paused = false
	var config: GameConfigDef = ContentDB.get_config()
	SceneManager.go_to_room(config.starting_room, config.starting_entry)


func _on_quest_completed(_payload: Dictionary) -> void:
	if _end_shown:
		return
	_end_shown = true
	_end_pending = true


## The end card (D-008): closure with jokes, then the player chooses between
## the post-finale sandbox (25.4) and the main menu.
func _show_end_card() -> void:
	story_card.show_card(
		"ui.end.title",
		["ui.end.line1", "ui.end.line2", "ui.end.line3"],
		[
			{"text_key": "ui.end.stay", "action": func() -> void: pass},
			{"text_key": "ui.end.to_menu", "action": menu_ui.show_main_menu},
		]
	)


## Continue: load the most recent save and rebuild its room.
func continue_game() -> void:
	if not SaveService.load_slot(SaveService.AUTO_SLOT):
		return
	gameplay_ui.visible = true
	menu_ui.hide_all()
	GameStateService.paused = false
	SceneManager.rebuild_current_room()


func _toggle_pause() -> void:
	if menu_ui.is_pause_open():
		_on_resume()
		return
	GameStateService.paused = true
	menu_ui.show_pause_menu()


func _on_resume() -> void:
	GameStateService.paused = false
	menu_ui.hide_all()


func _on_quit() -> void:
	get_tree().quit()


## A precise, readable failure screen beats a silent broken build (5.6).
func _show_content_failure(report: ValidationReport) -> void:
	var label := Label.new()
	label.text = "El contenido no ha superado la validación:\n\n" + report.format_report()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.anchor_right = 1.0
	label.anchor_bottom = 1.0
	label.add_theme_font_size_override("font_size", 18)
	var layer := CanvasLayer.new()
	layer.add_child(label)
	add_child(layer)
	push_error(report.format_report())
