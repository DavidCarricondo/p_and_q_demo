class_name ActorDef
extends EntityDef

## The player character and NPCs (Sections 6.7, 12.2, 15.1).
##
## Actors extend the common entity anatomy with a movement/animation contract
## and — for NPCs — dialogue bindings, relationships and future-ready
## inventory/schedule fields.

var walk_speed: float = 220.0
var facings: Array[String] = []
## Animation slot ("idle_left", "walk_left", "talk_left", "interact", …) -> name.
var animations: Dictionary = {}
var mirror_left_right: bool = false
var portrait: String = ""
var text_color: Color = Color.WHITE
## Ordered dialogue bindings: [{ conditions: Array, dialogue_id: String }] (15.2).
var dialogues: Array = []
## Target entity ID -> Array[String] of initial relationship tags (15.4).
var relationships: Dictionary = {}
var inventory: Array[String] = []
var schedule: Array = []


static func from_dict(data: Dictionary) -> ActorDef:
	var actor := ActorDef.new()
	actor._read_common(data)
	actor.kind = "npc" if actor.id.begins_with(Statuses.PREFIX_NPC) else "pc"
	actor.walk_speed = float(data.get("walk_speed", 220.0))
	for facing: Variant in ContentUtils.as_array(data.get("facings")):
		actor.facings.append(String(facing))
	var anims: Dictionary = ContentUtils.as_dict(data.get("animations"))
	actor.mirror_left_right = bool(anims.get("mirror_left_right", false))
	anims.erase("mirror_left_right")
	actor.animations = anims
	actor.portrait = ContentUtils.as_id(data.get("portrait"))
	actor.text_color = Color.html(String(data.get("text_color", "#FFFFFF")))
	actor.dialogues = ContentUtils.as_array(data.get("dialogues"))
	actor.relationships = ContentUtils.as_dict(data.get("relationships"))
	for item_id: Variant in ContentUtils.as_array(data.get("inventory")):
		actor.inventory.append(String(item_id))
	actor.schedule = ContentUtils.as_array(data.get("schedule"))
	return actor


## Animation name for `slot` and `facing`, honouring left/right mirroring.
## Returns "" when the actor declares no animation for the request.
func get_animation(slot: String, facing: String) -> String:
	var key: String = "%s_%s" % [slot, facing]
	if animations.has(key):
		return String(animations[key])
	if mirror_left_right and facing == Statuses.FACING_RIGHT:
		var mirrored: String = "%s_%s" % [slot, Statuses.FACING_LEFT]
		if animations.has(mirrored):
			return String(animations[mirrored])
	if animations.has(slot):
		return String(animations[slot])
	return ""


## True when this actor is drawn mirrored for `facing` (12.2).
func is_mirrored_for(facing: String) -> bool:
	if not mirror_left_right or facing != Statuses.FACING_RIGHT:
		return false
	return not animations.has("%s_%s" % ["idle", Statuses.FACING_RIGHT])
