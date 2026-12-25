extends RefCounted

const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const Village = preload("res://scripts/tools/build_jabuticabeiras_coast_village.gd")
const Ground = preload("res://scripts/tools/build_jabuticabeiras_ground.gd")
const Masonry = preload("res://scripts/tools/build_jabuticabeiras_masonry.gd")
const TreeMesh = preload("res://scripts/tools/build_jabuticabeiras_trees.gd")
const BakedMultiMesh = preload("res://scripts/city/baked_multimesh.gd")
const M = Masonry.Finish
const Slope = preload("res://assets/shaders/jabuticabeiras/foothills.gdshader")
const Woods = preload("res://assets/textures/figueiras/mata-da-serra.png")
const Meadow = preload("res://assets/textures/jabuticabeiras/grama-do-largo.png")
const LEAVES = preload("res://assets/textures/jabuticabeiras/jabuticaba-spray.png")
const FOLIAGE = preload("res://assets/shaders/jabuticabeiras/leaves.gdshader")
const CONIFER_BARK = preload("res://assets/textures/rally/bark.png")
const NORTH_EDGE := Layout.LENGTH + 24.0
const SOUTH_EDGE := -24.0
const LATERAL_EDGE := 49.0
const GOLDEN_ANGLE := 2.39996323

const SOUTH_HILLS := [
	Vector4(-46.0, 19.0, 7.9, 11.0), Vector4(-54.0, -25.0, 9.5, 14.0),
	Vector4(-73.0, -47.0, 18.5, 22.0), Vector4(-86.0, 43.0, 17.8, 19.0),
	Vector4(-105.0, -5.0, 10.3, 22.0), Vector4(-136.0, 8.0, 18.8, 26.0),
]
const GROVES := [
	Vector4(205, 37, 15, 29), Vector4(245, 45, 18, 30),
	Vector4(166.8, -18.9, 4.4, 9), Vector4(181.5, -19.8, 4.6, 12),
	Vector4(201.0, -17.0, 5.0, 9), Vector4(223.0, -22.3, 5.9, 11),
	Vector4(242.2, -33.2, 3.6, 7), Vector4(255.2, -42.5, 4.0, 7),
	Vector4(264.0, -54.5, 3.6, 7), Vector4(278.9, -66.8, 4.1, 6),
	Vector4(293.5, -64.0, 4.6, 7), Vector4(244, -19, 5.2, 7), Vector4(259, -37, 7, 12),
	Vector4(276, -51, 6.5, 11), Vector4(284, -32, 9.0, 12),
	Vector4(293, -39, 6.5, 10), Vector4(308, -40, 8.5, 18),
	Vector4(272, 53, 20, 35), Vector4(299, 19, 19, 36),
	Vector4(-47, -27, 10, 28), Vector4(-46, 22, 15, 42),
	Vector4(-69, -43, 16, 30), Vector4(-95, 40, 17, 32),
	Vector4(-110, -9, 19, 27),
	Vector4(44, -62, 17, 24), Vector4(74, -52, 14, 21),
	Vector4(24, 64, 14, 22), Vector4(109, 58, 12, 28),
	Vector4(11, -20.5, 6.2, 8), Vector4(34, 22.0, 7.2, 9),
	Vector4(58, -22.0, 7.8, 10), Vector4(75, 21.0, 7.2, 9),
	Vector4(125, 25.0, 8.0, 10),
	Vector4(166.0, 24.8, 11.6, 19), Vector4(177.0, 30.0, 11.1, 16),
	Vector4(179.5, 37.2, 16.4, 27), Vector4(226.0, 13.8, 13.6, 19),
	Vector4(205.0, 60.5, 20.2, 23), Vector4(274.0, -37.0, 10.5, 18),
	Vector4(-28.0, -20.4, 11.1, 17), Vector4(-34.0, 36.1, 17.0, 19),
]
# Tall pines stand inland, above the roofs.
const ARAUCARIA_GROVES := [
	[Vector3(156.0, 24.4, 11.4), Vector3(167.1, 24.9, 14.0), Vector3(172.1, 23.6, 10.8),
		Vector3(183.5, 33.9, 13.5), Vector3(189.0, 28.2, 11.9)],
	[Vector3(-27.1, 17.6, 10.8), Vector3(-37.0, 20.0, 14.6), Vector3(-52.5, 18.2, 12.8),
		Vector3(-32.0, -19.1, 13.4), Vector3(-49.0, -23.8, 14.2)],
	[Vector3(35.8, 31.0, 13.9), Vector3(40.0, 28.4, 10.5), Vector3(69.7, -29.3, 13.6),
		Vector3(79.6, -31.6, 12.4), Vector3(122.0, 34.5, 14.9)],
]
const REAR_LOTS := [
	Vector3(11.2, 19.6, 5.1), Vector3(20.7, 25.8, 6.2), Vector3(32.8, -23.9, 6.1),
	Vector3(37.1, 16.9, 4.7), Vector3(49.6, -20.7, 6.4), Vector3(56.2, 23.2, 5.8),
	Vector3(68.9, 17.4, 6.0), Vector3(77.8, -23.6, 5.2), Vector3(82.5, 27.2, 6.8),
	Vector3(96.3, 19.0, 5.5), Vector3(117.7, 20.5, 4.8),
	Vector3(138.8, 22.9, 6.0),
]

