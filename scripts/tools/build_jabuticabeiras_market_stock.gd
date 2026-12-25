extends RefCounted

# The fruit, their crowns, the glassware and the wrapped labels share one opaque
# surface. All positions and colors are chosen once, when the street is baked.
enum Kind { TOMATO, POTATO, ORANGE, BANANA, GLASS, LABEL, LID, LEAF }
const MeshLods = preload("res://scripts/tools/bake_mesh_lods.gd")
const STOCK_SHADER = preload("res://assets/shaders/jabuticabeiras/market_stock.gdshader")
const PEELS = preload("res://assets/textures/jabuticabeiras/cascas-da-feira.jpg")
const LABELS = preload("res://assets/textures/jabuticabeiras/rotulos-da-baia.svg")
# Profile pairs describe radius and elevation measured in local fruit radii.
const TOMATO := [Vector2(0.13,-0.76),Vector2(0.59,-0.71),Vector2(0.82,-0.57),Vector2(0.97,-0.31),Vector2(1.0,-0.04),Vector2(0.98,0.26),Vector2(0.87,0.50),
	Vector2(0.70,0.66),Vector2(0.28,0.70),Vector2(0.14,0.59)]
const POTATO := [Vector2(0.22,-0.88),Vector2(0.61,-0.78),Vector2(0.88,-0.53),Vector2(1.0,-0.12),Vector2(0.96,0.27),Vector2(0.83,0.57),Vector2(0.54,0.79),Vector2(0.24,0.87)]
const ORANGE := [Vector2(0.19,-0.96),Vector2(0.51,-0.85),Vector2(0.77,-0.66),Vector2(1.0,-0.08),Vector2(0.90,0.42),
	Vector2(0.70,0.69),Vector2(0.48,0.86),Vector2(0.17,0.94)]
const PAINT := [
	[Color("a92c21"),Color("b83824"),Color("cb4c2f"),Color("b34225")],
	[Color("967246"),Color("b18c58"),Color("a5815c"),Color("987946")],
	[Color("cb711d"),Color("df892e"),Color("cd822b"),Color("d49232")],
	[Color("d8b542"),Color("d6bd46"),Color("d9bc54"),Color("c9ac37")]]
const SHELF_HEIGHTS := [1.55, 1.868, 2.158, 2.48]
var _surface := SurfaceTool.new()
var _count := 0
var _open_sky := Vector3.UP
var _neighbors := PackedVector4Array()
var _bin_floor := Plane()
var _contact_radius := 0.0


func _init() -> void:
	var finish := ShaderMaterial.new()
	finish.resource_name = "CascasVidrosEPapel"
	finish.shader = STOCK_SHADER
	finish.set_shader_parameter("paper_labels", LABELS)
	finish.set_shader_parameter("skin_albedo", PEELS)
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_material(finish)


func install(parent: Node3D) -> void:
	var stock := MeshInstance3D.new()
	stock.name = "ExpositorDaMercearia"
	stock.mesh = MeshLods.bake(_surface.commit())
	parent.add_child(stock)


