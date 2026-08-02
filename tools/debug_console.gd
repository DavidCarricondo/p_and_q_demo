class_name DebugConsole
extends Control

## Debug console (Section 29.3). Every command is expressed as standard effect
## ops, so the console cannot create states normal play could not reach.

const COMMANDS: Dictionary = {
	"tp": "tp <room_id> [entry_id]",
	"flag": "flag <name> <value>",
	"give": "give <item_id>",
	"state": "state <entity_id> <state>",
	"quest": "quest <quest_id> <stage>",
	"solve": "solve <puzzle_id> <step_id>",
	"dlg": "dlg <dialogue_id>",
	"events": "events — dump the effect/event ring buffer",
	"save": "save [slot]",
	"load": "load [slot]",
	"help": "help",
}

var _input: LineEdit = null
var _output: RichTextLabel = null


func _init() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_TOP_WIDE)
	offset_bottom = 360.0
	var background: ColorRect = UiTheme.make_panel(Color(0, 0, 0, 0.85))
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_output = RichTextLabel.new()
	_output.set_anchors_preset(Control.PRESET_FULL_RECT)
	_output.offset_bottom = -36.0
	_output.scroll_following = true
	background.add_child(_output)
	_input = LineEdit.new()
	_input.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_input.offset_top = -36.0
	_input.text_submitted.connect(_run)
	background.add_child(_input)


func toggle() -> void:
	visible = not visible
	if visible:
		_input.grab_focus()


## Runs one console line. Public so the smoke test can exercise the commands
## without synthesising keystrokes.
func run_command(line: String) -> void:
	_run(line)


func _run(line: String) -> void:
	_input.clear()
	_print("> " + line)
	var parts: PackedStringArray = line.strip_edges().split(" ", false)
	if parts.is_empty():
		return
	var command: String = parts[0]
	var args: PackedStringArray = parts.slice(1)
	match command:
		"tp":
			_effect(
				{
					"op": Ops.CHANGE_ROOM,
					"room_id": args[0],
					"entry_id": args[1] if args.size() > 1 else "entry_default",
				}
			)
		"flag":
			_effect({"op": Ops.SET_FLAG, "name": args[0], "value": _parse(args[1])})
		"give":
			_effect({"op": Ops.ADD_ITEM, "item_id": args[0]})
		"state":
			_effect({"op": Ops.SET_ENTITY_STATE, "entity_id": args[0], "state": args[1]})
		"quest":
			_effect({"op": Ops.SET_QUEST_STAGE, "quest_id": args[0], "stage": args[1]})
		"solve":
			_effect(
				{
					"op": Ops.SET_PUZZLE_STEP,
					"puzzle_id": args[0],
					"step_id": args[1],
					"status": Statuses.STEP_DONE,
				}
			)
		"dlg":
			_effect({"op": Ops.START_DIALOGUE, "dialogue_id": args[0]})
		"events":
			for entry: String in Log.dump(80):
				_print(entry)
		"save":
			SaveService.save(args[0] if args.size() > 0 else "1")
		"load":
			SaveService.load_slot(args[0] if args.size() > 0 else "1")
			SceneManager.rebuild_current_room()
		_:
			for usage: String in COMMANDS.values():
				_print(usage)


func _effect(op: Dictionary) -> void:
	GameStateService.enqueue_effects([op], "debug_console")


func _parse(raw: String) -> Variant:
	if raw == "true":
		return true
	if raw == "false":
		return false
	if raw.is_valid_int():
		return raw.to_int()
	return raw


func _print(text: String) -> void:
	_output.append_text(text + "\n")
