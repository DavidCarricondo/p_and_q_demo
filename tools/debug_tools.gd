class_name DebugTools
extends Node

## F3 overlay and debug console (Section 29.3), debug builds only.
##
## The overlay is the ground truth for fixing authored coordinates, and every
## console command goes through the standard effect ops — the console cannot
## create states normal play could not.

var _overlay: DebugOverlay = null
var _console: DebugConsole = null


## Installs both tools under `menu_layer`. A no-op in release builds.
static func install(parent: Node, menu_layer: CanvasLayer) -> DebugTools:
	if not OS.is_debug_build():
		return null
	var tools := DebugTools.new()
	tools.name = "DebugTools"
	parent.add_child(tools)
	tools._overlay = DebugOverlay.new()
	menu_layer.add_child(tools._overlay)
	tools._console = DebugConsole.new()
	menu_layer.add_child(tools._console)
	return tools


## The two tools, for tests and for any future in-game trigger.
func get_overlay() -> DebugOverlay:
	return _overlay


func get_console() -> DebugConsole:
	return _console


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_overlay"):
		get_viewport().set_input_as_handled()
		_overlay.visible = not _overlay.visible
	elif event.is_action_pressed("debug_console"):
		get_viewport().set_input_as_handled()
		_console.toggle()