func heap(frame: Transform3D, base: Vector3, width: float, kind: Kind, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_open_sky = (frame.basis * Vector3(-0.36, 0.63, 0.76)).normalized()
	var normal := (frame.basis * Vector3(0.0, 1.0, 0.58)).normalized()
	_bin_floor = Plane(normal, frame * (base + Vector3(0.0, 0.105, 0.245)))
	if kind == Kind.BANANA:
		_contact_radius = 0.024
		var hands := maxi(2, roundi((width - 0.085) / 0.21))
		for row in 3:
			var count := hands - int(row == 1 and hands > 2)
			for i in count:
				var x := ((i + 0.5) / count - 0.5) * (width - 0.092) + rng.randf_range(-0.014, 0.014)
				var z := 0.161 - row * 0.153 + rng.randf_range(-0.012, 0.012)
				var head := base + Vector3(x, _bin_height(z) + 0.036 + (row % 2) * 0.019, z)
				var yaw := rng.randf_range(0.32, 1.08) + PI * ((i + row) % 2)
				var orientation := Basis(Vector3.RIGHT, 0.52) * Basis(Vector3.UP, yaw)
				_banana_hand(frame, head, orientation, rng)
		return
	# Offset neighboring rows and nest a shorter second layer in hollows
	# between three fruit. The rear rows rest on the inclined wooden bottom.
	var pitch := 0.131 if kind == Kind.POTATO else 0.112
	var columns := maxi(3, roundi((width - 0.095) / pitch))
	var across := (width - 0.079) / columns
	var items: Array[Dictionary] = []
	for layer in 2:
		for row in range(4 - layer):
			var stagger := (row + layer) % 2
			for col in range(columns - stagger):
				var along := (col + 0.5 + 0.5 * stagger) / columns
				var fullness := 0.63 - 1.16 * absf(along - 0.48) - 0.15 * maxf(0, 1 - row)
				if layer == 1 and rng.randf() > fullness:
					continue
				var x := (along - 0.5) * (width - 0.079) + rng.randf_range(-0.015, 0.015)
				var z := 0.179 - row * 0.116 - layer * 0.052 + rng.randf_range(-0.012, 0.012)
				var radius := clampf(across * 0.52, 0.049, 0.060) * rng.randf_range(0.90, 1.05)
				var scale := Vector3(radius, radius, radius)
				if kind == Kind.POTATO:
					scale *= Vector3(rng.randf_range(1.13, 1.32), rng.randf_range(0.77, 0.96), 0.90)
				var orientation := rand_rotation(rng, 0.46)
				if kind == Kind.TOMATO:
					var roll := rng.randf()
					var angle := rng.randf_range(0.70, 2.63) if roll < 0.67 else rng.randf_range(0.0, 0.58)
					orientation = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, angle) * Basis(Vector3.UP, rng.randf() * TAU)
				var axes := orientation * Basis.from_scale(scale)
				var anatomy := Vector3(1.0, 0.77 if kind == Kind.TOMATO else 0.95, 1.0)
				var support := axes * Basis.from_scale(anatomy)
				var extent := Vector3(support.transposed().x.length(), support.transposed().y.length(), support.transposed().z.length())
				var site := Vector3(x, 0.0, z)
				var ground_n := Vector3(0.0, 1.0, 0.58)
				site.y = _bin_height(z) + (support.transposed() * ground_n).length() * 0.96
				if layer > 0:
					for below in items:
						if below.layer > 0:
							continue
						var other: Vector3 = below.site
						var reach: Vector3 = extent + below.extent
						var lateral := Vector2((x - other.x) / reach.x, (z - other.z) / reach.z).length_squared()
						if lateral < 1.0:
							site.y = maxf(site.y, other.y + reach.y * sqrt(1.0 - lateral) * 0.95)
				var pose := Transform3D(frame.basis * axes, frame * (base + site))
				var tint: Color = PAINT[kind][rng.randi_range(0, 3)]
				items.append({"pose": pose, "tint": tint, "phase": rng.randf() * TAU, "radius": radius,
					"site": site, "extent": extent, "layer": layer})
	var profile: Array = [TOMATO, POTATO, ORANGE][kind]
	for i in items.size():
		var item: Dictionary = items[i]
		var pose: Transform3D = item.pose
		_contact_radius = item.radius
		_neighbors.clear()
		for j in items.size():
			if i == j:
				continue
			var other: Transform3D = items[j].pose
			var reach: float = item.radius + 1.8 * items[j].radius
			if pose.origin.distance_squared_to(other.origin) < reach * reach:
				_neighbors.append(Vector4(other.origin.x, other.origin.y, other.origin.z, items[j].radius))
		_lathe(pose, profile, 20 if kind == Kind.TOMATO else 16, kind, item.tint, item.phase)
		if kind == Kind.TOMATO:
			_calyx(pose, item.phase)
		elif kind == Kind.ORANGE:
			_citrus_scar(pose, item.phase)
	_neighbors.clear()


func _bin_height(z: float) -> float:
	return 0.105 + (0.245 - z) * 0.58


func rand_rotation(rng: RandomNumberGenerator, tilt: float) -> Basis:
	return Basis.from_euler(Vector3(rng.randf_range(-tilt, tilt), rng.randf_range(-PI, PI), rng.randf_range(-tilt, tilt)))


