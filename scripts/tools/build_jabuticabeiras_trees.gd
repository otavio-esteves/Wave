extends "res://scripts/tools/street/tree_mesh.gd"

const GOLDEN_ANGLE := 2.39996323
const OUTLINES := [
	Vector3(0.37, 0.60, 0.35), Vector3(0.27, 0.68, 0.29), Vector3(0.42, 0.57, 0.32),
]
const INNER_LEAF := Color("738b68")
const OUTER_LEAF := Color("d4dfa3")
# Compatibility selects LODs from the MultiMesh node transform. Scale the
# error by the largest placement stored in each family’s instance buffer.
const STREET_BARK_SCALE := 10.0
const DISTANT_BARK_SCALE := 17.0

var _stem_rings: Array[Vector2i] = []


func build_street_tree(variant: int, flowering := false) -> Dictionary:
	random.seed = 38311 + variant * 159 + int(flowering) * 643
	_begin_bark()
	leaves = SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spread: Vector3 = OUTLINES[variant]
	var drift := Vector3(variant * 0.034 - 0.044, 0.0, 0.018 - variant * 0.011)
	var trunk := PackedVector3Array([
		Vector3.DOWN * 0.032, Vector3(0.002, 0.018, -0.004),
		-drift * 0.32 + Vector3.UP * 0.083, -drift * 0.43 + Vector3.UP * 0.153,
		drift * 0.45 + Vector3.UP * 0.246, drift * 1.24 + Vector3.UP * 0.33,
		drift * 1.93 + Vector3.UP * 0.46, drift * 1.65 + Vector3.UP * 0.57,
		drift * 1.91 + Vector3.UP * 0.69, drift * 1.70 + Vector3.UP * (0.85 if flowering else 0.88),
	])
	_stem(trunk, PackedFloat32Array([
		0.043, 0.038, 0.031, 0.028, 0.025, 0.022, 0.016, 0.012, 0.0072, 0.0018]), 15, 0.19)
	_root_flare(trunk[1], variant)
	var crown_center := drift + Vector3.UP * (spread.y + 0.045)
	for limb in 10:
		var rank := float(limb) / 9.0
		var angle := limb * GOLDEN_ANGLE + variant * 0.68 + random.randf_range(-0.24, 0.24)
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var reach := lerpf(1.03, 0.37, pow(rank, 1.65)) * random.randf_range(0.82, 1.09)
		if variant == 2 and outward.x < -0.18:
			reach *= 0.78
		var bend := outward * Vector3(spread.x, 0.0, spread.z)
		var lower := 4 + mini(limb / 3, 3)
		var start := trunk[lower].lerp(trunk[lower + 1], 0.16 + random.randf() * 0.52)
		var tip := drift * 1.50 + bend * reach
		tip.y = spread.y + rank * 0.29 + random.randf_range(-0.061, 0.047)
		if flowering:
			tip.y += 0.056
		_crown_limb(start, tip, outward, crown_center, rank, limb, flowering)
	bark.generate_tangents()
	leaves.index()
	return {"bark": _finish_bark(STREET_BARK_SCALE), "leaves": leaves.commit()}


func _root_flare(base: Vector3, variant: int) -> void:
	for spur in 7:
		var bearing := spur * GOLDEN_ANGLE + variant * 0.92
		var direction := Vector3(cos(bearing), 0.0, sin(bearing))
		var length := random.randf_range(0.055, 0.105)
		var reach := direction * length
		var collar := base + direction * 0.009 + Vector3.UP * random.randf_range(0.041, 0.075)
		var shoulder := base + reach * 0.24 + Vector3.UP * 0.014
		_stem(PackedVector3Array([
			collar, shoulder, base + reach * 0.58 - Vector3.UP * 0.011, base + reach - Vector3.UP * 0.031,
		]), PackedFloat32Array([0.016, 0.014, 0.009, 0.0016]), 7, 0.14)


