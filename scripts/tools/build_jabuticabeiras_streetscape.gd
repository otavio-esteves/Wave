extends RefCounted

const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const Ground = preload("res://scripts/tools/build_jabuticabeiras_ground.gd")
const Masonry = preload("res://scripts/tools/build_jabuticabeiras_masonry.gd")
const M = Masonry.Finish

var _street
var _masonry: Masonry
var _frame: Transform3D


func _init(street, masonry: Masonry) -> void:
	_street = street
	_masonry = masonry


func build() -> void:
	_bicycle()
	_shelter()
	var ground := _street.scene_root.find_child("Pavement_3_*", false, false) as MeshInstance3D
	for bed: Vector4 in [Vector4(50.1, 6.67, 8.0, 2.65), Vector4(77.8, 6.80, 6.4, 2.19),
			Vector4(96.0, 6.75, 7.8, 2.60), Vector4(118.4, 6.58, 12.2, 3.15),
			Vector4(142.2, 6.82, 5.8, 2.55)]:
		_verge_bed(bed, ground.mesh.surface_get_material(0))


func _bicycle() -> void:
	_install_bike_materials()
	var station := 16.0
	var offset := Layout.half_width(station) + 0.61
	var yaw: float = _street.rotation_for_cross(station) - PI * 0.50
	var pos := _site(station, offset)
	var lean := Basis(Vector3.RIGHT, -0.094)
	_frame = Transform3D(Basis(Vector3.UP, yaw) * lean, pos + Vector3.UP * 0.008)
	var rear := Vector3(-0.55, 0.322, 0.0)
	var front := Vector3(0.55, 0.322, 0.0)
	for wheel: Vector3 in [rear, front]:
		var rim := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), wheel)
		for part in [Vector2i(0, 0), Vector2i(1, -1), Vector2i(1, 1)]:
			var element := rim
			element.origin += Vector3.BACK * float(part.y) * 0.009
			var mesh := "bike_tire" if part.x == 0 else "bike_rim"
			var material := "bike_rubber" if part.x == 0 else "bike_chrome"
			_street.add_transformed_instance(mesh, material, _frame * element)
		_beam(wheel + Vector3.FORWARD * 0.058, wheel + Vector3.BACK * 0.058, 0.025, "bike_chrome")
		for index in 14:
			var angle := index * TAU / 14.0
			var target := wheel + Vector3(cos(angle) * 0.296, sin(angle) * 0.296, 0.0)
			var hub := wheel + Vector3.BACK * (0.036 if index % 2 else -0.036)
			_beam(hub, target, 0.0024, "bike_chrome")
	var crank := Vector3(-0.096, 0.321, 0.0)
	var saddle := Vector3(-0.272, 0.852, 0.0)
	var steering := Vector3(0.314, 0.810, 0.0)
	_beam(crank, saddle, 0.024, "bike_paint")
	var knee := steering + Vector3(0.046, -0.152, 0)
	var run := crank.lerp(knee, 0.53) - Vector3.UP * 0.067
	_beam(crank, run, 0.027, "bike_paint")
	_beam(run, knee, 0.026, "bike_paint")
	_beam(knee, steering, 0.026, "bike_paint")
	for side: float in [-1.0, 1.0]:
		var plane := Vector3.BACK * 0.054 * side
		_beam(rear + plane, crank + plane * 0.78, 0.012, "bike_paint")
		_beam(rear + plane, saddle + Vector3.DOWN * 0.16, 0.012, "bike_paint")
		_beam(front + plane, knee + plane * 1.16, 0.016, "bike_paint")
		_beam(crank + plane, crank + plane * 3.41 + Vector3.UP * (0.045 * side), 0.011, "bike_chrome")
		_bike_box(crank + plane * 3.1 + Vector3.UP * 0.041 * side, Vector3(0.094, 0.018, 0.064), "bike_rubber")
	_beam(crank + Vector3.BACK * 0.024, rear + Vector3.BACK * 0.043, 0.013, "dark_iron")
	_beam(saddle, saddle + Vector3.UP * 0.075, 0.016, "bike_chrome")
	_bike_box(saddle + Vector3(0.014, 0.093, 0.0), Vector3(0.237, 0.048, 0.135), "bike_rubber")
	var post := steering + Vector3(0.022, 0.198, 0.0)
	_beam(steering, post, 0.018, "bike_chrome")
	for side: float in [-1.0, 1.0]:
		var grip := post + Vector3(-0.048, 0.012, side * 0.27)
		var bend := post + Vector3(0.037, 0.017, side * 0.16)
		_beam(post, bend, 0.013, "bike_chrome")
		_beam(bend, grip, 0.013, "bike_chrome")
		_beam(grip, grip + Vector3.BACK * side * 0.081, 0.018, "bike_rubber")
	_beam(Vector3(-0.32, 0.29, 0.021), Vector3(-0.47, 0.011, 0.13), 0.010, "bike_chrome")
	for axle: Vector3 in [rear, front]:
		var before := axle + Vector3(-0.309, 0.071, 0.0)
		for section in 14:
			var angle := 2.92 - (section + 1.0) / 14.0 * 2.80
			var vertex := axle + Vector3(cos(angle), sin(angle), 0) * 0.340
			_beam(before, vertex, 0.014, "bike_fender")
			before = vertex
	_basket(Vector3(0.54, 0.82, 0.0))
	_street.add_collision(_frame * Vector3(0, 0.46, 0), Vector3(1.72, 0.88, 0.20), yaw)