func _vertex(point: Vector3, normal: Vector3, uv: Vector2, kind: Kind, color: Color, phase: float) -> void:
	_surface.set_normal(normal)
	_surface.set_uv(uv)
	var occlusion := 0.0
	if _contact_radius > 0.0:
		var gap := _bin_floor.distance_to(point)
		occlusion = (1.0 - smoothstep(0.0, _contact_radius * 0.85, gap)) * clampf(0.27 - 0.72 * normal.dot(_bin_floor.normal), 0.0, 0.84)
	for neighbor in _neighbors:
		var ray := Vector3(neighbor.x, neighbor.y, neighbor.z) - point
		var distance := ray.length()
		if distance < 1.7 * neighbor.w and distance > 0.0001:
			var facing := clampf(0.42 + 0.58 * normal.dot(ray / distance), 0.0, 1.0)
			occlusion += (1.0 - smoothstep(neighbor.w * 0.83, neighbor.w * 1.7, distance)) * facing
	_surface.set_uv2(Vector2(kind + 0.36 * clampf(occlusion, 0.0, 1.0), phase))
	# Daylight reaches into the canopy from its open face. Bake this smooth
	# directional fill into the stock so its shaded side keeps its curvature.
	var sky := clampf(0.5 + 0.5 * normal.dot(_open_sky), 0.0, 1.0)
	_surface.set_color(Color(color.r, color.g, color.b, sky * sky))
	_surface.add_vertex(point)
	_count += 1


func _triangle(a: int, b: int, c: int) -> void:
	_surface.add_index(a)
	_surface.add_index(b)
	_surface.add_index(c)


func _join_rows(first: int, stride: int, rows: int) -> void:
	for row in rows - 1:
		for i in stride - 1:
			var a := first + row * stride + i
			_triangle(a, a + 1, a + stride)
			_triangle(a + 1, a + stride + 1, a + stride)


func _lathe(frame: Transform3D, profile: Array, segments: int, kind: Kind, tint: Color, phase: float) -> void:
	var first := _count
	var normals := frame.basis.inverse().transposed()
	var low: Vector2 = profile[0]
	var high: Vector2 = profile[-1]
	for row in profile.size():
		var ring: Vector2 = profile[row]
		var rise: Vector2 = profile[mini(profile.size() - 1, row + 1)] - profile[maxi(0, row - 1)]
		for i in segments + 1:
			var angle := TAU * i / segments
			var radial := Vector3(cos(angle), 0.0, sin(angle))
			var radius := ring.x
			var y := ring.y
			if kind == Kind.TOMATO:
				radius *= 1.0 + (0.048 + 0.058 * absf(y)) * cos(angle * 5.0 + phase)
				y += 0.043 * cos(angle * 5.0 + phase) * maxf(0.0, y)
			elif kind == Kind.POTATO:
				radius *= 1.0 + 0.080 * sin(angle * 3.0 + phase + y) + 0.055 * cos(angle * 2.0 - y)
				y += 0.055 * cos(angle * 2.0 + phase)
			var shape := radial * radius + Vector3.UP * y
			if kind == Kind.POTATO:
				shape.x += 0.17 * y * y
			var normal := (normals * (radial * rise.y - Vector3.UP * rise.x)).normalized()
			var t := inverse_lerp(low.y, high.y, ring.y)
			var shade := lerpf(0.79, 1.0, smoothstep(0.0, 0.90, t))
			if kind == Kind.POTATO:
				shade *= 0.92 + 0.08 * sin(phase + 2.0 * angle + y)
			_vertex(frame * shape, normal, Vector2(float(i)/segments, t), kind, tint * shade, phase)
	_join_rows(first, segments + 1, profile.size())
	for end in 2:
		var offset := first + end * (profile.size() - 1) * (segments + 1)
		var cap := _count
		var sign_y := -1.0 if end == 0 else 1.0
		_vertex(frame * (Vector3.UP * (low.y if end == 0 else high.y)), (normals * Vector3.UP * sign_y).normalized(),
			Vector2(0.5, 0.5), kind, tint, phase)
		for i in segments:
			if end == 0:
				_triangle(cap, offset + i + 1, offset + i)
			else:
				_triangle(cap, offset + i, offset + i + 1)


