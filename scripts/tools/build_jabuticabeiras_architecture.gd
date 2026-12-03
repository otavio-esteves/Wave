extends RefCounted

const Masonry = preload("res://scripts/tools/build_jabuticabeiras_masonry.gd")
const M = Masonry.Finish
const STONE := Color("b8af9b")
const BASALT := Color("8b8b79")

var _street
var _mesh: Masonry


func _init(street, masonry: Masonry) -> void:
	_street = street
	_mesh = masonry


func arcade(frame: Transform3D, span: float, reach: float, floor_y: float, cornice_y: float,
		bays: int, masonry_color: Color, trim: Color, solid: bool) -> void:
	var pitch := span / bays
	var column_width := minf(0.42, pitch * 0.185)
	var rise := minf(0.78, pitch * 0.43)
	var spring := cornice_y - rise - 0.25
	var front := reach - 0.16
	var back := front - 0.35
	var reveal := (pitch - column_width) * 0.5
	_mesh.eased_box(Vector3(0, floor_y - 0.12, reach * 0.5 - 0.08),
		Vector3(span + 0.60, 0.21, reach + 0.64), 0.03, M.RUBBLE, BASALT)
	_mesh.eased_box(Vector3(0, floor_y + 0.015, reach * 0.5 - 0.08),
		Vector3(span + 0.55, 0.073, reach + 0.67), 0.016, M.STONE, STONE)
	for bay in bays:
		var center := -span * 0.5 + pitch * (bay + 0.5)
		_arc(center, spring, reveal, rise, cornice_y, front, back, masonry_color, trim)
	for post in bays + 1:
		var x := -span * 0.5 + pitch * post
		column(Vector3(x, floor_y + 0.04, (front + back) * 0.5), spring - floor_y - 0.04,
			column_width, masonry_color, trim)
		if solid:
			var support_size := Vector3(column_width * 1.44, spring - floor_y, column_width * 1.44)
			_street.add_collision(frame * Vector3(x, floor_y + support_size.y * 0.5, (front + back) * 0.5),
				support_size, frame.basis.get_euler().y)
	var width := span + column_width + 0.23
	_mesh.eased_box(Vector3(0, cornice_y + 0.061, reach * 0.5 - 0.08),
		Vector3(width, 0.20, reach + 0.35), 0.036, M.WORN_LIME, masonry_color)
	_mesh.eased_box(Vector3(0, cornice_y + 0.187, reach * 0.5 - 0.05),
		Vector3(width + 0.17, 0.068, reach + 0.47), 0.018, M.STONE, trim)
	for bay in bays:
		var x := -span * 0.5 + pitch * (bay + 0.5)
		var lantern := Vector3(x, cornice_y - 0.12, reach * 0.58)
		_mesh.box(lantern, Vector3(0.18, 0.068, 0.18), M.LIGHT, Color("efd097"))
		_street.add_lamp(frame * lantern, 2.55, 0.61, 0.39)


func _arc(x: float, spring: float, width: float, rise: float, top: float, front: float, back: float,
		wall: Color, trim: Color) -> void:
	const SEGMENTS := 15
	for section in SEGMENTS:
		var first := PI * section / SEGMENTS
		var last := PI * (section + 1) / SEGMENTS
		var a := Vector3(x - cos(first) * width, spring + sin(first) * rise, front)
		var b := Vector3(x - cos(last) * width, spring + sin(last) * rise, front)
		var outer_a := a + Vector3(-cos(first), sin(first), 0) * 0.16
		var outer_b := b + Vector3(-cos(last), sin(last), 0) * 0.16
		var mortar := a.lerp(b, 0.021)
		var other := b.lerp(a, 0.021)
		var lip := Vector3.BACK * 0.028
		_mesh.quad(a, b, outer_b, outer_a, M.STONE, trim.darkened(0.25))
		_mesh.quad(mortar + lip, other + lip, outer_b.lerp(outer_a, 0.022) + lip,
			outer_a.lerp(outer_b, 0.022) + lip, M.STONE, trim.darkened(0.023 * ((section * 7) % 5)))
		_mesh.quad(outer_a, outer_b, Vector3(outer_b.x, top, front), Vector3(outer_a.x, top, front), M.WORN_LIME, wall)
		_mesh.quad(Vector3(b.x, b.y, back), Vector3(a.x, a.y, back), a, b, M.STONE, trim, 0.72)
		_mesh.quad(Vector3(b.x, b.y, back), Vector3(a.x, a.y, back),
			Vector3(a.x, top, back), Vector3(b.x, top, back), M.WORN_LIME, wall, 0.78)