const TreeClearance = preload("res://scripts/tools/street/tree_clearance.gd")

var _masonry: Masonry
var _tree_clearance: TreeClearance
var _random := RandomNumberGenerator.new()
var _terrain := ShaderMaterial.new()
var _canopy_material: ShaderMaterial
var _canopy_meshes: Array[ArrayMesh] = []


func _init(masonry: Masonry, tree_clearance: TreeClearance) -> void:
	_masonry = masonry
	_tree_clearance = tree_clearance


func build(parent: Node3D) -> void:
	dress_terrain(parent)
	_random.seed = 617493
	_terrain.resource_name = "CapimEMataDaEncosta"
	_terrain.shader = Slope
	_terrain.set_shader_parameter("meadow_map", Meadow)
	_terrain.set_shader_parameter("sea_level", _sea_level())
	_terrain.set_shader_parameter("coast_start", NORTH_EDGE)
	_terrain.set_shader_parameter("woodland_map", Woods)
	for side: float in [-1.0, 1.0]:
		var start := -130.0 if side < 0.0 else LATERAL_EDGE - 0.7
		var end := -LATERAL_EDGE + 0.7 if side < 0.0 else 130.0
		_patch(parent, Rect2(Vector2(start, SOUTH_EDGE), Vector2(end - start, NORTH_EDGE - SOUTH_EDGE)), 2.6)
	for rect: Rect2 in [
		Rect2(-131.0, NORTH_EDGE - 0.7, 131.0, 124.0),
		Rect2(0.0, NORTH_EDGE - 0.7, 131.0, 124.0),
		Rect2(-131.0, -150.0, 131.0, 127.0),
		Rect2(0.0, -150.0, 131.0, 127.0),
	]:
		_patch(parent, rect, 2.2)
	_water(parent)
	_rocky_shore(parent)
	_hillside_houses()
	Village.new().build(parent, self)


# Use the material shared by the collision-matched surface and raised beds so
# the contact/sun bakes update both through the regular pavement pipeline.
static func dress_terrain(parent: Node3D) -> void:
	var strip := parent.find_child("Pavement_3_*", false, false) as MeshInstance3D
	if strip:
		var finish := strip.mesh.surface_get_material(0) as ShaderMaterial
		finish.set_shader_parameter("albedo_map", preload("res://assets/textures/jabuticabeiras/solo-dos-quintais.jpg"))
		finish.set_shader_parameter("normal_texture", preload("res://assets/textures/jabuticabeiras/solo-dos-quintais-normal.jpg"))
		finish.set_shader_parameter("has_garden_floor", true)


func plant_groves(parent: Node3D) -> void:
	_install_canopy_meshes()
	_forest(parent)
	_araucarias(parent)


