extends "res://scripts/tools/street/tree_mesh.gd"

# Atlas quadrants have independent twigs. Inset the UVs to leave a mip gutter.
const WoodField = preload("res://scripts/tools/street/fused_tree_bark.gd")
const ATLAS_CELL := 0.5
const ATLAS_INSET := 0.003

var _crown_center: Vector3
var _spray_size: float
var _flowering: bool
var _new_growth: float
var _shoot_colors := RandomNumberGenerator.new()
var _habit: Vector3
var _wood: WoodField
var _shade := PackedVector4Array()


func build_catalog_tree(profile: Dictionary) -> Dictionary:
	random.seed = profile.seed
	_shoot_colors.seed = profile.seed
	_new_growth = profile.new_growth
	_begin_bark()
	_wood = WoodField.new()
	_wood.setup(profile.seed, profile.flowers)
	leaves = SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shade = PackedVector4Array()
	_flowering = profile.flowers
	_habit = profile.habit
	_spray_size = profile.spray
	var outline: Vector3 = profile.outline
	var drift: Vector3 = profile.lean
	var base: float = profile.base
	var fork: float = profile.fork
	var branch_count: int = profile.limbs
	var trunk_habit: Vector3 = profile.wood
	var view_angle := fposmod(float(profile.seed) * 1.671, TAU)
	var sweep := Vector3(cos(view_angle), 0.0, sin(view_angle)) * trunk_habit.x
	_crown_center = drift * 0.61 + Vector3.UP * (outline.y + 0.045)
	var trunk := PackedVector3Array([
		Vector3.DOWN * 0.028, Vector3.UP * 0.012,
		-drift * 0.10 - sweep * 0.19 + Vector3.UP * 0.075,
		drift * 0.12 + sweep * 0.78 + Vector3.UP * (fork * 0.58),
		drift * 0.38 + sweep + Vector3.UP * fork,
		drift * 0.67 + sweep * 0.38 + Vector3.UP * (fork + 0.12),
		drift * 0.92 - sweep * 0.34 + Vector3.UP * (outline.y + 0.10),
		drift + Vector3.UP * (outline.y + 0.23),
	])
	var trunk_radii := PackedFloat32Array([
		base * lerpf(1.20, 1.46, trunk_habit.y), base * lerpf(1.07, 1.20, trunk_habit.y),
		base * 0.88, base * 0.75, base * 0.64, base * 0.43, base * 0.23, 0.0014])
	_curved_stem(trunk, trunk_radii, 0.008, base * trunk_habit.y * 0.56)
	_roots(trunk[1], base, trunk_habit.y)
	for index in branch_count:
		var rank := float(index) / (branch_count - 1)
		var angle := index * GOLDEN_ANGLE + random.randf_range(-0.24, 0.24)
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var reach := lerpf(0.99, 0.23, pow(rank, 1.48)) * random.randf_range(0.79, 1.12)
		var lobe := sin(angle * 2.0 + float(profile.seed) * 0.17)
		reach *= 1.0 + _habit.x * lobe
		var tip := drift + direction * outline * reach
		tip.y = outline.y - 0.06 + rank * 0.28 + _habit.z * lobe + random.randf_range(-0.042, 0.045)
		# A second leader makes an actual fork low on the stem.
		var row := 3 + floori(rank * 2.8)
		var start := trunk[row].lerp(trunk[row + 1], random.randf_range(0.38, 0.87))
		var thickness := base * lerpf(0.43, 0.16, rank)
		if index == 0 and profile.split:
			start = trunk[3].lerp(trunk[4], 0.28)
			thickness = base * 0.67
		_limb(start, tip, direction, thickness, profile.density)
	_wood.prepare()
	_scars(trunk, trunk_radii, view_angle, trunk_habit.z)
	var trunk_mesh := _wood.mesh()
	bark.index()
	bark.commit(trunk_mesh)
	var optimized := ImporterMesh.from_mesh(_wood.map_grain(trunk_mesh))
	optimized.generate_lods(30.0, 0.0, [])
	leaves.index()
	return {
		"bark": optimized.get_mesh(), "leaves": leaves.commit(), "shade": _shade,
		"fruit": _trunk_fruit(trunk, trunk_radii) if profile.fruiting else null,
	}


func _curved_stem(points: PackedVector3Array, radii: PackedFloat32Array, blend: float, fluting := 0.0) -> void:
	var path := PackedVector3Array()
	var taper := PackedFloat32Array()
	for row in points.size() - 1:
		var first := points[row]
		var last := points[row + 1]
		var before := points[row - 1] if row > 0 else first * 2.0 - last
		var after := points[row + 2] if row + 2 < points.size() else last * 2.0 - first
		path.append(first)
		taper.append(radii[row])
		path.append(first.cubic_interpolate(last, before, after, 0.5))
		taper.append(lerpf(radii[row], radii[row + 1], 0.50))
	path.append(points[-1])
	taper.append(radii[-1])
	_wood.add_stem(path, taper, blend, fluting)


