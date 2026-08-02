class_name DefaultsValidator
extends RefCounted

## Validates `data/defaults/default_responses.json` (Appendix B.11,
## Section 24.4): the guaranteed-response floor under Pillar 1.

const ENTRY_FIELDS: Array[String] = ["text_key", "variants", "speaker_id"]


static func validate(
	report: ValidationReport, refs: ReferenceCollector, file_path: String, data: Dictionary
) -> void:
	var required: Array[String] = Verbs.ALL.duplicate()
	required.append(Verbs.DEFAULT_BLOCKED)
	required.append(Verbs.DEFAULT_UNREACHABLE)

	for key: String in data.keys():
		if key.begins_with("_"):
			continue
		var ctx: String = "%s [%s]" % [file_path, key]
		if not required.has(key):
			report.error(ctx, "unknown default-response key '%s'" % key)
			continue
		var entry: Variant = data[key]
		if not (entry is Dictionary):
			report.error(ctx, "default response must be an object")
			continue
		var entry_dict: Dictionary = entry
		Schema.check_fields(report, ctx, entry_dict, ENTRY_FIELDS)
		var variants: String = Schema.optional_string(
			report, ctx, entry_dict, "variants", Statuses.VARIANTS_RANDOM
		)
		Schema.check_enum(report, ctx, variants, Statuses.VARIANTS_ALL, "variants")
		refs.add_key(
			Schema.require_string(report, ctx, entry_dict, "text_key"), ctx, variants
		)
		if entry_dict.has("speaker_id"):
			refs.add_id(
				ReferenceCollector.KIND_SPEAKER, String(entry_dict["speaker_id"]), ctx
			)

	for key: String in required:
		if not data.has(key):
			report.error(file_path, "missing default response for '%s' (Pillar 1 floor)" % key)
