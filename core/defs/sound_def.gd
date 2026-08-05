class_name SoundDef
extends RefCounted

## One entry of the audio registry (Appendix B.11). Content data references
## sounds by ID only; file paths and buses live here.

var id: String = ""
var path: String = ""
var bus: String = Statuses.BUS_SFX
var loop: bool = false


static func from_dict(sound_id: String, data: Dictionary) -> SoundDef:
	var sound := SoundDef.new()
	sound.id = sound_id
	sound.path = String(data.get("path", ""))
	sound.bus = String(data.get("bus", Statuses.BUS_SFX))
	sound.loop = bool(data.get("loop", false))
	return sound
