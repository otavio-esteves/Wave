extends RefCounted

const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const F = preload("res://scripts/tools/build_jabuticabeiras_facades.gd").Facade
const Masonry = preload("res://scripts/tools/build_jabuticabeiras_masonry.gd")
const Architecture = preload("res://scripts/tools/build_jabuticabeiras_architecture.gd")
const M = Masonry.Finish
const STATION := 32.5
const STEP_DEPTH := 0.43
const STEP_RISE := 0.164
const STEPS := 14
const HALF_WIDTH := 1.83

var _street
var _masonry: Masonry
var _frame := Transform3D.IDENTITY
var _yaw := 0.0


func _init(street, masonry: Masonry) -> void:
	_street = street
	_masonry = masonry


func build(facades: RefCounted) -> void:
	var inward := -Layout.right(STATION)
	_yaw = atan2(inward.x, inward.y)
	var origin := Layout.position_at(STATION, Layout.half_width(STATION) + Layout.SIDEWALK_WIDTH + 0.34, 0.158)
	_frame = Transform3D(Basis(Vector3.UP, _yaw), origin)
	_masonry.begin(_frame)
	_box(Vector3(0, -0.06, 0.05), Vector3(4.1, 0.15, 1.42), "basalt_wall")
	for index in STEPS:
		var z := -0.64 - index * STEP_DEPTH
		var y := (index + 1) * STEP_RISE
		_box(Vector3(0, y * 0.5 - 0.13, z), Vector3(HALF_WIDTH * 2.0, y + 0.24, STEP_DEPTH), "basalt_wall", true)
		_treads(index, y, z)
		for side: float in [-1.0, 1.0]:
			var x := side * (HALF_WIDTH + 0.22)
			var center := Vector3(x, y * 0.5 + 0.17, z)
			var size := Vector3(0.43, y + 0.74, STEP_DEPTH)
			_street.add_collision(_frame * center, size, _yaw)
			_masonry.box(center, size, M.RUBBLE, Color("979485"))
			_masonry.eased_box(Vector3(x, y + 0.57, z + 0.010), Vector3(0.52, 0.086, STEP_DEPTH + 0.037),
				0.016, M.CUT_STONE, Color("d9d2bf"))
			if index % 3 == 0:
				_post(Vector3(x, y + 0.60, z))
	for direction: float in [-1.0, 1.0]:
		var x := direction * (HALF_WIDTH + 0.22)
		var first := Vector3(x, STEP_RISE + 0.96, -0.64)
		var slope := Vector3(0, STEP_RISE / STEP_DEPTH, -1.0)
		var last := first + slope * (STEP_DEPTH * (STEPS - 1) + 0.20)
		_street.beam(_frame * (first - slope * 0.30), _frame * last, 0.034, "dark_iron")
		_entry_pier(x, int(direction))
		_street.add_lamp(_frame * Vector3(x, 1.52, 0.49), 2.5, 0.74, 0.53)
		_planting(direction)
	_terraces()
	_upper_gallery()
	_stairs_sign()
	_courtyard(facades)


func _treads(index: int, y: float, z: float) -> void:
	var breaks := [-1.85, -0.99 + 0.08 * sin(index * 2.2), 0.073 + 0.11 * cos(index * 1.8),
		0.92 + 0.13 * sin(index * 1.3), 1.85]
	for block in breaks.size() - 1:
		var left: float = breaks[block] + 0.006
		var right: float = breaks[block + 1] - 0.006
		var face := z + STEP_DEPTH * 0.526
		var lift := 0.021 + 0.008 * sin(block * 1.98 + index * 2.4)
		var tone := Color("a9a496").darkened(0.027 * ((block * 6 + index * 3) % 7))
		_masonry.eased_box(Vector3((left + right) * 0.5, y - STEP_RISE * 0.42, z + 0.012),
			Vector3(right - left, STEP_RISE + 0.023, STEP_DEPTH + 0.039), 0.012, M.CUT_STONE, tone)
		_masonry.quad(Vector3(left, y - 0.018, face + 0.033), Vector3(right, y - 0.018, face + 0.033),
			Vector3(right, y + lift, face + 0.017), Vector3(left, y + lift, face + 0.017), M.CUT_STONE, tone.lightened(0.06))


func _entry_pier(x: float, side: int) -> void:
	var center := Vector3(x, 0.64, 0.34)
	_street.add_collision(_frame * center, Vector3(0.59, 1.46, 0.61), _yaw)
	_masonry.box(center, Vector3(0.578, 1.45, 0.60), M.CUT_STONE, Color("b4aa96"))
	# Opposing split courses make a bonded pier, including the returns that
	# are visible to a driver passing the stairway at a shallow angle.
	var course := 0.202
	for row in 7:
		var split := 0.38 + 0.16 * sin(2.3 * row + side)
		for piece in 2:
			var start := 0.0 if piece == 0 else split
			var end := split if piece == 0 else 1.0
			var block := Vector3(0.61, course - 0.012, 0.63)
			var axis := 0 if row % 2 == 0 else 2
			var offset := Vector3(0.0, -0.065 + (row + 0.5) * course, 0.0)
			offset[axis] = ((start + end) * 0.5 - 0.5) * block[axis]
			block[axis] = block[axis] * (end - start) - 0.011
			var tone := Color("76766a").lerp(Color("9d9787"), 0.5 + 0.38 * sin(4.51 * row + 2.18 * piece + side))
			_masonry.eased_box(Vector3(x, 0, 0.34) + offset, block, 0.011, M.CUT_STONE, tone)
	_masonry.eased_box(Vector3(x, 1.34, 0.34), Vector3(0.63, 0.067, 0.66), 0.013, M.CUT_STONE, Color("a19a87"))
	_masonry.eased_box(Vector3(x, 1.398, 0.34), Vector3(0.69, 0.105, 0.72), 0.018, M.CUT_STONE, Color("d6d0c0"))
	_box(Vector3(x, 1.487, 0.34), Vector3(0.275, 0.073, 0.28), "dark_iron")
	_masonry.eased_box(Vector3(x, 1.569, 0.34), Vector3(0.255, 0.154, 0.25), 0.016, M.GLASS, Color("e3dac0"))
	_box(Vector3(x, 1.662, 0.34), Vector3(0.305, 0.037, 0.31), "zinc")