func _patch(parent: Node3D, area: Rect2, spacing: float) -> void:
	var across_count := ceili(area.size.x / spacing)
	var lane_count := ceili(area.size.y / spacing)
	var vertices := PackedVector3Array()
	var local := PackedVector2Array()
	var shades := PackedColorArray()
	var normals := PackedVector3Array()
	for lane in lane_count + 1:
		for column in across_count + 1:
			var offset := lerpf(area.position.x, area.end.x, float(column) / across_count)
			var station := lerpf(area.position.y, area.end.y, float(lane) / lane_count)
			var point := _ground(station, offset)
			if station >= SOUTH_EDGE and station <= NORTH_EDGE and absf(offset) <= LATERAL_EDGE:
				point.y -= 0.045
			vertices.append(point)
			local.append(Vector2(offset, station))
	var width := across_count + 1
	for lane in lane_count + 1:
		for column in across_count + 1:
			var index := lane * width + column
			var left := lane * width + maxi(0, column - 1)
			var right := lane * width + mini(across_count, column + 1)
			var lower := maxi(0, lane - 1) * width + column
			var upper := mini(lane_count, lane + 1) * width + column
			var normal := (vertices[right] - vertices[left]).cross(vertices[upper] - vertices[lower]).normalized()
			normals.append(normal)
			shades.append(_biome(local[index].y, local[index].x, normal))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_terrain)
	for lane in lane_count:
		for column in across_count:
			var lower := lane * width + column
			var upper := lower + width
			for index in [lower, upper, upper + 1, lower, upper + 1, lower + 1]:
				surface.set_color(shades[index])
				surface.set_uv(local[index])
				surface.set_normal(normals[index])
				surface.add_vertex(vertices[index])
	surface.index()
	var mesh := MeshInstance3D.new()
	mesh.name = "Encosta_%d_%d" % [roundi(area.position.x), roundi(area.position.y)]
	mesh.mesh = surface.commit()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)


func _ground(station: float, offset: float) -> Vector3:
	return Layout.position_at(station, offset, _height(station, offset))


func _height(station: float, offset: float) -> float:
	var inside := clampf(station, SOUTH_EDGE, NORTH_EDGE)
	var lateral := clampf(offset, -LATERAL_EDGE, LATERAL_EDGE)
	var street_lift := Ground.surface_lift(inside, lateral) + Layout.grade(inside) - Layout.grade(station)
	var reach := maxf(absf(offset) - LATERAL_EDGE, 0.0)
	var west_flank := (10.0 + 9.1 * cos(station * 0.042 - 0.55)) * smoothstep(0.0, 54.0, reach)
	var east_flank := (12.0 + 9.5 * sin(station * 0.038 + 1.28)) * smoothstep(0.0, 62.0, reach)
	var length := absf(inside - station)
	var flutes := sin(station * 0.116 + offset * 0.127) * 1.28 + cos(station * 0.055 - offset * 0.23) * 1.67
	var bank := (west_flank if offset < 0.0 else east_flank) + flutes * smoothstep(0.0, 34.0, reach)
	bank *= 1.0 - smoothstep(15.0, 52.0, length)
	if offset < 0.0:
		bank = lerpf(bank, -reach * 0.20, smoothstep(89.0, 109.0, station))
	if station > NORTH_EDGE:
		var shore := offset - _shoreline(station)
		var fold := 0.26 * sin(offset * 0.42 + station * 0.096) + 0.53 * sin(station * 0.165)
		var beach := minf(shore, 10.0) * 0.105
		var rise := maxf(shore - 10.0, 0.0) * (0.25 + 0.079 * sin(station * 0.058))
		var headland := minf(beach + rise, 18.0) + fold * 0.52
		var upcountry := 10.0 * smoothstep(17.0, 83.0, shore) * (0.66 + 0.34 * cos(station * 0.10))
		return lerpf(street_lift + bank, _sea_level() + headland + upcountry - Layout.grade(station),
			smoothstep(0.0, 29.0, length))
	if is_equal_approx(inside, station):
		return street_lift + bank
	var floor_height := -6.0 - 0.044 * length
	var hills := 0.0
	for hill: Vector4 in SOUTH_HILLS:
		var separation := Vector2((station - hill.x) * 1.14, offset - hill.y).length_squared()
		var h := hill.z * exp(-separation / (hill.w * hill.w * 1.47))
		hills = maxf(hills, h) + minf(hills, h) * 0.33
	var variation := sin(station * 0.128 + offset * 0.092) * 0.95 + cos(station * 0.191 - offset * 0.115) * 0.62
	variation += sin(station * 0.43 + offset * 0.27) * 0.29 + cos(station * 0.36 - offset * 0.42) * 0.24
	return lerpf(street_lift + bank, floor_height + hills + variation, smoothstep(0.0, 15.0, length))