func column(base: Vector3, height: float, width: float, body: Color, trim: Color) -> void:
	for shoe in [Vector2(0.053, 1.43), Vector2(0.155, 1.25)]:
		_mesh.eased_box(base + Vector3.UP * shoe.x, Vector3(width * shoe.y, 0.11, width * shoe.y), 0.021, M.STONE, trim)
	var feet := base + Vector3.UP * 0.195
	var shoulder := base + Vector3.UP * (height - 0.17)
	for face in 12:
		var theta := TAU * (float(face) + 0.5) / 12.0
		var delta := TAU / 12.0
		var a := Vector3(cos(theta), 0, sin(theta))
		var b := Vector3(cos(theta + delta), 0, sin(theta + delta))
		_mesh.quad(feet + b * width * 0.49, feet + a * width * 0.49,
			shoulder + a * width * 0.40, shoulder + b * width * 0.40, M.WORN_LIME, body)
	for cap in [Vector2(height - 0.16, 1.10), Vector2(height - 0.05, 1.37)]:
		_mesh.eased_box(base + Vector3.UP * cap.x, Vector3(width * cap.y, 0.112, width * cap.y), 0.019, M.STONE, trim)


func iron_balcony(frame: Transform3D, center: float, floor_y: float, span: float, reach: float,
		iron: Color, covered: bool, slim_pickets := false) -> void:
	var width := span * 1.12 + 0.17
	var projection := reach + (0.20 if covered else 0.05)
	var top_clearance := 2.56 if covered else 1.15
	_street.tree_clearance.add(frame, AABB(Vector3(center - width * 0.5, floor_y - 0.66, 0.0),
		Vector3(width, top_clearance + 0.66, projection)))
	var lip := reach - 0.09
	_mesh.eased_box(Vector3(center, floor_y - 0.095, reach * 0.49),
		Vector3(span + 0.16, 0.195, reach + 0.09), 0.034, M.STONE, STONE)
	var bays := ceili(span / (0.18 if slim_pickets else 0.48))
	for section in bays + 1:
		var x := center + span * (float(section) / bays - 0.5)
		var wire := 0.022 if slim_pickets else 0.038
		_mesh.box(Vector3(x, floor_y + 0.445, lip), Vector3(wire, 0.88, wire), M.METAL, iron)
		if section < bays and not slim_pickets:
			var middle := x + span * 0.5 / bays
			var emblem := Vector3(middle, floor_y + 0.47, lip)
			for turn in 4:
				var a := TAU * turn / 4.0
				var b := TAU * (turn + 1) / 4.0
				var first := emblem + Vector3(cos(a) * 0.142, sin(a) * 0.242, 0)
				var last := emblem + Vector3(cos(b) * 0.142, sin(b) * 0.242, 0)
				_street.beam(frame * first, frame * last, 0.014, "steel_gate")
	if slim_pickets:
		for side: float in [-1.0, 1.0]:
			for depth in range(1, 6):
				_mesh.box(Vector3(center + side * span * 0.5, floor_y + 0.45, depth * lip / 6.0),
					Vector3(0.022, 0.80, 0.022), M.METAL, iron)
	for rail: float in [0.12, 0.85]:
		_mesh.eased_box(Vector3(center, floor_y + rail, lip), Vector3(span + 0.11, 0.043, 0.075), 0.010, M.METAL, iron)
		for side: float in [-1.0, 1.0]:
			_mesh.box(Vector3(center + side * span * 0.5, floor_y + rail, lip * 0.5),
				Vector3(0.048, 0.041, lip), M.METAL, iron)
	for side: float in [-1.0, 1.0]:
		var x := center + side * span * 0.36
		_street.beam(frame * Vector3(x, floor_y - 0.07, lip * 0.83), frame * Vector3(x, floor_y - 0.65, 0.055),
			0.032, "dark_iron")
	if covered:
		var top := floor_y + 2.22
		_mesh.quad(Vector3(center - span * 0.56, top, reach + 0.12), Vector3(center + span * 0.56, top, reach + 0.12),
			Vector3(center + span * 0.56, top + 0.31, 0), Vector3(center - span * 0.56, top + 0.31, 0), M.AGED_TILE, Color("b08c70"))
		_mesh.box(Vector3(center, top - 0.046, reach + 0.13), Vector3(span * 1.12, 0.12, 0.11), M.PAINTED_JOINERY, iron)
		for side: float in [-1.0, 1.0]:
			var x := center + side * span * 0.485
			_mesh.box(Vector3(x, (floor_y + top) * 0.5, lip), Vector3(0.16, top - floor_y, 0.16), M.PAINTED_JOINERY, iron)


