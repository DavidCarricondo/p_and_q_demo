class_name RoomGeometry
extends RefCounted

## Pure geometry helpers over a room's authored polygons (Section 10).
##
## Kept in the core so headless tests can assert reachability and hotspot picking
## without a scene tree — the same maths the views and the walker use.


## True when `point` lies inside a walkable polygon and outside every hole.
static func is_inside_walkable(room: RoomDef, point: Vector2) -> bool:
	var inside: bool = false
	for polygon: PackedVector2Array in room.walkable_polygons:
		if Geometry2D.is_point_in_polygon(point, polygon):
			inside = true
			break
	if not inside:
		return false
	for hole: PackedVector2Array in room.walkable_holes:
		if Geometry2D.is_point_in_polygon(point, hole):
			return false
	return true


## Nearest point on the walkable boundary — the fallback for clicks outside the
## walkable area (12.1.2).
static func closest_walkable_point(room: RoomDef, point: Vector2) -> Vector2:
	var best: Vector2 = point
	var best_distance: float = INF
	for polygon: PackedVector2Array in room.walkable_polygons:
		for i: int in polygon.size():
			var a: Vector2 = polygon[i]
			var b: Vector2 = polygon[(i + 1) % polygon.size()]
			var candidate: Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
			var distance: float = candidate.distance_squared_to(point)
			if distance < best_distance:
				best_distance = distance
				best = candidate
	return best


## True when `point` is inside `polygon`.
static func polygon_contains(polygon: PackedVector2Array, point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, polygon)


## Axis-aligned bounds of a polygon, for cheap pre-checks and debug drawing.
static func polygon_bounds(polygon: PackedVector2Array) -> Rect2:
	if polygon.is_empty():
		return Rect2()
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point: Vector2 in polygon:
		bounds = bounds.expand(point)
	return bounds
