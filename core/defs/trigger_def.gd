class_name TriggerDef
extends RefCounted

## The content-facing way to react to events (Section 8.5). Content never
## touches the EventBus API: it declares triggers, and the TriggerSystem
## subscribes on its behalf.

const UNLIMITED: int = -1

var id: String = ""
var event: String = ""
## Payload fields that must match for the trigger to fire.
var match_fields: Dictionary = {}
var conditions: Array = []
var effects: Array = []
## Number of times this trigger may fire; `UNLIMITED` for "unlimited".
var fire_limit: int = 1
var enabled: bool = true
## Declaration order across the corpus — the documented evaluation order (8.5).
var order: int = 0


static func from_dict(data: Dictionary) -> TriggerDef:
	var trigger := TriggerDef.new()
	trigger.id = String(data.get("id", ""))
	var on: Dictionary = ContentUtils.as_dict(data.get("on"))
	trigger.event = String(on.get("event", ""))
	trigger.match_fields = ContentUtils.as_dict(on.get("match"))
	trigger.conditions = ContentUtils.as_condition_list(data.get("conditions"))
	trigger.effects = ContentUtils.as_array(data.get("effects"))
	var limit: Variant = data.get("fire_limit", 1)
	var unlimited: bool = limit is String and (limit as String) == "unlimited"
	trigger.fire_limit = UNLIMITED if unlimited else int(limit)
	trigger.enabled = bool(data.get("enabled", true))
	return trigger


## True when `payload` satisfies every declared match field.
func matches(payload: Dictionary) -> bool:
	for field: String in match_fields.keys():
		if not payload.has(field):
			return false
		if payload[field] != match_fields[field]:
			return false
	return true