func street_gable(center: float, width: float, eaves: float, front: float, depth: float, rise: float,
		wall: Color, trim: Color) -> void:
	var half := width * 0.5
	var peak := Vector3(center, eaves + rise, front)
	var left := Vector3(center - half, eaves, front)
	var right := Vector3(center + half, eaves, front)
	var run := Vector3.FORWARD * depth
	_mesh.triangle(left, right, peak, M.WORN_LIME, wall)
	_mesh.quad(left, peak, peak + run, left + run, M.AGED_TILE, Color("b69b80"))
	_mesh.quad(peak, right, right + run, peak + run, M.AGED_TILE, Color("ad8d73"))
	_mesh.eased_box(Vector3(center, eaves + 0.055, front + 0.021), Vector3(width + 0.11, 0.13, 0.26), 0.018, M.STONE, trim)
	for side: float in [-1.0, 1.0]:
		var end := left if side < 0.0 else right
		var surface := Vector3.BACK * 0.105
		var sill := Vector3.DOWN * 0.12
		if side < 0.0:
			_mesh.quad(end + sill + surface, peak + sill + surface, peak + surface, end + surface, M.STONE, trim)
		else:
			_mesh.quad(peak + sill + surface, end + sill + surface, end + surface, peak + surface, M.STONE, trim)
		_mesh.box(Vector3(end.x, eaves + 0.12, front - 0.03), Vector3(0.28, 0.45, 0.31), M.WORN_LIME, wall)
	_mesh.box(Vector3(center, eaves + rise * 0.35, front + 0.027), Vector3(0.69, rise * 0.32, 0.097), M.PAINTED_JOINERY, Color("577069"))
	for blade in 4:
		_mesh.box(Vector3(center, eaves + rise * 0.26 + blade * 0.054, front + 0.09), Vector3(0.55, 0.026, 0.037), M.METAL, Color("555e55"))


func rubble_wall(center: Vector3, width: float, height: float, depth: float, seed: int) -> void:
	_mesh.box(center, Vector3(width, height, depth), M.RUBBLE, BASALT.darkened(0.30))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var rows := ceili(height / 0.29)
	var course := height / rows
	var common_left := center.x - width * 0.5
	var right := center.x + width * 0.5
	for row in rows:
		var x := common_left
		while x < right - 0.020:
			var next := minf(x + rng.randf_range(0.28, 0.74), right)
			var span := next - x - 0.019
			if span > 0.053:
				var y := center.y - height * 0.5 + (row + 0.5) * course
				var face := center.z + depth * 0.5 + rng.randf_range(0.005, 0.039)
				var shade := rng.randf_range(0.78, 1.06)
				_mesh.eased_box(Vector3((x + next) * 0.5, y, face), Vector3(span, course - 0.021, 0.125),
					minf(0.026, course * 0.14), M.RUBBLE, BASALT * shade)
			x = next
	_mesh.eased_box(center + Vector3(0, height * 0.5 + 0.018, 0.02),
		Vector3(width + 0.12, 0.13, depth + 0.20), 0.029, M.STONE, STONE)


