class_name AudioValidator
extends RefCounted

## Validates `data/audio/audio_registry.json` (Appendix B.11): sound ID ->
## asset path + bus, the only place sound file paths appear (Section 26.2).

const ENTRY_FIELDS: Array[String] = ["path", "bus", "loop"]
const PREFIXES: Array[String] = [
	Statuses.PREFIX_SFX, Statuses.PREFIX_MUSIC, Statuses.PREFIX_AMBIENT
]


static func validate(report: ValidationReport, file_path: String, data: Dictionary) -> void:
	for sound_id: String in data.keys():
		if sound_id.begins_with("_"):
			continue
		var ctx: String = "%s [%s]" % [file_path, sound_id]
		var has_valid_prefix: bool = false
		for prefix: String in PREFIXES:
			if sound_id.begins_with(prefix):
				has_valid_prefix = true
		if not has_valid_prefix:
			report.error(ctx, "sound id must start with sfx_, music_ or amb_ (27.1)")
		var entry: Variant = data[sound_id]
		if not (entry is Dictionary):
			report.error(ctx, "audio entry must be an object")
			continue
		var entry_dict: Dictionary = entry
		Schema.check_fields(report, ctx, entry_dict, ENTRY_FIELDS)
		Schema.require_string(report, ctx, entry_dict, "path")
		Schema.check_enum(
			report,
			ctx,
			Schema.require_string(report, ctx, entry_dict, "bus"),
			Statuses.BUS_ALL,
			"bus"
		)
		Schema.optional_bool(report, ctx, entry_dict, "loop")
		var expected_bus: String = ""
		if sound_id.begins_with(Statuses.PREFIX_MUSIC):
			expected_bus = Statuses.BUS_MUSIC
		elif sound_id.begins_with(Statuses.PREFIX_AMBIENT):
			expected_bus = Statuses.BUS_AMBIENT
		elif sound_id.begins_with(Statuses.PREFIX_SFX):
			expected_bus = Statuses.BUS_SFX
		if expected_bus != "" and String(entry_dict.get("bus", "")) != expected_bus:
			report.error(ctx, "sound id prefix implies bus '%s'" % expected_bus)