func _install_bike_materials() -> void:
	var tires := TorusMesh.new()
	tires.inner_radius = 0.292
	tires.outer_radius = 0.322
	tires.rings = 28
	tires.ring_segments = 8
	var rims := TorusMesh.new()
	rims.inner_radius = 0.285
	rims.outer_radius = 0.298
	rims.rings = 28
	rims.ring_segments = 5
	_street.meshes["bike_tire"] = tires
	_street.meshes["bike_rim"] = rims
	var colors := {
		"bike_paint": Color("507b6e"), "bike_fender": Color("688d81"),
		"bike_rubber": Color("393937"), "bike_chrome": Color("8f9694"),
		"basket_rust": Color("8c6744"),
	}
	for name: String in colors:
		var finish := StandardMaterial3D.new()
		finish.resource_name = name
		finish.albedo_color = colors[name]
		finish.roughness = 0.44 if name in ["bike_paint", "bike_chrome"] else 0.75
		finish.metallic = 0.72 if name == "bike_chrome" else 0.12
		_street.materials[name] = finish


func _basket(center: Vector3) -> void:
	_bike_box(center + Vector3.DOWN * 0.062, Vector3(0.26, 0.032, 0.29), "basket_rust")
	for y: float in [-0.053, -0.008, 0.035, 0.091]:
		var width := 0.146 + (y + 0.05) * 0.16
		var depth := 0.132 + (y + 0.05) * 0.19
		for side: float in [-1.0, 1.0]:
			_beam(center + Vector3(-depth, y, side * width), center + Vector3(depth, y, side * width), 0.0065, "basket_rust")
			_beam(center + Vector3(side * depth, y, -width), center + Vector3(side * depth, y, width), 0.0065, "basket_rust")
	for division in 8:
		var t := (division - 3.5) / 3.5
		for side: float in [-1.0, 1.0]:
			_beam(center + Vector3(t * 0.132, -0.063, side * 0.146),
				center + Vector3(t * 0.16, 0.09, side * 0.168), 0.0045, "basket_rust")
			_beam(center + Vector3(side * 0.132, -0.063, t * 0.146),
				center + Vector3(side * 0.159, 0.09, t * 0.168), 0.0045, "basket_rust")


func _bike_box(center: Vector3, size: Vector3, material: String) -> void:
	_street.add_transformed_instance("box", material, _frame * Transform3D(Basis.from_scale(size), center))


