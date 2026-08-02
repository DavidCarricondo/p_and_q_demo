extends Node

## Bootstrap (Section 4.4/5.5): load configuration, initialise services, validate
## all content, then hand control to the game-flow controller.
##
## Content errors are fatal here by design — a malformed data file is a startup
## error with a precise message, never a runtime surprise mid-game (2.2).

var gameplay_ui: GameplayUi = null
var menu_ui: MenuUi = null

var _content_ok: bool = false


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
	SceneManager.attach(%World, %FadeRect)
	DebugTools.install(self, %Menus)

	menu_ui.new_game_requested.connect(start_new_game)
	menu_ui.continue_requested.connect(continue_game)
	menu_ui.resume_requested.connect(_on_resume)
	menu_ui.quit_requested.connect(_on_quit)
	menu_ui.show_main_menu()
	gameplay_ui.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not _content_ok or not event.is_action_pressed("menu"):
		return
	if menu_ui.is_main_menu_open():
		return
	get_viewport().set_input_as_handled()
	if GameStateService.interpreter != null and not GameStateService.interpreter.is_idle():
		# Esc first fast-forwards a skippable sequence (8.7), only then pauses.
		GameStateService.interpreter.skip_current_sequence()
		return
	_toggle_pause()


## New game: build initial state, then load the starting room at its entry.
func start_new_game() -> void:
	GameStateService.new_game()
	gameplay_ui.visible = true
	menu_ui.hide_all()
	GameStateService.paused = false
	var config: GameConfigDef = ContentDB.get_config()
	SceneManager.go_to_room(config.starting_room, config.starting_entry)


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
