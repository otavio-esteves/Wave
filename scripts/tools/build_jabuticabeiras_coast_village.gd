extends RefCounted

const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const LIME = preload("res://assets/textures/jabuticabeiras/reboco-mineral.png")
const TILE = preload("res://assets/textures/jabuticabeiras/telha-colonial.png")
const WALLS := [Color("dfcb9f"), Color("d8a880"), Color("c4c7ac"), Color("f2dbc1"),
	Color("afbab8"), Color("e1b684"), Color("cdad94")]
const ROOFS := [Color("fff4d7"), Color("f7dfba"), Color("d5c0a5"), Color("eac4a2")]
const FOUNDATION := Color("877967")

var _terrain: RefCounted
var _walls: SurfaceTool
var _roofs: SurfaceTool
var _joinery: SurfaceTool


func build(parent: Node3D, terrain: RefCounted) -> void:
	_terrain = terrain
	_walls = _surface(LIME)
	_roofs = _surface(TILE)
	_joinery = _surface(null)
	# These three garden streets step down the bluff below the outside of the bend.
	for lot: Vector4 in [
		Vector4(166.4, -16.8, 7.4, 2), Vector4(174.8, -19.1, 6.4, 2),
		Vector4(179.4, -15.4, 6.4, 1), Vector4(185.3, -18.8, 7.6, 2),
		Vector4(191.1, -15.3, 6.4, 1), Vector4(194.6, -22.2, 6.8, 2),
		Vector4(200.3, -19.0, 7.0, 2), Vector4(207.0, -14.9, 6.3, 2),
		Vector4(212.2, -18.0, 6.8, 2), Vector4(220.3, -14.7, 7.6, 2),
		Vector4(229.2, -17.2, 6.6, 2),
	]:
		_house(lot.x, lot.y, lot.z, int(lot.w), roundi(lot.x), true)
	# The straight continuation of the street axis beyond the playable map is
	# a reference grid for the settlement. Each footprint samples its actual
	# ground elevation at all four corners, including at the edge of a terrace.
	for row in 3:
		for col in 23:
			if row == 2 and (col < 4 or col > 19 or col % 6 == 0):
				continue
			if row == 0 and col in [4, 12, 19]:
				continue
			var index := col + 29 * row
			var station := 236.5 + col * 3.9 + fmod(row * 1.7, 2.8) + 0.37 * sin(index * 1.7)
			var frontage := 13.8 + row * 8.7 + 1.46 * cos(col * 0.72 + row)
			var offset: float = _terrain._shoreline(station) + frontage
			var floors := 1 + int((index + row) % 4 != 1)
			if row == 1 and col in [3, 9, 15]:
				floors = 3
			_house(station, offset, 5.35 + 0.85 * sin(index * 1.35), floors, index, false)
	var surfaces := ArrayMesh.new()
	for sheet: SurfaceTool in [_walls, _roofs, _joinery]:
		sheet.index()
		sheet.commit(surfaces)
	var village := MeshInstance3D.new()
	village.name = "CasarioDaEnseada"
	village.mesh = surfaces
	parent.add_child(village)


func _surface(texture: Texture2D) -> SurfaceTool:
	var finish := StandardMaterial3D.new()
	finish.albedo_texture = texture
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(finish)
	return surface