# The paired timber leaves have a glazed transom and recessed raised panels.
func carriage_doors(opening: Rect2, trim: Color, painted := false) -> void:
	var center := opening.get_center()
	var span := opening.size.x
	var height := opening.size.y
	var timber := trim if painted else Color("b08155").lerp(trim, 0.26)
	var finish := M.METAL if painted else M.WOOD
	var panels := M.METAL if painted else M.PAINTED_JOINERY
	var split := opening.end.y - 0.39
	var leaf_height := split - opening.position.y
	_mesh.box(Vector3(center.x, center.y, -0.19), Vector3(span, height, 0.09), finish, timber.darkened(0.26))
	_mesh.box(Vector3(center.x, split + 0.19, -0.131), Vector3(span - 0.17, 0.32, 0.028), M.GLASS, Color("97afa7"))
	for column in 4:
		var x := opening.position.x + (column + 0.5) * span / 4.0
		for row in 2:
			var y := opening.position.y + leaf_height * (0.25 + row * 0.5)
			_mesh.eased_box(Vector3(x, y, -0.118), Vector3(span * 0.25 - 0.085, leaf_height * 0.5 - 0.10, 0.048),
				0.019, finish, timber.lightened(0.06))
			_mesh.eased_box(Vector3(x, y, -0.098), Vector3(span * 0.25 - 0.18, leaf_height * 0.5 - 0.20, 0.048),
				0.023, panels, timber)
	for bar in 5:
		var x := opening.position.x + 0.045 + bar * (span - 0.09) / 4.0
		_mesh.box(Vector3(x, split + 0.18, -0.095), Vector3(0.055, 0.37, 0.085), finish, timber)
	for y: float in [opening.position.y + 0.09, split, opening.end.y - 0.035]:
		_mesh.box(Vector3(center.x, y, -0.084), Vector3(span, 0.094, 0.105), finish, timber)
	for side: float in [-1.0, 1.0]:
		_mesh.box(Vector3(center.x + side * 0.11, center.y - 0.10, -0.039), Vector3(0.038, 0.23, 0.083), M.METAL, Color("c5a674"))


func fabric_awning(window: Rect2, trim: Color) -> void:
	var span := window.size.x + 0.30
	var center := window.get_center().x
	var top := window.end.y + 0.16
	var colors := [trim.lerp(Color("58847e"), 0.42), Color("eadabe")]
	for stripe in 9:
		var x := center + span * (stripe / 9.0 - 0.5)
		var cloth: Color = colors[stripe % 2]
		var left := Vector3(x, top, 0.045)
		var across := Vector3.RIGHT * span / 9.0
		for fold in 4:
			var t := (fold + 1) / 4.0
			var lip := Vector3(x, top - 0.37 * t * t, 0.045 + 0.66 * t)
			_mesh.quad(lip, lip + across, left + across, left, M.PLASTER, cloth)
			left = lip
		_mesh.quad(left + Vector3.DOWN * 0.112, left + across + Vector3.DOWN * 0.112, left + across, left, M.PLASTER, cloth)
		_mesh.triangle(left + Vector3.DOWN * 0.111, left + across * 0.5 + Vector3.DOWN * 0.17,
			left + across + Vector3.DOWN * 0.111, M.PLASTER, cloth)
	for side: float in [-1.0, 1.0]:
		var x := center + span * 0.47 * side
		_mesh.box(Vector3(x, top - 0.407, 0.35), Vector3(0.028, 0.029, 0.68), M.METAL, trim)