func _shoreline(station: float) -> float:
	var headland := (station - 278.0) / 24.0
	return -23.0 - 0.39 * (station - NORTH_EDGE) - 27.0 * exp(-headland * headland)


func _sea_level() -> float:
	return Layout.grade(140.0) - 14.25


func _water(parent: Node3D) -> void:
	var surface := PlaneMesh.new()
	surface.size = Vector2(840.0, 570.0)
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://assets/shaders/jabuticabeiras/bay_water.gdshader")
	finish.set_shader_parameter("shore", preload("res://assets/textures/jabuticabeiras/encosta-do-mirante.jpg"))
	var water := MeshInstance3D.new()
	water.name = "Baia"
	water.mesh = surface
	water.material_override = finish
	water.position = Vector3(-187.0, _sea_level(), -350.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)


# Rounded granite shelves break through the soil above the water. The same
# set of cracks continues into the shallows. Group the two finishes once
# for the whole bank; all positions are sampled from the baked landform.
func _rocky_shore(parent: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 529141
	var rocks := SurfaceTool.new()
	rocks.begin(Mesh.PRIMITIVE_TRIANGLES)
	var granite := StandardMaterial3D.new()
	granite.vertex_color_use_as_albedo = true
	granite.vertex_color_is_srgb = true
	granite.roughness = 0.88
	rocks.set_material(granite)
	var thicket := SurfaceTool.new()
	thicket.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := ShaderMaterial.new()
	leaves.shader = FOLIAGE
	leaves.set_shader_parameter("leaf_spray", preload("res://assets/textures/jabuticabeiras/xanadu.png"))
	leaves.set_shader_parameter("sun_direction", Layout.SUN_DIRECTION.normalized())
	thicket.set_material(leaves)
	for ledge: Vector3 in [Vector3(110, -17, 1.4), Vector3(120, -13, 1.6),
			Vector3(133, -24, 2.45), Vector3(145, -12.5, 1.2), Vector3(156, -21, 1.8),
			Vector3(170, -25, 1.5), Vector3(189, -30, 2.3), Vector3(201, -26, 1.8)]:
		for block in 6:
			var station := ledge.x + rng.randf_range(-4.8, 4.8)
			var offset := ledge.y + rng.randf_range(-2.3, 2.3)
			var width := ledge.z * rng.randf_range(0.43, 1.65)
			var size := Vector3(width * 1.66, width * 0.80, width)
			_granite(rocks, _ground(station, offset), size, rng)
	for cluster in 37:
		var station := 103.0 + cluster * 2.28 + rng.randf_range(-0.85, 0.85)
		var verge := -Layout.half_width(station) - Layout.SIDEWALK_WIDTH
		var offset := verge - rng.randf_range(1.42, 4.1)
		for plant in rng.randi_range(3, 8):
			var site := _ground(station + rng.randf_range(-1.8, 1.8), offset + rng.randf_range(-0.74, 0.74))
			var width := rng.randf_range(0.47, 1.18)
			var height := width * rng.randf_range(0.48, 0.74)
			var bearing := rng.randf_range(0.0, PI)
			for spray in 3:
				var along := Vector3(cos(bearing), 0.0, sin(bearing))
				var lean := along.cross(Vector3.UP) * height * 0.30
				var right := along * width * 0.66
				var tip := site + Vector3.UP * height + lean
				var base := site - Vector3.UP * 0.12
				var corners := [base - right, base + right, tip + right, tip - right]
				var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
				for vertex: int in [0, 1, 2, 0, 2, 3]:
					thicket.set_uv(uv[vertex])
					thicket.set_normal((along.cross(Vector3.UP) + Vector3.UP * 1.3).normalized())
					thicket.set_color(Color("898c65") if vertex < 2 else Color("c6c997"))
					thicket.add_vertex(corners[vertex])
				bearing += 2.02
	var coast := ArrayMesh.new()
	rocks.generate_normals()
	for surface in [rocks, thicket]:
		surface.index()
		surface.commit(coast)
	var bank := MeshInstance3D.new()
	bank.name = "Encosta_Costao"
	bank.mesh = coast
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bank)