func _shelter() -> void:
	var station := 71.36
	var offset := Layout.half_width(station) + 2.40
	var yaw: float = _street.rotation_for_cross(station) - PI * 0.5
	_frame = Transform3D(Basis(Vector3.UP, yaw), _site(station, offset))
	_masonry.begin(_frame)
	var iron := Color("4b6260")
	var concrete := Color("b3aa94")
	var basalt := Color("8b8e80")
	var oak := Color("977355")
	_masonry.eased_box(Vector3(0.0, 0.045, 0.01), Vector3(4.77, 0.17, 1.94), 0.037, M.RUBBLE, basalt)
	_masonry.eased_box(Vector3(0.0, 0.122, 0.08), Vector3(4.75, 0.092, 1.93), 0.019, M.STONE, concrete)
	_masonry.eased_box(Vector3(0.0, 0.49, -0.77), Vector3(4.32, 0.73, 0.29), 0.041, M.RUBBLE, basalt)
	_masonry.eased_box(Vector3(0.0, 0.86, -0.765), Vector3(4.38, 0.095, 0.37), 0.019, M.STONE, concrete)
	for x: float in [-2.12, 2.12]:
		var pier := Vector3(x, 1.348, -0.69)
		_masonry.eased_box(pier, Vector3(0.36, 2.43, 0.31), 0.046, M.WORN_LIME, concrete)
		_masonry.eased_box(pier + Vector3.DOWN * 1.05, Vector3(0.48, 0.34, 0.42), 0.034, M.RUBBLE, basalt)
		_street.add_collision(_frame * pier, Vector3(0.38, 2.44, 0.33), yaw)
		_beam(Vector3(x, 2.53, -0.67), Vector3(x, 2.75, 0.91), 0.067, "awning_metal")
		_beam(Vector3(x, 1.90, -0.60), Vector3(x, 2.68, 0.55), 0.032, "awning_metal")
		if x < 0.0:
			# A single low built-in trough extends the masonry bench at the uphill end.
			var tray := Vector3(x - 0.46, 0.27, -0.44)
			_masonry.eased_box(tray, Vector3(0.86, 0.46, 0.74), 0.035, M.CUT_STONE, Color("d6c8b0"))
			_masonry.box(tray + Vector3.UP * 0.235, Vector3(0.73, 0.024, 0.61), M.PLASTER, Color("604e38"))
			_street.xanadu(_frame * (tray + Vector3.UP * 0.25), 1.03, yaw + 0.46)
			_street.add_collision(_frame * tray, Vector3(0.86, 0.46, 0.74), yaw)
	for x: float in [-1.98, -0.67, 0.67, 1.98]:
		_masonry.eased_box(Vector3(x, 1.65, -0.78), Vector3(0.046, 1.56, 0.083), 0.008, M.METAL, iron)
	var glazing := StandardMaterial3D.new()
	glazing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glazing.cull_mode = BaseMaterial3D.CULL_DISABLED
	glazing.albedo_color = Color(0.48, 0.66, 0.64, 0.14)
	glazing.roughness = 0.17
	_panel("VidroDoAbrigo", Transform3D(Basis.IDENTITY, Vector3(0, 1.65, -0.78)), Vector2(3.95, 1.45), glazing)
	for bar: float in [0.94, 2.37]:
		_masonry.box(Vector3(0.0, bar, -0.77), Vector3(4.04, 0.101, 0.139), M.PAINTED_JOINERY, iron)
	_shelter_roof(concrete, iron)
	for slat in 5:
		_masonry.eased_box(Vector3(0.0, 0.61, -0.48 + slat * 0.094), Vector3(3.13, 0.061, 0.081), 0.014, M.WOOD, oak)
	for leg: float in [-1.29, 1.29]:
		_masonry.eased_box(Vector3(leg, 0.366, -0.30), Vector3(0.155, 0.45, 0.443), 0.021, M.METAL, iron)
	for site: Vector3 in [Vector3(-1.38, 2.52, -0.16), Vector3(1.38, 2.52, -0.16)]:
		_masonry.box(site, Vector3(0.31, 0.063, 0.109), M.LIGHT, Color("efdaaa"))
		_street.add_lamp(_frame * site, 2.89, 0.71, 0.47)
	_street.add_collision(_frame * Vector3(0, 0.48, -0.77), Vector3(4.32, 0.78, 0.29), yaw)
	_street.add_collision(_frame * Vector3(0, 0.61, -0.29), Vector3(3.13, 0.09, 0.47), yaw)
	var sign := Vector3(0.0, 2.717, 1.019)
	_masonry.eased_box(sign, Vector3(1.36, 0.255, 0.091), 0.012, M.FASCIA, Color("405d55"))
	_street.lettering("CIRCULAR", _frame * (sign + Vector3.BACK * 0.052), yaw, 0.00375, Color("f1e6ca"), true)
	# The uphill end faces the approaching lane. Leave the entire front open
	# for boarding and keep the notice case within the footprint of the shelter.
	var board := Vector3(2.06, 1.48, 0.04)
	_masonry.eased_box(board, Vector3(0.10, 1.86, 1.25), 0.022, M.METAL, Color("374742"))
	var notice := StandardMaterial3D.new()
	notice.albedo_texture = preload("res://assets/textures/jabuticabeiras/cartaz-circular.svg")
	notice.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	notice.roughness = 0.50
	_panel("ItinerarioDoMirante", Transform3D(Basis(Vector3.UP, PI * 0.5),
		board + Vector3.RIGHT * 0.052), Vector2(1.17, 1.76), notice)
	_street.add_collision(_frame * board, Vector3(0.12, 1.86, 1.25), yaw)


