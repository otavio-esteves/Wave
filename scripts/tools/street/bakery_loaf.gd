extends RefCounted

# A pão francês opens along the length of the scoring cut during baking.
# The raised edge browns more strongly than the crumb exposed inside it.
const SLICES := 14
const SIDES := 32


static func build() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(SLICES + 1):
		var u := float(i) / SLICES
		for j in SIDES:
			var angle := TAU * j / SIDES - PI
			var incision := _cut_angle(u)
			var score := absf(angle - incision)
			var top := maxf(0.0, cos(angle))
			var baked := clampf(top * 0.58 + 0.17 * cos(i * 1.81 + j * 0.8) + 0.21, 0.0, 1.0)
			var color := Color("bb873e").lerp(Color("a65b22"), baked)
			var in_cut := (1.0 - smoothstep(0.09, 0.34, score)) * sin(PI * u)
			color = color.lerp(Color("efd399"), in_cut)
			var p := _point(u, angle)
			var along := _point(minf(1.0, u + 0.003), angle) - _point(maxf(0.0, u - 0.003), angle)
			var contour := _point(u, angle + 0.004) - _point(u, angle - 0.004)
			surface.set_normal(contour.cross(along).normalized())
			surface.set_color(color)
			surface.add_vertex(p)
	for i in SLICES:
		for j in SIDES:
			var a := i * SIDES + j
			var b := i * SIDES + (j + 1) % SIDES
			for idx: int in [a, a + SIDES, b, b, a + SIDES, b + SIDES]:
				surface.add_index(idx)
	# The final ring is a little crusty nub, rather than a point.
	for j in range(1, SIDES - 1):
		for idx: int in [0, j, j + 1, SLICES * SIDES, SLICES * SIDES + j + 1, SLICES * SIDES + j]:
			surface.add_index(idx)
	return surface.commit()


static func _cut_angle(t: float) -> float:
	return 0.13 * sin(t * 4.9) + 0.48 * (t - 0.5)


static func _point(t: float, angle: float) -> Vector3:
	var end := pow(maxf(0.00001, sin(PI * t)), 0.41)
	var score := angle - _cut_angle(t)
	var cut := exp(-34.0 * score * score)
	var raised := exp(-40.0 * pow(score - 0.30, 2.0))
	var curl := end * sin(PI * t) * (0.145 * raised - 0.11 * cut)
	var crumb := (1.0 + 0.025 * sin(3.0 * angle + t * 7.0))
	var h := end * cos(angle) * 0.49
	if h < -0.26:
		h = -0.26 + (h + 0.26) * 0.30
	return Vector3(t - 0.5, h + curl - 0.055, end * sin(angle) * 0.50 * crumb)
