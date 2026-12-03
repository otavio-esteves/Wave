extends RefCounted

# Stations follow the northing. The curving centreline is about 214 m long.
const LENGTH := 185.0
const HALF_WIDTH := 3.35
const SIDEWALK_WIDTH := 1.92
const PAVED_SETBACK := 1.55
const CURB_WIDTH := 0.16
const CURB_RISE := 0.135
const SPAWN_STATION := 28.25
const SPAWN_OFFSET := 1.62
const SUN_DIRECTION := Vector3(-0.49, 0.73, -0.48)


static func half_width(station: float) -> float:
	# The two ends widen into paved turning areas.
	return HALF_WIDTH + 2.75 * (1.0 - smoothstep(6.0, 16.0, station) + smoothstep(174.0, 183.0, station))


# Distance accumulated while the tangent increases linearly between two stations.
static func _ramp_distance(station: float, start: float, end: float) -> float:
	var within := clampf(station - start, 0.0, end - start)
	return within * within / (2.0 * (end - start)) + maxf(0.0, station - end)


static func grade(station: float) -> float:
	return 12.0 + 0.008 * station - 0.082 * _ramp_distance(station, 20.0, 45.0) + 0.025 * _ramp_distance(station, 128.0, 176.0)


static func paving_edge(station: float) -> float:
	var corner_setback := 0.93 * (1.0 - smoothstep(12.0, 22.0, station) + smoothstep(174.0, 183.0, station))
	return half_width(station) + SIDEWALK_WIDTH + PAVED_SETBACK + corner_setback


static func right(station: float) -> Vector2:
	var slope := 0.015 + 0.62 * clampf((station - 86.0) / 62.0, 0.0, 1.0)
	slope += 0.95 * clampf((station - 132.0) / 52.0, 0.0, 1.0)
	return Vector2(1.0, slope).normalized()


static func center(station: float) -> Vector2:
	var x := -1.4 + 0.015 * station + 0.62 * _ramp_distance(station, 86.0, 148.0)
	return Vector2(x + 0.95 * _ramp_distance(station, 132.0, 184.0), -station)


static func position_at(station: float, offset: float, lift := 0.0) -> Vector3:
	var point := center(station) + right(station) * offset
	var crown := minf(absf(offset), half_width(station)) * 0.014
	return Vector3(point.x, grade(station) - crown + lift, point.y)


static func coordinates(point: Vector2) -> Vector2:
	var station := -point.y
	for iteration in 2:
		var across := right(station)
		station += (point - center(station)).dot(Vector2(across.y, -across.x)) * across.x
	return Vector2((point - center(station)).dot(right(station)), station)


static func spawn() -> Transform3D:
	var yaw := -atan2(right(SPAWN_STATION).y, right(SPAWN_STATION).x)
	return Transform3D(Basis(Vector3.UP, yaw), position_at(SPAWN_STATION, SPAWN_OFFSET, 0.39))