func _panel(label: String, local: Transform3D, size: Vector2, finish: Material) -> void:
	var panel := QuadMesh.new()
	panel.size = size
	panel.material = finish
	var holder := MeshInstance3D.new()
	holder.name = label
	holder.mesh = panel
	holder.transform = _frame * local
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_street.scene_root.add_child(holder)


func _shelter_roof(concrete: Color, iron: Color) -> void:
	var half := 2.44
	for panel in 9:
		var start := panel / 9.0
		var end := (panel + 1.0) / 9.0
		var near := _canopy_point(start)
		var far := _canopy_point(end)
		var left := Vector3.LEFT * half
		_masonry.quad(near + left, near - left, far - left, far + left, M.WORN_LIME, concrete)
		var underside := Vector3.DOWN * 0.101
		_masonry.quad(near - left + underside, near + left + underside, far + left + underside, far - left + underside,
			M.PAINTED_JOINERY, iron.darkened(0.09), 0.72)
		_masonry.quad(near + left + underside, near + left, far + left, far + left + underside, M.STONE, concrete)
		_masonry.quad(near - left, near - left + underside, far - left + underside, far - left, M.STONE, concrete)
	var lip := _canopy_point(0.0) + Vector3.DOWN * 0.036
	_masonry.eased_box(lip, Vector3(half * 2.0 + 0.05, 0.126, 0.16), 0.023, M.METAL, iron)


func _canopy_point(t: float) -> Vector3:
	return Vector3(0.0, lerpf(2.73, 2.54, t) + 0.26 * sin(t * PI), lerpf(1.03, -0.93, t))


func _site(station: float, offset: float) -> Vector3:
	return Layout.position_at(station, offset, Ground.surface_lift(station, offset))


func _beam(a: Vector3, b: Vector3, radius: float, material: String) -> void:
	_street.beam(_frame * a, _frame * b, radius, material)