func _scars(trunk: PackedVector3Array, radii: PackedFloat32Array, bearing: float, age: float) -> void:
	for mark in int(roundf(age * 3.0)):
		var row := 2 + mark
		var travel := 0.51 - mark * 0.075
		var center := trunk[row].lerp(trunk[row + 1], travel)
		var up := (trunk[row + 1] - trunk[row]).normalized()
		var outward := up.cross(Vector3.FORWARD).normalized().rotated(up, bearing + mark * 2.22)
		var girth := lerpf(radii[row], radii[row + 1], travel)
		var size := girth * lerpf(0.47, 0.74, age) * (1.0 - 0.09 * mark)
		_wood.add_scar(center, outward, up, girth, size, sin(bearing + mark) * 0.48)


func _trunk_fruit(trunk: PackedVector3Array, radii: PackedFloat32Array) -> ArrayMesh:
	var berry := SphereMesh.new()
	berry.radius = 1.0
	berry.height = 2.0
	berry.radial_segments = 8
	berry.rings = 3
	var skin_normals: PackedVector3Array = berry.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var skin_colors := PackedColorArray()
	var ripening := RandomNumberGenerator.new()
	ripening.seed = random.seed
	var first_bunch := ripening.randi_range(0, 15)
	var fruit := SurfaceTool.new()
	fruit.begin(Mesh.PRIMITIVE_TRIANGLES)
	for group in 16:
		var row := 2 + group % 4
		var along := random.randf_range(0.16, 0.85)
		var center := trunk[row].lerp(trunk[row + 1], along)
		var trunk_radius := lerpf(radii[row], radii[row + 1], along)
		var bearing := group * GOLDEN_ANGLE
		var axis := (trunk[row + 1] - trunk[row]).normalized()
		var radial := axis.cross(Vector3.FORWARD).normalized().rotated(axis, bearing)
		# Fruit from the same flush ripens together, with some variation within a bunch.
		var stage := (group * 7 + first_bunch) % 16
		for cluster in random.randi_range(3, 5):
			var size := random.randf_range(0.0011, 0.00215)
			var offset := radial.rotated(axis, random.randf_range(-0.31, 0.31))
			var shoot := center + axis * random.randf_range(-0.009, 0.009)
			var maturity := ripening.randf()
			var skin := Color("392439").lerp(Color("241e2a"), maturity)
			var blush := Color("4d3046")
			if stage < 2:
				size *= lerpf(0.73, 0.89, maturity)
				skin = Color("95a455").lerp(Color("768648"), maturity)
				blush = Color("747846")
			elif stage < 5:
				size *= lerpf(0.87, 0.96, maturity)
				skin = Color("9c7457").lerp(Color("713f51"), maturity)
				blush = Color("653649")
			var site := shoot + offset * (_wood.radius_on(shoot, offset, trunk_radius) + size * 0.37)
			var scale := Vector3(1.0, ripening.randf_range(0.91, 1.03), 1.0) * size
			fruit.append_from(berry, 0, Transform3D(Basis.from_scale(scale), site))
			for normal in skin_normals:
				skin_colors.append(skin.lerp(blush, smoothstep(-0.2, 0.85, normal.dot(offset)) * 0.54))
	var arrays := fruit.commit_to_arrays()
	arrays[Mesh.ARRAY_COLOR] = skin_colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _roots(base: Vector3, thickness: float, age: float) -> void:
	for spur in 6:
		var angle := spur * GOLDEN_ANGLE + random.randf_range(-0.21, 0.21)
		var reach := Vector3(cos(angle), 0, sin(angle)) * thickness * random.randf_range(1.48, 2.39)
		reach *= lerpf(0.84, 1.15, age) * (1.13 if spur % 3 == 0 else 0.92)
		var elbow := reach.cross(Vector3.UP) * (0.10 + 0.08 * sin(angle))
		_curved_stem(PackedVector3Array([
			base + reach * 0.10 + Vector3.UP * random.randf_range(0.048, 0.088),
			base + reach * 0.47 + elbow + Vector3.UP * 0.014,
			base + reach * 0.79 + elbow * 0.62 - Vector3.UP * 0.010,
			base + reach - Vector3.UP * 0.037,
		]), PackedFloat32Array([thickness * 0.48, thickness * 0.32, thickness * 0.20, 0.0022]), thickness * 0.28)