# A curved balcony slab wraps back to the wall on each side. Alternating
# apartment blocks use terracotta breeze blocks or continuous rendered rails.
func apartment_loggias(width: float, height: float, floor_y: float, wall: Color, trim: Color, pattern: int) -> void:
	var cream := Color("e3d4b5")
	var accent := trim.lerp(Color("4c8c8c"), 0.51)
	var half := width * 0.43
	for level: float in [floor_y, height - 2.43]:
		var path: Array[Vector3] = []
		for side: float in [-1.0, 1.0]:
			for corner in 6:
				var angle := (corner if side < 0 else 5 - corner) * PI / 10.0
				path.append(Vector3(side * (half - 0.57 + cos(angle) * 0.57), level, 0.12 + sin(angle) * 1.13))
		for i in path.size() - 1:
			var a := path[i]
			var b := path[i + 1]
			_mesh.quad(a, b, Vector3(b.x, level, 0), Vector3(a.x, level, 0), M.SHOP_TILE, cream)
			_mesh.quad(a - Vector3.UP * 0.19, b - Vector3.UP * 0.19, b, a, M.STONE, cream)
			_mesh.quad(Vector3(a.x, level - 0.19, 0), Vector3(b.x, level - 0.19, 0),
				b - Vector3.UP * 0.19, a - Vector3.UP * 0.19, M.PLASTER, wall)
			var solid := pattern % 2 == 0 or i != 5
			if solid:
				_mesh.quad(a, b, b + Vector3.UP * 0.81, a + Vector3.UP * 0.81, M.SHOP_TILE, accent)
			var inset := Vector3.FORWARD * 0.095
			var top := Vector3.UP * 0.85
			_mesh.quad(a + top, b + top, b + top + inset, a + top + inset, M.STONE, cream)
			_mesh.quad(a + top * 0.93, b + top * 0.93, b + top, a + top, M.STONE, cream)
		if pattern % 2 == 1:
			_breeze_blocks(Vector3(0, level, 1.25), (half - 0.57) * 2.0)
	# Set the stair headhouse back to give the roof terrace a second silhouette.
	var tower := Vector3(-width * 0.18, height + 0.81, -1.83)
	_mesh.box(tower, Vector3(width * 0.45, 1.66, 2.64), M.WORN_LIME, wall)
	_mesh.box(tower + Vector3.UP * 0.88, Vector3(width * 0.49, 0.14, 2.87), M.STONE, cream)
	_mesh.box(tower + Vector3.BACK * 1.33, Vector3(width * 0.33, 0.62, 0.055), M.GLASS, Color("698686"))
	for bar in 5:
		_mesh.box(tower + Vector3((bar - 2) * width * 0.073, 0, 1.38), Vector3(0.07, 0.67, 0.11), M.PAINTED_JOINERY, accent)


func _breeze_blocks(base: Vector3, span: float) -> void:
	var columns := maxi(1, roundi(span / 0.39))
	var cell := Vector2(span / columns, 0.4)
	for row in 2:
		for col in columns:
			var center := base + Vector3((col + 0.5) * cell.x - span * 0.5, (row + 0.5) * cell.y, 0)
			var clay := Color("c9895f").darkened(0.027 * ((row + 7 * col) % 4))
			for edge in 8:
				var a := Vector2.from_angle(edge * PI / 4.0)
				var b := Vector2.from_angle((edge + 1) * PI / 4.0)
				var outer_a := cell * a * 0.5 / maxf(absf(a.x), absf(a.y))
				var outer_b := cell * b * 0.5 / maxf(absf(b.x), absf(b.y))
				var inner_a := center + Vector3(a.x * cell.x * 0.39, a.y * cell.y * 0.39, 0)
				var inner_b := center + Vector3(b.x * cell.x * 0.39, b.y * cell.y * 0.39, 0)
				_mesh.quad(inner_a, center + Vector3(outer_a.x, outer_a.y, 0),
					center + Vector3(outer_b.x, outer_b.y, 0), inner_b, M.PLASTER, clay)
				_mesh.quad(inner_b, inner_b + Vector3.FORWARD * 0.10, inner_a + Vector3.FORWARD * 0.10,
					inner_a, M.PLASTER, clay.darkened(0.19))


