extends "res://scripts/tools/street/tree_mesh.gd"

const OUTLINES := [
	Vector3(0.37, 0.60, 0.35), Vector3(0.27, 0.68, 0.29), Vector3(0.42, 0.57, 0.32),
]
const INNER_LEAF := Color("738b68")
const OUTER_LEAF := Color("d4dfa3")
# Compatibility selects LODs from the MultiMesh node transform. Scale the
# error by the largest placement stored in each family’s instance buffer.
const DISTANT_BARK_SCALE := 17.0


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


# Musa plants form a clump of differently aged suckers. Model the blades in
# transverse sections so their folded midribs and wind-torn edges read in silhouette.
func build_banana() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stem in 3:
		var foot := [Vector3.ZERO, Vector3(0.51, 0, 0.21), Vector3(-0.30, 0, 0.46)][stem] as Vector3
		var height := 1.93 - 0.49 * stem
		var head := foot + Vector3(-0.08 + 0.07 * stem, height, 0.05)
		var basal := 0.13 - 0.025 * stem
		for face in 12:
			var a := Vector2.from_angle(TAU * face / 12.0)
			var b := Vector2.from_angle(TAU * (face + 1) / 12.0)
			var u := Vector3(a.x, 0, a.y)
			var v := Vector3(b.x, 0, b.y)
			var tint := Color("819043").lerp(Color("968063"), 0.5 + 0.45 * cos(face * 2.1))
			_banana_quad(surface, foot + u * basal, foot + v * basal,
				head + v * basal * 0.56, head + u * basal * 0.56, tint, tint.lightened(0.07), u + v)
		for blade in 7:
			var age := float(blade) / 6.0
			var azimuth := blade * GOLDEN_ANGLE + stem * 1.7
			var outward := Vector3(cos(azimuth), 0, sin(azimuth))
			var along := lerpf(1.83, 0.70, age) * (1.0 - 0.14 * stem)
			var rise := lerpf(0.72, 1.31, age) * (1.0 - 0.15 * stem)
			var base := head - Vector3.UP * (1.0 - age) * 0.24
			var flank := outward.cross(Vector3.UP)
			var color := Color("556d39").lerp(Color("8b9e4d"), age + 0.10 * sin(azimuth))
			for side: float in [-1.0, 1.0]:
				var last_rib := base
				var last_mid := base
				var last_edge := base + flank * side * 0.012
				for row in range(1, 21):
					var t := row / 20.0
					var rib := base + outward * (along * t) + Vector3.UP * (rise * sin(t * lerpf(2.53, 1.34, age)))
					var shape := sin(PI * clampf((t - 0.18) / 0.82, 0.0, 1.0))
					var width := 0.010 + (0.19 + 0.036 * cos(blade)) * pow(maxf(0.0, shape), 0.74)
					var edge := rib + flank * side * width - Vector3.UP * width * (0.31 + 0.15 * sin(row * 1.7))
					var mid := rib.lerp(edge, 0.52) + Vector3.UP * width * 0.085
					var tone := color.lightened(0.032 * (row % 2) + 0.025 * (side + 1.0))
					var petiole := Color("a1a45c") if t < 0.25 else tone.lightened(0.09)
					_banana_quad(surface, last_rib, last_mid, mid, rib, petiole, tone)
					# A split runs in from the margin along a lateral vein.
					if t > 0.40 and row < 19 and (row + blade + stem + int(side)) % 7 == 0:
						var split := mid.lerp(edge, 0.20) + outward * 0.025
						_banana_quad(surface, last_mid, last_edge, split, mid, tone, tone.darkened(0.045))
						last_edge = edge + outward * 0.049 - Vector3.UP * 0.034
					else:
						_banana_quad(surface, last_mid, last_edge, edge, mid, tone, tone.darkened(0.045))
						last_edge = edge
					last_rib = rib
					last_mid = mid
	surface.index()
	return surface.commit()


