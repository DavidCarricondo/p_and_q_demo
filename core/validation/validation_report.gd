class_name ValidationReport
extends RefCounted

## Collects content-validation findings with `file / id / field` context
## (Section 5.6). Errors are fatal at startup and in CI; warnings are the
## Section 9.4.6 lints, which CI also treats as fatal.

var errors: Array[String] = []
var warnings: Array[String] = []
## Informational lines (coverage tables, clue listings) printed by tools only.
var notes: Array[String] = []


func error(context: String, message: String) -> void:
	errors.append("%s: %s" % [context, message])


func warn(context: String, message: String) -> void:
	warnings.append("%s: %s" % [context, message])


func note(line: String) -> void:
	notes.append(line)


func has_errors() -> bool:
	return not errors.is_empty()


func has_warnings() -> bool:
	return not warnings.is_empty()


## Merges another report into this one (used by the per-domain passes).
func absorb(other: ValidationReport) -> void:
	errors.append_array(other.errors)
	warnings.append_array(other.warnings)
	notes.append_array(other.notes)


## Human-readable summary suitable for stdout and `push_error`.
func format_report(include_notes: bool = false) -> String:
	var lines: Array[String] = []
	for err: String in errors:
		lines.append("ERROR   " + err)
	for warning: String in warnings:
		lines.append("WARNING " + warning)
	if include_notes:
		for note_line: String in notes:
			lines.append("NOTE    " + note_line)
	lines.append(
		"%d error(s), %d warning(s)" % [errors.size(), warnings.size()]
	)
	return "\n".join(lines)
