class_name DialogueBeat
extends RefCounted

## What the dialogue engine hands to the UI for one step of a session
## (Section 14.2): a line to show, a menu to offer, or the end of the session.

const KIND_LINE: String = "line"
const KIND_CHOICE: String = "choice"
const KIND_END: String = "end"

var kind: String = KIND_END
var node_id: String = ""
var speaker_id: String = ""
## Concrete key after variant resolution — the UI never resolves variants.
var text_key: String = ""
var auto: bool = false
var duration_sec: float = 0.0
## For `choice`: Array of { id, text_key } in display order.
var options: Array[Dictionary] = []


static func line(
	node_id_value: String,
	speaker: String,
	key: String,
	auto_advance: bool,
	duration: float
) -> DialogueBeat:
	var beat := DialogueBeat.new()
	beat.kind = KIND_LINE
	beat.node_id = node_id_value
	beat.speaker_id = speaker
	beat.text_key = key
	beat.auto = auto_advance
	beat.duration_sec = duration
	return beat


static func choice(node_id_value: String, option_list: Array[Dictionary]) -> DialogueBeat:
	var beat := DialogueBeat.new()
	beat.kind = KIND_CHOICE
	beat.node_id = node_id_value
	beat.options = option_list
	return beat


static func ended() -> DialogueBeat:
	return DialogueBeat.new()