func _crown_limb(start: Vector3, tip: Vector3, outward: Vector3, crown_center: Vector3,
		rank: float, limb: int, flowering: bool) -> void:
	var lateral := outward.cross(Vector3.UP)
	var curved := lateral * random.randf_range(-0.038, 0.038)
	var elbow := start.lerp(tip, 0.39) + curved - Vector3.UP * 0.052
	var wrist := start.lerp(tip, 0.70) + curved * 0.77 - Vector3.UP * 0.041
	var shoulder := start.lerp(elbow, 0.28) - outward * 0.006
	var radius := lerpf(0.016, 0.0062, rank)
	_stem(PackedVector3Array([start, shoulder, elbow, wrist, wrist.lerp(tip, 0.59), tip]),
		PackedFloat32Array([radius * 1.09, radius, radius * 0.67, radius * 0.42, radius * 0.23, 0.0011]), 8)
	_crown_tuft(wrist, tip, crown_center, outward, flowering, 7)
	for fork in 4:
		var side := -1.0 if (limb + fork) % 2 == 0 else 1.0
		var along := 0.17 + fork * 0.252
		var base := elbow.lerp(tip, along)
		var bud := base + lateral * side * random.randf_range(0.044, 0.115)
		bud += outward * random.randf_range(0.026, 0.089)
		bud.y += random.randf_range(0.012, 0.103)
		var crook := base.lerp(bud, 0.52) - Vector3.UP * 0.015
		var fork_radius := radius * lerpf(0.37, 0.17, along)
		_stem(PackedVector3Array([base, crook, bud]), PackedFloat32Array([fork_radius, fork_radius * 0.68, 0.00067]), 5)
		_crown_tuft(crook, bud, crown_center, (bud - base).normalized(), flowering, 5)


func _crown_tuft(stem: Vector3, tip: Vector3, crown_center: Vector3, outward: Vector3,
		flowering: bool, patches: int) -> void:
	var forward := (tip - stem).normalized()
	var crosswise := Vector3.UP.cross(forward).normalized()
	var up := forward.cross(crosswise).normalized()
	var crown_normal := (tip - crown_center).normalized()
	for patch in patches:
		var portion := (patch + 0.39) / patches
		var phase := patch * GOLDEN_ANGLE + random.randf_range(-0.21, 0.21)
		var radius := random.randf_range(0.024, 0.064)
		var site := stem.lerp(tip, 0.15 + portion * 1.03)
		site += (crosswise * cos(phase) + up * sin(phase)) * radius
		var fluff := (site - tip).normalized()
		var normal := (crown_normal * 0.69 + fluff * 0.37 + outward * 0.13).normalized()
		var angle := atan2(outward.x, outward.z) + phase * 0.31
		var tilt := Basis.from_euler(Vector3(random.randf_range(-0.90, 0.84), angle,
			random.randf_range(-1.30, 1.30)))
		var extent := random.randf_range(0.060, 0.097) * (1.08 if flowering else 1.0)
		var exposure := clampf(0.17 + portion * 0.45 + normal.y * 0.31 + random.randf() * 0.18, 0.04, 0.95)
		var tint := INNER_LEAF.lerp(OUTER_LEAF, exposure)
		tint.a = lerpf(0.35, 0.95, exposure)
		_cluster(site, tilt.scaled_local(Vector3(1.06, 1.0, 0.81)), extent, tint, normal)


func build_distant_bark(variant: int) -> ArrayMesh:
	_begin_bark()
	var drift := Vector3(variant * 0.037 - 0.039, 0.0, 0.021)
	_stem(PackedVector3Array([Vector3.DOWN * 0.017, Vector3.UP * 0.12, drift + Vector3.UP * 0.34,
		drift * 2.0 + Vector3.UP * 0.63, drift * 1.8 + Vector3.UP * 0.84]),
		PackedFloat32Array([0.036, 0.021, 0.014, 0.007, 0.001]), 7)
	for index in 7:
		var bearing := index * GOLDEN_ANGLE - 0.21 * variant
		var level := float(index) / 6.0
		var reach := 0.27 - 0.14 * level
		var first := drift + Vector3.UP * (0.28 + 0.34 * level)
		var tip := Vector3(cos(bearing) * reach, 0.65 + 0.26 * level, sin(bearing) * reach)
		var elbow := first.lerp(tip, 0.58) - Vector3.UP * 0.035
		_stem(PackedVector3Array([first, elbow, tip]), PackedFloat32Array([0.011, 0.0048, 0.0018]), 5)
	return _finish_bark(DISTANT_BARK_SCALE)


