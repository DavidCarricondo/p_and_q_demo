extends SceneTree

## Windowed render smoke test (Section 30.1, last row):
##
##     godot --script tools/screenshot.gd -- [seconds] [out.png]
##
## Boots `main.tscn`, starts a new game, fast-forwards the intro, lets a few
## frames render and writes a screenshot. Used to eyeball the real thing and, in
## CI under a virtual framebuffer, to prove the game still draws.

const DEFAULT_SECONDS: float = 6.0
const DEFAULT_OUT: String = "user://smoke.png"

var _main: Node = null
var _elapsed: float = 0.0
var _seconds: float = DEFAULT_SECONDS
var _out_path: String = DEFAULT_OUT
var _shot_taken: bool = false
var _game_state: Node = null
## Pass "keep-intro" as the third argument to photograph the cutscene itself.
var _skip_intro: bool = true


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_seconds = float(args[0])
	if args.size() > 1:
		_out_path = args[1]
	if args.size() > 2:
		_skip_intro = args[2] != "keep-intro"
	_game_state = root.get_node_or_null("GameStateService")
	_main = load("res://main.tscn").instantiate()
	root.add_child(_main)


func _process(delta: float) -> bool:
	_elapsed += delta
	if _elapsed > 0.5 and _main.get("menu_ui") != null and _main.menu_ui.is_main_menu_open():
		_main.call("start_new_game")
	# Esc-equivalent: do not wait out the intro cutscene for a screenshot.
	if (
		_skip_intro
		and _elapsed > 1.0
		and _game_state != null
		and _game_state.get("interpreter") != null
	):
		_game_state.interpreter.skip_current_sequence()
	if _elapsed >= _seconds and not _shot_taken:
		_shot_taken = true
		_capture()
		return true
	return false


func _capture() -> void:
	var image: Image = root.get_texture().get_image()
	if image == null:
		printerr("no framebuffer to capture (running headless?)")
		return
	image.save_png(_out_path)
	print("screenshot: %s (%dx%d)" % [_out_path, image.get_width(), image.get_height()])
	print("room: ", _game_state.call("get_current_room") if _game_state != null else "?")