func tile_eaves(half: float, front: float, y: float, tile: Color) -> void:
	var tiles := ceili(2.0 * half / 0.235)
	var pitch := 2.0 * half / tiles
	for i in tiles:
		var center := Vector3(-half + pitch * (i + 0.5), y + 0.029, front + 0.114)
		var clay := tile.lightened(0.08 + 0.026 * ((i * 7) % 5))
		for segment in 5:
			var a := Vector2.from_angle(segment * PI / 5.0)
			var b := Vector2.from_angle((segment + 1) * PI / 5.0)
			var outer_a := center + Vector3(a.x * pitch * 0.5, a.y * 0.084, 0)
			var outer_b := center + Vector3(b.x * pitch * 0.5, b.y * 0.084, 0)
			var inner_a := center + (outer_a - center) * 0.76
			var inner_b := center + (outer_b - center) * 0.76
			_mesh.quad(inner_a, outer_a, outer_b, inner_b, M.PLASTER, clay)
			var lap := Vector3(0, 0.08, -0.34)
			_mesh.quad(outer_b, outer_a, outer_a + lap, outer_b + lap, M.PLASTER, clay)


func oriel(opening: Rect2, trim: Color, room: int) -> void:
	var center := opening.get_center()
	var half := opening.size.x * 0.5
	var bottom := opening.position.y
	var top := opening.end.y
	var ends := [Vector3(center.x - half - 0.08, bottom, 0.016),
		Vector3(center.x - half * 0.69, bottom, 0.57), Vector3(center.x + half * 0.69, bottom, 0.57),
		Vector3(center.x + half + 0.08, bottom, 0.016)]
	var sash := trim.lerp(Color("a8845d"), 0.47)
	for i in 3:
		var a: Vector3 = ends[i]
		var b: Vector3 = ends[i + 1]
		var head := Vector3.UP * opening.size.y
		_mesh.quad(a, b, b + head, a + head, M.GLASS, Color("809494"))
		_mesh.quad(a - Vector3.UP * 0.31, b - Vector3.UP * 0.31, b, a, M.PAINTED_JOINERY, sash)
		_mesh.quad(a + head, b + head, b + head + Vector3.UP * 0.11, a + head + Vector3.UP * 0.11, M.WOOD, sash)
		var peak := Vector3(center.x, top + 0.50, 0.007)
		_mesh.triangle(a + head + Vector3.UP * 0.11, b + head + Vector3.UP * 0.11, peak, M.METAL, trim)
		_mesh.triangle(b - Vector3.UP * 0.31, a - Vector3.UP * 0.31,
			Vector3(center.x, bottom - 0.47, 0.007), M.WOOD, sash)
	for joint: Vector3 in ends:
		_mesh.box(joint + Vector3.UP * opening.size.y * 0.5, Vector3(0.066, opening.size.y + 0.12, 0.082), M.WOOD, sash)
	_mesh.picture(Vector3(center.x, center.y, 0.574), Vector2(half * 1.38 - 0.06, opening.size.y - 0.05), M.ROOM, room)
	for y: float in [bottom - 0.02, top - 0.27, top]:
		_mesh.eased_box(Vector3(center.x, y, 0.587), Vector3(half * 1.38 + 0.09, 0.072, 0.13), 0.014, M.WOOD, sash)
	_mesh.box(Vector3(center.x, center.y, 0.59), Vector3(0.054, opening.size.y, 0.058), M.WOOD, sash)