func _begin_bark() -> void:
	bark = SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	_stem_rings.clear()


func _finish_bark(placement_scale: float) -> ArrayMesh:
	bark.index()
	var arrays := bark.commit_to_arrays()
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var lods := {}
	var previous_error := 0.0
	var previous_count := indices.size()
	for keep_trunk: bool in [true, false]:
		var simplified := PackedInt32Array()
		var error := 0.0
		var offset := 0
		for stem: Vector2i in _stem_rings:
			var sides := stem.x
			var first_column := 0
			var split := 1 if keep_trunk and offset == 0 else 2
			while first_column < sides:
				# A four-sided branch still needs at least three sides.
				var step := 1 if sides == 4 and first_column >= 2 else split
				var last_column := mini(first_column + step, sides) - 1
				for row in stem.y:
					var start := offset + (row * sides + first_column) * 6
					var end := offset + (row * sides + last_column) * 6
					var a := indices[start]
					var b := indices[start + 1]
					var c := indices[end + 2]
					var d := indices[end + 5]
					simplified.append_array(PackedInt32Array([a, b, c, a, c, d]))
					if start != end:
						var lower := positions[indices[start + 5]]
						var upper := positions[indices[start + 2]]
						error = maxf(error, lower.distance_to(Geometry3D.get_closest_point_to_segment(lower, positions[a], positions[d])))
						error = maxf(error, upper.distance_to(Geometry3D.get_closest_point_to_segment(upper, positions[b], positions[c])))
				first_column = last_column + 1
			offset += sides * stem.y * 6
		if simplified.size() < previous_count:
			previous_error = maxf(error * placement_scale, previous_error + 0.0001)
			previous_count = simplified.size()
			lods[previous_error] = simplified
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	return mesh


func _stem(path: PackedVector3Array, radii: PackedFloat32Array, sides: int, flare := 0.0) -> void:
	_stem_rings.append(Vector2i(sides, path.size() - 1))
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var azimuth := (path[1] - path[0]).normalized()
	var across := azimuth.cross(Vector3.FORWARD)
	if across.length_squared() < 0.1:
		across = azimuth.cross(Vector3.RIGHT)
	across = across.normalized()
	var distance := 0.0
	var repeats := maxf(1.0, roundf(radii[0] * TAU * 11.0))
	for row in path.size():
		var prior := maxi(row - 1, 0)
		var next := mini(row + 1, path.size() - 1)
		var axis := (path[next] - path[prior]).normalized()
		across = (across - axis * across.dot(axis)).normalized()
		var perpendicular := axis.cross(across).normalized()
		distance += path[row].distance_to(path[prior])
		for column in sides + 1:
			var angle := TAU * (column % sides) / sides
			var radial := across * cos(angle) + perpendicular * sin(angle)
			var root_spread := flare * (1.0 - smoothstep(-0.025, 0.22, path[row].y))
			var lobe := 1.0 + (0.048 + root_spread) * sin(angle * 4.0 + path[row].y * 7.1)
			lobe += 0.034 * cos(angle * 7.0 - path[row].y * 9.7)
			var mineral := 0.935 + 0.065 * cos(angle * 2.0 + path[row].y * 7.8)
			var darkness := lerpf(0.46, 1.0, smoothstep(-0.029, 0.19, path[row].y)) * mineral
			vertices.append(path[row] + radial * radii[row] * lobe)
			var slope := (radii[next] - radii[prior]) / path[next].distance_to(path[prior])
			normals.append((radial - axis * clampf(slope, -0.63, 0.63)).normalized())
			uv.append(Vector2(float(column) / sides * repeats + path[0].x * 9.0, distance * 11.0 + path[0].y * 11.0))
			colors.append(Color(darkness, darkness, darkness * lerpf(0.93, 1.0, darkness)))
	var width := sides + 1
	for row in path.size() - 1:
		for column in sides:
			var a := row * width + column
			var b := (row + 1) * width + column
			for index in [a, b, b + 1, a, b + 1, a + 1]:
				bark.set_normal(normals[index])
				bark.set_uv(uv[index])
				bark.set_color(colors[index])
				bark.add_vertex(vertices[index])


