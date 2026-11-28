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
		iron: Color, covered: bool) -> void:
	var lip := reach - 0.09
	_mesh.eased_box(Vector3(center, floor_y - 0.095, reach * 0.49),
		Vector3(span + 0.16, 0.195, reach + 0.09), 0.034, M.STONE, STONE)
	var bays := ceili(span / 0.48)
	for section in bays + 1:
		var x := center + span * (float(section) / bays - 0.5)
		_mesh.box(Vector3(x, floor_y + 0.445, lip), Vector3(0.038, 0.88, 0.042), M.METAL, iron)
		if section < bays:
			var middle := x + span * 0.5 / bays
			var emblem := Vector3(middle, floor_y + 0.47, lip)
			for turn in 4:
				var a := TAU * turn / 4.0
				var b := TAU * (turn + 1) / 4.0
				var first := emblem + Vector3(cos(a) * 0.142, sin(a) * 0.242, 0)
				var last := emblem + Vector3(cos(b) * 0.142, sin(b) * 0.242, 0)
				_street.beam(frame * first, frame * last, 0.014, "steel_gate")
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