func _granite(surface: SurfaceTool, site: Vector3, size: Vector3, rng: RandomNumberGenerator) -> void:
	var rings := PackedVector3Array()
	var angle := rng.randf_range(0.0, TAU)
	var grain := Color("988771").lerp(Color("7e8278"), rng.randf())
	const SIDES := 9
	for band: Vector2 in [Vector2(0.72, -0.78), Vector2(1.0, -0.06), Vector2(0.78, 0.54),
			Vector2(0.42, 0.85), Vector2(0.0, 1.0)]:
		for side in SIDES:
			var phi := TAU * side / SIDES
			var radius := band.x * (1.0 + 0.11 * sin(3.0 * phi + angle) + 0.065 * cos(5.0 * phi - 1.8))
			var point := Vector3(radius * cos(phi), band.y + radius * 0.16 * sin(phi + angle), radius * sin(phi)) * size
			rings.append(site + point.rotated(Vector3.UP, angle))
	for band in 4:
		for side in SIDES:
			var a := band * SIDES + side
			var b := band * SIDES + (side + 1) % SIDES
			var indices := [a, b, b + SIDES, a, b + SIDES, a + SIDES] if band < 3 else [a, b, b + SIDES]
			for i: int in indices:
				var vertex := rings[i]
				var wet := 1.0 - smoothstep(_sea_level() + 0.12, _sea_level() + 0.83, vertex.y)
				var color := grain.lerp(Color("4a5851"), wet * 0.78)
				surface.set_color(color.darkened(0.10 * (1.0 - float(i / SIDES) * 0.25)))
				surface.add_vertex(vertex)


func _biome(station: float, offset: float, normal: Vector3) -> Color:
	var steepness := Vector2(normal.x, normal.z).length() / maxf(normal.y, 0.18)
	var tune := 0.52 + 0.27 * sin(station * 0.084 + offset * 0.21) + 0.16 * cos(station * 0.19 - offset * 0.06)
	var woods := smoothstep(0.24, 0.72, tune + 0.25 * steepness)
	for grove: Vector4 in GROVES:
		var gap := Vector2(station - grove.x, offset - grove.y)
		if absf(gap.x) < grove.z * 1.26 and absf(gap.y) < grove.z * 1.26:
			var reach := gap.length() / grove.z
			var closure := (1.0 - smoothstep(0.44, 1.26, reach)) * (0.81 + 0.16 * tune)
			woods = maxf(woods, closure)
	var sun := normal.dot(Layout.SUN_DIRECTION.normalized())
	var shade := lerpf(0.68, 1.0, smoothstep(-0.26, 0.72, sun))
	var soil := smoothstep(0.22, 0.80, steepness) * (1.0 - woods) * (0.48 + tune * 0.52)
	return Color(woods, shade, soil)


func _install_canopy_meshes() -> void:
	_canopy_material = ShaderMaterial.new()
	_canopy_material.resource_name = "CopasDaSerra"
	_canopy_material.shader = FOLIAGE
	_canopy_material.set_shader_parameter("leaf_spray", LEAVES)
	_canopy_material.set_shader_parameter("distant_grove", true)
	_canopy_material.set_shader_parameter("sun_direction", Layout.SUN_DIRECTION.normalized())
	var builder := TreeMesh.new()
	for species in 3:
		_canopy_meshes.append(builder.build_forest_crown(species))