func build_understory(fern: bool) -> ArrayMesh:
	random.seed = 1764 if fern else 1566
	leaves = SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	for branch in (10 if fern else 14):
		var angle := branch * GOLDEN_ANGLE
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var spread := random.randf_range(0.13, 0.38)
		var lift := 0.12 + pow(random.randf(), 1.45) * (0.29 if fern else 0.41)
		var slope := random.randf_range(-0.91, -0.27) if fern else random.randf_range(-1.30, -0.56)
		var hinge := radial * spread + Vector3.UP * lift
		var tilt := Basis.from_euler(Vector3(slope, PI * 0.5 - angle, random.randf_range(-0.78, 0.78)))
		var tint := Color("918d75").lerp(Color("e5ddca"), smoothstep(0.09, 0.55, lift))
		var size := random.randf_range(0.22, 0.38) if fern else random.randf_range(0.17, 0.34)
		_cluster(hinge, tilt, size, tint, (radial * 0.48 + Vector3.UP).normalized())
	leaves.index()
	return leaves.commit()


func build_climber() -> ArrayMesh:
	random.seed = 54793
	leaves = SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spray in 12:
		var phase := spray * GOLDEN_ANGLE
		var spread := sqrt((spray + 0.42) / 12.0)
		var point := Vector3(cos(phase) * spread * 0.43, sin(phase) * spread * 0.33, random.randf_range(-0.05, 0.19))
		var turn := Basis.from_euler(Vector3(PI * 0.5 + random.randf_range(-0.6, 0.6),
			random.randf_range(-0.5, 0.5), random.randf_range(-1.25, 1.25))).scaled_local(Vector3(1.25, 0.72, 0.78))
		var outward := (Vector3.BACK + Vector3(point.x, point.y, 0.0) * 1.34).normalized()
		var tint := Color("b6b7a6").lerp(Color("e4dcc9"), random.randf())
		_cluster(point, turn, random.randf_range(0.18, 0.29), tint, outward)
	leaves.index()
	return leaves.commit()


func build_xanadu() -> ArrayMesh:
	leaves = SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spray in 5:
		var yaw := TAU * spray / 5.0
		var radial := Vector3(cos(yaw), 0.0, sin(yaw))
		var tilt := Basis.from_euler(Vector3(1.22 + 0.21 * sin(spray * 2.14), yaw, 0.16 * cos(spray)))
		tilt = tilt.scaled_local(Vector3(1.35, 0.80, 0.75))
		var tint := Color("b7c1ac").lerp(Color("e0e7c9"), 0.5 + 0.5 * cos(spray * 2.81))
		_cluster(radial * 0.10 + Vector3.UP * 0.31, tilt, 0.40, tint, (Vector3.UP * 0.75 + radial).normalized())
	leaves.index()
	return leaves.commit()