# Level planting shelves step down the hill. Each face has a buried footing,
# backfill to the top course and a gravel drain at the toe.
func _verge_bed(bed: Vector4, ground: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = roundi(bed.x * 101.0)
	var earth := SurfaceTool.new()
	earth.begin(Mesh.PRIMITIVE_TRIANGLES)
	earth.set_material(ground)
	var grass := SurfaceTool.new()
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	grass.set_material(_street.materials["folha_bananeira"])
	var count := ceili(bed.z / 3.9)
	for section in count:
		var start := bed.x - bed.z * 0.5 + section * bed.z / count
		var stop := start + bed.z / count
		var first := _site(start, bed.y)
		var last := _site(stop, bed.y)
		var inward := Vector3(last.z - first.z, 0, first.x - last.x).normalized()
		var axis := Vector3(inward.z, 0, -inward.x)
		var frame := Transform3D(Basis(axis, Vector3.UP, inward), (first + last) * 0.5)
		var length := Vector2(last.x - first.x, last.z - first.z).length()
		var height := 0.34 + 0.08 * sin(bed.x * 2.09)
		_masonry.begin(frame)
		_garden_wall(length, height, rng)
		_street.add_collision(frame * Vector3.UP * (height * 0.40), Vector3(length, height + 0.24, 0.34),
			frame.basis.get_euler().y)
		if section == 0 or section == count - 1:
			var cap_side := 1.0 if section == 0 else -1.0
			var depth := bed.w * 0.54
			_masonry.eased_box(Vector3(cap_side * (length - 0.23) * 0.5, (height - 0.22) * 0.5, -depth * 0.5),
				Vector3(0.26, height + 0.22, depth), 0.025, M.RUBBLE, Color("837864"))
		var shelf := frame.origin.y + height - 0.058
		# Berm toes meet or pass just under the existing ground. A few extra
		# cross-sections follow the curve of the road over each level shelf.
		var rows: Array[PackedVector3Array] = []
		for i in 6:
			var station := lerpf(start, stop, i / 5.0)
			var depth := bed.w + 0.14 * sin(station * 1.46)
			var row := PackedVector3Array()
			for distance: float in [-0.62, -0.19, 0.05, depth * 0.50, depth, depth + 0.58]:
				var p := _site(station, bed.y + distance)
				if distance < 0.0:
					p.y += 0.012 if distance < -0.5 else 0.032
				elif distance < depth:
					p.y = shelf + minf(distance, 0.46) * 0.078
				else:
					p.y += 0.048 if distance <= depth else -0.02
				row.append(p)
			rows.append(row)
			if i > 0:
				for band in [0, 2, 3, 4]:
					_garden_strip(earth, rows[i - 1], row, band, 2.0 if band == 0 else 1.0)
		for endpoint in [0, rows.size() - 1]:
			var rim := rows[endpoint]
			var toe := PackedVector3Array()
			for top: Vector3 in rim:
				var uv := Layout.coordinates(Vector2(top.x, top.z))
				toe.append(_site(uv.y, uv.x) - Vector3.UP * 0.06)
			for band in [2, 3, 4]:
				if endpoint == 0:
					_garden_strip(earth, toe, rim, band, 1.0)
				else:
					_garden_strip(earth, rim, toe, band, 1.0)
		# Rosettes make up the low foreground. One broader plant anchors the
		# back of each group. The open pockets show leaf litter between them.
		for patch in 3:
			var station := lerpf(start, stop, (patch + rng.randf_range(0.20, 0.79)) / 3.0)
			var offset := bed.y + rng.randf_range(0.47, bed.w * 0.56)
			var p := _site(station, offset)
			p.y = shelf + 0.024
			var size := rng.randf_range(0.57, 1.04)
			if patch == int(bed.x + section) % 3:
				_taioba(grass, p, size * 0.99, rng)
			elif patch == int(bed.x + section + 1) % 3:
				_street.add_instance("bromelia", "folha_bananeira", p, Vector3.ONE * size * 0.71, station, false)
			else:
				_street.xanadu(p, size * 1.15, station * 0.61)
		for tuft in rng.randi_range(10, 16):
			var station := rng.randf_range(start + 0.04, stop - 0.04)
			var offset := bed.y + rng.randf_range(0.20, bed.w * 0.50)
			var p := _site(station, offset)
			p.y = shelf + 0.012
			_grass_tuft(grass, p, rng.randf_range(0.14, 0.46), rng)
		# Taller grasses colonise discontinuous patches of the bank behind
		# the planted terrace. Give each tuft its own local ground contact.
		var clump := rng.randf_range(start + 0.4, stop - 0.4)
		var uphill := bed.y + bed.w + rng.randf_range(0.75, 3.4)
		for i in rng.randi_range(12, 24):
			var heading := rng.randf_range(0.0, TAU)
			var reach := sqrt(rng.randf())
			var station := clampf(clump + cos(heading) * reach * 2.1, start, stop)
			var offset := uphill + sin(heading) * reach * 1.19
			var p := _site(station, offset) - Vector3.UP * 0.024
			_grass_tuft(grass, p, rng.randf_range(0.25, 0.83) * (1.0 - reach * 0.36), rng)
			if i % 9 == 0:
				_taioba(grass, p, rng.randf_range(0.52, 1.21), rng)
	earth.index()
	earth.generate_tangents()
	grass.index()
	var bed_mesh := ArrayMesh.new()
	earth.commit(bed_mesh)
	grass.commit(bed_mesh)
	var planted := MeshInstance3D.new()
	planted.name = "CanteiroDeArrimo_%d" % int(bed.x)
	planted.mesh = bed_mesh
	_street.scene_root.add_child(planted)


func _garden_wall(length: float, height: float, rng: RandomNumberGenerator) -> void:
	var foot := -0.32
	var depth := 0.33
	_masonry.box(Vector3(0, (height + foot) * 0.5, 0), Vector3(length + 0.042, height - foot, depth),
		M.RUBBLE, Color("756d5d"))
	# Stagger dark basalt joints. Individual slabs cap the short, horizontal lifts.
	for course in 2:
		var left := -length * 0.5
		var bottom := -0.23 if course == 0 else height * 0.36
		var top := height * 0.36 if course == 0 else height - 0.05
		while left < length * 0.5 - 0.008:
			var right := minf(left + rng.randf_range(0.31, 0.72), length * 0.5)
			if right - left > 0.05:
				var tint := Color("6b6659").lerp(Color("aca28d"), rng.randf_range(0.02, 0.76))
				_masonry.eased_box(Vector3((left + right) * 0.5, (top + bottom) * 0.5, depth * 0.5 + 0.013),
					Vector3(right - left - 0.014, top - bottom - 0.014, 0.085), 0.015, M.RUBBLE, tint)
			left = right
	var cap_count := ceili(length / 0.80)
	for i in cap_count:
		var width := length / cap_count
		var center := -length * 0.5 + (i + 0.5) * width
		var cap := Color("a2977f").lerp(Color("c1b9a3"), rng.randf() * 0.58)
		_masonry.eased_box(Vector3(center, height - 0.018, 0.012), Vector3(width - 0.009, 0.083, depth + 0.14),
			0.015, M.CUT_STONE, cap)
	var drain_x := -length * 0.37
	_masonry.eased_box(Vector3(drain_x, 0.058, depth * 0.5 + 0.065), Vector3(0.17, 0.104, 0.062),
		0.011, M.BRICK, Color("877059"))
	_masonry.box(Vector3(drain_x, 0.058, depth * 0.5 + 0.099), Vector3(0.123, 0.068, 0.004),
		M.METAL, Color("292922"), 0.68)


func _garden_strip(surface: SurfaceTool, prior: PackedVector3Array, row: PackedVector3Array,
		band: int, kind: float) -> void:
	var corners := [prior[band], row[band], row[band + 1], prior[band + 1]]
	var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	for i: int in [0, 1, 2, 0, 2, 3]:
		var p: Vector3 = corners[i]
		var coordinates := Layout.coordinates(Vector2(p.x, p.z))
		surface.set_normal(normal)
		surface.set_uv(coordinates)
		surface.set_uv2(Vector2(Layout.half_width(coordinates.y), kind))
		surface.add_vertex(p)


func _grass_tuft(surface: SurfaceTool, center: Vector3, height: float, rng: RandomNumberGenerator) -> void:
	var turn := rng.randf_range(0, TAU)
	var straw := rng.randf_range(0.0, 0.55)
	for leaf in 14:
		var heading := turn + leaf * 2.39996
		var radial := Vector3(cos(heading), 0, sin(heading))
		var edge := radial.cross(Vector3.UP) * (height * rng.randf_range(0.022, 0.052))
		var root := center + radial * rng.randf_range(0.009, 0.055)
		var length := rng.randf_range(0.64, 1.2) * height
		var bend := root + (Vector3.UP * 0.59 + radial * 0.24) * length
		var tip := root + (Vector3.UP * rng.randf_range(0.54, 1.0) + radial * 0.68) * length
		var tint := Color("46572f").lerp(Color("b48e52"), straw + rng.randf_range(0.0, 0.34))
		var points := [root - edge, root + edge, bend + edge * 0.72, bend - edge * 0.72, tip]
		for vertex: int in [0, 1, 2, 0, 2, 3, 3, 2, 4]:
			var shade := tint.darkened(0.34) if vertex < 2 else tint.lightened(0.13 if vertex == 4 else 0.01)
			surface.set_color(shade.srgb_to_linear())
			surface.set_normal((radial * 0.53 + Vector3.UP).normalized())
			surface.add_vertex(points[vertex])


# A sagittate leaf hangs from a raised petiole, with two lobes, a creased
# centre vein and folded margins. Its silhouette and shadows are opaque.
func _taioba(surface: SurfaceTool, site: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	var phase := rng.randf_range(0.0, TAU)
	for leaf in rng.randi_range(7, 11):
		var heading := phase + leaf * 2.39996
		var out := Vector3(cos(heading), 0, sin(heading))
		var side := out.cross(Vector3.UP)
		var length := size * rng.randf_range(0.42, 0.75)
		var root := site + out * 0.046
		var hinge := root + (out * rng.randf_range(0.24, 0.55) + Vector3.UP * rng.randf_range(0.68, 1.36)) * length
		var stem := side * length * 0.017
		var hue := Color("637c43").lerp(Color("90ab5d"), rng.randf_range(0.18, 0.72))
		_plant_quad(surface, root - stem, root + stem, hinge + stem, hinge - stem, hue.darkened(0.32), hue)
		for flank: float in [-1.0, 1.0]:
			var twist := rng.randf_range(0.15, 0.46)
			var rib := hinge - out * length * 0.03
			var outer := hinge - out * length * 0.26 + side * (flank * length * 0.26) + Vector3.UP * length * 0.15
			for row in range(1, 6):
				var t := row / 5.0
				var curve := sin(t * PI)
				var next_rib := hinge + out * length * t + Vector3.UP * length * (0.12 * curve - t * t * 0.41)
				var width := length * (0.18 * (1.0 - t) + 0.30 * curve)
				var next_edge := next_rib + side * flank * width + Vector3.UP * width * (twist - 0.22 * t)
				var light := hue.lightened(0.10 * (1.0 - t)) if flank < 0.0 else hue.darkened(0.13)
				_plant_quad(surface, outer, rib, next_rib, next_edge, light.darkened(0.04), light)
				rib = next_rib
				outer = next_edge


func _plant_quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		root_tint: Color, tip_tint: Color) -> void:
	var normal := (b - a).cross(d - a).normalized()
	if normal.length_squared() < 0.5:
		normal = (c - a).cross(d - a).normalized()
	var flipped := normal.y < 0.0
	if flipped:
		normal = -normal
	var order := [0, 1, 2, 0, 2, 3] if flipped else [0, 2, 1, 0, 3, 2]
	for i: int in order:
		surface.set_normal(normal)
		surface.set_color((root_tint if i < 2 else tip_tint).srgb_to_linear())
		surface.add_vertex([a, b, c, d][i])