func _forest(parent: Node3D) -> void:
	var trunks := TreeMesh.new().build_distant_bark(0)
	var timber := StandardMaterial3D.new()
	timber.albedo_texture = CONIFER_BARK
	timber.vertex_color_use_as_albedo = true
	timber.albedo_color = Color("8e8272")
	timber.roughness = 0.96
	# Groups follow crests and sheltered hollows. Houses occupy the gaps.
	for patch_index in GROVES.size():
		var patch: Vector4 = GROVES[patch_index]
		var shoreline := patch.x > 154.0 and patch.y < 0.0
		var trunk_placements: Array = []
		var placements: Array[Array] = [[], [], []]
		var orientation := Basis(Vector3.UP, patch_index * GOLDEN_ANGLE)
		for index in int(patch.w):
			var angle := index * GOLDEN_ANGLE + _random.randf_range(-0.32, 0.32)
			var radial := Vector2.from_angle(angle) * patch.z * sqrt((index + 0.5) / patch.w)
			var sample := orientation * Vector3(radial.x, 0.0, radial.y * (0.77 + 0.16 * sin(patch_index)))
			var station := patch.x + sample.x
			var offset := patch.y + sample.z
			var age := _random.randf_range(3.5, 7.6) * (1.28 if index % 11 == 0 else 1.0)
			var species := index % 3
			var tree := _ground(station, offset)
			var shape := Vector3(age * _random.randf_range(0.72, 1.13), age, age * _random.randf_range(0.68, 1.07))
			var frame := Transform3D(Basis(Vector3.UP, angle).scaled_local(shape), tree)
			var bounds := _canopy_meshes[species].get_aabb()
			if shoreline:
				bounds = bounds.merge(trunks.get_aabb())
			if _tree_clearance.fits(frame, bounds):
				placements[species].append(frame)
				if shoreline:
					trunk_placements.append(frame)
		for species in 3:
			var label := "Mata_%d_%d" % [patch_index, species]
			_group(parent, label, _ground(patch.x, patch.y), placements[species],
				_canopy_meshes[species], _canopy_material)

		if shoreline:
			_group(parent, "Mata_%d_fustes" % patch_index, _ground(patch.x, patch.y), trunk_placements, trunks, timber)


func _araucarias(parent: Node3D) -> void:
	var builder := TreeMesh.new()
	var first := builder.build_hillside_araucaria(0)
	var second := builder.build_hillside_araucaria(1)
	var conifers := [first, second]
	var foliage := _canopy_material.duplicate() as ShaderMaterial
	foliage.resource_name = "CopasDasAraucarias"
	var timber := StandardMaterial3D.new()
	timber.resource_name = "CascaDasAraucarias"
	timber.albedo_texture = CONIFER_BARK
	timber.albedo_color = Color("8b8072")
	timber.vertex_color_use_as_albedo = true
	timber.roughness = 0.92
	for area in ARAUCARIA_GROVES.size():
		var sites: Array = ARAUCARIA_GROVES[area]
		var center := _ground(sites[0].x, sites[0].y)
		var placements: Array[Array] = [[], []]
		for index in sites.size():
			var site: Vector3 = sites[index]
			var turn := index * GOLDEN_ANGLE + area * 0.91
			var shape := Vector3(0.91 + 0.09 * sin(turn), 1.0, 0.94 + 0.12 * cos(turn)) * site.z
			var matrix := Transform3D(Basis(Vector3.UP, turn).scaled_local(shape), _ground(site.x, site.y))
			var model: Dictionary = conifers[index % 2]
			var bounds: AABB = model.bark.get_aabb().merge(model.leaves.get_aabb())
			if _tree_clearance.fits(matrix, bounds):
				placements[index % 2].append(matrix)
		for species in 2:
			var label := "Mata_Araucaria_%d_%d" % [area, species]
			var tree: Dictionary = conifers[species]
			_group(parent, label + "_copa", center, placements[species], tree.leaves, foliage)
			_group(parent, label + "_tronco", center, placements[species], tree.bark, timber)


func _group(parent: Node3D, label: String, center: Vector3, placements: Array, mesh: ArrayMesh,
		material: Material) -> void:
	if placements.is_empty():
		return
	var multimesh := BakedMultiMesh.new()
	multimesh.mesh = mesh
	var transforms: Array[Transform3D] = []
	for tree: Transform3D in placements:
		tree.origin -= center
		transforms.append(tree)
	multimesh.instance_transforms = transforms
	var grove := MultiMeshInstance3D.new()
	grove.name = label
	grove.position = center
	grove.multimesh = multimesh
	grove.material_override = material
	grove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(grove)


func _hillside_houses() -> void:
	var lots := [
		Vector4(-41, 15.9, 5.4, PI + 0.29), Vector4(-48, 26.7, 4.9, PI - 0.31),
		Vector4(-58, 15.5, 4.6, PI + 0.18), Vector4(-62, 22.7, 5.2, PI - 0.29),
	]
	for index in lots.size():
		var lot: Vector4 = lots[index]
		_cottage(_ground(lot.x, lot.y), lot.z, lot.w, index)
	for index in REAR_LOTS.size():
		var lot: Vector3 = REAR_LOTS[index]
		var across := Layout.right(lot.x) * -signf(lot.y)
		var yaw := atan2(across.x, across.y) + 0.18 * sin(index * 1.41)
		_cottage(_ground(lot.x, lot.y), lot.z, yaw, index + lots.size())


