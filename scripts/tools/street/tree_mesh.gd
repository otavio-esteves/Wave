extends RefCounted

# Original, deterministic volumetric foliage. Unit height; instanced offline.
# Textured branch-tip clusters are folded and fixed in 3D, never camera-facing.
const GOLDEN_ANGLE := 2.39996323

var random := RandomNumberGenerator.new()
var bark: SurfaceTool
var leaves: SurfaceTool
var _stem_rings: Array[Vector2i] = []

func build(variant: int) -> Dictionary:
	random.seed = 8719 + variant * 173
	bark = SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	leaves = SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := Vector3(0.015 * (variant % 3 - 1), 0, 0.016)
	var fork := Vector3(0, 0.38, 0) + lean
	_branch(Vector3.ZERO, fork, 0.022, 0.013)
	for root in 4:
		var angle := TAU * root / 4
		_branch(Vector3(cos(angle) * 0.042, 0.005, sin(angle) * 0.042), Vector3(0, 0.10, 0), 0.007, 0.014)
	var width: float = [0.34, 0.19, 0.14, 0.29, 0.30, 0.25][variant % 6]
	for cluster in 15:
		var angle := TAU * cluster / 7.0 + random.randf_range(-0.3, 0.3)
		var radius := width * (0.54 if cluster < 7 else 0.24)
		var center := Vector3(cos(angle) * radius, 0.55 + (cluster * 0.035 if variant in [1, 2] else (0.20 if cluster >= 7 else random.randf_range(-0.03, 0.12))), sin(angle) * radius) + lean
		var elbow := fork.lerp(center, 0.56) + Vector3.UP * 0.06
		_branch(fork, elbow, 0.011, 0.006)
		_branch(elbow, center, 0.006, 0.002)
		var crown := Vector3(width * 0.65, 0.22 if variant in [1, 2] else 0.13 + variant * 0.006, width * 0.65)
		for twig in 3:
			var end := center + _direction() * crown * 0.7
			_branch(center, end, 0.003, 0.0008)
		for bunch in 15:
			var offset := _direction() * crown * pow(random.randf(), 0.3333)
			var point := center + offset
			var orientation := Basis.from_euler(Vector3(random.randf_range(-1.4, 1.4), random.randf() * TAU, random.randf_range(-1.1, 1.1)))
			var size := random.randf_range(0.10, 0.15)
			var normal := (point - Vector3(0, 0.53, 0)).normalized()
			var shade := lerpf(0.84, 1.0, clampf(offset.y / crown.y * 0.4 + 0.6, 0, 1))
			# The photographic leaf texture already supplies green. Near-neutral tints
			# preserve its colour instead of multiplying two dark green surfaces.
			var tint: Color = [Color("d4d9bb"), Color("c6d6ce"), Color("bfcfb8"), Color("dbd7b5"), Color("cbd4b4"), Color("c1d4b7")][variant % 6] * Color(shade, shade, shade)
			_cluster(point, orientation, size, tint, normal)
	bark.index()
	leaves.index()
	var canopy := leaves.commit()
	var with_lods := preload("res://scripts/tools/street/foliage_mesh_lod.gd").bake(canopy.surface_get_arrays(0))
	return {"bark": bark.commit(), "leaves": with_lods}

func build_shrub(folded := true) -> ArrayMesh:
	random.seed = 9047
	leaves = SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in 28:
		var angle := index * 2.39996
		var height := lerpf(-0.57, 0.45, float(index) / 27.0)
		var spread := sqrt(1.0 - pow(height * 1.25, 2.0))
		var point := Vector3(cos(angle) * spread, height, sin(angle) * spread) * Vector3(0.49, 1.0, 0.49)
		var tilt := Basis.from_euler(Vector3(random.randf_range(-1.3, 1.3), angle, random.randf_range(-1.4, 1.4)))
		var tint := Color("91a07c").lerp(Color("d8d6b1"), smoothstep(-0.45, 0.45, height))
		var size := random.randf_range(0.22, 0.34)
		if folded or index % 5 in [0, 1, 3]:
			_cluster(point, tilt, size if folded else size * 1.22, tint, (point + Vector3.UP * 0.52).normalized(), folded)
	leaves.index()
	return leaves.commit()

