class_name StateDef
extends RefCounted

## One named state of an entity (Section 6.4).
##
## A state bundles presentation and behaviour overrides; anything it does not
## override falls back to the entity's top-level defaults.

var id: String = ""
var sprite: String = ""
var sprite_anim: String = ""
var examine_key: String = ""
var interaction_set: String = ""
var default_verb: String = ""
var on_enter_effects: Array = []
var on_exit_effects: Array = []
## Optional walkable-polygon hole contributed while this state is active (12.4).
var nav_hole: PackedVector2Array = PackedVector2Array()
var has_nav_hole: bool = false


static func from_dict(state_id: String, data: Dictionary) -> StateDef:
	var state := StateDef.new()
	state.id = state_id
	state.sprite = String(data.get("sprite", ""))
	state.sprite_anim = String(data.get("sprite_anim", ""))
	state.examine_key = String(data.get("examine_key", ""))
	state.interaction_set = String(data.get("interaction_set", ""))
	state.default_verb = String(data.get("default_verb", ""))
	state.on_enter_effects = ContentUtils.as_array(data.get("on_enter_effects"))
	state.on_exit_effects = ContentUtils.as_array(data.get("on_exit_effects"))
	if data.has("nav_hole"):
		state.nav_hole = ContentUtils.as_polygon(data["nav_hole"])
		state.has_nav_hole = state.nav_hole.size() >= 3
	return state