func _limb(start: Vector3, tip: Vector3, outward: Vector3, radius: float, density: int) -> void:
	var lateral := Vector3.UP.cross(outward)
	var bend := lateral * random.randf_range(-0.036, 0.036)
	var elbow := start.lerp(tip, 0.35) + bend - Vector3.UP * (_habit.y + random.randf_range(0.016, 0.031))
	var wrist := start.lerp(tip, 0.68) + bend * 0.62 - Vector3.UP * (_habit.y * 0.71 + 0.011)
	var shoulder := start.lerp(elbow, 0.32) - outward * radius * 0.24
	_curved_stem(PackedVector3Array([start, shoulder, elbow, wrist, tip]),
		PackedFloat32Array([radius * 1.10, radius * 0.94, radius * 0.63, radius * 0.34, 0.00088]),
		maxf(radius * 0.44, 0.0047), radius * (0.31 if _flowering else 0.15))
	for twig in 5:
		var along := 0.13 + twig * 0.199
		var side := -1.0 if twig % 2 else 1.0
		var base := elbow.lerp(wrist, along * 2.0) if along < 0.5 else wrist.lerp(tip, along * 2.0 - 1.0)
		var end := base + lateral * side * random.randf_range(0.032, 0.105)
		end += outward * random.randf_range(0.025, 0.078) + Vector3.UP * random.randf_range(0.025, 0.109)
		var crook := base.lerp(end, 0.53) - Vector3.UP * 0.018
		var twig_radius := maxf(radius * lerpf(0.36, 0.17, along), 0.0016)
		var twig_path := PackedVector3Array([base, crook, end])
		var twig_radii := PackedFloat32Array([twig_radius, twig_radius * 0.64, 0.00051])
		_stem(twig_path, twig_radii, 6)
		_wood.add_stem(twig_path, twig_radii, 0.0, 0.0, false)
		_sprays(base, crook, end, density, along)
	_sprays(wrist, wrist.lerp(tip, 0.46), tip, density + 4, 1.0)


func _sprays(base: Vector3, twig: Vector3, tip: Vector3, count: int, exposure: float) -> void:
	var axis := (tip - twig).normalized()
	var blade_side := axis.cross(Vector3.UP).normalized()
	var blade_up := blade_side.cross(axis)
	var tip_normal := (tip - _crown_center).normalized()
	var spread := _spray_size * random.randf_range(0.80, 1.16)
	var cluster_roll := random.randf_range(-0.5, 0.5)
	# Age varies between shoots. Its youngest sprays are at the growing end.
	var shoot_tone := _shoot_colors.randf()
	var flushing := _shoot_colors.randf() < _new_growth
	var shade_center := twig.lerp(tip, 0.60)
	_shade.append(Vector4(shade_center.x, shade_center.y, shade_center.z, spread * 2.12))
	for index in count:
		var length := (index + 0.5) / count
		var phase := index * GOLDEN_ANGLE + random.randf_range(-0.36, 0.36)
		var side := blade_side * cos(phase) + blade_up * sin(phase)
		var spray_axis := (axis * 0.55 + side * 0.71 + Vector3.UP * (0.10 - length * 0.22)).normalized()
		var flush := smoothstep(0.22, 0.94, length) if flushing else 0.0
		spray_axis = (spray_axis - Vector3.UP * (0.34 * flush)).normalized()
		var size := spread * random.randf_range(0.62, 1.22)
		size *= 1.0 - flush * 0.16
		var attachment := twig.lerp(tip, length)
		# Whole leafy branchlets fill the interior and overlap the adjacent limb.
		# The smaller, individually shaded tips still break up the outer contour.
		var whole_branch := index % 3 == 0
		if whole_branch:
			attachment = base.lerp(twig, length * 1.25)
			size = spread * lerpf(1.82, 2.46, length) * (0.85 if _flowering else 1.0)
			# Fan along the crown surface where the shoot already reaches its rim.
			spray_axis = (spray_axis - tip_normal * maxf(0.0, spray_axis.dot(tip_normal)) * 0.55).normalized()
			flush *= 0.18
		var orientation := _spray_basis(spray_axis, phase + cluster_roll)
		if whole_branch:
			orientation *= Basis(Vector3.UP, -PI * 0.25)
		var site := attachment + spray_axis * size * (0.96 if not _flowering else 0.67)
		var face := orientation.y if orientation.y.dot(tip_normal) >= 0.0 else -orientation.y
		var normal := (tip_normal * 0.58 + face * 0.42 + Vector3.UP * 0.20).normalized()
		var light := clampf(0.38 + exposure * 0.26 + normal.y * 0.25 + random.randf_range(-0.12, 0.13), 0.10, 0.94)
		var tint := Color("a9b49a").lerp(Color("f7f4c9"), light)
		if _flowering:
			tint = Color("d9bd8c").lerp(Color("fff2da"), light)
		tint.a = lerpf(0.42, 0.95, light)
		var tile := random.randi_range(0, 3)
		var uv := Rect2(Vector2(tile % 2, tile / 2) * ATLAS_CELL + Vector2.ONE * ATLAS_INSET,
			Vector2.ONE * (ATLAS_CELL - 2.0 * ATLAS_INSET))
		if whole_branch:
			# U from 2 to 3 selects the original full branch texture.
			uv = Rect2(2, 0, 1, 1)
		leaves.set_uv2(Vector2(flush, shoot_tone))
		_cluster(site, orientation, size, tint, normal, true, uv)


func _spray_basis(axis: Vector3, phase: float) -> Basis:
	# In the atlas the twig points from lower left to upper right. Aim it
	# down the shoot, then twist the face around that direction.
	var side := axis.cross(Vector3.FORWARD)
	if side.length_squared() < 0.08:
		side = axis.cross(Vector3.UP)
	side = side.normalized().rotated(axis, phase * 0.61)
	var x := (axis + side).normalized()
	var z := (side - axis).normalized()
	return Basis(x, z.cross(x), z)
