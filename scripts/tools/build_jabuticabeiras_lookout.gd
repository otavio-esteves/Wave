extends RefCounted

const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const Ground = preload("res://scripts/tools/build_jabuticabeiras_ground.gd")
const Masonry = preload("res://scripts/tools/build_jabuticabeiras_masonry.gd")
const Architecture = preload("res://scripts/tools/build_jabuticabeiras_architecture.gd")
const M = Masonry.Finish
const FIRST_POST := 104.0
const BAY_WIDTH := 2.58

var _street
var _masonry: Masonry


func _init(street, masonry: Masonry) -> void:
	_street = street
	_masonry = masonry


func build() -> void:
	var bays := ceili((Layout.LENGTH - FIRST_POST) / BAY_WIDTH)
	var stone := Architecture.new(_street, _masonry)
	var previous := Vector3.ZERO
	for index in bays + 1:
		var station := lerpf(FIRST_POST, Layout.LENGTH, float(index) / bays)
		var offset := -Layout.half_width(station) - Layout.SIDEWALK_WIDTH - 0.16
		var foot := Layout.position_at(station, offset, Ground.surface_lift(station, offset))
		var yaw: float = _street.rotation_for_cross(station)
		var timber := Color("91816a").lerp(Color("c0a88a"), 0.44 + 0.39 * sin(index * 2.02))
		var stone_before := _stone_bay(index)
		var stone_after := _stone_bay(index + 1)
		if stone_before != stone_after:
			_pier(foot, yaw)
		elif not stone_before:
			_post(foot, yaw, 0.97 + 0.045 * cos(index * 1.49), timber)
		if index > 0:
			var along := foot - previous
			if stone_before:
				var face := along.cross(Vector3.UP).normalized()
				var axis := along.normalized()
				_masonry.begin(Transform3D(Basis(axis, face.cross(axis), face), previous.lerp(foot, 0.5)))
				stone.rubble_wall(Vector3.UP * 0.26, along.length() - 0.02, 0.75, 0.39, 486 + index)
				_collision(previous, foot, 0.70, 0.57)
			else:
				var outer := Vector3(along.z, 0.0, -along.x).normalized()
				for level: float in [0.33, 0.74]:
					var shift := Vector3.UP * level + outer * 0.074
					_board(previous + shift, foot + shift, 0.101, 0.054, timber.darkened(0.09))
				_collision(previous, foot)
		previous = foot
	_end_gate(previous)
	_farm_lane()
	_retaining_wall()


func _stone_bay(index: int) -> bool:
	return (index >= 2 and index <= 6) or (index >= 13 and index <= 20) or (index >= 26 and index <= 29)


func _pier(foot: Vector3, yaw: float) -> void:
	_masonry.begin(Transform3D(Basis(Vector3.UP, yaw), foot))
	_masonry.eased_box(Vector3.UP * 0.40, Vector3(0.56, 0.86, 0.55), 0.021, M.RUBBLE, Color("999181"))
	_masonry.eased_box(Vector3.UP * 0.855, Vector3(0.64, 0.11, 0.64), 0.025, M.CUT_STONE, Color("c8bc9e"))
	_street.add_collision(foot + Vector3.UP * 0.45, Vector3(0.62, 0.91, 0.62), yaw)


func _post(foot: Vector3, yaw: float, height: float, tone: Color) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), foot)
	_masonry.begin(frame)
	_masonry.box(Vector3.UP * (height * 0.5 - 0.025), Vector3(0.14, height, 0.155), M.WOOD, tone)
	# The weathered top has two shallow pitched cuts that shed rain.
	var a := Vector3(-0.07, height - 0.025, 0.0775)
	var b := Vector3(0.07, height - 0.025, 0.0775)
	var c := Vector3(0.07, height - 0.025, -0.0775)
	var d := Vector3(-0.07, height - 0.025, -0.0775)
	var front := Vector3(0, height + 0.019, 0.0775)
	var back := Vector3(0, height + 0.019, -0.0775)
	_masonry.quad(a, front, back, d, M.WOOD, tone.lightened(0.08))
	_masonry.quad(front, b, c, back, M.WOOD, tone.lightened(0.04))
	_masonry.triangle(a, b, front, M.WOOD, tone)
	_masonry.triangle(c, d, back, M.WOOD, tone)
	for level: float in [0.33, 0.74]:
		_masonry.box(Vector3(0.071, level, 0.0), Vector3(0.011, 0.024, 0.024), M.METAL, Color("666056"))


func _board(first: Vector3, last: Vector3, height: float, thickness: float, tone: Color) -> void:
	var along := (last - first).normalized()
	var outer := along.cross(Vector3.UP).normalized()
	var up := outer.cross(along)
	_masonry.begin(Transform3D(Basis(along, up, outer), first.lerp(last, 0.5)))
	_masonry.box(Vector3.ZERO, Vector3(first.distance_to(last) + 0.016, height, thickness), M.WOOD, tone)


func _collision(first: Vector3, last: Vector3, height := 1.0, thickness := 0.15) -> void:
	var span := last - first
	var center := first.lerp(last, 0.5) + Vector3.UP * height * 0.5
	_street.add_collision(center, Vector3(Vector2(span.x, span.z).length() + 0.03, height, thickness),
		atan2(-span.z, span.x))