func _planting(direction: float) -> void:
	var edge := direction * (HALF_WIDTH + 0.60)
	for branch in 5:
		var site := Vector3(edge + 0.13 * direction, 0.08 + branch * 0.112, -0.38 - 0.71 * branch)
		if branch in [0, 3]:
			_street.planter(_frame * site, 0.91 + 0.12 * branch, _yaw + direction * 0.5)
		else:
			_street.understory(_frame * site, 1.10 + 0.12 * (branch % 2), _yaw + branch * 1.73, branch == 2)


func _terraces() -> void:
	var architecture := Architecture.new(_street, _masonry)
	for tier in 3:
		var depth := 0.76 + tier * 1.61
		var height := 0.82 + tier * 0.56
		for side: float in [-1.0, 1.0]:
			var x := side * (2.69 + (tier % 2) * 0.14)
			architecture.rubble_wall(Vector3(x, height * 0.36, -depth), 1.18, height, 0.39, tier * 29 + int(side * 103))
			_masonry.box(Vector3(x, height * 0.38, -depth - 0.71), Vector3(1.05, height * 0.73, 1.47),
				M.RUBBLE, Color("8c8e7d"))
			_box(Vector3(x, height * 0.77, -depth - 0.58), Vector3(1.02, 0.09, 1.07), "soil")
			_street.xanadu(_frame * Vector3(x, height * 0.82, -depth - 0.64), 1.36 + (tier % 2) * 0.24, _yaw + side * 2 + tier)


func _upper_gallery() -> void:
	var upper := _frame * Transform3D(Basis.IDENTITY, Vector3(0.0, STEPS * STEP_RISE, -8.41))
	_masonry.begin(upper)
	var structure := Architecture.new(_street, _masonry)
	structure.arcade(upper, 4.86, 1.35, 0.055, 2.69, 2, Color("c2b390"), Color("b5a58b"), false)
	structure.street_gable(0.0, 5.21, 2.88, 1.56, 1.91, 0.86, Color("c7ba9e"), Color("b6aaa0"))
	_masonry.begin(_frame)


func _stairs_sign() -> void:
	var plaque := Vector3(-1.99, 1.16, 0.675)
	_masonry.box(plaque, Vector3(0.84, 0.28, 0.053), M.WOOD, Color("6d6451"))
	_masonry.box(plaque + Vector3.BACK * 0.035, Vector3(0.78, 0.234, 0.031), M.METAL, Color("546779"))
	for x: float in [-0.39, 0.39]:
		_masonry.box(plaque + Vector3(x, 0.0, 0.049), Vector3(0.017, 0.24, 0.015), M.STONE, Color("bdb697"))
	_street.lettering("ESCADARIA\nDAS FIGUEIRAS", _frame * (plaque + Vector3.BACK * 0.055),
		_yaw, 0.00365, Color("ebdcac"), true)


func _courtyard(facades: RefCounted) -> void:
	var level := STEPS * STEP_RISE
	_box(Vector3(0, level * 0.5 - 0.065, -8.10), Vector3(5.66, level + 0.18, 3.70), "basalt_wall", true)
	_box(Vector3(0, level + 0.018, -8.10), Vector3(5.71, 0.081, 3.74), "window_sill")
	for side: float in [-1.0, 1.0]:
		var x := side * 2.55
		_box(Vector3(x, level + 0.31, -8.34), Vector3(0.51, 0.62, 3.08), "basalt_wall")
		_box(Vector3(x, level + 0.644, -8.34), Vector3(0.60, 0.075, 3.18), "coping")
		for z: float in [-7.52, -9.04]:
			_street.planter(_frame * Vector3(x * 0.91, level + 0.70, z), 0.81, _yaw)
	facades.add(_frame * Vector3(0, level + 0.056, -9.72), 5.48, 3.52, 4.18, _yaw, F.IVORY, true, 118)


func _post(base: Vector3) -> void:
	_box(base + Vector3.UP * 0.18, Vector3(0.044, 0.36, 0.044), "dark_iron")
	_masonry.box(base + Vector3.UP * 0.018, Vector3(0.098, 0.036, 0.098), M.METAL, Color("73766d"))


func _box(center: Vector3, size: Vector3, material: String, solid := false) -> void:
	_street.add_box(_frame * center, size, material, solid, _yaw)
