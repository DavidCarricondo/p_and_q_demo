class_name ContentUtils
extends RefCounted

## Small conversion helpers shared by every definition builder.
##
## Definitions are built only from data that already passed validation, so these
## helpers normalise shapes (a bare condition into a condition list, a JSON
## array of numbers into a Vector2) without reporting errors.


## Normalises an optional array field into a plain `Array`.
static func as_array(value: Variant) -> Array:
	if value is Array:
		return (value as Array).duplicate(true)
	return []


## Normalises a `conditions` field. A dictionary is a single leaf/composite; an
## array is an implicit `all` (Section 9.3).
static func as_condition_list(value: Variant) -> Array:
	if value is Array:
		return (value as Array).duplicate(true)
	if value is Dictionary:
		return [(value as Dictionary).duplicate(true)]
	return []


## Converts a two-number JSON array into a `Vector2`.
static func as_vector2(value: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	if value is Array and (value as Array).size() >= 2:
		var arr: Array = value
		return Vector2(float(arr[0]), float(arr[1]))
	return fallback


## Converts a JSON polygon (array of `[x, y]` pairs) into a `PackedVector2Array`.
static func as_polygon(value: Variant) -> PackedVector2Array:
	var poly := PackedVector2Array()
	if value is Array:
		for point: Variant in value:
			poly.append(as_vector2(point))
	return poly


## Converts a JSON array of polygons into an array of `PackedVector2Array`.
static func as_polygons(value: Variant) -> Array[PackedVector2Array]:
	var polys: Array[PackedVector2Array] = []
	if value is Array:
		for poly: Variant in value:
			polys.append(as_polygon(poly))
	return polys


## Reads an optional ID field, mapping JSON `null` and missing keys to "".
static func as_id(value: Variant) -> String:
	if value == null:
		return ""
	return String(value)


## Deep-copies a dictionary field, defaulting to an empty dictionary.
static func as_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return (value as Dictionary).duplicate(true)
	return {}


## Reads a `[x, y]` position that content may legitimately omit.
## Returns `has = false` in that case rather than a silent (0, 0).
static func as_optional_vector2(value: Variant) -> Dictionary:
	if value is Array and (value as Array).size() >= 2:
		return {"has": true, "value": as_vector2(value)}
	return {"has": false, "value": Vector2.ZERO}
