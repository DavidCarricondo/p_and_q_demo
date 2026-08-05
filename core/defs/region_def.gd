class_name RegionDef
extends RefCounted

## An invisible walk-in area publishing `region_entered` / `region_exited`
## events for triggers to consume (Section 10.2). Regions have no cursor and no
## interactions of their own.

var id: String = ""
var polygon: PackedVector2Array = PackedVector2Array()


static func from_dict(data: Dictionary) -> RegionDef:
	var region := RegionDef.new()
	region.id = String(data.get("id", ""))
	region.polygon = ContentUtils.as_polygon(data.get("polygon"))
	return region
