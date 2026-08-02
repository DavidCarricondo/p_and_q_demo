class_name Schema
extends RefCounted

## Field-level schema primitives shared by every domain validator (Section 9.5).
##
## Each helper reports precise `file / id / field` errors into a
## `ValidationReport` and returns a usable value, so validators read as a
## declaration of the Appendix B tables rather than as defensive plumbing.


## Reports every key of `data` that is not in `allowed` (typo catcher).
## `_note` is always allowed and ignored by loaders (Section 27.4).
static func check_fields(
	report: ValidationReport, ctx: String, data: Dictionary, allowed: Array[String]
) -> void:
	for key: String in data.keys():
		if key == "_note" or key.begins_with("_"):
			continue
		if not allowed.has(key):
			report.error(ctx, "unknown field '%s' (allowed: %s)" % [key, ", ".join(allowed)])


static func require_string(
	report: ValidationReport, ctx: String, data: Dictionary, field: String
) -> String:
	if not data.has(field):
		report.error(ctx, "missing required field '%s'" % field)
		return ""
	if not (data[field] is String):
		report.error(ctx, "field '%s' must be a string" % field)
		return ""
	var value: String = data[field]
	if value.is_empty():
		report.error(ctx, "field '%s' must not be empty" % field)
	return value


static func optional_string(
	report: ValidationReport,
	ctx: String,
	data: Dictionary,
	field: String,
	fallback: String = ""
) -> String:
	if not data.has(field) or data[field] == null:
		return fallback
	if not (data[field] is String):
		report.error(ctx, "field '%s' must be a string" % field)
		return fallback
	return data[field]


static func optional_bool(
	report: ValidationReport, ctx: String, data: Dictionary, field: String, fallback: bool = false
) -> bool:
	if not data.has(field):
		return fallback
	if not (data[field] is bool):
		report.error(ctx, "field '%s' must be a boolean" % field)
		return fallback
	return data[field]


static func optional_number(
	report: ValidationReport, ctx: String, data: Dictionary, field: String, fallback: float = 0.0
) -> float:
	if not data.has(field):
		return fallback
	if not (data[field] is float or data[field] is int):
		report.error(ctx, "field '%s' must be a number" % field)
		return fallback
	return float(data[field])


static func require_dict(
	report: ValidationReport, ctx: String, data: Dictionary, field: String
) -> Dictionary:
	if not data.has(field):
		report.error(ctx, "missing required field '%s'" % field)
		return {}
	if not (data[field] is Dictionary):
		report.error(ctx, "field '%s' must be an object" % field)
		return {}
	return data[field]


static func optional_dict(
	report: ValidationReport, ctx: String, data: Dictionary, field: String
) -> Dictionary:
	if not data.has(field) or data[field] == null:
		return {}
	if not (data[field] is Dictionary):
		report.error(ctx, "field '%s' must be an object" % field)
		return {}
	return data[field]


static func require_array(
	report: ValidationReport, ctx: String, data: Dictionary, field: String
) -> Array:
	if not data.has(field):
		report.error(ctx, "missing required field '%s'" % field)
		return []
	if not (data[field] is Array):
		report.error(ctx, "field '%s' must be an array" % field)
		return []
	return data[field]


static func optional_array(
	report: ValidationReport, ctx: String, data: Dictionary, field: String
) -> Array:
	if not data.has(field) or data[field] == null:
		return []
	if not (data[field] is Array):
		report.error(ctx, "field '%s' must be an array" % field)
		return []
	return data[field]


## Validates a `[x, y]` coordinate pair.
static func check_point(
	report: ValidationReport, ctx: String, value: Variant, field: String
) -> void:
	if not (value is Array) or (value as Array).size() != 2:
		report.error(ctx, "field '%s' must be a [x, y] pair" % field)
		return
	for component: Variant in value as Array:
		if not (component is float or component is int):
			report.error(ctx, "field '%s' must contain numbers" % field)
			return


## Validates a polygon: at least three `[x, y]` points.
static func check_polygon(
	report: ValidationReport, ctx: String, value: Variant, field: String
) -> void:
	if not (value is Array):
		report.error(ctx, "field '%s' must be an array of [x, y] points" % field)
		return
	var points: Array = value
	if points.size() < 3:
		report.error(ctx, "field '%s' needs at least 3 points (got %d)" % [field, points.size()])
	for point: Variant in points:
		check_point(report, ctx, point, field)


## Validates that `value` is one of `allowed`.
static func check_enum(
	report: ValidationReport, ctx: String, value: String, allowed: Array, field: String
) -> void:
	if not allowed.has(value):
		report.error(ctx, "field '%s': '%s' is not one of %s" % [field, value, str(allowed)])


## Validates the kind prefix of an ID (Section 6.2) and its casing.
static func check_id(
	report: ValidationReport, ctx: String, value: String, prefix: String, field: String = "id"
) -> void:
	if not value.begins_with(prefix):
		report.error(ctx, "field '%s': '%s' must start with '%s'" % [field, value, prefix])
	if value != value.to_lower():
		report.error(ctx, "field '%s': '%s' must be lowercase snake_case" % [field, value])
	var valid := RegEx.create_from_string("^[a-z][a-z0-9_]*$")
	if valid.search(value) == null:
		report.error(ctx, "field '%s': '%s' is not a valid snake_case identifier" % [field, value])