# One vertex-coloured mesh for the fibrous trunk, rachises and folded
# pinnae. The crown keeps its open silhouette in the distance without alpha.
func build_jeriva() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := PackedVector3Array()
	const SIDES := 10
	for ring in 39:
		var t := float(ring) / 38.0
		var center := Vector3(0.48 * t * t, 8.7 * t, 0.23 * sin(t * 2.6))
		var radius := 0.15 + 0.09 * pow(1.0 - t, 8) + 0.06 * smoothstep(0.91, 0.99, t)
		for side in SIDES:
			var phi := float(side) * TAU / SIDES
			rings.append(center + Vector3(cos(phi), 0.0, sin(phi)) * radius)
	for ring in 38:
		var bark := Color("948876").lerp(Color("aaa08b"), 0.5 + 0.5 * sin(ring * 2.23))
		for side in SIDES:
			var a := ring * SIDES + side
			var b := ring * SIDES + (side + 1) % SIDES
			var n := (rings[b] - rings[a]).cross(Vector3.DOWN).normalized()
			var scar_a := rings[a].lerp(rings[a + SIDES], 0.10)
			var scar_b := rings[b].lerp(rings[b + SIDES], 0.10)
			_banana_quad(surface, rings[a], rings[b], scar_b, scar_a, bark.darkened(0.24), bark.darkened(0.22), n)
			_banana_quad(surface, scar_a, scar_b, rings[b + SIDES], rings[a + SIDES], bark, bark, n)
	var crown := Vector3(0.48, 8.64, 0.13)
	for blade in 18:
		var age := (blade + 0.35) / 18.0
		var bearing := blade * GOLDEN_ANGLE
		var outward := Vector3(cos(bearing), 0.0, sin(bearing))
		var lateral := outward.cross(Vector3.UP)
		var length := lerpf(3.85, 2.1, age) * (1.0 + 0.13 * sin(bearing * 3.1))
		var rise := 1.05 + age * 1.85
		var droop := lerpf(3.0, 0.54, age)
		var tone := Color("606b37").lerp(Color("8fa35a"), 0.26 + age * 0.67)
		var previous := crown
		for pinna in range(1, 25):
			var t := float(pinna) / 24.0
			var spathe := crown + outward * length * t + lateral * 0.24 * sin(PI * t + bearing) * t
			spathe.y += rise * sin(PI * 0.84 * t) - droop * t * t
			var rib := lateral * lerpf(0.034, 0.007, t)
			_banana_quad(surface, previous - rib, previous + rib, spathe + rib, spathe - rib,
				tone.lightened(0.09), tone.lightened(0.07))
			var spread := maxf(0.04, pow(maxf(0.0, sin(PI * t)), 0.71)) * (1.04 - 0.37 * age)
			for flank: float in [-1.0, 1.0]:
				var base := previous.lerp(spathe, 0.52 + 0.24 * flank)
				var tip := base + lateral * (spread * flank) + outward * (0.24 + 0.34 * t)
				tip.y -= spread * (0.51 + 0.32 * sin(bearing + pinna * 0.53))
				var mid := base.lerp(tip, 0.40) + Vector3.UP * spread * 0.12
				var width := outward * lerpf(0.028, 0.066, spread)
				var color := tone.darkened(0.11 * (1.0 - sin(bearing + pinna * 2.3)))
				_banana_quad(surface, base, mid - width, tip, mid + width, color.lightened(0.05), color)
			previous = spathe
	surface.index()
	return surface.commit()


# Narrow arching blades and a red-green rosette below the canopy establish
# scale against the tree grate and break up the broad leaves in garden beds.
func build_bromeliad() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in 21:
		var age := float(blade) / 21.0
		var phase := blade * GOLDEN_ANGLE
		var out := Vector3(cos(phase), 0.0, sin(phase))
		var side := out.cross(Vector3.UP)
		var reach := lerpf(0.60, 0.14, age) * (1.0 + 0.18 * sin(phase))
		var height := 0.36 + age * 0.30
		var hue := Color("636d38").lerp(Color("914a42"), smoothstep(0.43, 1.0, age))
		var old_rib := Vector3.UP * 0.02
		var old_left := old_rib - side * 0.034
		var old_right := old_rib + side * 0.034
		for step_index in range(1, 6):
			var t := step_index / 5.0
			var rib := out * reach * t + Vector3.UP * height * sin((2.56 - 0.96 * age) * t)
			var half := 0.068 * sin(PI * (0.23 + 0.77 * t))
			var edge := rib + Vector3.UP * half * 0.44
			var left := edge - side * half
			var right := edge + side * half
			var color := hue.lerp(Color("a9ab57"), t * (1.0 - age) * 0.65)
			_banana_quad(surface, old_left, old_rib, rib, left, color.darkened(0.09), color)
			_banana_quad(surface, old_rib, old_right, right, rib, color, color.lightened(0.09))
			old_left = left
			old_rib = rib
			old_right = right
	surface.index()
	return surface.commit()


func _banana_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		inner: Color, outer: Color, outside := Vector3.UP) -> void:
	var normal := (b - a).cross(d - a).normalized()
	if normal.length_squared() < 0.5:
		normal = (c - a).cross(d - a).normalized()
	var flipped := normal.dot(outside) < 0.0
	if flipped:
		normal = -normal
	var points := [a, b, c, a, c, d] if flipped else [a, c, b, a, d, c]
	for point: Vector3 in points:
		surface.set_normal(normal)
		surface.set_color((outer if point == b or point == c else inner).srgb_to_linear())
		surface.add_vertex(point)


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
