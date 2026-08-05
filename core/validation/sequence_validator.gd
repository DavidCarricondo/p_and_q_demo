class_name SequenceValidator
extends RefCounted

## Validates scripted sequences (Appendix B.10, Section 8.7).

const FIELDS: Array[String] = ["id", "locks_input", "skippable", "effects"]


static func validate(
	report: ValidationReport, refs: ReferenceCollector, file_path: String, data: Dictionary
) -> void:
	var ctx: String = file_path
	Schema.check_fields(report, ctx, data, FIELDS)
	var id: String = Schema.require_string(report, ctx, data, "id")
	Schema.check_id(report, ctx, id, Statuses.PREFIX_SEQUENCE)
	ctx = "%s [%s]" % [file_path, id]

	Schema.optional_bool(report, ctx, data, "locks_input", true)
	Schema.optional_bool(report, ctx, data, "skippable", true)
	if not data.has("effects"):
		report.error(ctx, "sequence requires an 'effects' list")
	EffectValidator.validate_list(report, refs, ctx + ".effects", data.get("effects"))
	if ContentUtils.as_array(data.get("effects")).is_empty():
		report.error(ctx, "sequence 'effects' must not be empty")