func _calyx(frame: Transform3D, phase: float) -> void:
	var green := Color("465c32").lerp(Color("68673b"), 0.37 + 0.36 * sin(phase))
	var normal := frame.basis.y.normalized()
	for i in 5:
		var a := TAU * i / 5.0 + phase + 0.09 * sin(phase + 2.0 * i)
		var leaf := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		var root := Vector3.UP * 0.63
		var shoulder := Vector3.UP * 0.738 + leaf * 0.26
		var reach := 0.46 + 0.15 * sin(a * 2.0 + phase)
		var tip := Vector3.UP * (0.708 + 0.075 * sin(a * 3.0)) + leaf * reach + side * 0.061 * cos(a)
		var first := _count
		for point: Vector3 in [root, shoulder - side * 0.074, shoulder + Vector3.UP * 0.084,
				shoulder + side * 0.075, tip]:
			_vertex(frame * point, normal, Vector2.ZERO, Kind.LEAF, green, phase)
		_triangle(first, first + 1, first + 2)
		_triangle(first, first + 2, first + 3)
		_triangle(first + 1, first + 4, first + 2)
		_triangle(first + 2, first + 4, first + 3)
	if phase > 2.2:
		var stem := frame * Transform3D(Basis(Vector3.RIGHT, 0.42 + phase * 0.066) * Basis.from_scale(Vector3(0.048,0.19,0.043)), Vector3.UP * 0.64)
		_lathe(stem, [Vector2(1.0,0.0),Vector2(0.61,1.0)], 5, Kind.LEAF, green.darkened(0.10), phase)


func _citrus_scar(frame: Transform3D, phase: float) -> void:
	var first := _count
	for i in 5:
		var a := TAU * i / 5.0 + phase
		_vertex(frame * Vector3(cos(a) * 0.11, 0.922, sin(a) * 0.11), frame.basis.y.normalized(), Vector2.ZERO,
			Kind.LEAF, Color("675a37"), phase)
	for i in range(1, 4):
		_triangle(first, first + i, first + i + 1)


func _banana_hand(frame: Transform3D, head: Vector3, rotation: Basis, rng: RandomNumberGenerator) -> void:
	var bunch := frame * Transform3D(rotation, head - rotation * Vector3(0.0, 0.0, 0.080))
	# Several pedicels join at the single cut crown of each hand. Rotate
	# loose bunches, while the fruit of a hand keep their shared curvature.
	var fingers := rng.randi_range(3, 5)
	var twist := rng.randf_range(-0.024, 0.024)
	for finger in fingers:
		var fan := (2.0 * finger / (fingers - 1)) - 1.0
		var length := rng.randf_range(0.175, 0.216)
		var curl := rng.randf_range(0.048, 0.075) + twist
		var tint: Color = PAINT[Kind.BANANA][rng.randi_range(0, 3)]
		var p0 := Vector3(fan * 0.009, 0.023, -0.011)
		var p1 := Vector3(fan * 0.056 + curl, -0.024, length * 0.24)
		var p2 := Vector3(fan * 0.079 + curl, -0.037, length * 0.86)
		var p3 := Vector3(fan * 0.072 - 0.009, rng.randf_range(0.032, 0.058), length)
		var steps := [0.00, 0.08, 0.18, 0.33, 0.51, 0.68, 0.84, 0.93, 0.978, 1.0]
		var radii := [0.006, 0.007, 0.014, 0.020, 0.0225, 0.022, 0.018, 0.013, 0.009, 0.007]
		var first := _count
		for row in steps.size():
			var t: float = steps[row]
			var at := p0.bezier_interpolate(p1, p2, p3, t)
			var tangent := p0.bezier_derivative(p1, p2, p3, t).normalized()
			var side := tangent.cross(Vector3.UP).normalized()
			var up := side.cross(tangent)
			for i in 11:
				var a := TAU * i / 10.0
				var n := (side * cos(a) + up * sin(a)).normalized()
				var col := tint
				if row == 0 or row == steps.size() - 1:
					col = Color("665136")
				elif row < 3:
					col = col.lerp(Color("99a053"), 0.72 - 0.22 * row)
				_vertex(bunch * (at + n * float(radii[row])), (bunch.basis * n).normalized(),
					Vector2(float(i)/10.0, t), Kind.BANANA, col, fan)
		_join_rows(first, 11, steps.size())
		var tip := first + (steps.size() - 1) * 11
		for edge in range(1,9):
			_triangle(tip, tip + edge, tip + edge + 1)
	var crown := bunch * Transform3D(Basis.from_scale(Vector3(0.021, 0.024, 0.016)), Vector3(0,0.015,-0.013))
	_lathe(crown, [Vector2(0.67,0), Vector2(1.0,0.56), Vector2(0.89,1.0)], 8, Kind.LEAF, Color("867648"), 0.0)