func build_forest_crown(species: int) -> ArrayMesh:
	random.seed = 10943 + species * 43
	leaves = SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline: Vector3 = OUTLINES[species]
	var crown := Vector3.UP * (0.61 + (species % 2) * 0.075)
	for lobe in 11:
		var angle := lobe * GOLDEN_ANGLE + random.randf_range(-0.27, 0.24)
		var spread := random.randf_range(0.70, 1.18) * (0.57 if lobe > 6 else 1.0)
		var axis := Vector3(cos(angle) * outline.x, 0.0, sin(angle) * outline.z) * spread
		var lift := crown.y + (0.12 if lobe > 6 else -0.095) + random.randf_range(-0.09, 0.061)
		for spray in 5:
			var point := axis + Vector3.UP * lift + _direction() * random.randf_range(0.023, 0.082)
			var inclination := Basis.from_euler(Vector3(-0.71 + spray * 0.38, angle + spray * 1.41,
				random.randf_range(-1.14, 1.14)))
			var exposure := smoothstep(0.41, 0.91, point.y)
			var color := INNER_LEAF.lerp(OUTER_LEAF, exposure * 0.69 + random.randf() * 0.18)
			color.a = lerpf(0.39, 0.90, exposure)
			var extent := random.randf_range(0.132, 0.196) * (1.07 if lobe < 7 else 0.96)
			_cluster(point, inclination, extent, color, (point - crown).normalized(), false)
	leaves.index()
	# Every lobe stays present. The distant canopy already uses flat cards.
	return leaves.commit()


func build_hillside_araucaria(variant: int) -> Dictionary:
	# Old araucárias have a bare straight trunk and a candelabra-shaped crown.
	random.seed = 63183 + variant * 41
	_begin_bark()
	leaves = SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := PackedVector3Array([Vector3.DOWN * 0.017, Vector3.UP * 0.061, Vector3.UP * 0.43,
		Vector3(-0.011, 0.67, 0.005), Vector3(-0.010, 0.82, 0.010), Vector3(-0.013, 0.95, 0.008)])
	_stem(trunk, PackedFloat32Array([0.036, 0.027, 0.019, 0.014, 0.008, 0.0019]), 8)
	for branch in 12:
		var upper := branch >= 8
		var angle := branch * GOLDEN_ANGLE + variant * 0.75
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var base := trunk[3].lerp(trunk[4], 0.68 if upper else random.randf_range(-0.26, 0.26))
		var length := random.randf_range(0.15, 0.24) if upper else random.randf_range(0.27, 0.35)
		var wrist := base + direction * length * 0.72 - Vector3.UP * 0.024
		var end := base + direction * length + Vector3.UP * random.randf_range(0.056, 0.15)
		_stem(PackedVector3Array([base, wrist, wrist.lerp(end, 0.58), end]),
			PackedFloat32Array([0.0075, 0.0052, 0.0029, 0.0009]), 5)
		for fork in 3:
			var side := direction.cross(Vector3.UP) * (fork - 1)
			var toe := wrist + side * 0.029
			var needle_tip := end + side * random.randf_range(0.022, 0.062)
			_stem(PackedVector3Array([toe, toe.lerp(needle_tip, 0.53), needle_tip]),
				PackedFloat32Array([0.0027, 0.0017, 0.0007]), 4)
			_araucaria_cushion(needle_tip, direction, angle + fork * 0.81, upper)
	_araucaria_cushion(trunk[-1], Vector3.BACK, variant * 1.33, true)
	bark.generate_tangents()
	leaves.index()
	return {"bark": _finish_bark(DISTANT_BARK_SCALE), "leaves": leaves.commit()}


func _araucaria_cushion(point: Vector3, direction: Vector3, angle: float, upper: bool) -> void:
	for spray in 5:
		var bearing := angle + spray * 1.26
		var tilt := Basis.from_euler(Vector3(-0.74 + spray * 0.33, bearing, 0.31 * sin(bearing)))
		var center := point + Vector3(sin(bearing), 0.70 + cos(bearing) * 0.26, cos(bearing)) * 0.033
		var tint := Color("697e58").lerp(Color("a0ac73"), random.randf_range(0.25, 0.72))
		tint.a = 0.46 + (spray % 3) * 0.14
		_cluster(center, tilt.scaled_local(Vector3(1.23, 1.0, 0.78)), 0.072 if upper else 0.085, tint,
			(Vector3.UP * 0.69 + direction * 0.62).normalized(), false)