func _end_gate(first: Vector3) -> void:
	var offset := Layout.half_width(Layout.LENGTH) + Layout.SIDEWALK_WIDTH + 0.16
	var last := Layout.position_at(Layout.LENGTH, offset, Ground.surface_lift(Layout.LENGTH, offset))
	var middle := first.lerp(last, 0.5)
	var yaw: float = _street.rotation_for_cross(Layout.LENGTH)
	var tone := Color("9b846a")
	_post(last, yaw, 1.09, tone)
	for end: Vector3 in [first, last]:
		for level: float in [0.34, 0.83]:
			_board(end + Vector3.UP * level, middle + Vector3.UP * level, 0.105, 0.072, tone)
		_board(end + Vector3.UP * 0.34, middle + Vector3.UP * 0.83, 0.086, 0.057, tone)
	_masonry.begin(Transform3D(Basis(Vector3.UP, yaw), middle))
	_masonry.box(Vector3.UP * 0.60, Vector3(0.13, 0.61, 0.093), M.WOOD, tone)
	_collision(first, last)

func _ground(station: float, side: float) -> Vector3:
	return Layout.position_at(station, side, Ground.surface_lift(station, side))


func _farm_lane() -> void:
	# The entrance flares at the open road and narrows into the two wheel tracks.
	var earth := StandardMaterial3D.new()
	earth.resource_name = "SaibroDaPorteira"
	earth.vertex_color_use_as_albedo = true
	earth.roughness = 0.97
	earth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	earth.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var grit := _gravel()
	earth.albedo_texture = ImageTexture.create_from_image(grit)
	grit.clear_mipmaps()
	grit.bump_map_to_normal_map(0.65)
	grit.generate_mipmaps(true)
	earth.normal_enabled = true
	earth.normal_texture = ImageTexture.create_from_image(grit)
	earth.normal_scale = 0.38
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(earth)
	var previous := PackedVector3Array()
	var tracks := [-1.0, -0.87, -0.72, -0.53, -0.34, 0.0, 0.34, 0.53, 0.72, 0.87, 1.0]
	for row in 25:
		var t := row / 24.0
		var station := Layout.LENGTH + 8.5 * t
		var center := t * (0.4 + 7.4 * t)
		var shoulder := lerpf(4.42, 1.64, smoothstep(0, 0.79, t))
		var current := PackedVector3Array()
		for lane: float in tracks:
			var margin := lane * shoulder + 0.12 * pow(absf(lane), 3) * sin(row * 1.37 + lane)
			current.append(_ground(station, center + margin) + Vector3.UP * 0.025)
		if row > 0:
			for band in tracks.size() - 1:
				var corners := [previous[band], current[band], current[band + 1], previous[band + 1]]
				for i: int in [0, 1, 2, 0, 2, 3]:
					var point: Vector3 = corners[i]
					var across := absf(float(tracks[band + int(i >= 2)]))
					var rut := (1.0 - smoothstep(0.53, 0.95, across)) * smoothstep(0.10, 0.53, across)
					var tone := Color("91816c").lerp(Color("b2a38b"), rut)
					var lane_t := (row - int(i == 0 or i == 3)) / 24.0
					tone.a = (1.0 - smoothstep(0.83, 1.0, across)) * (1.0 - smoothstep(0.88, 1.0, lane_t))
					mesh.set_color(tone.srgb_to_linear())
					mesh.set_uv(Vector2(point.x, point.z) * 0.92)
					mesh.set_normal(Vector3.UP)
					mesh.add_vertex(point)
		previous = current
	mesh.index()
	mesh.generate_tangents()
	var path := MeshInstance3D.new()
	path.name = "CaminhoDeSaibro"
	path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	path.mesh = mesh.commit()
	_street.scene_root.add_child(path)


func _gravel() -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 80655
	var image := Image.create(192, 192, false, Image.FORMAT_RGB8)
	for y in 192:
		for x in 192:
			var speck := rng.randf_range(0.78, 0.99)
			image.set_pixel(x, y, Color(speck, speck * 0.98, speck * 0.93))
	for stone in 1550:
		var x := rng.randi_range(0, 191)
		var y := rng.randi_range(0, 191)
		var size := rng.randi_range(1, 3)
		var shade := rng.randf_range(0.68, 1.0)
		for yy in size:
			for xx in size:
				if (xx == 0 and yy == 0) or xx + yy < size + 1:
					var light := shade * (0.89 if xx + yy >= size else 1.0)
					image.set_pixel((x + xx) % 192, (y + yy) % 192, Color(light, light * 0.97, light * 0.92))
	image.generate_mipmaps()
	return image


func _retaining_wall() -> void:
	var stone := Architecture.new(_street, _masonry)
	var points: Array[Vector2] = [
		Vector2(181.6, 9.1), Vector2(185.0, 8.15), Vector2(188.2, 7.05),
		Vector2(191.2, 7.70), Vector2(194.5, 11.6), Vector2(196.0, 16.4),
		Vector2(195.4, 22.8),
	]
	for i in range(1, points.size()):
		var a := _ground(points[i - 1].x, points[i - 1].y)
		var b := _ground(points[i].x, points[i].y)
		var axis := (a - b).normalized()
		var face := axis.cross(Vector3.UP).normalized()
		var basis := Basis(axis, face.cross(axis), face)
		_masonry.begin(Transform3D(basis, a.lerp(b, 0.5)))
		var high := 0.91 + 0.11 * sin(i * 0.82)
		stone.rubble_wall(Vector3.UP * (high * 0.5 - 0.19), a.distance_to(b) + 0.14, high, 0.49, 1590 + i)