func pantry(frame: Transform3D, span: float) -> void:
	_contact_radius = 0.0
	var bay := (span - 0.25) / 3.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 24033
	_open_sky = (frame.basis * Vector3(-0.38, 0.40, 0.83)).normalized()
	for row in 3:
		for cabinet in 3:
			var center := (cabinet - 1) * bay
			var count := rng.randi_range(6, 8)
			var split := rng.randi_range(3, 4)
			for i in count:
				var group := int(i >= split)
				var family := (row * 2 + cabinet + group) % 4
				var radius := rng.randf_range(0.043, 0.061) if family != 1 else rng.randf_range(0.040, 0.047)
				var x := center + (i - (count - 1) * 0.5) * 0.139 + (group - 0.5) * 0.117 + rng.randf_range(-0.012, 0.012)
				var z := 0.453 - group * 0.072 + rng.randf_range(-0.046, 0.041)
				var base := Vector3(x, SHELF_HEIGHTS[row] + 0.026, z)
				var height: float = [0.184, 0.246, 0.195, 0.169][family] * rng.randf_range(0.92, 1.07)
				var jars := frame * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.42, 0.42))
						* Basis.from_scale(Vector3(radius, height, radius)), base)
				_container(jars, family, rng.randf())


func _container(frame: Transform3D, family: int, phase: float) -> void:
	var profile: Array
	var cap_r: float
	if family == 1:
		profile = [Vector2(0.85,0), Vector2(1,0.04), Vector2(1,0.63), Vector2(0.93,0.71), Vector2(0.37,0.79), Vector2(0.37,0.94)]
		cap_r = 0.43
	elif family == 2 or family == 3:
		profile = [Vector2(0.95,0), Vector2(1,0.035), Vector2(1,0.92), Vector2(0.94,0.97)]
		cap_r = 1.025
	else:
		profile = [Vector2(0.79,0), Vector2(0.98,0.055), Vector2(1,0.15), Vector2(1,0.72), Vector2(0.89,0.80), Vector2(0.84,0.91)]
		cap_r = 0.93
	var tint: Color = [Color("793c2b"), Color("567049"), Color("815332"), Color("9a5744")][family]
	_lathe(frame, profile, 10, Kind.GLASS if family < 2 else Kind.LID, tint, phase)
	var top: float = profile[-1].y
	var cap := [Vector2(cap_r,top), Vector2(cap_r,0.986), Vector2(cap_r * 0.94,1.0)]
	var metal: Color = [Color("b59857"), Color("384d3c"), Color("a59c7e"), Color("b7a589")][family]
	_lathe(frame, cap, 10, Kind.LID, metal, phase)
	var first := _count
	for row in 2:
		for i in 8:
			var u := i / 7.0
			var a := TAU * (6.0 - i) / 10.0
			var n := Vector3(cos(a), 0, sin(a))
			var point := n * 1.005 + Vector3.UP * (0.17 if row == 0 else (0.61 if family == 1 else 0.74))
			var uv := Vector2((family + lerpf(0.010, 0.990, u)) / 4.0, 0.98 if row == 0 else 0.02)
			_vertex(frame * point, (frame.basis * n).normalized(), uv, Kind.LABEL, Color.WHITE, phase)
	# The print runs left to right across the front, opposite to the lathe winding.
	for i in 7:
		_triangle(first + i, first + 8 + i, first + i + 1)
		_triangle(first + i + 1, first + 8 + i, first + 9 + i)
