class_name GameConfigDef
extends RefCounted

## Global content configuration from `data/game.json` (Appendix B.1): where a
## new game starts and what the world already knows at that moment.

var starting_room: String = ""
var starting_entry: String = ""
var starting_inventory: Array[String] = []
var initial_flags: Dictionary = {}
var initial_quest_id: String = ""
var initial_quest_stage: String = ""
var pinned_locale: String = "es"
var player_actor_id: String = "pc_player"


static func from_dict(data: Dictionary) -> GameConfigDef:
	var config := GameConfigDef.new()
	config.starting_room = String(data.get("starting_room", ""))
	config.starting_entry = String(data.get("starting_entry", ""))
	for item_id: Variant in ContentUtils.as_array(data.get("starting_inventory")):
		config.starting_inventory.append(String(item_id))
	config.initial_flags = ContentUtils.as_dict(data.get("initial_flags"))
	var quest: Dictionary = ContentUtils.as_dict(data.get("initial_quest"))
	config.initial_quest_id = String(quest.get("quest_id", ""))
	config.initial_quest_stage = String(quest.get("stage", ""))
	config.pinned_locale = String(data.get("pinned_locale", "es"))
	config.player_actor_id = String(data.get("player_actor_id", "pc_player"))
	return config
