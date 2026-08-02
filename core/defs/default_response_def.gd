class_name DefaultResponseDef
extends RefCounted

## The guaranteed-response floor under Pillar 1 (Sections 11.4e, 24.4): a
## characterful Spanish fallback line per verb, plus the generic `blocked` and
## `unreachable` buckets.

var key: String = ""  ## verb ID, "blocked" or "unreachable"
var text_key: String = ""
var variants: String = Statuses.VARIANTS_RANDOM
var speaker_id: String = ""


static func from_dict(response_key: String, data: Dictionary) -> DefaultResponseDef:
	var response := DefaultResponseDef.new()
	response.key = response_key
	response.text_key = String(data.get("text_key", ""))
	response.variants = String(data.get("variants", Statuses.VARIANTS_RANDOM))
	response.speaker_id = String(data.get("speaker_id", ""))
	return response