func build_araucaria() -> Dictionary:
	random.seed = 1063
	bark = SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	leaves = SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	_branch(Vector3.ZERO, Vector3(0.009, 0.61, -0.018), 0.020, 0.010)
	_branch(Vector3(0.009, 0.61, -0.018), Vector3(0.025, 0.94, -0.017), 0.010, 0.0036)
	for whorl in 3:
		var base := Vector3(0.01, 0.66 + whorl * 0.102, -0.012)
		var span := 0.29 - whorl * 0.037
		for bough in 6:
			var angle := TAU * bough / 6.0 + whorl * 0.61 + random.randf_range(-0.22, 0.22)
			var outward := Vector3(cos(angle), 0.0, sin(angle))
			var elbow := base + outward * span * 0.63 - Vector3.UP * 0.020
			var tip := base + outward * span * random.randf_range(0.80, 1.15) + Vector3.UP * random.randf_range(0.075, 0.128)
			_branch(base, elbow, 0.0063 - whorl * 0.0008, 0.0040)
			_branch(elbow, tip, 0.0040, 0.0012)
			for spray in 4:
				var on_bough := elbow.lerp(tip, 0.33 + spray * 0.22)
				var spread := Vector3.UP.cross(outward) * random.randf_range(-0.040, 0.040)
				var orientation := Basis.from_euler(Vector3(random.randf_range(-0.46, 0.48), angle, random.randf_range(-0.52, 0.48)))
				var tint := Color("b8c5a1").lerp(Color("d2d4b3"), random.randf())
				_cluster(on_bough + spread, orientation, random.randf_range(0.075, 0.100), tint, (outward * 0.34 + Vector3.UP).normalized())
	bark.index()
	leaves.index()
	return {"bark": bark.commit(), "leaves": leaves.commit()}

func _direction() -> Vector3:
	return Vector3(random.randf_range(-1, 1), random.randf_range(-1, 1), random.randf_range(-1, 1)).normalized()

func _branch(start: Vector3, end: Vector3, bottom: float, top: float) -> void:
	# Fine twigs already appear in the leaf texture; do not draw hidden cylinders.
	if bottom <= 0.003:
		return
	var direction := (end - start).normalized()
	var right := direction.cross(Vector3.FORWARD).normalized()
	var up := direction.cross(right).normalized()
	for segment in 6:
		var angle := TAU * segment / 6.0
		var next := TAU * (segment + 1) / 6.0
		var n0 := right * cos(angle) + up * sin(angle)
		var n1 := right * cos(next) + up * sin(next)
		var tint := Color("80705c").darkened(0.10 if segment % 2 else 0)
		_face(bark, start + n0 * bottom, end + n0 * top, end + n1 * top, tint, (n0 + n1).normalized())
		_face(bark, start + n0 * bottom, end + n1 * top, start + n1 * bottom, tint, (n0 + n1).normalized())

func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color, normal: Vector3) -> void:
	if (b - a).cross(c - a).dot(normal) > 0:
		var swap := b
		b = c
		c = swap
	for point in [a, b, c]:
		surface.set_color(tint.srgb_to_linear())
		surface.set_normal(normal)
		surface.add_vertex(point)

func _cluster(center: Vector3, orientation: Basis, size: float, tint: Color, normal: Vector3, folded := true, uv_rect := Rect2(0, 0, 1, 1)) -> void:
	# Two angled halves give each branch-tip patch physical depth and parallax.
	var strips := 2 if folded else 1
	for strip in strips:
		var u0 := float(strip) / strips
		var u1 := float(strip + 1) / strips
		var x0 := u0 * 2.0 - 1.0
		var x1 := u1 * 2.0 - 1.0
		var a := center + orientation * Vector3(x0 * size, -size * 0.10 * absf(x0), -size)
		var b := center + orientation * Vector3(x1 * size, -size * 0.10 * absf(x1), -size)
		var c := center + orientation * Vector3(x1 * size, -size * 0.10 * absf(x1), size)
		var d := center + orientation * Vector3(x0 * size, -size * 0.10 * absf(x0), size)
		for triangle in [[a, b, c, Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1)], [a, c, d, Vector2(u0, 0), Vector2(u1, 1), Vector2(u0, 1)]]:
			for index in 3:
				leaves.set_normal(normal)
				leaves.set_color(tint.srgb_to_linear())
				var uv: Vector2 = triangle[index + 3]
				leaves.set_uv(uv_rect.position + uv * uv_rect.size)
				leaves.add_vertex(triangle[index])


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
