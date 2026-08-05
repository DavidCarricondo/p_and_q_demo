class_name AssetPaths
extends RefCounted

## The single place asset-path conventions of Section 26.1 are written down.
##
## Rooms name their own `bg.png`, entity sprites live under their entity ID, and
## item icons under their item ID — so swapping placeholder art for final art is
## a file overwrite, never a data edit.

const ROOMS: String = "res://assets/rooms"
const SPRITES: String = "res://assets/sprites"
const ITEMS: String = "res://assets/items"
const CURSORS: String = "res://assets/cursors"


static func room_background(room_id: String) -> String:
	return "%s/%s/bg.png" % [ROOMS, room_id]


## Sprite for an entity state. `sprite_name` is the state's `sprite` /
## `sprite_anim` value; an empty name falls back to `idle`.
static func entity_sprite(entity_id: String, sprite_name: String) -> String:
	var name: String = sprite_name if not sprite_name.is_empty() else "idle"
	return "%s/%s/%s.png" % [SPRITES, entity_id, name]


static func item_icon(item_id: String) -> String:
	return "%s/%s.png" % [ITEMS, item_id]


static func cursor(cursor_name: String) -> String:
	return "%s/%s.png" % [CURSORS, cursor_name]
