class_name MenuUi
extends Control

## Main menu, pause menu, options and the save/load panel (Section 18.4).

signal new_game_requested
signal continue_requested
signal resume_requested
signal quit_requested

var _main_panel: Control = null
var _pause_panel: Control = null
var _options_panel: Control = null
var _save_panel: SavePanel = null
var _continue_button: Button = null


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_panel = _build_main_menu()
	_pause_panel = _build_pause_menu()
	_options_panel = _build_options()
	_save_panel = SavePanel.new()
	add_child(_main_panel)
	add_child(_pause_panel)
	add_child(_options_panel)
	add_child(_save_panel)
	hide_all()


func show_main_menu() -> void:
	hide_all()
	_continue_button.visible = SaveService.has_any_save()
	_main_panel.visible = true


func show_pause_menu() -> void:
	hide_all()
	_pause_panel.visible = true


func hide_all() -> void:
	_main_panel.visible = false
	_pause_panel.visible = false
	_options_panel.visible = false
	_save_panel.visible = false


func is_main_menu_open() -> bool:
	return _main_panel.visible


func is_pause_open() -> bool:
	return _pause_panel.visible or _options_panel.visible or _save_panel.visible


func _build_main_menu() -> Control:
	var panel: Control = _make_panel()
	var box: VBoxContainer = _make_box(panel)
	box.add_child(UiTheme.make_label(LocalizationHelper.t("ui.title"), 64, UiTheme.COLOR_HIGHLIGHT))
	box.add_child(_make_button("ui.menu.new_game", func() -> void: new_game_requested.emit()))
	_continue_button = _make_button("ui.menu.continue", func() -> void: continue_requested.emit())
	box.add_child(_continue_button)
	box.add_child(_make_button("ui.menu.options", func() -> void: _open(_options_panel)))
	box.add_child(_make_button("ui.menu.quit", func() -> void: quit_requested.emit()))
	return panel


func _build_pause_menu() -> Control:
	var panel: Control = _make_panel()
	var box: VBoxContainer = _make_box(panel)
	box.add_child(UiTheme.make_label(LocalizationHelper.t("ui.menu.paused"), 48))
	box.add_child(_make_button("ui.menu.resume", func() -> void: resume_requested.emit()))
	box.add_child(_make_button("ui.menu.save", func() -> void: _open_save(true)))
	box.add_child(_make_button("ui.menu.load", func() -> void: _open_save(false)))
	box.add_child(_make_button("ui.menu.options", func() -> void: _open(_options_panel)))
	box.add_child(_make_button("ui.menu.to_main", func() -> void: show_main_menu()))
	return panel


## Three volume sliders plus fullscreen — the demo's minimum (18.4).
func _build_options() -> Control:
	var panel: Control = _make_panel()
	var box: VBoxContainer = _make_box(panel)
	box.add_child(UiTheme.make_label(LocalizationHelper.t("ui.menu.options"), 48))
	for setting: Array in [
		["volume_music", "ui.options.music"],
		["volume_ambient", "ui.options.ambient"],
		["volume_sfx", "ui.options.sfx"],
	]:
		var key: String = setting[0]
		box.add_child(UiTheme.make_label(LocalizationHelper.t(String(setting[1])), 24))
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = float(SettingsStore.get_value(key))
		slider.custom_minimum_size = Vector2(360, 24)
		slider.value_changed.connect(
			func(value: float) -> void: SettingsStore.set_value(key, value)
		)
		box.add_child(slider)
	var fullscreen := CheckBox.new()
	fullscreen.text = LocalizationHelper.t("ui.options.fullscreen")
	fullscreen.button_pressed = bool(SettingsStore.get_value("fullscreen"))
	fullscreen.toggled.connect(
		func(pressed: bool) -> void: SettingsStore.set_value("fullscreen", pressed)
	)
	box.add_child(fullscreen)
	box.add_child(_make_button("ui.menu.back", func() -> void: _close_sub_panel()))
	return panel


func _open(panel: Control) -> void:
	_main_panel.visible = false
	_pause_panel.visible = false
	panel.visible = true


func _open_save(saving: bool) -> void:
	_save_panel.configure(saving)
	_open(_save_panel)


func _close_sub_panel() -> void:
	hide_all()
	if GameStateService.state == null:
		show_main_menu()
	else:
		show_pause_menu()


func _make_panel() -> Control:
	var panel: ColorRect = UiTheme.make_panel(Color(0.04, 0.04, 0.07, 0.96))
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	return panel


func _make_box(parent: Control) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.offset_left = -220.0
	box.offset_right = 220.0
	box.offset_top = -260.0
	box.offset_bottom = 260.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	parent.add_child(box)
	return box


func _make_button(text_key: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.text = LocalizationHelper.t(text_key)
	button.custom_minimum_size = Vector2(360, 52)
	button.add_theme_font_size_override("font_size", 28)
	button.pressed.connect(on_pressed)
	return button
