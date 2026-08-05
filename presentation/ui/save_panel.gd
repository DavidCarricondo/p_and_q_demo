class_name SavePanel
extends Control

## Slot list for saving and loading (Sections 18.4, 19.1).
##
## Corrupt slots render as «Dañada» and are never overwritten silently; the
## autosave slot is labelled «Automático» and cannot be written by hand.

var _saving: bool = true
var _list: VBoxContainer = null
var _title: Label = null


func _init() -> void:
	var background: ColorRect = UiTheme.make_panel(Color(0.04, 0.04, 0.07, 0.96))
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_list = VBoxContainer.new()
	_list.set_anchors_preset(Control.PRESET_CENTER)
	_list.offset_left = -420.0
	_list.offset_right = 420.0
	_list.offset_top = -320.0
	_list.offset_bottom = 320.0
	_list.add_theme_constant_override("separation", 8)
	background.add_child(_list)
	_title = UiTheme.make_label("", 40, UiTheme.COLOR_HIGHLIGHT)


## Rebuilds the panel for saving (`true`) or loading (`false`).
func configure(saving: bool) -> void:
	_saving = saving
	for child: Node in _list.get_children():
		child.queue_free()
	_title = UiTheme.make_label(
		LocalizationHelper.t("ui.menu.save" if saving else "ui.menu.load"),
		40,
		UiTheme.COLOR_HIGHLIGHT
	)
	_list.add_child(_title)
	for slot: Dictionary in SaveService.list_slots():
		_list.add_child(_make_row(slot))
	var back := Button.new()
	back.text = LocalizationHelper.t("ui.menu.back")
	back.pressed.connect(func() -> void: visible = false)
	_list.add_child(back)


func _make_row(slot: Dictionary) -> Button:
	var slot_id: String = String(slot["slot"])
	var button := Button.new()
	button.custom_minimum_size = Vector2(820, 48)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text = _row_text(slot, slot_id)
	var is_auto: bool = slot_id == SaveService.AUTO_SLOT
	var usable: bool = (
		not bool(slot.get("corrupt", false))
		and (bool(slot.get("exists", false)) or (_saving and not is_auto))
	)
	button.disabled = not usable or (_saving and is_auto)
	button.pressed.connect(func() -> void: _activate(slot_id))
	return button


func _row_text(slot: Dictionary, slot_id: String) -> String:
	var label: String = (
		LocalizationHelper.t("ui.save.auto")
		if slot_id == SaveService.AUTO_SLOT
		else LocalizationHelper.t_format("ui.save.slot", {"n": slot_id})
	)
	if bool(slot.get("corrupt", false)):
		return "%s — %s" % [label, LocalizationHelper.t("ui.save.corrupt")]
	if not bool(slot.get("exists", false)):
		return "%s — %s" % [label, LocalizationHelper.t("ui.save.empty")]
	var meta: Dictionary = slot.get("meta", {})
	return (
		"%s — %s · %s · %s"
		% [
			label,
			String(meta.get("room_display_name", "")),
			String(meta.get("timestamp_iso", "")),
			_format_playtime(float(meta.get("playtime_sec", 0.0))),
		]
	)


func _activate(slot_id: String) -> void:
	if _saving:
		if not GameStateService.can_save():
			return
		SaveService.save(slot_id)
		_toast("ui.toast.saved")
	else:
		if not SaveService.load_slot(slot_id):
			return
		SceneManager.rebuild_current_room()
		_toast("ui.toast.loaded")
	visible = false
	configure(_saving)


func _toast(text_key: String) -> void:
	GameStateService.enqueue_effects(
		[{"op": Ops.SHOW_TEXT, "text_key": text_key}], "save_panel.toast"
	)


func _format_playtime(seconds: float) -> String:
	return "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]