func _cottage(site: Vector3, width: float, yaw: float, index: int) -> void:
	var walls := [Color("c2b099"), Color("a78e7c"), Color("b5b8a5"), Color("aab4b2"), Color("c2b69c")]
	var wall: Color = walls[index % walls.size()]
	var roof := Color("c6a08e").lerp(Color("8d827d"), 0.24 * (index % 4))
	var joinery := Color("55594e").lerp(Color("6c7a77"), 0.24 * (index % 3))
	var height := 2.65 + (0.90 if index % 4 == 1 else 0.20 * (index % 3))
	var depth := 3.3 + 0.25 * (index % 3)
	var foundation := site + Vector3.UP * 0.29
	var half := width * 0.5
	var eaves := half + 0.24
	var peak := height + 0.88 + (index % 3) * 0.14
	var frame := Transform3D(Basis(Vector3.UP, yaw), foundation)
	_tree_clearance.add(frame, AABB(Vector3(-eaves, -2.1, -depth - 0.36),
		Vector3(eaves * 2.02, peak + 2.25, depth + 0.72)))
	_masonry.begin(frame)
	_masonry.box(Vector3(0, -0.96, -depth * 0.5), Vector3(width + 0.17, 2.05, depth + 0.42), M.STONE, Color("8e8e7e"), 0.92)
	_masonry.box(Vector3(0, height * 0.5, -depth * 0.5), Vector3(width, height, depth), M.PLASTER, wall)
	_masonry.quad(Vector3(-eaves, height, 0.32), Vector3(eaves, height, 0.32),
		Vector3(eaves, peak, -depth * 0.56), Vector3(-eaves, peak, -depth * 0.56), M.TILE, roof)
	_masonry.quad(Vector3(eaves, height, -depth - 0.35), Vector3(-eaves, height, -depth - 0.35),
		Vector3(-eaves, peak, -depth * 0.56), Vector3(eaves, peak, -depth * 0.56), M.TILE, roof.darkened(0.12))
	for side: float in [-1.0, 1.0]:
		var left := Vector3(side * half, height - 0.008, -depth)
		var right := Vector3(side * half, height - 0.008, 0.0)
		var top := Vector3(side * half, peak, -depth * 0.56)
		if side < 0.0:
			_masonry.triangle(left, right, top, M.PLASTER, wall.darkened(0.10))
		else:
			_masonry.triangle(right, left, top, M.PLASTER, wall.darkened(0.10))
	_masonry.box(Vector3(0, peak + 0.015, -depth * 0.56), Vector3(eaves * 2.01, 0.13, 0.23), M.TILE, roof)
	_masonry.box(Vector3(0, height - 0.045, 0.273), Vector3(eaves * 2.02, 0.13, 0.075), M.WOOD, joinery)
	for side: float in [-1.0, 1.0]:
		var x := width * 0.27 * side
		var center := Vector3(x, height * 0.66, 0.025)
		var glass := Color("617789").lerp(joinery, 0.30 + 0.18 * ((index + int(side > 0.0)) % 3))
		_masonry.box(center, Vector3(0.96, 0.91, 0.085), M.WOOD, joinery)
		_masonry.box(center + Vector3.BACK * 0.055, Vector3(0.78, 0.73, 0.025), M.GLASS, glass, 0.90)
		_masonry.box(center + Vector3.BACK * 0.073, Vector3(0.045, 0.76, 0.028), M.WOOD, joinery)
		_masonry.box(center + Vector3(0, -0.43, 0.084), Vector3(1.03, 0.09, 0.17), M.STONE, wall)
	_masonry.box(Vector3(0, 0.93, 0.024), Vector3(0.75, 1.86, 0.09), M.WOOD, joinery)
	if index % 3 != 1:
		_masonry.box(Vector3(-width * 0.31, peak + 0.20, -depth * 0.74), Vector3(0.37, 0.94, 0.42), M.BRICK, roof)
		_masonry.box(Vector3(-width * 0.31, peak + 0.65, -depth * 0.74), Vector3(0.48, 0.10, 0.52), M.STONE, wall)