func _house(station: float, offset: float, width: float, floors: int, index: int, near_road: bool) -> void:
	var depth := 4.35 + 0.63 * cos(index * 2.19) + (0.54 if near_road else 0.0)
	var skew := 0.17 * sin(index * 1.72)
	var corners := PackedVector3Array()
	var low := INF
	var high := -INF
	var meter := Layout.right(station).x
	for sign_pair: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var x := sign_pair.x * width * 0.5
		var z := sign_pair.y * depth * 0.5
		var point: Vector3 = _terrain._ground(station + (x - skew * z) * meter, offset + z + skew * x)
		corners.append(point)
		low = minf(low, point.y)
		high = maxf(high, point.y)
	if high < float(_terrain._sea_level()) + 0.4:
		return
	var floor_y := lerpf(low, high, 0.66) + 0.16
	var height := floors * (2.27 if near_road else 2.08)
	var wall: Color = WALLS[index % WALLS.size()]
	var roof: Color = ROOFS[index % ROOFS.size()]
	var plan := PackedVector3Array()
	var eaves := PackedVector3Array()
	var centre := (corners[0] + corners[1] + corners[2] + corners[3]) * 0.25
	centre.y = floor_y
	for corner in corners:
		var p := Vector3(corner.x, floor_y, corner.z)
		plan.append(p)
		var overhang := (p - centre).normalized() * 0.39
		eaves.append(p + overhang + Vector3.UP * (height + 0.18))
	var up := Vector3.UP * height
	for side in 4:
		var next := (side + 1) % 4
		var a := plan[side]
		var b := plan[next]
		var crest_a := eaves[side]
		var crest_b := eaves[next]
		_quad(_walls, corners[next] - Vector3.UP * 0.75, corners[side] - Vector3.UP * 0.75, a, b, FOUNDATION)
		_quad(_walls, b, a, a + up, b + up, wall)
		_quad(_joinery, crest_b - Vector3.UP * 0.15, crest_a - Vector3.UP * 0.15, crest_a, crest_b, Color("72503b"))
		_openings(b, a, floors, index + side, height, near_road)
	var gabled := index % 5 == 2 or (near_road and index % 4 == 0)
	var flat := floors >= 2 and index % 6 == 1
	var shorten := 0.0 if gabled else 0.19
	var ridge_a := eaves[0].lerp(eaves[3], 0.5).lerp(eaves[1].lerp(eaves[2], 0.5), shorten)
	var ridge_b := eaves[1].lerp(eaves[2], 0.5).lerp(eaves[0].lerp(eaves[3], 0.5), shorten)
	var roof_rise := 1.18 + 0.34 * sin(index * 1.14) + (0.39 if near_road else 0.0)
	if flat:
		_quad(_walls, eaves[3], eaves[2], eaves[1], eaves[0], Color("ac9e86"))
		for side in 4:
			var back := eaves[side]
			var front := eaves[(side + 1) % 4]
			_quad(_walls, back, front, front + Vector3.UP * 0.34, back + Vector3.UP * 0.34, wall)
		if near_road or index % 3 == 1:
			var tank := eaves[1].lerp(eaves[3], 0.37) + Vector3.UP * 0.12
			var dark_blue := Color("526b76")
			for slice in 10:
				var first := Vector2.from_angle(slice * TAU / 10.0)
				var last := Vector2.from_angle((slice + 1) * TAU / 10.0)
				var a := Vector3(first.x, 0, first.y)
				var b := Vector3(last.x, 0, last.y)
				_quad(_joinery, tank + b * 0.49, tank + a * 0.49,
					tank + a * 0.65 + Vector3.UP * 0.80, tank + b * 0.65 + Vector3.UP * 0.80, dark_blue)
				_face(_joinery, tank + b * 0.68 + Vector3.UP * 0.81, tank + a * 0.68 + Vector3.UP * 0.81,
					tank + Vector3.UP * 0.94, dark_blue.lightened(0.1))
	else:
		ridge_a.y += roof_rise
		ridge_b.y += roof_rise
		_quad(_roofs, eaves[1], eaves[0], ridge_a, ridge_b, roof)
		_quad(_roofs, eaves[3], eaves[2], ridge_b, ridge_a, roof)
		var gable_sheet := _walls if gabled else _roofs
		var gable_tint := wall if gabled else roof
		_face(gable_sheet, eaves[0], eaves[3], ridge_a, gable_tint)
		_face(gable_sheet, eaves[2], eaves[1], ridge_b, gable_tint)
	var clearance := AABB(plan[0] - Vector3.UP * 0.6, Vector3.ZERO)
	for corner in eaves:
		clearance = clearance.expand(corner + Vector3.UP * roof_rise)
	_terrain._tree_clearance.add(Transform3D.IDENTITY, clearance)


func _openings(a: Vector3, b: Vector3, floors: int, index: int, height: float, near_road: bool) -> void:
	var along := (b - a).normalized()
	var out := along.cross(Vector3.UP) * 0.044
	var bays := 3 if a.distance_to(b) > 5.9 else 2
	var share := height / floors
	var frame := Color("625b4c").lerp(Color("647578"), 0.25 * (index % 4))
	for level in floors:
		for bay in bays:
			var center := a.lerp(b, (bay + 0.56) / (bays + 0.11)) + out + Vector3.UP * (share * (level + 0.56))
			var half := along * (0.34 + 0.045 * (index % 3))
			var vertical := Vector3.UP * (0.41 + 0.025 * (index % 3))
			_quad(_joinery, center - half - vertical, center + half - vertical,
				center + half + vertical, center - half + vertical, frame)
			if not near_road:
				continue
			var sill := center - vertical + out
			var trim := Color("c7bd9f")
			var depth := out * 4.1
			_quad(_joinery, sill - half * 1.19, sill + half * 1.19,
				sill + half * 1.19 + depth, sill - half * 1.19 + depth, trim)
			_quad(_joinery, sill - half * 1.19 + depth - Vector3.UP * 0.080, sill + half * 1.19 + depth - Vector3.UP * 0.080,
				sill + half * 1.19 + depth, sill - half * 1.19 + depth, trim.darkened(0.08))
			if level > 0 or (bay + index) % 3 == 1:
				for side: float in [-1.0, 1.0]:
					var post := center + side * half + out
					var shutter := half * side * 0.64 + out * (1.2 + (bay % 2) * 1.6)
					_quad(_joinery, post - vertical, post + shutter - vertical,
						post + shutter + vertical, post + vertical, frame.lightened(0.084))
			_quad(_joinery, center - along * 0.027 - vertical + out, center + along * 0.027 - vertical + out,
				center + along * 0.027 + vertical + out, center - along * 0.027 + vertical + out, trim)
	if near_road and floors > 1 and index % 3 == 0:
		var level := a.lerp(b, 0.50) + Vector3.UP * share
		var span := along * (a.distance_to(b) * 0.35)
		var front := out * 18.0
		var floor_a := level - span + front
		var floor_b := level + span + front
		_quad(_walls, floor_b, floor_a, level - span, level + span, Color("b6a58c"))
		_quad(_walls, floor_a - Vector3.UP * 0.14, floor_b - Vector3.UP * 0.14, floor_b, floor_a, Color("ad9c81"))
		for rail: float in [0.16, 0.78]:
			var high := Vector3.UP * rail
			_quad(_joinery, floor_a + high, floor_b + high, floor_b + high + Vector3.UP * 0.047,
				floor_a + high + Vector3.UP * 0.047, frame)
		for bar in 10:
			var post := floor_a.lerp(floor_b, float(bar) / 9.0)
			_quad(_joinery, post - along * 0.021, post + along * 0.021, post + along * 0.021 + Vector3.UP * 0.79,
				post - along * 0.021 + Vector3.UP * 0.79, frame)


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_face(tool, a, b, c, color)
	_face(tool, a, c, d, color)


func _face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var fixed_light := 0.72 + 0.30 * maxf(normal.dot(Layout.SUN_DIRECTION.normalized()), 0.0)
	var tint := Color(color.r * fixed_light, color.g * fixed_light, color.b * fixed_light)
	var along := Vector3.UP.cross(normal)
	if along.length_squared() < 0.01:
		along = Vector3.RIGHT
	along = along.normalized()
	var across := normal.cross(along)
	for vertex: Vector3 in [a, c, b]:
		tool.set_color(tint)
		tool.set_normal(normal)
		tool.set_uv(Vector2(vertex.dot(along), vertex.dot(across)) * 0.62)
		tool.add_vertex(vertex)
