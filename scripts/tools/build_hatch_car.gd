extends SceneTree

# Gol 1000 (1993), modeled offline from the factory dimensions and period bodywork.
const OUTPUT := "res://assets/models/hatch_1000"
const MeshLods = preload("res://scripts/tools/bake_mesh_lods.gd")
const WINDOW_GLASS := preload("res://assets/shaders/hatch_glass.gdshader")
const BODY_PAINT := preload("res://assets/shaders/hatch_paint.gdshader")
const SKY_PANORAMA := preload("res://assets/textures/jabuticabeiras/ceu-diurno-da-serra.png")
const TRIM_PATH := "res://assets/textures/hatch_1000/"
const Cockpit = preload("res://scripts/vehicle/hatch_cockpit_layout.gd")
const Occlusion = preload("res://scripts/tools/bake_hatch_cabin_occlusion.gd")
const DASH_PROFILE := [Vector2(-0.654, 0.429), Vector2(-0.611, 0.445), Vector2(-0.563, 0.463),
	Vector2(-0.529, 0.473), Vector2(-0.496, 0.480), Vector2(-0.469, 0.484), Vector2(-0.433, 0.488),
	Vector2(-0.402, 0.492), Vector2(-0.374, 0.495), Vector2(-0.346, 0.497), Vector2(-0.325, 0.497),
	Vector2(-0.312, 0.495), Vector2(-0.303, 0.492), Vector2(-0.297, 0.488), Vector2(-0.293, 0.482),
	Vector2(-0.2918, 0.475)]
# Left/right edges and the pair of pad stations bounding each duct.
const DEMISTER_SPANS := [Vector4(-0.670, -0.582, 6, 8), Vector4(-0.508, -0.221, 1, 2),
	Vector4(0.190, 0.496, 1, 2), Vector4(0.582, 0.670, 6, 8)]
const SEAT_SLIDE := 0.114
const PAINT := Color("dddcd6")
const BUMPER := Color("656562")
const CHROME := Color("c7c8c7")
const DARK := Color("2a2c2c")
const SEAL := Color("262726")
# The body mesh sits 410 mm above the road in the player scene.
const FRONT_AXLE := -1.179
const REAR_AXLE := 1.179
const WHEEL_Y := -0.126
const FRONT_END := -1.945
const REAR_END := 1.865
const FRONT_WING_END := -1.857
const REAR_WING_END := 1.796
const FRONT_GLASS_BOTTOM := Vector3(0.727, 0.429, -0.686)
const FRONT_GLASS_TOP := Vector3(0.600, 0.896, -0.132)
const WIPER_PINS := Vector2(-0.583, 0.039)
const WIPER_BLADE_START := Vector3(0.176, 0.054, 0.007)
const WIPER_BLADE_END := Vector3(0.602, 0.096, 0.007)
const HATCH_GLASS_BOTTOM := Vector3(0.742, 0.470, 1.772)
const HATCH_GLASS_TOP := Vector3(0.618, 0.923, 1.046)
const POST_SILL := 0.502
const POST_ROOF := 0.465
const SILL_Y := -0.226
const AXLES := [FRONT_AXLE, REAR_AXLE]
const ARCH_FOOT_RUN := 0.005
const ARCH_OUTER := 1.21
const ARCH_RINGS := [1.0, 1.025, 1.05, 1.08, 1.115, 1.15, 1.185, ARCH_OUTER]
const ROOF_COLUMNS := [-1.0, -0.995, -0.983, -0.955, -0.90, -0.75, -0.50, -0.25, 0.0,
	0.25, 0.50, 0.75, 0.90, 0.955, 0.983, 0.995, 1.0]
const WHEEL_SEGMENTS := 60
const LENS_MATERIALS := ["turn_lamp", "tail_lamp", "reverse_lamp"]
var surfaces: Dictionary = {}
var materials: Dictionary = {}
var _occlusion := Occlusion.new()

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	_shader_material("paint", BODY_PAINT)
	_material("bumper", 0.61, 0.0)
	_material("chrome", 0.19, 0.59)
	_material("steel", 0.31, 0.27)
	materials["key_ring"] = materials["steel"]
	_material("dark", 0.67, 0.0)
	_shader_material("glass", WINDOW_GLASS)
	materials["glass"].set_shader_parameter("dashboard_reflection", load(TRIM_PATH + "reflexo-painel.png"))
	materials["glass"].set_shader_parameter("blade_ends", Vector4(WIPER_BLADE_START.x, WIPER_BLADE_START.y,
		WIPER_BLADE_END.x, WIPER_BLADE_END.y))
	var wiper_finish := ShaderMaterial.new()
	wiper_finish.resource_name = "Hatch1000_wiper"
	wiper_finish.shader = preload("res://assets/shaders/hatch_wiper.gdshader")
	materials["wiper"] = wiper_finish
	var mount := _wiper_mount(0.0)
	for finish: ShaderMaterial in [wiper_finish, materials["glass"]]:
		finish.set_shader_parameter("wiper_pins", Vector4(WIPER_PINS.x, WIPER_PINS.y, mount.origin.y, mount.origin.z))
		finish.set_shader_parameter("glass_rise", Vector2(mount.basis.y.y, mount.basis.y.z))
	_material("lens", 0.24, 0.0)
	_material("headlight_glass", 0.15, 0.05)
	_material("rubber", 0.82, 0.0)
	_material("tail_lamp", 0.22, 0.0)
	_material("reverse_lamp", 0.25, 0.0)
	_bake_surface("paint", 0.009, 0.012)
	_bake_surface("rubber", 0.16, 0.15)
	_bake_surface("dark", 0.09, 0.10)
	materials["bumper"].albedo_texture = materials["dark"].albedo_texture
	materials["bumper"].normal_texture = materials["dark"].normal_texture
	materials["bumper"].normal_enabled = true
	materials["bumper"].normal_scale = 0.16
	_cabin_finish("dashpad", "painel-grafite", Color("828384"), 0.23)
	_cabin_finish("grip", "poliuretano-moldado", Color("e2e1de"), 0.25)
	materials["grip"].metallic_specular = 0.24
	_cabin_finish("jacquard", "tecido-canelado", Color.WHITE, 0.46)
	materials["jacquard"].metallic_specular = 0.18
	_cabin_finish("headlining", "forro-perfurado", Color("9a9994"), 0.34)
	_material("visor_trim", 0.89, 0.0)
	materials["visor_trim"].metallic_specular = 0.16
	materials["visor_trim"].albedo_color = Color("898779")
	materials["visor_trim"].normal_enabled = true
	materials["visor_trim"].normal_texture = load(TRIM_PATH + "vinil-painel-relevo.png")
	materials["visor_trim"].normal_scale = 0.15
	_cabin_finish("door_card", "painel-grafite", Color("b2b2b2"), 0.28)
	_cabin_finish("horn_badge", "aro-moldado", Color("ededea"), 0.0)
	_material("horn_lettering", 0.49, 0.16)
	materials["horn_lettering"].metallic_specular = 0.20
	materials["horn_lettering"].albedo_color = Color("888784")
	materials["horn_badge"].metallic_specular = 0.21
	_cabin_finish("controls", "comandos-analogicos", Color("ededed"), 0.0)
	_material("vent_vanes", 0.48, 0.025)
	_material("control_ink", 0.64, 0.0)
	var ink: StandardMaterial3D = materials["control_ink"]
	ink.albedo_texture = load(TRIM_PATH + "console.png")
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	ink.alpha_scissor_threshold = 0.24
	ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cabin_finish("vinyl", "courvin-grafite", Color("e5e5e1"), 0.38)
	_cabin_finish("velour", "courvin-grafite", Color("f5f5f5"), 0.14)
	materials["velour"].metallic_specular = 0.16
	materials["velour"].roughness = 1.0
	_cabin_finish("carpet", "carpete-agulhado", Color("d8d7d2"), 0.55)
	_cabin_finish("floor_rubber", "tapete-canelado", Color("f8f8f7"), 0.86)
	materials["cabin_abs"] = materials["dark"].duplicate()
	materials["cabin_abs"].resource_name = "Hatch1000_cabin_abs"
	materials["cabin_abs"].metallic_specular = 0.33
	_material("plate", 0.69, 0.04)
	materials["plate"].albedo_color = Color("e0dfd5")
	materials["plate"].albedo_texture = load(TRIM_PATH + "placa.png")
	_material("sidewall", 0.85, 0.0)
	materials["sidewall"].albedo_texture = load(TRIM_PATH + "pneu.png")
	materials["sidewall"].albedo_color = Color("868984")
	_material("turn_lamp", 0.24, 0.0)
	_prepare_optics()
	_prepare_street_materials()
	_build_body()
	if not _save_key_ring() or not _save_mesh("body_street.res"):
		quit(1)
		return
	_build_steering_wheel()
	if not _save_mesh("steering.tres"):
		quit(1)
		return
	_build_body_shadow()
	if not _save_mesh("body_shadow.res"):
		quit(1)
		return
	_build_wheel()
	quit(0 if _save_mesh("wheel_street.res") else 1)

func _cabin_finish(label: String, photo: String, tint: Color, bump: float) -> void:
	_material(label, 0.75, 0.0)
	var finish: StandardMaterial3D = materials[label]
	finish.albedo_texture = load(TRIM_PATH + photo + ".jpg")
	finish.albedo_color = tint
	finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	finish.metallic_specular = 0.36
	if bump > 0.0:
		var relief: Texture2D = load(TRIM_PATH + photo + "-relevo.png")
		finish.normal_enabled = true
		finish.normal_texture = relief
		finish.normal_scale = bump
		finish.roughness = 1.0
		finish.roughness_texture = relief
		finish.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA


func _material(label: String, roughness: float, metallic: float) -> void:
	var material := StandardMaterial3D.new()
	material.resource_name = "Hatch1000_" + label
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	match label:
		"bumper", "dark", "rubber":
			material.albedo_color = Color("919391")
		"steel":
			material.albedo_color = Color("deded9")
	material.roughness = roughness
	material.metallic = metallic
	if label == "headlight_glass":
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.metallic_specular = 0.65
		material.disable_receive_shadows = true
	if label in ["lens", "tail_lamp", "reverse_lamp"]:
		material.clearcoat_enabled = true
		material.clearcoat = 0.65
		material.clearcoat_roughness = 0.12
	if label in ["tail_lamp", "reverse_lamp"]:
		material.emission_enabled = true
		material.emission = Color("f52013") if label == "tail_lamp" else Color("fff4df")
		material.emission_energy_multiplier = 0.12 if label == "tail_lamp" else 0.0
	materials[label] = material


func _shader_material(label: String, shader: Shader) -> void:
	var material := ShaderMaterial.new()
	material.resource_name = "Hatch1000_" + label
	material.shader = shader
	material.set_shader_parameter("sky_panorama", SKY_PANORAMA)
	materials[label] = material


func _bake_surface(label: String, contrast: float, strength: float) -> void:
	# Local-space triplanar detail follows the vehicle; maps are original offline assets.
	var image := Image.create_empty(128, 128, false, Image.FORMAT_RGB8)
	var relief := Image.create_empty(128, 128, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + label.hash()
	for y in 128:
		for x in 128:
			var noise := rng.randf_range(-1.0, 1.0)
			var tone := 0.96 + noise * contrast * 0.25
			image.set_pixel(x, y, Color(tone, tone, tone))
			var height := 0.5 + noise * 0.12
			relief.set_pixel(x, y, Color(height, height, height))
	relief.bump_map_to_normal_map(strength)
	image.generate_mipmaps()
	relief.generate_mipmaps()
	var albedo := ImageTexture.create_from_image(image)
	var normal := ImageTexture.create_from_image(relief)
	if label == "paint":
		var paint: ShaderMaterial = materials[label]
		paint.set_shader_parameter("paint_albedo", albedo)
		paint.set_shader_parameter("paint_normal", normal)
		return
	var material: StandardMaterial3D = materials[label]
	material.albedo_texture = albedo
	material.normal_texture = normal
	material.normal_enabled = true
	material.normal_scale = 0.45
	material.uv1_triplanar = true
	material.uv1_scale = Vector3.ONE * 12.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func _prepare_street_materials() -> void:
	_material("rub_strip", 0.54, 0.0)
	var bumper: StandardMaterial3D = materials["bumper"]
	bumper.albedo_color = Color("a9aeb0")
	bumper.roughness = 0.60
	bumper.metallic_specular = 0.30
	var strip: StandardMaterial3D = materials["rub_strip"]
	strip.roughness = 0.73
	strip.metallic_specular = 0.22
	strip.albedo_texture = bumper.albedo_texture
	strip.normal_texture = bumper.normal_texture
	strip.normal_enabled = true
	strip.normal_scale = 0.22
	strip.uv1_triplanar = true
	strip.uv1_scale = Vector3.ONE * 19.0
	var steel: StandardMaterial3D = materials["steel"]
	steel.albedo_color = Color("d7d6d0")
	steel.metallic = 0.31
	steel.roughness = 0.43


func _prepare_optics() -> void:
	var files := {"headlight_glass": "farol", "turn_lamp": "seta", "tail_lamp": "lanterna", "reverse_lamp": "re"}
	var tints := {"headlight_glass": Color("c4c8c4"), "reverse_lamp": Color("c1c4bd")}
	var diffuser := _lens_prism_normals(false)
	for label: String in files:
		var finish: StandardMaterial3D = materials[label]
		var optic: Texture2D = load(TRIM_PATH + files[label] + ".jpg")
		if label in ["turn_lamp", "tail_lamp"]:
			finish.albedo_texture = _diffused_signal(optic, label == "turn_lamp")
		else:
			finish.albedo_texture = optic
			finish.albedo_color = tints[label]
		finish.normal_enabled = true
		finish.normal_texture = _lens_prism_normals(true) if label == "headlight_glass" else diffuser
		finish.normal_scale = 0.33 if label == "headlight_glass" else 0.44
		finish.vertex_color_use_as_albedo = label != "headlight_glass"
		finish.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		finish.emission_enabled = true
		finish.emission_texture = optic
		finish.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		finish.emission = Color.WHITE if label != "tail_lamp" else Color("ff735e")
		finish.emission_energy_multiplier = 0.0
		finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var reflex: StandardMaterial3D = materials["tail_lamp"].duplicate()
	reflex.resource_name = "Hatch1000_reflex_lens"
	reflex.albedo_color = Color("bfa3a4")
	reflex.emission_enabled = false
	materials["reflex_lens"] = reflex
	_material("optic_cover", 0.115, 0.0)
	var cover: StandardMaterial3D = materials["optic_cover"]
	cover.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cover.albedo_color = Color(0.76, 0.83, 0.82, 0.10)
	cover.metallic_specular = 0.84


func _diffused_signal(source: Texture2D, amber: bool) -> ImageTexture:
	# The pigmented housing scatters its reflector image in daylight. Preserve
	# the undiffused bulb pattern as the separate emission map for braking.
	var sheet := source.get_image()
	if sheet.is_compressed():
		sheet.decompress()
	sheet.resize(256, 128, Image.INTERPOLATE_LANCZOS)
	var blurred := sheet.duplicate() as Image
	blurred.resize(12, 8, Image.INTERPOLATE_LANCZOS)
	blurred.resize(256, 128, Image.INTERPOLATE_CUBIC)
	var lens := Image.create_empty(256, 128, false, Image.FORMAT_RGB8)
	var dye := Color("ff9c1b") if amber else Color("db1b14")
	for y in lens.get_height():
		var v := (y + 0.5) / lens.get_height()
		for x in lens.get_width():
			var u := (x + 0.5) / lens.get_width()
			var original := sheet.get_pixel(x, y)
			var chamber := blurred.get_pixel(x, y)
			var light := 0.40 * chamber.r + 0.48 * chamber.g + 0.12 * chamber.b
			var falloff := 0.87 + 0.19 * exp(-pow((u - 0.35) / 0.31, 2) - pow((v - 0.51) / 0.46, 2))
			var prism := 0.074 * cos(TAU * x / 9.6) + 0.054 * cos(TAU * y / 7.68)
			var scatter := 0.74 + 0.24 * light + 0.14 * original.r + prism
			lens.set_pixel(x, y, (dye * falloff * scatter).lerp(original, 0.30))
	lens.generate_mipmaps()
	return ImageTexture.create_from_image(lens)


func _lens_prism_normals(headlamp: bool) -> ImageTexture:
	# The H4 glass bends light with long flutes. The tail lamps use small crossed prisms.
	var relief := Image.create_empty(256, 128, false, Image.FORMAT_RGB8)
	for y in relief.get_height():
		for x in relief.get_width():
			var nx := 0.69 * sin(TAU * (x + 0.5) / (8.0 if headlamp else 6.4))
			var ny := 0.10 * sin(TAU * (y + 0.5) / 32.0) if headlamp else 0.57 * sin(TAU * (y + 0.5) / 5.12)
			var n := Vector3(nx, ny, 1.0).normalized()
			relief.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	relief.generate_mipmaps(true)
	return ImageTexture.create_from_image(relief)


func _surface(label: String) -> SurfaceTool:
	if not surfaces.has(label):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(materials[label])
		surfaces[label] = surface
	return surfaces[label]

func _triangle(a: Vector3, b: Vector3, c: Vector3, label: String, color: Color, outward: Vector3) -> void:
	# Godot front faces use clockwise winding and explicit outward normals.
	if (b - a).cross(c - a).dot(outward) > 0.0:
		var swap := b
		b = c
		c = swap
	if (c - a).cross(b - a).length_squared() < 0.00000000000001:
		return
	var normal := (c - a).cross(b - a).normalized()
	var surface := _surface(label)
	for point in [a, b, c]:
		var shading_normal := normal
		if label == "rubber" and absf(normal.y) < 0.3:
			shading_normal = Vector3(point.x, 0, point.z).normalized()
		surface.set_normal(shading_normal)
		if label in ["vinyl", "velour", "jacquard", "carpet", "dashpad", "grip", "headlining", "door_card", "visor_trim"]:
			surface.set_uv(_trim_uv(point, normal, label))
		surface.set_color(_vertex_color(label, color, point))
		surface.add_vertex(point)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, label: String, color: Color, outward: Vector3) -> void:
	_triangle(a, b, c, label, color, outward)
	_triangle(a, c, d, label, color, outward)

func _box(center: Vector3, size: Vector3, label: String, color: Color) -> void:
	var half := size * 0.5
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for sign_value in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = sign_value
			var points: Array[Vector3] = []
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var point := center
				point[axis] += sign_value * half[axis]
				point[u] += corner.x * half[u]
				point[v] += corner.y * half[v]
				points.append(point)
			_quad(points[0], points[1], points[2], points[3], label, color, normal)

func _line(a: Vector3, b: Vector3, width: float, label: String, color: Color) -> void:
	var direction := (b - a).normalized()
	var side := direction.cross(Vector3.UP)
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized() * width * 0.5
	var up := direction.cross(side).normalized() * width * 0.5
	_quad(a - side - up, b - side - up, b + side - up, a + side - up, label, color, -up)
	_quad(a - side + up, b - side + up, b + side + up, a + side + up, label, color, up)
	_quad(a - side - up, b - side - up, b - side + up, a - side + up, label, color, -side)
	_quad(a + side - up, b + side - up, b + side + up, a + side + up, label, color, side)

func _round_face(center: Vector3, radius: float, outward: Vector3, label: String, color: Color, segments: int = 20) -> void:
	var right := outward.cross(Vector3.UP).normalized()
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	var up := right.cross(outward).normalized()
	for index in segments:
		var a := TAU * index / segments
		var b := TAU * (index + 1) / segments
		_triangle(center, center + radius * (right * cos(a) + up * sin(a)), center + radius * (right * cos(b) + up * sin(b)), label, color, outward)

func _body_width(z: float) -> float:
	return 0.793 - 0.047 * smoothstep(1.47, absf(FRONT_END) - 0.035, absf(z))


func _body_height(z: float) -> float:
	if z < FRONT_GLASS_BOTTOM.z:
		var t := inverse_lerp(-1.903, FRONT_GLASS_BOTTOM.z, z)
		return lerpf(0.295, 0.412, t) + 0.012 * sin(t * PI)
	return lerpf(0.412, 0.451, smoothstep(1.30, HATCH_GLASS_BOTTOM.z, z))


func _shoulder_height(z: float) -> float:
	return lerpf(0.220, 0.288, smoothstep(-1.90, -0.57, z))


func _build_body() -> void:
	var stations: Array[float] = [FRONT_WING_END, FRONT_GLASS_BOTTOM.z, HATCH_GLASS_BOTTOM.z, REAR_WING_END]
	for index in range(1, 52):
		stations.append(lerpf(FRONT_WING_END, REAR_WING_END, index / 52.0))
	for axle: float in AXLES:
		var outer_width := _arch_width(axle) * ARCH_OUTER
		for segment in 41:
			stations.append(axle + outer_width * cos(PI * segment / 40.0))
		for side: float in [-1, 1]:
			for toe: float in [0.25, 0.5, 0.75, 1.0]:
				stations.append(axle + side * (outer_width + toe * ARCH_FOOT_RUN))
	stations.sort()
	for index in range(stations.size() - 1):
		var z0 := stations[index]
		var z1 := stations[index + 1]
		if z1 - z0 < 0.00001:
			continue
		# The bonnet and scuttle leave an open cabin behind the windscreen.
		if z1 <= FRONT_GLASS_BOTTOM.z:
			for section in 16:
				var t0 := section / 8.0 - 1.0
				var t1 := (section + 1) / 8.0 - 1.0
				_smooth_quad([_hood_point(z0, t0), _hood_point(z1, t0), _hood_point(z1, t1), _hood_point(z0, t1)],
					[_hood_normal(z0, t0), _hood_normal(z1, t0), _hood_normal(z1, t1), _hood_normal(z0, t1)], "paint", PAINT)
		for side: float in [-1, 1]:
			_build_side_section(side, z0, z1)
	for side: float in [-1, 1]:
		for axle: float in AXLES:
			_build_wheel_well(axle, side, stations)
		var front_foot := Vector2(-0.794, -0.197)
		var rear_foot := Vector2(0.512, -0.197)
		_door_cut(side, Vector2(-0.691, 0.417), Vector2(-0.634, 0.262), Vector2(-0.624, -0.039), front_foot)
		_door_cut(side, Vector2(0.548, 0.420), Vector2(0.638, 0.235), Vector2(0.638, -0.053), rear_foot)
		_panel_seam(side, front_foot, rear_foot)
		_sill_fold(side)
	_box(Vector3(0, -0.175, -0.033), Vector3(1.19, 0.125, 3.04), "dark", Color("252420"))
	_build_interior()
	_build_cabin()
	_build_ends()
	_panel_details()
	_coachwork_details()
	_street_coachwork()


func _build_side_section(side: float, z0: float, z1: float) -> void:
	var left := _side_rows(z0)
	var right := _side_rows(z1)
	for row in range(left.size() - 1):
		var points: Array[Vector3] = [_side_point(z0, left[row], side), _side_point(z1, right[row], side),
			_side_point(z1, right[row + 1], side), _side_point(z0, left[row + 1], side)]
		var normals: Array[Vector3] = []
		for point in points:
			normals.append(_side_normal(point, side))
		_smooth_quad(points, normals, "paint", PAINT)


func _rocker_height(z: float) -> float:
	var front_corner := smoothstep(1.596, absf(FRONT_WING_END), -z)
	var rear_corner := smoothstep(1.534, REAR_WING_END, z)
	return SILL_Y + 0.272 * front_corner + 0.247 * rear_corner


func _side_rows(z: float) -> PackedFloat32Array:
	var bottom := maxf(_arch_bottom(z, ARCH_OUTER), _rocker_height(z))
	var top := _body_height(z)
	var shoulder := _shoulder_height(z)
	# The separate rolled arch meets the lower edge of this sheet.
	var rows := PackedFloat32Array([bottom])
	for y: float in [SILL_Y + 0.010, -0.202, -0.174, -0.147, -0.131, -0.117, -0.101,
			-0.075, -0.037, 0.0, 0.037, 0.074, 0.111, 0.145, 0.172, 0.192]:
		rows.append(maxf(bottom, y))
	for offset: float in [-0.026, -0.017, -0.010, -0.004, 0.004, 0.012, 0.024]:
		rows.append(maxf(bottom, shoulder + offset))
	for fraction: float in [0.25, 0.50, 0.75, 0.90, 1.0]:
		rows.append(maxf(bottom, lerpf(shoulder + 0.024, top, fraction)))
	return rows


func _build_wheel_well(axle: float, side: float, stations: Array[float]) -> void:
	# Concentric strips follow the pressed flare so its highlight flows around
	# the tire. Both the outer sheet and the inner return share the edge.
	var face := Vector3.RIGHT * side
	var center := Vector3(side * 0.55, WHEEL_Y, axle)
	var width := _arch_width(axle)
	var outer_width := width * ARCH_OUTER
	var previous: Array[Vector3] = []
	var previous_fold := Vector3.ZERO
	var previous_back := Vector3.ZERO
	var previous_radial := Vector3.ZERO
	for z in stations:
		if absf(z - axle) > outer_width + ARCH_FOOT_RUN + 0.00001:
			continue
		var u := clampf((z - axle) / outer_width, -1.0, 1.0)
		var rise := sqrt(1.0 - u * u)
		var toe := clampf((absf(z - axle) - outer_width) / ARCH_FOOT_RUN, 0.0, 1.0)
		var ring: Array[Vector3] = []
		for radius: float in ARCH_RINGS:
			var run := axle + u * (width * radius + toe * ARCH_FOOT_RUN)
			var height := WHEEL_Y + rise * _arch_top(axle) * radius + toe * (SILL_Y - WHEEL_Y)
			ring.append(_side_point(run, maxf(height, _rocker_height(run)), side))
		ring[-1] = _side_point(z, maxf(_arch_bottom(z, ARCH_OUTER), _rocker_height(z)), side)
		var edge := ring[0]
		var radial := Vector3(0, maxf(edge.y - WHEEL_Y, 0.0), edge.z - axle).normalized()
		var fold := edge - face * 0.005 - radial * 0.004
		var back := Vector3(center.x, fold.y, fold.z)
		if not previous.is_empty():
			for j in range(ring.size() - 1):
				var points: Array[Vector3] = [previous[j], ring[j], ring[j + 1], previous[j + 1]]
				_smooth_quad(points, [_side_normal(points[0], side), _side_normal(points[1], side),
					_side_normal(points[2], side), _side_normal(points[3], side)], "paint", PAINT)
			_smooth_quad([previous[0], edge, fold, previous_fold],
				[_side_normal(previous[0], side), _side_normal(edge, side), -radial, -previous_radial], "paint", PAINT)
			_quad(previous_fold, fold, back, previous_back, "dark", Color("393934"), -radial)
			_triangle(previous_back, back, center, "dark", Color("242521"), face)
		previous = ring
		previous_fold = fold
		previous_back = back
		previous_radial = radial


func _arch_width(axle: float) -> float:
	return 0.325 if axle < 0 else 0.319


func _arch_top(axle: float) -> float:
	return 0.323 if axle < 0 else 0.321


func _arch_radius(axle: float, z: float, y: float) -> float:
	return Vector2((z - axle) / _arch_width(axle), maxf(0.0, y - WHEEL_Y) / _arch_top(axle)).length()


func _build_cabin() -> void:
	for side: float in [-1, 1]:
		var corners: Array[Vector3] = [_cabin_edge(0, 0, side), _cabin_edge(0, 1, side),
			_cabin_edge(1, 1, side), _cabin_edge(1, 0, side)]
		var post_low := _cabin_edge(POST_SILL, 0, side)
		var post_top := _cabin_edge(POST_ROOF, 1, side)
		var door: Array[Vector3] = [corners[0], corners[1], post_top, post_low]
		var quarter: Array[Vector3] = [post_low, post_top, corners[2], corners[3]]
		var outward := Vector3.RIGHT * side
		_window(door, [Vector2(0.083, 0.055), Vector2(0.062, 0.933), Vector2(0.950, 0.933), Vector2(0.948, 0.052)], outward, 0.045)
		_window(quarter, [Vector2(0.049, 0.051), Vector2(0.066, 0.933), Vector2(0.849, 0.928), Vector2(0.792, 0.073)], outward, 0.090)
		# A separate fixed quarter-light is visible behind each mirror.
		var divider_top := _panel_point(door, 0.230, 0.931) + outward * 0.010
		var divider_low := _panel_point(door, 0.376, 0.055) + outward * 0.010
		_line(divider_low, divider_top, 0.015, "dark", SEAL)
		var shut_top := post_top + outward * 0.002
		_shut_line(shut_top, post_low + outward * 0.002, outward, 0.003)
		_line(post_low + outward * 0.003, _side_point(post_low.z, 0.416, side) + outward * 0.005, 0.004, "dark", Color("52504c"))
		_roof_gutter(side)
		# The liftgate continues down the outer edge of the rear glass frame.
		var hatch_top := corners[2].lerp(Vector3(0, corners[2].y, corners[2].z), 0.029)
		var hatch_base := corners[3].lerp(Vector3(0, corners[3].y, corners[3].z), 0.027)
		var hatch_normal := _hatch_normal()
		_shut_line(hatch_top + hatch_normal * 0.0015, hatch_base + hatch_normal * 0.0015, hatch_normal, 0.004)
		_shut_line(hatch_base + Vector3.BACK * 0.002, _hatch_point(hatch_base.x, 0.312) + Vector3.BACK * 0.002, Vector3.BACK, 0.004)
		_build_mirror(side)
		for segment in 24:
			var u0 := segment / 24.0
			var u1 := (segment + 1) / 24.0
			var a := _cabin_edge(u0, 0.0, side)
			var b := _cabin_edge(u1, 0.0, side)
			var normal_a := _beltline_normal(u0, side)
			var normal_b := _beltline_normal(u1, side)
			_smooth_quad([a, b, _side_point(b.z, _body_height(b.z), side), _side_point(a.z, _body_height(a.z), side)],
				[normal_a, normal_b, normal_b, normal_a], "paint", PAINT)
	for segment in 24:
		var u := segment / 12.0 - 1.0
		var v := (segment + 1) / 12.0 - 1.0
		var a := _hood_point(FRONT_GLASS_BOTTOM.z, u)
		var b := _hood_point(FRONT_GLASS_BOTTOM.z, v)
		var lip := FRONT_GLASS_BOTTOM
		_quad(a, b, Vector3(lip.x * v, lip.y, lip.z), Vector3(lip.x * u, lip.y, lip.z), "paint", PAINT, Vector3.UP)
	_window(_end_window(FRONT_GLASS_BOTTOM, FRONT_GLASS_TOP),
		[Vector2(0.049, 0.047), Vector2(0.044, 0.927), Vector2(0.956, 0.927), Vector2(0.951, 0.047)], Vector3.FORWARD, 0.063, 0.0)
	_window(_end_window(HATCH_GLASS_BOTTOM, HATCH_GLASS_TOP),
		[Vector2(0.081, 0.091), Vector2(0.058, 0.908), Vector2(0.942, 0.908), Vector2(0.919, 0.091)], Vector3.BACK, 0.084)
	for column in ROOF_COLUMNS.size() - 1:
		for row in 10:
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			for corner: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]:
				var u: float = ROOF_COLUMNS[column + int(corner.x)]
				var v := (row + corner.y) / 10.0
				points.append(_roof_point(u, v))
				var across := _roof_point(u + 0.001, v) - _roof_point(u - 0.001, v)
				var along := _roof_point(u, v + 0.001) - _roof_point(u, v - 0.001)
				normals.append(along.cross(across).normalized())
			_smooth_quad(points, normals, "paint", PAINT)
	for front: bool in [true, false]:
		var edge := FRONT_GLASS_TOP if front else HATCH_GLASS_TOP
		var t := 0.0 if front else 1.0
		for column in ROOF_COLUMNS.size() - 1:
			var u0: float = ROOF_COLUMNS[column]
			var u1: float = ROOF_COLUMNS[column + 1]
			_quad(Vector3(u0 * edge.x, edge.y, edge.z), Vector3(u1 * edge.x, edge.y, edge.z),
				_roof_point(u1, t), _roof_point(u0, t), "paint", PAINT, Vector3.FORWARD if front else Vector3.BACK)
			if not front:
				var inset := Vector3(0, -0.010, -0.005)
				var a := Vector3(u0 * edge.x, edge.y, edge.z) + inset
				var b := Vector3(u1 * edge.x, edge.y, edge.z) + inset
				_quad(a, b, _roof_point(u1, t) + Vector3(-0.010 * u1, -0.018, 0),
					_roof_point(u0, t) + Vector3(-0.010 * u0, -0.018, 0), "headlining", Color("b6b5ab"), Vector3.FORWARD)


func _roof_point(u: float, v: float) -> Vector3:
	var edge := FRONT_GLASS_TOP.lerp(HATCH_GLASS_TOP, v)
	edge.x *= u
	var crown := (1.0 - u * u) * (0.014 + 0.014 * sin(PI * v))
	# The last 27 mm of the crown roll over towards the gutter.
	var roll := maxf(0.0, (absf(u) - 0.955) / 0.045)
	edge.y += crown + 0.012 * (1.0 - roll * roll)
	return edge


func _roof_gutter(side: float) -> void:
	var profile := PackedVector2Array([Vector2(0, -0.004), Vector2(0.006, -0.003),
		Vector2(0.010, 0.001), Vector2(0.010, 0.005), Vector2(0.007, 0.006), Vector2(0.004, 0.002)])
	for segment in 12:
		var rings: Array[PackedVector3Array] = []
		for column in 2:
			var t := (segment + column) / 12.0
			var foot := _cabin_edge(t, 1.0, side)
			var taper := 0.18 + 0.82 * smoothstep(0.0, 0.09, minf(t, 1.0 - t))
			var ring := PackedVector3Array()
			for p in profile:
				ring.append(foot + Vector3(side * p.x, p.y, 0) * taper)
			rings.append(ring)
		for row in profile.size() - 1:
			var section := profile[row + 1] - profile[row]
			_quad(rings[0][row], rings[1][row], rings[1][row + 1], rings[0][row + 1],
				"paint", PAINT, Vector3(side * section.y, -section.x, 0))


func _cabin_edge(u: float, v: float, side: float) -> Vector3:
	var lower := FRONT_GLASS_BOTTOM.lerp(HATCH_GLASS_BOTTOM, u)
	var upper := FRONT_GLASS_TOP.lerp(HATCH_GLASS_TOP, u)
	return lower.lerp(upper, v) * Vector3(side, 1, 1)


func _beltline_normal(u: float, side: float) -> Vector3:
	var upper := _cabin_edge(u, 0.0, side)
	var lower := _side_point(upper.z, _body_height(upper.z), side)
	var before := _cabin_edge(u - 0.002, 0.0, side)
	var after := _cabin_edge(u + 0.002, 0.0, side)
	return ((after - before).cross(lower - upper) * side).normalized()


func _end_window(lower: Vector3, upper: Vector3) -> Array[Vector3]:
	var left := Vector3(-1, 1, 1)
	return [lower * left, upper * left, upper, lower]


func _panel_point(points: Array[Vector3], u: float, v: float) -> Vector3:
	return points[0].lerp(points[3], u).lerp(points[1].lerp(points[2], u), v)


func _window(perimeter: Array[Vector3], opening_uv: Array[Vector2], outward: Vector3, rounding: float, bead_height := 0.0035) -> void:
	var opening: Array[Vector3] = []
	for uv in opening_uv:
		opening.append(_panel_point(perimeter, uv.x, uv.y))
	var pane_normal := (perimeter[1] - perimeter[0]).cross(perimeter[3] - perimeter[0]).normalized()
	if pane_normal.dot(outward) < 0.0:
		pane_normal = -pane_normal
	# A flush windshield bead keeps its two colored bands visible from the
	# outside and lets the driver look through the full opening.
	var bead_lift := pane_normal * bead_height * 1.28
	var pane_lift := pane_normal * (minf(0.001, bead_height) - 0.0045)
	var bead := _inset_opening(opening, pane_normal, 0.004)
	var glass := _inset_opening(opening, pane_normal, 0.013 if outward == Vector3.BACK else 0.010)
	var bow := 0.008 if absf(outward.z) > 0.5 else 0.005
	var corners := PackedVector2Array([Vector2.ZERO, Vector2.DOWN, Vector2.ONE, Vector2.RIGHT])
	var boundary := PackedVector2Array()
	for index in 4:
		var previous := corners[index].lerp(corners[(index + 3) % 4], rounding)
		var next := corners[index].lerp(corners[(index + 1) % 4], rounding)
		for sample in 5:
			var t := sample / 4.0
			boundary.append(previous.lerp(corners[index], t).lerp(corners[index].lerp(next, t), t))
	for index in boundary.size():
		var next := (index + 1) % boundary.size()
		var uv := boundary[index]
		var uv_next := boundary[next]
		var a := _panel_point(opening, uv.x, uv.y)
		var b := _panel_point(opening, uv_next.x, uv_next.y)
		var bead_a := _panel_point(bead, uv.x, uv.y) + bead_lift
		var bead_b := _panel_point(bead, uv_next.x, uv_next.y) + bead_lift
		var inner_a := _glass_point(glass, uv, pane_normal, bow) + pane_lift
		var inner_b := _glass_point(glass, uv_next, pane_normal, bow) + pane_lift
		var outer_a := perimeter[index / 5].lerp(a, 0.76) + pane_normal * 0.0015
		var outer_b := perimeter[next / 5].lerp(b, 0.76) + pane_normal * 0.0015
		_triangle(perimeter[index / 5], outer_a, outer_b, "paint", PAINT, outward)
		if index % 5 == 4:
			_triangle(perimeter[index / 5], outer_b, perimeter[next / 5], "paint", PAINT, outward)
		_quad(outer_a, outer_b, b, a, "paint", PAINT, outward)
		if outward != Vector3.FORWARD:
			# The cabin sees the inside lip of the side windows and liftgate.
			var lining := -pane_normal * 0.011
			var pillar_a := perimeter[index / 5] + lining
			var pillar_b := perimeter[next / 5] + lining
			if outward == Vector3.BACK:
				_liftgate_reveal(pillar_a, pillar_b, a + lining, b + lining, -pane_normal)
			else:
				_triangle(pillar_a, a + lining, b + lining, "dark", Color("575952"), -pane_normal)
				if index % 5 == 4:
					_triangle(pillar_a, b + lining, pillar_b, "dark", Color("575952"), -pane_normal)
			_quad(a + lining, b + lining, inner_b - pane_normal * 0.003, inner_a - pane_normal * 0.003,
				"dark", Color("323632"), -pane_normal)
		# Follow the inclined pane to keep the raised lip facing outward at
		# the rounded corners.
		_quad(a, b, bead_b, bead_a, "dark", Color("515551"), pane_normal)
		var crown_a := bead_a.lerp(inner_a, 0.26) + pane_normal * 0.002
		var crown_b := bead_b.lerp(inner_b, 0.26) + pane_normal * 0.002
		_quad(bead_a, bead_b, crown_b, crown_a, "rub_strip", Color("545856"), pane_normal)
		_quad(crown_a, crown_b, inner_b, inner_a, "dark", SEAL, pane_normal)
		_pane_sector(glass, uv, uv_next, pane_normal, pane_lift, bow)


# Offset the glazing channel perpendicular to each edge so the gasket keeps
# its width along the long window sill and around the pointed quarter light.
func _inset_opening(opening: Array[Vector3], normal: Vector3, width: float) -> Array[Vector3]:
	var inset: Array[Vector3] = []
	var center := _panel_point(opening, 0.5, 0.5)
	for index in 4:
		var p := opening[index]
		var before := normal.cross(p - opening[(index + 3) % 4]).normalized()
		var after := normal.cross(opening[(index + 1) % 4] - p).normalized()
		var bisector := (before + after).normalized()
		if bisector.dot(center - p) < 0.0:
			bisector = -bisector
		inset.append(p + bisector * width / maxf(absf(bisector.dot(after)), 0.10))
	return inset


# The inner liftgate pressing rolls away from the roof flange, then steps
# back around the rubber glazing channel. This relief also catches skylight
# in the rear-view mirror when the two frames overlap.
func _liftgate_reveal(outer_a: Vector3, outer_b: Vector3, inner_a: Vector3, inner_b: Vector3, normal: Vector3) -> void:
	var a := outer_a
	var b := outer_b
	for section: Vector2 in [Vector2(0.06, 0.0008), Vector2(0.12, 0.005), Vector2(0.21, 0.009),
			Vector2(0.31, 0.010), Vector2(0.70, 0.009), Vector2(0.78, 0.007),
			Vector2(0.83, 0.002), Vector2(0.89, 0), Vector2(1, 0)]:
		var next_a := outer_a.lerp(inner_a, section.x) + normal * section.y
		var next_b := outer_b.lerp(inner_b, section.x) + normal * section.y
		_quad(a, b, next_b, next_a, "door_card", Color("a9aaa4"), normal)
		a = next_a
		b = next_b


func _glass_point(glass: Array[Vector3], uv: Vector2, normal: Vector3, bow: float) -> Vector3:
	var p := uv * 2.0 - Vector2.ONE
	return _panel_point(glass, uv.x, uv.y) + normal * bow * (1.0 - p.x * p.x) * (1.0 - p.y * p.y)


func _pane_sector(glass: Array[Vector3], a: Vector2, b: Vector2, normal: Vector3, lift: Vector3, bow: float) -> void:
	# All sectors sample one continuous sheet. A radial normal per triangle
	# would fold a straight reflected curb where two sectors meet.
	var spans := ceili(a.distance_to(b) * 8.0)
	for segment in spans:
		for ring in 4:
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var edge := a.lerp(b, float(segment + corner.y) / spans)
				var uv := Vector2(0.5, 0.5).lerp(edge, (ring + corner.x) / 4.0)
				points.append(_glass_point(glass, uv, normal, bow) + lift)
				var p := uv * 2.0 - Vector2.ONE
				var du := (glass[3] - glass[0]).lerp(glass[2] - glass[1], uv.y) - normal * 4.0 * bow * p.x * (1.0 - p.y * p.y)
				var dv := (glass[1] - glass[0]).lerp(glass[2] - glass[3], uv.x) - normal * 4.0 * bow * p.y * (1.0 - p.x * p.x)
				var n := du.cross(dv).normalized()
				normals.append(n if n.dot(normal) > 0.0 else -n)
			_smooth_quad(points, normals, "glass", Color.WHITE)


func _build_mirror(side: float) -> void:
	# The triangular sail sits against the door. The housing pivots on a short stalk.
	var sail := PackedVector3Array([Vector3(side * 0.731, 0.443, -0.652),
		Vector3(side * 0.722, 0.527, -0.556), Vector3(side * 0.739, 0.448, -0.506)])
	var outward := Vector3.RIGHT * side
	var edge := outward * 0.009
	_triangle(sail[0] + edge, sail[1] + edge, sail[2] + edge, "bumper", Color("4c4e4c"), outward)
	# Inside, a triangular snap-on cover conceals the fasteners. Fold its
	# edges into the quarter-light seal and let its domed face pick up light.
	var rounded := PackedVector3Array()
	for i in 3:
		var tip := sail[i] - outward * 0.015
		var before := tip.lerp(sail[(i + 2) % 3] - outward * 0.015, 0.057)
		var after := tip.lerp(sail[(i + 1) % 3] - outward * 0.015, 0.057)
		for k in 5:
			var t := k / 4.0
			rounded.append(before.lerp(tip, t).lerp(tip.lerp(after, t), t))
	var center := (sail[0] + sail[1] + sail[2]) / 3.0 - outward * 0.015
	for i in rounded.size():
		var a := rounded[i]
		var b := rounded[(i + 1) % rounded.size()]
		var inner_a := a.lerp(center, 0.095) - outward * 0.004
		var inner_b := b.lerp(center, 0.095) - outward * 0.004
		_quad(a + outward * 0.016, b + outward * 0.016, b, a, "cabin_abs", Color("575954"), (a + b) * 0.5 - center)
		_quad(a, b, inner_b, inner_a, "cabin_abs", Color("757972"), -outward)
		_triangle(inner_a, inner_b, center - outward * 0.007, "cabin_abs", Color("777a73"), -outward)
	for i in 3:
		var j := (i + 1) % 3
		_quad(sail[i], sail[j], sail[j] + edge, sail[i] + edge, "dark", SEAL, sail[i] - sail[3 - i - j])
	_tube(Vector3(side * 0.740, 0.469, -0.563), Vector3(side * 0.806, 0.478, -0.547),
		0.023, 0.021, "rub_strip", Color("424441"), 12)
	# Width, height, corner radius and depth, from the windward nose to the glass lip.
	var sections: Array[Vector4] = [Vector4(0.052, 0.030, 0.014, -0.603),
		Vector4(0.106, 0.065, 0.025, -0.596), Vector4(0.157, 0.091, 0.030, -0.576),
		Vector4(0.179, 0.106, 0.026, -0.552), Vector4(0.185, 0.108, 0.023, -0.521),
		Vector4(0.182, 0.106, 0.019, -0.490), Vector4(0.177, 0.100, 0.017, -0.477),
		Vector4(0.169, 0.093, 0.015, -0.473)]
	var rings: Array[PackedVector3Array] = []
	for section in sections:
		var crown := 1.0 - smoothstep(-0.602, -0.553, section.w)
		var frame := Transform3D(Basis.IDENTITY, Vector3(side * (0.847 - 0.013 * crown), 0.490 - 0.006 * crown, 0))
		var ring := _control_loop(frame, Vector2(section.x, section.y), section.z, section.w)
		for i in ring.size():
			var tip := (ring[i].x - frame.origin.x) * side / (0.5 * section.x)
			ring[i].z += (0.005 * tip + 0.003 * (ring[i].y - frame.origin.y) / (0.5 * section.y)) * crown
		rings.append(ring)
	var normals: Array[PackedVector3Array] = []
	for k in rings.size():
		var ring := rings[k]
		var strip := PackedVector3Array()
		for i in ring.size():
			var arc := (ring[i] - ring[posmod(i - 1, ring.size())]).normalized() + (ring[(i + 1) % ring.size()] - ring[i]).normalized()
			var axial := rings[mini(rings.size() - 1, k + 1)][i] - rings[maxi(0, k - 1)][i]
			strip.append(arc.cross(axial).normalized())
		normals.append(strip)
	for k in rings.size() - 1:
		for i in rings[k].size():
			var j := (i + 1) % rings[k].size()
			_smooth_quad([rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]],
				[normals[k][i], normals[k][j], normals[k + 1][j], normals[k + 1][i]], "bumper", Color("555854"))
	var nose := Vector3(side * 0.834, 0.484, -0.605)
	for i in rings[0].size():
		_triangle(nose, rings[0][i], rings[0][(i + 1) % rings[0].size()], "bumper", Color("555854"), Vector3.FORWARD)
	var glass_frame := Transform3D(Basis.IDENTITY, Vector3(side * 0.847, 0.490, 0))
	var channel := _control_loop(glass_frame, Vector2(0.146, 0.078), 0.009, -0.4742)
	var glass := _control_loop(glass_frame, Vector2(0.137, 0.070), 0.007, -0.4766)
	_control_band(rings[-1], channel, "rub_strip", Color("3a3d3b"))
	_control_band(channel, glass, "dark", SEAL)
	_control_cap(glass_frame, glass, -0.4766, "chrome", Color("959f9e"))


func _build_ends() -> void:
	for end: float in [-1, 1]:
		_build_fascia(end)
		_build_bumper(end)
		_license_plate(end)
	var front := Vector3.FORWARD
	_radiator_grille()
	for side: float in [-1, 1]:
		_headlamp(side)
		_optic(side, 0.707, 0.802, 0.129, 0.294, -1, 0.018, "dark", Color("4b3b2e"))
		_front_indicator(side)
		_rear_lamp(side)
	var front_badge := _fascia_point(Vector2(0, 0.209), -1, 0.021)
	_vw_badge(front_badge, 0.052, front)
	_vw_badge(_hatch_point(-0.605, 0.402) + Vector3.BACK * 0.006, 0.048, Vector3(0, 0.32, 1).normalized())
	_hatch_badge()
	var lock := _hatch_point(0, 0.390) + Vector3.BACK * 0.004
	_round_face(lock, 0.014, Vector3.BACK, "chrome", CHROME, 16)
	_round_face(lock + Vector3.BACK * 0.002, 0.009, Vector3.BACK, "dark", DARK, 12)
	for x in [-0.115, 0.115]:
		_rounded_box(Vector3(x, 0.271, 1.826), Vector3(0.066, 0.018, 0.024), 0.007, "dark", Color("302f2b"))
		_box(Vector3(x, 0.265, 1.843), Vector3(0.043, 0.007, 0.003), "lens", Color("b9ae91"))
	_exhaust(Vector3(-0.529, -0.240, 1.799))


func _radiator_grille() -> void:
	# Air and light pass between the louvers. The radiator sits 52 mm behind them.
	var opening := Rect2(-0.400, 0.135, 0.800, 0.157)
	var front := Vector3.FORWARD
	var rear := 0.050
	var low := opening.position.y
	var high := opening.end.y
	var width := opening.size.x * 0.5
	var z := _fascia_point(Vector2(0, low), -1).z
	_quad(Vector3(-width, low, z + rear), Vector3(width, low, z + rear), Vector3(width, high, z + rear),
		Vector3(-width, high, z + rear), "dark", Color("222421"), front)
	for side: float in [-1, 1]:
		_quad(Vector3(side * width, low, z - 0.003), Vector3(side * width, high, z - 0.003),
			Vector3(side * width, high, z + rear), Vector3(side * width, low, z + rear), "bumper", Color("3b3c39"), Vector3.LEFT * side)
	for y: float in [low, high]:
		_quad(Vector3(-width, y, z - 0.004), Vector3(width, y, z - 0.004), Vector3(width, y, z + rear),
			Vector3(-width, y, z + rear), "bumper", Color("454743"), Vector3.UP if y == low else Vector3.DOWN)
	for column in range(-15, 16):
		_box(Vector3(column * 0.025, (low + high) * 0.5, z + rear - 0.003), Vector3(0.0025, high - low, 0.004),
			"dark", Color("40433f"))
	for x: float in [-0.306, -0.154, 0.0, 0.154, 0.306]:
		_box(Vector3(x, (high + low) * 0.5, z + 0.014), Vector3(0.008, high - low, 0.022), "bumper", Color("464844"))
	for row in 6:
		var y := lerpf(low + 0.0005, high - 0.003, row / 5.0)
		# Drafted blade profile with a little crown across the nose of the car.
		var profile: Array[Vector2] = [Vector2(0.006, -0.014), Vector2(0.003, 0.008),
			Vector2(0.001, 0.016), Vector2(-0.003, 0.017), Vector2(-0.005, 0.013), Vector2(-0.003, -0.012)]
		for col in 10:
			var x0 := lerpf(-0.410, 0.410, col / 10.0)
			var x1 := lerpf(-0.410, 0.410, (col + 1) / 10.0)
			for k in profile.size() - 1:
				var t := profile[k]
				var b := profile[k + 1]
				var n := Vector3(0, b.y - t.y, b.x - t.x).normalized()
				var left_crown := 0.004 * (1.0 - pow(x0 / 0.410, 2))
				var right_crown := 0.004 * (1.0 - pow(x1 / 0.410, 2))
				_quad(_fascia_point(Vector2(x0, y + t.x), -1, t.y + left_crown),
					_fascia_point(Vector2(x1, y + t.x), -1, t.y + right_crown),
					_fascia_point(Vector2(x1, y + b.x), -1, b.y + right_crown),
					_fascia_point(Vector2(x0, y + b.x), -1, b.y + left_crown),
					"bumper", Color("686b64") if k < 3 else Color("464844"), n)


func _build_fascia(end: float) -> void:
	var front := end < 0
	var rows := PackedFloat32Array([0.044, 0.095, 0.135, 0.292, 0.298]) if front else PackedFloat32Array([0.001, 0.067, 0.077, 0.100, 0.188, 0.259, 0.287, 0.294])
	for segment in 40:
		var x0 := -0.800 + 1.600 * segment / 40.0
		var x1 := -0.800 + 1.600 * (segment + 1) / 40.0
		for row in range(rows.size() - 1):
			if front and row == 2 and absf((x0 + x1) * 0.5) < 0.720:
				continue
			var a := _fascia_point(Vector2(x0, rows[row]), end)
			var b := _fascia_point(Vector2(x1, rows[row]), end)
			var c := _fascia_point(Vector2(x1, rows[row + 1]), end)
			var d := _fascia_point(Vector2(x0, rows[row + 1]), end)
			_quad(a, b, c, d, "paint", PAINT, Vector3.BACK * end)
		if front:
			# The fold turns from the face above the lamps onto the bonnet.
			for k in 5:
				var points: Array[Vector3] = []
				var normals: Array[Vector3] = []
				for c: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
					var x := x0 if c.x == 0 else x1
					var t := (k+c.y)/5.0
					var dx := _bonnet_nose(minf(0.8,x+0.001),t) - _bonnet_nose(maxf(-0.8,x-0.001),t)
					var dy := _bonnet_nose(x,minf(1,t+0.001)) - _bonnet_nose(x,maxf(0,t-0.001))
					points.append(_bonnet_nose(x,t))
					normals.append(_hood_normal(FRONT_WING_END,x/0.8) if t == 1.0 else dy.cross(dx).normalized())
				_smooth_quad(points,normals,"paint",PAINT)
		else:
			var a := _fascia_point(Vector2(x0, 0.294), end)
			var b := _fascia_point(Vector2(x1, 0.294), end)
			var c := _hatch_point(x1 * 0.745 / 0.800, 0.306)
			var d := _hatch_point(x0 * 0.745 / 0.800, 0.306)
			_quad(a, b, c, d, "paint", PAINT, Vector3.BACK)
			_stamped_hatch_section(x0, x1)
			_shut_line(a + Vector3.BACK * 0.0025, b + Vector3.BACK * 0.0025, Vector3.BACK, 0.0035)
	for side: float in [-1, 1]:
		if not front:
			var lower := _hatch_point(side * 0.745, 0.306)
			var upper := _hatch_point(side * 0.742, 0.470)
			_quad(lower, upper, _side_point(REAR_WING_END, _body_height(REAR_WING_END), side),
				_fascia_point(Vector2(side * 0.800, 0.294), end), "paint", PAINT, Vector3.RIGHT * side)
			_line(lower + Vector3.BACK * 0.002, upper + Vector3.BACK * 0.002, 0.005, "dark", Color("59534d"))


func _bonnet_nose(x: float, t: float) -> Vector3:
	var root := _fascia_point(Vector2(x, 0.298), -1)
	var top := _hood_point(FRONT_WING_END, x / 0.800)
	var rise := top.y - root.y
	var first := root.lerp(top, 0.07)
	first.y = root.y + rise * 0.77
	var last := root.lerp(top, 0.42)
	last.y = top.y - 0.001
	return root.bezier_interpolate(first, last, top, t)


func _fascia_point(point: Vector2, end: float, offset := 0.0) -> Vector3:
	var corner := smoothstep(0.610, 0.800, absf(point.x))
	var flat := 1.904 if end < 0 else 1.832
	var wing := FRONT_WING_END if end < 0 else REAR_WING_END
	var width := _side_width(wing, point.y)
	var x := lerpf(point.x, point.x * width / 0.800, smoothstep(0.40, 0.800, absf(point.x)))
	var z := lerpf(flat * end, wing, corner) + offset * end * (1.0 - corner * 0.72)
	if end > 0:
		var recess := (1.0 - smoothstep(0.218, 0.277, absf(point.x))) * smoothstep(0.077, 0.100, point.y)
		z -= 0.031 * recess * (1.0 - smoothstep(0.251, 0.287, point.y))
	return Vector3(x + signf(x) * offset * corner * 0.65, point.y, z)


func _hatch_point(x: float, y: float) -> Vector3:
	var height := inverse_lerp(0.306, 0.470, y)
	var depth := lerpf(1.832, HATCH_GLASS_BOTTOM.z, height) - 0.013 * pow(absf(x) / 0.745, 4) * (1.0 - height)
	var crown := 1.0 - pow(clampf(absf(x) / 0.745, 0.0, 1.0), 2.5)
	var taper := smoothstep(0.306, 0.340, y) * (1.0 - smoothstep(0.435, 0.470, y))
	depth += crown * taper * (0.005 + 0.0018 * exp(-pow((y - 0.429) / 0.015, 2.0)))
	return Vector3(x, y, depth)


func _stamped_hatch_section(x0: float, x1: float) -> void:
	var rows := PackedFloat32Array([0.306, 0.319, 0.337, 0.383, 0.420, 0.432, 0.447, 0.470])
	for row in rows.size() - 1:
		var points: Array[Vector3] = []
		var normals: Array[Vector3] = []
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var y := rows[row + corner.y]
			var width := lerpf(0.745, HATCH_GLASS_BOTTOM.x, inverse_lerp(0.306, 0.470, y))
			var x := (x0 if corner.x == 0 else x1) * width / 0.800
			var horizontal := _hatch_point(x + 0.001, y) - _hatch_point(x - 0.001, y)
			var vertical := _hatch_point(x, y + 0.001) - _hatch_point(x, y - 0.001)
			points.append(_hatch_point(x, y))
			normals.append(horizontal.cross(vertical).normalized())
		_smooth_quad(points, normals, "paint", PAINT)


func _build_bumper(end: float) -> void:
	# Cross sections follow one molded bumper from the axle back around the nose.
	var front := end < 0
	var z := absf(FRONT_END if front else REAR_END)
	var outline: Array[Vector2] = [Vector2(0, z), Vector2(0.211, z - 0.002), Vector2(0.590, z - 0.014),
		Vector2(0.650, z - 0.022), Vector2(0.698, z - 0.033), Vector2(0.731, z - 0.048),
		Vector2(0.753, z - 0.062), Vector2(0.769, z - 0.080), Vector2(0.781, z - 0.105),
		Vector2(0.790, z - 0.173), Vector2(0.790, z - 0.316)]
	var upper := 0.060 if front else 0.036
	var profiles: Array[Vector2] = [Vector2(upper + 0.006, 0.046), Vector2(upper + 0.003, 0.019), Vector2(upper - 0.010, 0.006),
		Vector2(upper - 0.031, 0), Vector2(-0.041, 0.003), Vector2(-0.048, 0.011), Vector2(-0.053, 0.005),
		Vector2(-0.131, 0.015), Vector2(-0.168, 0.035), Vector2(-0.200, 0.078), Vector2(-0.209, 0.115)]
	var shades: Array[Color] = [Color("73736e"), BUMPER, BUMPER, BUMPER, Color("4d4d4a"), Color("52524f"), BUMPER,
		Color("5b5a56"), Color("50504c"), Color("484844")]
	if not front:
		# The rear cover has a broad tread above the rub face, two narrow
		# mould lines and a skirt that turns under the car.
		outline.insert(outline.size() - 1, Vector2(0.790, z - 0.218))
		outline.insert(outline.size() - 1, Vector2(0.790, z - 0.268))
		outline.append(Vector2(0.792, z - 0.397))
		profiles = [Vector2(0.044, 0.089), Vector2(0.046, 0.043), Vector2(0.045, 0.024),
			Vector2(0.042, 0.014), Vector2(0.036, 0.005), Vector2(0.030, 0.001),
			Vector2(0.024, 0.001), Vector2(0.021, 0.005), Vector2(0.017, 0.005),
			Vector2(0.014, 0.001), Vector2(-0.009, 0), Vector2(-0.057, 0.002),
			Vector2(-0.084, 0.006), Vector2(-0.090, 0.011), Vector2(-0.094, 0.016),
			Vector2(-0.098, 0.011), Vector2(-0.111, 0.017), Vector2(-0.139, 0.032),
			Vector2(-0.164, 0.057), Vector2(-0.180, 0.079), Vector2(-0.185, 0.106)]
		shades.resize(profiles.size() - 1)
		shades.fill(Color("5d605e"))
		for row in range(15, shades.size()):
			shades[row] = shades[row].darkened(0.055 * (row - 14))
		for groove: int in [6, 7, 13, 14]:
			shades[groove] = Color("464844")
	for side: float in [-1, 1]:
		for row in range(profiles.size() - 1):
			for column in range(outline.size() - 1):
				var a := _bumper_point(outline[column], profiles[row], end, side)
				var b := _bumper_point(outline[column + 1], profiles[row], end, side)
				var c := _bumper_point(outline[column + 1], profiles[row + 1], end, side)
				var d := _bumper_point(outline[column], profiles[row + 1], end, side)
				if front and row == 6 and column == 1:
					_bumper_inlet(a,b,c,d)
					continue
				var normal_a := _bumper_normal(outline, profiles[row], profiles[row + 1], column, end, side)
				var normal_b := _bumper_normal(outline, profiles[row], profiles[row + 1], column + 1, end, side)
				var normals: Array[Vector3] = [normal_a, normal_b, normal_b, normal_a]
				if not front:
					# The generous mould radii share normals across profile rows.
					for j in 4:
						var step := -1 if j < 2 else 1
						var adjacent := clampi(row + step, 0, profiles.size() - 2)
						var col := column + (1 if j in [1, 2] else 0)
						var neighbor := _bumper_normal(outline, profiles[adjacent], profiles[adjacent + 1], col, end, side)
						if normals[j].dot(neighbor) > 0.60:
							normals[j] = (normals[j] + neighbor).normalized()
				_smooth_quad([a, b, c, d], normals, "bumper", shades[row])
			var outer_a := _bumper_point(outline[-1], profiles[row], end, side)
			var outer_b := _bumper_point(outline[-1], profiles[row + 1], end, side)
			var inward := Vector3(-side * (0.055 if front else 0.022), 0, 0)
			_quad(outer_a, outer_b, outer_b + inward, outer_a + inward, "bumper", BUMPER, Vector3.FORWARD * end)


func _bumper_inlet(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var outer := PackedVector3Array([a, b, c, d])
	var inner := PackedVector3Array([a.lerp(d, 0.18).lerp(b.lerp(c, 0.18), 0.014), b.lerp(c, 0.18).lerp(a.lerp(d, 0.18), 0.014),
		c.lerp(d, 0.047), d.lerp(c, 0.02)])
	var inset := Vector3.BACK * 0.031
	for i in 4:
		var j := (i + 1) % 4
		_quad(outer[i], outer[j], inner[j], inner[i], "bumper", BUMPER, Vector3.FORWARD)
		var center := (a + b + c + d) * 0.25
		_quad(inner[i], inner[j], inner[j] + inset, inner[i] + inset, "bumper", Color("454640"), center - inner[i])
	_quad(inner[0] + inset, inner[1] + inset, inner[2] + inset, inner[3] + inset, "dark", Color("242522"), Vector3.FORWARD)
	for row in 2:
		var t := (row + 1) / 3.0
		var left := inner[0].lerp(inner[3], t)
		var right := inner[1].lerp(inner[2], t)
		var back := Vector3(0, 0.004, 0.017)
		var lip := Vector3(0, -0.004, 0.0008)
		_quad(left, right, right + back, left + back, "bumper", Color("5e6059"), Vector3.UP)
		_quad(left, right, right + lip, left + lip, "bumper", Color("4a4c47"), Vector3.FORWARD)


func _bumper_point(station: Vector2, profile: Vector2, end: float, side: float) -> Vector3:
	var from_face := absf(FRONT_END if end < 0 else REAR_END) - station.y
	var corner := smoothstep(0.014, 0.173, from_face)
	var y := profile.x + 0.055 * smoothstep(0.105, 0.316, from_face) * smoothstep(0.0, 0.22, -profile.x)
	if end > 0:
		# Below the rub face the side return wraps the low rear quarter
		# all the way to its pinch weld at the wheel opening.
		y -= 0.110 * smoothstep(0.125, 0.295, from_face) * smoothstep(0.078, 0.185, -profile.x)
	var point := Vector3(side * (station.x - profile.y * corner * 0.38), y, end * (station.y - profile.y * (1.0 - corner * 0.7)))
	if end > 0 and from_face > 0.105:
		# The end follows the rolled wheel opening at each height.
		var reach := smoothstep(0.135, 0.397, from_face)
		var rise := clampf((y - WHEEL_Y) / _arch_top(REAR_AXLE), 0.0, 1.0)
		var toe := ARCH_FOOT_RUN * clampf(inverse_lerp(WHEEL_Y, SILL_Y, y), 0.0, 1.0)
		var arch := REAR_AXLE + _arch_width(REAR_AXLE) * sqrt(1.0 - rise * rise) + toe
		point.z = lerpf(point.z, arch, reach)
		var skin := _side_width(point.z, y) + 0.006
		point.x = side * lerpf(absf(point.x), skin, reach)
		var wrap := smoothstep(0.135, 0.216, from_face)
		point.x = side * lerpf(absf(point.x), maxf(absf(point.x), skin), wrap)
	return point


func _bumper_normal(outline: Array[Vector2], top: Vector2, bottom: Vector2, column: int, end: float, side: float) -> Vector3:
	var previous := maxi(0, column - 1)
	var next := mini(outline.size() - 1, column + 1)
	var middle := (top + bottom) * 0.5
	var tangent := _bumper_point(outline[next], middle, end, side) - _bumper_point(outline[previous], middle, end, side)
	if column == 0:
		tangent = Vector3.RIGHT * side
	var down := _bumper_point(outline[column], bottom, end, side) - _bumper_point(outline[column], top, end, side)
	return (down.cross(tangent) * side * end).normalized()


func _rear_lamp(side: float) -> void:
	_optic(side, 0.305, 0.801, 0.073, 0.289, 1, 0.010, "dark", Color("292221"))
	var amber := "turn_lamp"
	_rear_lens_cell(side, Vector2(0.314, 0.190), Vector2(0.420, 0.281), "reverse_lamp", Color("c2c8c6"))
	_rear_lens_cell(side, Vector2(0.423, 0.190), Vector2(0.676, 0.281), amber, Color("c47626"))
	_rear_lens_cell(side, Vector2(0.679, 0.190), Vector2(0.803, 0.281), amber, Color("b76519"))
	var red: Array[Color] = [Color("8e2221"), Color("a52422"), Color("7b201d")]
	var split := PackedFloat32Array([0.317, 0.438, 0.681, 0.801])
	for column in 3:
		_rear_lens_cell(side, Vector2(split[column] + 0.001, 0.080), Vector2(split[column + 1] - 0.002, 0.186),
			"reflex_lens" if column == 0 else "tail_lamp", red[column])
	_lamp_return(side, 1, 1.714, 0.073, 0.289, 0.013, "dark", Color("292221"))
	_lamp_return(side, 1, 1.721, 0.084, 0.185, 0.017, "tail_lamp", Color("81211f"))
	_lamp_return(side, 1, 1.721, 0.195, 0.281, 0.017, amber, Color("ad561b"))
	for y: float in [0.075, 0.188, 0.286]:
		var trim := Color("575049") if y > 0.28 else Color("38302c")
		var from := _fascia_point(Vector2(side * 0.309, y), 1, 0.016)
		for index in range(1, 14):
			var next := _fascia_point(Vector2(side * lerpf(0.309, 0.798, index / 13.0), y), 1, 0.016)
			_shut_line(from, next, Vector3.BACK, 0.0026, trim)
			from = next


func _rear_lens_cell(side: float, lo: Vector2, hi: Vector2, label: String, color: Color) -> void:
	# Each chamber has a brighter reflector behind the darker edges of its lens.
	var across := PackedFloat32Array([0.0, 0.06, 0.20, 0.37, 0.52, 0.70, 0.86, 0.95, 1.0])
	var vertical := PackedFloat32Array([0.0, 0.15, 0.42, 0.65, 0.9, 1.0])
	for column in range(across.size() - 1):
		for row in range(vertical.size() - 1):
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			var colors: Array[Color] = []
			var coordinates := PackedVector2Array()
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := across[column + corner.x]
				var v := vertical[row + corner.y]
				var x := side * lerpf(lo.x, hi.x, u)
				var y := lerpf(lo.y, hi.y, v)
				var face := sin(PI * u) * sin(PI * v)
				var chamfer := smoothstep(0.0, 0.09, minf(u, 1.0 - u)) * smoothstep(0.0, 0.16, minf(v, 1.0 - v))
				var depth := 0.018 + 0.007 * chamfer + 0.003 * face
				points.append(_fascia_point(Vector2(x, y), 1.0, depth))
				var tangent := _fascia_point(Vector2(x + 0.001, y), 1, depth) - _fascia_point(Vector2(x - 0.001, y), 1, depth)
				var up := _fascia_point(Vector2(x, y + 0.001), 1, depth) - _fascia_point(Vector2(x, y - 0.001), 1, depth)
				var bevel := Vector3(side * (u - 0.5), v - 0.5, 0.0) * (1.0 - chamfer) * 0.36
				normals.append((tangent.cross(up).normalized() + bevel).normalized())
				colors.append(color.lerp(Color.WHITE, 0.86) * (0.73 + 0.23 * chamfer + 0.10 * face))
				# The passive cell shows its small facets without a repeated bulb behind them.
				var sample_u := lerpf(0.012, 0.158, u) if label == "reflex_lens" else u
				if lo.x > 0.675:
					sample_u = lerpf(0.014, 0.46, u)
				coordinates.append(Vector2(sample_u, 1.0 - v))
			_smooth_quad(points, normals, label, color, colors, coordinates)


func _headlamp(side: float) -> void:
	# A rubber channel and a rolled metal bezel surround each pressed reflector bowl.
	var frame := Transform3D(Basis.IDENTITY, Vector3(0.557, 0.213, 0))
	var profiles: Array[Vector4] = [Vector4(0.306, 0.160, 0.012, 0.001),
		Vector4(0.302, 0.158, 0.011, 0.014), Vector4(0.292, 0.148, 0.010, 0.018),
		Vector4(0.284, 0.141, 0.012, 0.024), Vector4(0.271, 0.130, 0.014, 0.022)]
	var rim: Array[PackedVector3Array] = []
	for k in profiles.size():
		var section := profiles[k]
		var ring := _control_loop(frame, Vector2(section.x, section.y), section.z, 0)
		for i in ring.size():
			ring[i] = _fascia_point(Vector2(ring[i].x * side, ring[i].y), -1, section.w)
		rim.append(ring)
		if k == 0:
			continue
		var label := "dark" if k < 3 else "steel"
		var color := Color("454642") if k < 3 else Color("898e85")
		for i in ring.size():
			var j := (i + 1) % ring.size()
			_quad(rim[k - 1][i], rim[k - 1][j], ring[j], ring[i], label, color, Vector3.FORWARD)
	for column in 12:
		for row in 8:
			for cover: bool in [false, true]:
				var points: Array[Vector3] = []
				var normals: Array[Vector3] = []
				var uv := PackedVector2Array()
				for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var u := (column + c.x) / 12.0
					var v := (row + c.y) / 8.0
					points.append(_headlamp_point(side, u, v, cover))
					var dx := _headlamp_point(side, u + 0.0005, v, cover) - _headlamp_point(side, u - 0.0005, v, cover)
					var dy := _headlamp_point(side, u, v + 0.0005, cover) - _headlamp_point(side, u, v - 0.0005, cover)
					normals.append(dx.cross(dy).normalized() * -side)
					uv.append(Vector2(1.0 - u, 1.0 - v))
				_smooth_quad(points, normals, "optic_cover" if cover else "headlight_glass", Color.WHITE, [], uv)


func _headlamp_point(side: float, u: float, v: float, cover: bool) -> Vector3:
	var x := u * 2.0 - 1.0
	var y := v * 2.0 - 1.0
	var bowl := (1.0 - x * x) * (1.0 - y * y)
	var depth := (0.025 + 0.003 * bowl) if cover else (0.021 - 0.036 * bowl)
	var fillet := 0.005 * smoothstep(0.78, 1.0, absf(y))
	return _fascia_point(Vector2(side * (0.557 + x * (0.137 - fillet)), 0.213 + y * 0.066), -1, depth)


func _front_indicator(side: float) -> void:
	# One continuous molded lens follows the fender around the front corner.
	var amber := "turn_lamp"
	for column in 20:
		for row in 6:
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			var colors: Array[Color] = []
			var coordinates := PackedVector2Array()
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := (column + corner.x) / 20.0
				var v := (row + corner.y) / 6.0
				var tip := 0.011 * smoothstep(0.80, 1.0, u)
				var y := lerpf(0.136 + tip, 0.289 - tip, v)
				var depth := 0.026 + 0.002 * sin(PI * u) * sin(PI * v)
				if u <= 0.50:
					points.append(_fascia_point(Vector2(side * lerpf(0.712, 0.798, u * 2.0), y), -1, depth))
				else:
					points.append(_lamp_return_point(side, -1, -1.782, y, (u - 0.5) * 2.0, depth))
				normals.append(Vector3(side * smoothstep(0.18, 0.85, u), 0.16 * (v - 0.5), -1.0 + 0.90 * smoothstep(0.49, 0.9, u)).normalized())
				colors.append(Color.WHITE.lerp(Color("b3a392"), 0.27 * absf(u * 2.0 - 1.0) + 0.38 * absf(v * 2.0 - 1.0)))
				coordinates.append(Vector2(u, 1.0 - v))
			_smooth_quad(points, normals, amber, Color("d48425"), colors, coordinates)


func _lamp_return(side: float, end: float, z: float, low: float, high: float, depth: float, label: String, color: Color) -> void:
	# Follow the stamped side through the shoulder instead of spanning it with a flat lens.
	for row in 8:
		var y0 := lerpf(low, high, row / 8.0)
		var y1 := lerpf(low, high, (row + 1) / 8.0)
		for section in 5:
			var t0 := section / 5.0
			var t1 := (section + 1) / 5.0
			var points: Array[Vector3] = [_lamp_return_point(side, end, z, y0, t0, depth),
				_lamp_return_point(side, end, z, y0, t1, depth), _lamp_return_point(side, end, z, y1, t1, depth),
				_lamp_return_point(side, end, z, y1, t0, depth)]
			if label in LENS_MATERIALS:
				var normal := Vector3.RIGHT * side
				_smooth_quad(points, [normal, normal, normal, normal], label, color.lerp(Color.WHITE,0.83), [],
					PackedVector2Array([Vector2(t0, 1.0 - row / 8.0), Vector2(t1, 1.0 - row / 8.0),
						Vector2(t1, 1.0 - (row + 1) / 8.0), Vector2(t0, 1.0 - (row + 1) / 8.0)]))
				continue
			_quad(points[0], points[1], points[2], points[3], label, color, Vector3.RIGHT * side)


func _lamp_return_point(side: float, end: float, z: float, y: float, t: float, depth: float) -> Vector3:
	var corner := _fascia_point(Vector2(side * 0.798, y), end, depth)
	var along := lerpf(corner.z, z, t)
	var sidewall := _side_point(along, y, side) + Vector3.RIGHT * (depth * 1.03 * side)
	sidewall.x = lerpf(corner.x, sidewall.x, smoothstep(0.0, 0.28, t))
	return sidewall


func _optic(side: float, inner: float, outer: float, bottom: float, top: float, end: float, depth: float, label: String, color: Color) -> void:
	var x0 := minf(inner * side, outer * side)
	var x1 := maxf(inner * side, outer * side)
	_fascia_panel(Vector2(x0, bottom), Vector2(x1, top), end, depth, 0.010, label, color)


func _fascia_panel(lo: Vector2, hi: Vector2, end: float, depth: float, bevel: float, label: String, color: Color) -> void:
	var rise := minf(bevel, (hi.y - lo.y) * 0.37)
	var sections: Array[float] = [lo.x, lo.x + rise]
	for index in range(1, ceili((hi.x - lo.x) / 0.028)):
		var x := lerpf(lo.x, hi.x, index / float(ceili((hi.x - lo.x) / 0.028)))
		if x > lo.x + rise and x < hi.x - rise:
			sections.append(x)
	sections.append(hi.x - rise)
	sections.append(hi.x)
	var heights: Array[float] = [lo.y, lo.y + rise, hi.y - rise, hi.y]
	for column in range(sections.size() - 1):
		for row in 3:
			var face: Array[Vector3] = []
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var i := column + corner.x
				var j := row + corner.y
				var edge := j == 0 or j == 3 or i == 0 or i == sections.size() - 1
				var x := sections[i]
				if j == 0 or j == 3:
					x = clampf(x, lo.x + rise * 0.45, hi.x - rise * 0.45)
				face.append(_fascia_point(Vector2(x, heights[j]), end, depth - (rise * 0.55 if edge else 0.0)))
			_quad(face[0], face[1], face[2], face[3], label, color, Vector3.BACK * end)


func _license_plate(end: float) -> void:
	var front := end < 0
	var y := -0.082 if front else 0.176
	var z := FRONT_END - 0.002 if front else REAR_END - 0.047
	var direction := Vector3.BACK * end
	_rounded_box(Vector3(0, y, z), Vector3(0.410, 0.141, 0.013), 0.007, "dark", Color("414240"))
	_rounded_box(Vector3(0, y, z) + direction * 0.009, Vector3(0.391, 0.126, 0.007), 0.003, "lens", Color("b8b9b2"))
	var center := Vector3(0, y, z) + direction * 0.014
	_printed_face(center, Vector2(0.387, 0.123), "plate", end)
	for x: float in [-0.161, 0.161]:
		var screw := center + Vector3(x, 0.044, 0.002 * end)
		_round_face(screw, 0.0038, direction, "steel", Color("737771"), 10)
		_shut_line(screw + Vector3(-0.002, -0.001, 0.001*end), screw + Vector3(0.002, 0.001, 0.001*end),
			direction, 0.0008, DARK)


func _exhaust(tip: Vector3) -> void:
	var inlet := tip + Vector3(0.016, 0.045, -0.26)
	var bend := tip + Vector3(0.0, -0.004, -0.08)
	for segment in 20:
		var a := TAU * segment / 20.0
		var b := TAU * (segment + 1) / 20.0
		var radial_a := Vector3(cos(a), sin(a), 0)
		var radial_b := Vector3(cos(b), sin(b), 0)
		var normals: Array[Vector3] = [radial_a, radial_b, radial_b, radial_a]
		_smooth_quad([inlet + radial_a * 0.021, inlet + radial_b * 0.021,
			bend + radial_b * 0.021, bend + radial_a * 0.021], normals, "dark", Color("494740"))
		_smooth_quad([bend + radial_a * 0.021, bend + radial_b * 0.021,
			tip + radial_b * 0.024, tip + radial_a * 0.024], normals, "steel", Color("77756d"))
		_quad(tip + radial_a * 0.024, tip + radial_b * 0.024, tip + radial_b * 0.019, tip + radial_a * 0.019,
			"steel", Color("99978e"), Vector3.BACK)
	_round_face(tip - Vector3.BACK * 0.006, 0.020, Vector3.BACK, "dark", Color("181714"), 20)


func _vw_badge(center: Vector3, radius: float, outward: Vector3) -> void:
	var right := Vector3.RIGHT * signf(outward.z)
	var up := outward.cross(right).normalized()
	_round_face(center, radius, outward, "dark", Color("242427"), 32)
	for segment in 32:
		var a := TAU * segment / 32.0
		var b := TAU * (segment + 1) / 32.0
		var rim := center + outward * 0.003
		_line(rim + radius * (right * cos(a) + up * sin(a)), rim + radius * (right * cos(b) + up * sin(b)), radius * 0.067, "chrome", CHROME)
	for stroke in [[Vector2(-0.41, 0.65), Vector2(0, 0.05), Vector2(0.41, 0.65)],
			[Vector2(-0.70, 0.20), Vector2(-0.33, -0.65), Vector2(0, -0.13), Vector2(0.33, -0.65), Vector2(0.70, 0.20)]]:
		for index in range(stroke.size() - 1):
			var a: Vector2 = stroke[index] * radius
			var b: Vector2 = stroke[index + 1] * radius
			var face := center + outward * 0.004
			_line(face + right * a.x + up * a.y, face + right * b.x + up * b.y, radius * 0.074, "chrome", CHROME)


func _build_interior() -> void:
	_box(Vector3(0, 0.060, 0.40), Vector3(1.36, 0.10, 2.35), "carpet", Color.WHITE)
	_box(Vector3(0, 0.249, -0.614), Vector3(1.35, 0.365, 0.056), "carpet", Color("b9b5b1"))
	_tunnel_carpet()
	_dashboard()
	for side: float in [-1.0, 1.0]:
		var x := side * 0.35
		_sewn_pad(x, SeatPad.BASE)
		_sewn_pad(x, SeatPad.BACK)
		_seat_hardware(x)
		_door_trim(side)
		_pillar_lining(side)
		_floor_return(side)
		var belt_top := Vector3(side * 0.654, 0.813, 0.505)
		var belt_base := Vector3(side * 0.667, 0.251, 0.587)
		_shut_line(belt_top, belt_base, Vector3.LEFT * side, 0.036, Color("424743"))
		_rounded_box(belt_top, Vector3(0.019, 0.053, 0.054), 0.007, "cabin_abs", DARK)
		var latch := belt_top.lerp(belt_base, 0.47) + Vector3.LEFT * side * 0.010
		_rounded_box(latch, Vector3(0.013, 0.025, 0.046), 0.004, "cabin_abs", Color("525350"))
		_rounded_box(latch + Vector3(-side * 0.015, -0.014, -0.004), Vector3(0.026, 0.004, 0.023), 0.002, "steel", Color("babbb5"))
		var buckle := Vector3(x - side * 0.234, 0.324, 0.266 + _seat_slide(x))
		_rounded_box(buckle, Vector3(0.037, 0.073, 0.048), 0.009, "cabin_abs", DARK)
		_box(buckle + Vector3(0, 0.037, 0), Vector3(0.027, 0.006, 0.032), "bumper", Color("a94b3c"))
		_visor(x)
	_sewn_pad(0.0, SeatPad.BASE, true)
	_sewn_pad(0.0, SeatPad.BACK, true)
	_rear_lap_belts()
	_rounded_box(Vector3(0, 0.422, 1.466), Vector3(1.28, 0.042, 0.40), 0.017, "carpet", Color("b7b7b2"))
	for x: float in [-0.42, 0.42]:
		_round_face(Vector3(x, 0.445, 1.48), 0.064, Vector3.UP, "cabin_abs", Color("434545"))
		for rib in range(-4, 5):
			var reach := sqrt(0.0034 - pow(rib * 0.011, 2))
			_line(Vector3(x - reach, 0.447, 1.48 + rib * 0.011), Vector3(x + reach, 0.447, 1.48 + rib * 0.011), 0.004, "cabin_abs", DARK)
	_floor_console()
	_floor_controls()
	var park_pivot := Vector3(0.050, 0.275, 0.39)
	_tube(park_pivot, park_pivot + Vector3(0,0.042,-0.086), 0.014, 0.010, "cabin_abs", Color("838681"))
	var handle := park_pivot + Vector3(0,0.073,-0.188)
	_tube(park_pivot + Vector3(0,0.040,-0.082), handle, 0.014, 0.012, "grip", Color("b3b4af"), 18)
	_tube(handle, handle + Vector3(0,0.002,-0.007), 0.007, 0.005, "steel", Color("908f86"), 16)
	var mirror := Cockpit.mirror_mount()
	var glass_size := Cockpit.MIRROR_GLASS_SIZE
	var housing_back := _control_loop(mirror, glass_size - Vector2(0.014, 0.004), 0.013, -0.017)
	var housing_rim := _control_loop(mirror, glass_size + Vector2(0.018, 0.015), 0.012, 0.009)
	var gasket := _control_loop(mirror, glass_size + Vector2.ONE * 0.002, 0.007, Cockpit.MIRROR_GLASS_DEPTH)
	var silver := _control_loop(mirror, glass_size, 0.006, Cockpit.MIRROR_GLASS_DEPTH - 0.001)
	_control_band(housing_back, housing_rim, "cabin_abs", Color("53534e"))
	_control_band(housing_rim, gasket, "cabin_abs", Color("656661"))
	_control_band(gasket, silver, "dark", Color("333330"))
	_control_cap(mirror, silver, Cockpit.MIRROR_GLASS_DEPTH - 0.001, "chrome", Color("89928b"))
	for i in housing_back.size():
		_triangle(mirror * Vector3(0, 0, -0.025), housing_back[i], housing_back[(i + 1) % housing_back.size()],
			"cabin_abs", Color("454541"), -mirror.basis.z)
	_line(mirror * Vector3(0, 0.009, -0.020), Vector3(0, 0.869, -0.194), 0.012, "cabin_abs", DARK)
	_rounded_box(Vector3(0, 0.869, -0.194), Vector3(0.037, 0.016, 0.021), 0.005, "cabin_abs", DARK)
	for row in 8:
		for col in 12:
			var points: Array[Vector3] = []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var x := (col + c.x) / 6.0 - 1.0
				var z := (row + c.y) / 8.0
				points.append(_roof_point(x, z) + Vector3(-0.010 * x, -0.018, 0.0))
			_quad(points[0], points[1], points[2], points[3], "headlining", Color("d4d3cb"), Vector3.DOWN)
	# The glass border is one-sided from outside. Return the headlining and
	# lower weatherstrip to the actual opening so street pixels cannot show through.
	for i in 20:
		var x0 := i * 0.1 - 1.0
		var x1 := x0 + 0.1
		var a := _windshield_point(x0 * 0.596, 0.922) + Vector3(0, -0.002, 0.008)
		var b := _windshield_point(x1 * 0.596, 0.922) + Vector3(0, -0.002, 0.008)
		_quad(a, b, _roof_point(x1, 0.0) + Vector3(-0.010 * x1, -0.018, 0), _roof_point(x0, 0.0) + Vector3(-0.010 * x0, -0.018, 0), "headlining", Color("b6b5ab"), Vector3.DOWN)
		_line(a, b, 0.009, "cabin_abs", SEAL)
		var c := _windshield_point(x0 * 0.711, 0.048) + Vector3(0, -0.002, 0.006)
		var d := _windshield_point(x1 * 0.711, 0.048) + Vector3(0, -0.002, 0.006)
		_quad(c, d, Vector3(x1 * 0.717, 0.431, -0.604), Vector3(x0 * 0.717, 0.431, -0.604), "cabin_abs", Color("484841"), Vector3.UP)
		_line(c, d, 0.009, "cabin_abs", SEAL)


# The tunnel console is an open-bottomed moulding. The front ash receiver
# and gear gaiter fit into actual apertures in its inclined top.
func _floor_console() -> void:
	# Stations give the deck width and height along the tunnel, including
	# the flat landings for the two inserts. The skirt rolls into the deck.
	var sections: Array[Vector3] = [Vector3(-0.234, 0.100, 0.228), Vector3(-0.217, 0.107, 0.245),
		Vector3(-0.200, 0.108, 0.258), Vector3(-0.141, 0.106, 0.268), Vector3(-0.114, 0.104, 0.272),
		Vector3(-0.088, 0.101, 0.278), Vector3(-0.067, 0.099, 0.288), Vector3(-0.050, 0.098, 0.306),
		Vector3(-0.037, 0.097, 0.320), Vector3(-0.030, 0.097, 0.324), Vector3(-0.024, 0.097, 0.325),
		Vector3(0.151, 0.097, 0.325), Vector3(0.158, 0.096, 0.324), Vector3(0.169, 0.095, 0.319),
		Vector3(0.185, 0.091, 0.302), Vector3(0.194, 0.087, 0.284), Vector3(0.202, 0.083, 0.253),
		Vector3(0.204, 0.082, 0.239)]
	for side: float in [-1.0, 1.0]:
		var profiles: Array[PackedVector3Array] = []
		for station in sections:
			var width := station.y
			var top := station.z
			var foot := width + 0.020
			var outline := PackedVector3Array()
			for xy: Vector2 in [Vector2(foot - 0.002, 0.149), Vector2(foot, 0.152),
					Vector2(foot, 0.157), Vector2(foot - 0.002, 0.161), Vector2(foot - 0.003, 0.168),
					Vector2(width + 0.004, top - 0.026), Vector2(width + 0.001, top - 0.012),
					Vector2(width, top - 0.007), Vector2(width - 0.0014, top - 0.0035),
					Vector2(width - 0.0041, top - 0.0012), Vector2(width - 0.009, top)]:
				outline.append(Vector3(side * xy.x, xy.y, station.x))
			profiles.append(outline)
		var normals: Array[PackedVector3Array] = []
		for k in profiles.size():
			var row := PackedVector3Array()
			var profile := profiles[k]
			for j in profile.size():
				var along := profiles[mini(k + 1, profiles.size() - 1)][j] - profiles[maxi(k - 1, 0)][j]
				var around := (profile[j] - profile[maxi(j - 1, 0)]).normalized() + (profile[mini(j + 1, profile.size() - 1)] - profile[j]).normalized()
				var normal := along.cross(Vector3.RIGHT) if j == profile.size() - 1 else around.cross(along) * side
				row.append(normal.normalized())
			normals.append(row)
		for k in sections.size() - 1:
			var row := profiles[k]
			var next := profiles[k + 1]
			for j in row.size() - 1:
				_smooth_quad([row[j], row[j + 1], next[j + 1], next[j]], [normals[k][j],
					normals[k][j + 1], normals[k + 1][j + 1], normals[k + 1][j]], "dashpad", Color("d6d5ce"))
			var opening := 0.074 if k == 2 else 0.076 if k == 10 else 0.0
			var inner_a := Vector3(side * opening, row[-1].y, row[-1].z)
			var inner_b := Vector3(side * opening, next[-1].y, next[-1].z)
			_smooth_quad([row[-1], next[-1], inner_b, inner_a], [normals[k][-1], normals[k + 1][-1],
				normals[k + 1][-1], normals[k][-1]], "dashpad", Color("d6d5ce"))
		for k: int in [0, profiles.size() - 1]:
			var profile := profiles[k]
			var upright := Vector3.FORWARD if k == 0 else Vector3.BACK
			for j in profile.size() - 1:
				var point := profile[j]
				var next := profile[j + 1]
				_quad(point, next, Vector3(0, next.y, next.z), Vector3(0, point.y, point.z),
					"dashpad", Color("c4c5bd"), upright)
	# The receiver slopes towards the dash, with a knurled lip at its near edge.
	var a := sections[2]
	var b := sections[3]
	var slope := Vector3(0, a.z - b.z, a.x - b.x)
	var frame := Transform3D(Basis(Vector3.RIGHT, slope.normalized(), Vector3.RIGHT.cross(slope).normalized()),
		Vector3(0, (a.z + b.z) * 0.5, (a.x + b.x) * 0.5))
	var size := Vector2(0.148, slope.length())
	var edge := _control_loop(frame, size, 0, 0)
	var rim := _control_loop(frame, size - Vector2.ONE * 0.005, 0.003, 0.001)
	var floor_ring := _control_loop(frame, size - Vector2(0.015, 0.013), 0.004, -0.015)
	_control_band(edge, rim, "cabin_abs", Color("97978f"))
	_control_band(rim, floor_ring, "cabin_abs", Color("767872"))
	_control_cap(frame, floor_ring, -0.015, "cabin_abs", Color("3d403c"))
	var cover := frame.translated_local(Vector3(0, -0.010, -0.003))
	_control_button(cover, size * Vector2(0.94, 0.52), 0.004, 0.002, Color("686c67"))
	for j in 3:
		var ridge := cover.translated_local(Vector3(0, -0.002 + j * 0.003, 0.004))
		_control_button(ridge, Vector2(0.046, 0.0014), 0.0011, 0.0004, Color("94958c"))


func _floor_controls() -> void:
	for side: float in [-1, 1]:
		_floor_mat(side)
	for i in 3:
		_pedal(i)
	# An injection-moulded bezel traps the lower flange of the rubber bellows.
	var frame := Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, 0.325, 0.0635))
	var bezel := _control_loop(frame, Vector2(0.152, 0.175), 0, 0)
	var edge := _control_loop(frame, Vector2(0.150, 0.173), 0.005, 0.0018)
	var lip := _control_loop(frame, Vector2(0.140, 0.163), 0.006, 0.0023)
	var well := _control_loop(frame, Vector2(0.136, 0.159), 0.006, -0.0042)
	_control_band(bezel, edge, "cabin_abs", Color("898a82"))
	_control_band(edge, lip, "cabin_abs", Color("7e8079"))
	_control_band(lip, well, "cabin_abs", Color("484b47"))
	var folds := PackedVector2Array([Vector2(0.321, 0.069), Vector2(0.326, 0.068), Vector2(0.328, 0.0665),
		Vector2(0.3315, 0.056), Vector2(0.334, 0.052), Vector2(0.3375, 0.052), Vector2(0.341, 0.059),
		Vector2(0.343, 0.060), Vector2(0.345, 0.059), Vector2(0.349, 0.045), Vector2(0.352, 0.043),
		Vector2(0.355, 0.044), Vector2(0.358, 0.050), Vector2(0.360, 0.0505), Vector2(0.362, 0.049),
		Vector2(0.367, 0.034), Vector2(0.370, 0.032), Vector2(0.373, 0.033), Vector2(0.376, 0.038),
		Vector2(0.378, 0.038), Vector2(0.380, 0.036), Vector2(0.386, 0.020), Vector2(0.389, 0.018),
		Vector2(0.392, 0.018), Vector2(0.395, 0.020), Vector2(0.397, 0.019), Vector2(0.401, 0.010)])
	for row in folds.size() - 1:
		for segment in 32:
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var k := row + corner.y
				var turn := (segment + corner.x) / 8.0
				var point := _boot_fold(folds[k], turn)
				var around := _boot_fold(folds[k], turn + 0.002) - _boot_fold(folds[k], turn - 0.002)
				var into := point - _boot_fold(folds[maxi(k - 1, 0)], turn)
				var out := _boot_fold(folds[mini(k + 1, folds.size() - 1)], turn) - point
				points.append(point)
				normals.append((into.normalized() + out.normalized()).cross(around).normalized())
			# The underside of each raised lip is shaded by the fold above it.
			var shoulder := folds[row + 1].y > folds[row].y
			_smooth_quad(points, normals, "grip", Color("858680") if shoulder else Color("bdc0b9"))
	_tube(Vector3(0, 0.399, 0.051), Vector3(0, 0.412, 0.049), 0.010, 0.0085, "vinyl", Color("c9c8c3"), 20)
	_tube(Vector3(0, 0.408, 0.049), Vector3(0, 0.456, 0.040), 0.0068, 0.0057, "cabin_abs", Color("73766d"))
	_shift_knob()


func _boot_fold(section: Vector2, turn: float) -> Vector3:
	var t := inverse_lerp(0.321, 0.401, section.x)
	var angle := turn * PI * 0.5
	var direction := Vector2(cos(angle), sin(angle))
	# Each convolution is a pressed rectangle with radiused corners. Only
	# the collar rounds into the shaft, leaving four straight terraces.
	var exponent := lerpf(9.0, 2.0, smoothstep(0.73, 1.0, t))
	var ellipse := pow(pow(absf(direction.x), exponent) + pow(absf(direction.y), exponent), -1.0 / exponent)
	var radial := direction * ellipse * section.y
	return Vector3(radial.x, section.x, 0.0635 - 0.0125 * t + radial.y * lerpf(1.165, 1.0, t))


func _mat_point(side: float, uv: Vector2) -> Vector3:
	var u := uv.x * 2.0 - 1.0
	var v := uv.y
	var ends := pow(absf(2.0 * v - 1.0), 12.0)
	var width := (0.210 - 0.019 * ends) * (1.0 - 0.16 * (1.0 - smoothstep(0.0, 0.44, v)))
	var toe := 1.0 - smoothstep(0.0, 0.38, v)
	var curl := 0.009 * pow(absf(u), 5.0) + 0.003 * ends
	return Vector3(side * (0.380 + 0.021 * toe) + u * width, 0.121 + 0.075 * toe * toe + curl,
		lerpf(-0.582, 0.037, v) + 0.011 * pow(absf(u), 6.0) * (1.0 - 2.0 * v))


func _floor_mat(side: float) -> void:
	const COLUMNS := 12
	const ROWS := 18
	for row in ROWS:
		for col in COLUMNS:
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			var uvs := PackedVector2Array()
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				var uv := (Vector2(col, row) + corner) / Vector2(COLUMNS, ROWS)
				var du := _mat_point(side, uv + Vector2(0.001, 0)) - _mat_point(side, uv - Vector2(0.001, 0))
				var dv := _mat_point(side, uv + Vector2(0, 0.001)) - _mat_point(side, uv - Vector2(0, 0.001))
				points.append(_mat_point(side, uv))
				normals.append(dv.cross(du).normalized())
				uvs.append(uv * 0.998 + Vector2.ONE * 0.001)
			_smooth_quad(points, normals, "floor_rubber", Color.WHITE, [], uvs)
			# The exposed cut edge follows the curled top where it lifts off the carpet.
			for edge in 4:
				if [row == 0, col == COLUMNS - 1, row == ROWS - 1, col == 0][edge]:
					var a := points[edge]
					var b := points[(edge + 1) % 4]
					var down := Vector3.DOWN * 0.004
					_quad(a, b, b + down, a + down, "vinyl", Color("66645e"), Vector3.UP.cross(b-a).normalized())


func _pedal(index: int) -> void:
	var x := -0.447 + index * 0.092
	var face := Vector3(x, 0.211, -0.419 - 0.029 * index)
	var arm := face + Vector3(-0.009, 0.082, -0.046)
	_tube(face, arm, 0.007, 0.006, "steel", Color("5b5a54"), 8)
	_tube(arm, arm + Vector3(0.019, 0.097, -0.022), 0.006, 0.007, "steel", Color("5b5a54"), 8)
	var frame := Transform3D(Basis(Vector3.RIGHT, -0.33), face)
	var size := Vector2(0.033, 0.083) if index == 2 else Vector2(0.065, 0.049)
	_control_button(frame, size, 0.010, 0.008, Color("595a56"))
	var grip := frame.translated_local(Vector3(0, 0, 0.0095))
	for row in 5:
		var pos := grip.translated_local(Vector3(0, size.y * (row - 2) * 0.16, 0))
		_control_button(pos, Vector2(size.x * (0.82 - 0.045 * absf(row - 2)), 0.0032),
			0.0028, 0.0014, Color("92918a"))


func _floor_return(side: float) -> void:
	# Continuous carpet under the door seals and the toe board closes the
	# small space between the sill pressing, outer skin and the floor pan.
	var section := PackedVector2Array([Vector2(0.62, 0.109), Vector2(0.666, 0.112),
		Vector2(0.688, 0.123), Vector2(0.702, 0.147), Vector2(0.72, 0.159), Vector2(0.769, 0.160)])
	for row in 14:
		for k in section.size() - 1:
			var pts: Array[Vector3] = []
			var ns: Array[Vector3] = []
			for c: Vector2i in [Vector2i(0,0), Vector2i(1,0), Vector2i(1,1), Vector2i(0,1)]:
				var i := k + c.x
				var q := section[i]
				var z := lerpf(-0.704, 1.48, (row+c.y)/14.0)
				var tangent := section[mini(i+1,section.size()-1)] - section[maxi(0,i-1)]
				pts.append(Vector3(q.x*side, q.y, z))
				ns.append(Vector3(-side*tangent.y,tangent.x,0).normalized())
			_smooth_quad(pts,ns,"carpet",Color("b1b3ae"))
	var low := Vector3(side*0.768,0.158,-0.684)
	var upper := Vector3(side*0.748,0.415,-0.604)
	_quad(low, Vector3(0,0.103,-0.684), Vector3(0,0.415,-0.604), upper,"carpet",Color("a5a7a1"),Vector3.BACK)
	_quad(low, upper, Vector3(side*0.748,0.405,-0.373), Vector3(side*0.765,0.157,-0.28),"carpet",Color("959791"),Vector3.LEFT*side)


func _tunnel_carpet() -> void:
	var stations: Array[float] = []
	for row in 19:
		stations.append(row / 18.0)
	for z: float in [-0.28, -0.234, -0.21, -0.14, -0.051, 0.151, 0.19, 0.23, 0.27]:
		stations.append(inverse_lerp(-0.51, 1.18, z))
	stations.sort()
	for row in stations.size() - 1:
		for col in 16:
			var pts: Array[Vector3] = []
			var ns: Array[Vector3] = []
			for c: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var a := PI*(col+c.x)/16.0
				var t := stations[row + c.y]
				var p := _tunnel_point(a,t)
				var across := _tunnel_point(a+0.002,t) - _tunnel_point(a-0.002,t)
				var along := _tunnel_point(a,t+0.002) - _tunnel_point(a,t-0.002)
				pts.append(p)
				ns.append(across.cross(along).normalized())
			_smooth_quad(pts, ns, "carpet", Color("d2d1c9"))


func _tunnel_point(a: float, t: float) -> Vector3:
	var z := lerpf(-0.51,1.18,t)
	var height := 0.084 + 0.126 * smoothstep(-0.235, -0.051, z) - 0.069*smoothstep(0.12,0.47,z) - 0.074*smoothstep(0.61,1.15,z)
	var radius := 0.113 + 0.061 * (1.0 - smoothstep(-0.51,-0.17,z))
	# Under the moulded centre console the carpet is pressed around the steel
	# tunnel. Leave clearance for the ash receiver, the gaiter and the side walls.
	var under_console := smoothstep(-0.28, -0.21, z) * (1.0 - smoothstep(0.19, 0.27, z))
	height = lerpf(height, minf(height, 0.126), under_console)
	radius = lerpf(radius, 0.090, under_console)
	return Vector3(cos(a)*radius, 0.109 + height*pow(maxf(0.0,sin(a)),0.62), z)


func _pillar_lining(side: float) -> void:
	# Cap the sill and join the mirror sail to the bottom of the quarter light.
	var sill_front := Vector3(side * 0.728, 0.429, -0.64)
	var sill_rear := Vector3(side * 0.728, 0.448, 0.51)
	_quad(sill_front, sill_rear, sill_rear + Vector3(-side * 0.054, -0.027, 0),
		sill_front + Vector3(-side * 0.054, -0.027, 0), "dashpad", Color("75746c"), Vector3.UP)
	_triangle(Vector3(side * 0.697, 0.421, -0.61), Vector3(side * 0.675, 0.555, -0.481),
		Vector3(side * 0.700, 0.432, -0.415), "cabin_abs", Color("484943"), Vector3.LEFT * side)
	for limits: Vector2 in [Vector2(0.000, 0.049), Vector2(POST_SILL - 0.020, POST_SILL + 0.020), Vector2(0.934, 0.993)]:
		for row in 10:
			for col in 8:
				var pts: Array[Vector3] = []
				var ns: Array[Vector3] = []
				var uv := PackedVector2Array()
				for c: Vector2i in [Vector2i(0,0), Vector2i(1,0), Vector2i(1,1), Vector2i(0,1)]:
					var u := (col + c.x) / 8.0
					var v := (row + c.y) / 10.0
					var along := _post_trim(side, limits, u, v + 0.002) - _post_trim(side, limits, u, v - 0.002)
					var across := _post_trim(side, limits, u + 0.002, v) - _post_trim(side, limits, u - 0.002, v)
					pts.append(_post_trim(side, limits, u, v))
					ns.append(side * across.cross(along).normalized())
					uv.append(Vector2(u * 0.74, v * 5.1))
				# Exposed bodywork between the windshield seal and the door trim.
				if limits.x == 0.0 and col >= 2 and col < 6:
					_smooth_quad(pts, ns, "paint", PAINT)
				else:
					_smooth_quad(pts, ns, "dashpad", Color("b2b4ac"), [], uv)
		for boundary: float in [0.03, 0.97]:
			for k in 8:
				_tube(_post_trim(side, limits, boundary, k / 8.0), _post_trim(side, limits, boundary, (k+1) / 8.0),
					0.0028, 0.0028, "cabin_abs", Color("666860"), 8)
	_tube(_cabin_edge(0, 1, side) + Vector3.LEFT * side * 0.029 + Vector3.DOWN * 0.020,
		_cabin_edge(1, 1, side) + Vector3.LEFT * side * 0.029 + Vector3.DOWN * 0.020, 0.0065, 0.006, "dashpad", Color("8c8e87"))


func _post_trim(side: float, limits: Vector2, u: float, v: float) -> Vector3:
	var press := maxf(sin(PI * clampf(u, 0.0, 1.0)), 0.0)
	var crown := 0.014 + press * (0.018 + 0.004 * sin(PI * v))
	if limits.x == 0:
		# A-pillar trim flares into the end of the dash and feathers into the
		# headliner. A narrow straight land separates its crown from the seal.
		crown += press * (0.013 * (1.0 - smoothstep(0.01, 0.22, v)) - 0.008 * smoothstep(0.63, 1.0, v))
		crown -= 0.002 * exp(-pow((u - 0.17) / 0.068, 2.0))
	var station := lerpf(limits.x, limits.y, u)
	if limits.x > 0.3 and limits.x < 0.7:
		station += (POST_ROOF - POST_SILL) * v
	return _cabin_edge(station, v, side) + Vector3(-side * crown, -0.005 * press, 0.002 * press)



enum SeatPad { BASE, BACK, HEAD }

const SEAT_SEGMENTS := 48
# A closed upholstery pattern wraps continuously from the centre panel over the
# side rolls and around the back. The dense stations coincide with sewn pleats.
const SEAT_ROWS := [0.0, 0.007, 0.025, 0.055, 0.095, 0.15, 0.22, 0.29,
	0.335, 0.354, 0.370, 0.386, 0.42, 0.49, 0.55, 0.606, 0.635, 0.653,
	0.670, 0.695, 0.74, 0.82, 0.89, 0.94, 0.972, 0.99, 1.0]
const HEAD_ROWS := [0.0, 0.015, 0.055, 0.13, 0.24, 0.4, 0.58, 0.73, 0.84, 0.92, 0.971, 0.993, 1.0]


func _seat_slide(x: float) -> float:
	return SEAT_SLIDE + (0.080 if x > 0.0 else 0.0)


func _rear_seat_point(kind: SeatPad, angle: float, t: float) -> Vector3:
	var end := absf(2.0 * t - 1.0)
	var edge := pow(maxf(0.0, 1.0 - pow(end, 7.5)), 0.34)
	# At either end the front and rear faces meet along a broad ridge.
	# Collapsing the whole bench to one tip would fan long triangles across the crown.
	var taper := 0.938 + 0.062 * edge
	var side := sin(angle)
	var front := cos(angle)
	var lateral := absf(side)
	# Four seams divide a single bench into two outer inserts, end caps and
	# a centre strip. The shared bottom cushion follows the same pattern.
	var seam_distance := minf(absf(lateral - sin(PI / 12.0)), absf(lateral - sin(7.0 * PI / 24.0)))
	var seam := 0.0045 * exp(-pow(seam_distance / 0.013, 2.0))
	var panel := smoothstep(0.25, 0.34, lateral) * (1.0 - smoothstep(0.72, 0.80, lateral))
	var facing := smoothstep(0.03, 0.65, front)
	var fullness := signf(front) * pow(absf(front), 0.42)
	var x := 0.600 * side * taper
	if kind == SeatPad.BACK:
		var lumbar := 0.014 * exp(-pow((t - 0.32) / 0.30, 2.0))
		var padding := 0.049 * fullness + facing * (lumbar + panel * 0.007 - seam)
		return Vector3(x, 0.305 + 0.337 * t, 1.225 + 0.088 * t - edge * padding)
	var dish := panel * 0.013 * exp(-pow((t - 0.63) / 0.28, 2.0))
	var padding := 0.054 * fullness - facing * (dish + seam)
	return Vector3(x, 0.281 + edge * padding, 0.858 + 0.425 * t)


func _seat_point(x: float, kind: SeatPad, rear: bool, angle: float, t: float) -> Vector3:
	if rear:
		return _rear_seat_point(kind, angle, t)
	# The sewn corners round upward around the foam. The pattern boundary and
	# its neighbouring cells bend together, keeping the central insert flush.
	if kind != SeatPad.HEAD and cos(angle) > 0.0:
		var lower := smoothstep(0.0, 0.055, t) * exp(-pow((t - 0.055) / 0.084, 2.0))
		var upper := (1.0 - smoothstep(0.94, 1.0, t)) * exp(-pow((t - 0.94) / 0.084, 2.0))
		var seam_pos := absf(sin(angle))
		var corner := smoothstep(0.38, 0.72, seam_pos) * (1.0 - smoothstep(0.72, 0.97, seam_pos))
		t += corner * 0.059 * (lower - upper)
		angle -= signf(angle) * 0.15 * corner * (lower + upper)
	var sn := sin(angle)
	var cs := cos(angle)
	var end := absf(2.0 * t - 1.0)
	var cap := pow(maxf(0.0, 1.0 - pow(end, 5.3)), 0.34)
	var taper := 0.78 + 0.22 * pow(maxf(0.0, 1.0 - pow(end, 6.0)), 0.26)
	var side := sn * taper
	var face := signf(cs) * pow(absf(cs), 0.80)
	var slide := _seat_slide(x)
	if kind == SeatPad.HEAD:
		var outline := pow(maxf(0.0, 1.0 - pow(end, 3.8)), 0.36)
		var width := lerpf(0.123, 0.131, t)
		return Vector3(x + width * sn * (0.61 + 0.39 * outline), 0.719 + 0.141 * t,
			0.410 + slide + 0.016 * t - outline * (0.056 * face - 0.008 * sn * sn))
	var width := lerpf(0.231, 0.215, t)
	if kind == SeatPad.BACK:
		# Low hip wings ease into the waist and widen again at the shoulders.
		width = 0.218 - 0.025 * exp(-pow((t - 0.55) / 0.23, 2.0)) + 0.010 * sin(PI * t)
	var lateral := absf(sn)
	var roll := exp(-pow((lateral - 0.83) / 0.16, 2.0))
	var inset := 1.0 - smoothstep(0.67, 0.80, lateral)
	var seam_t := 0.653 if kind == SeatPad.BACK else 0.370
	var channel := 0.0045 * exp(-pow((t - seam_t) / 0.016, 2.0))
	var welt := 0.0038 * exp(-pow((lateral - 0.7071) / 0.035, 2.0))
	var exposed := smoothstep(0.0, 0.62, cs)
	# The fabric gathers along a diagonal toward the tension at the sewn bolster.
	var shoulder := exp(-pow((lateral - 0.65) / 0.22, 2.0))
	var pull := (lateral - 0.54) * (0.22 if kind == SeatPad.BACK else -0.24) + sn * 0.012
	var crease := shoulder * (0.005 * exp(-pow((t - 0.22 - pull) / 0.036, 2.0))
		+ 0.0035 * exp(-pow((t - 0.77 + pull) / 0.032, 2.0)))
	if kind == SeatPad.BACK:
		var lumbar := 0.028 * exp(-pow((t - 0.31) / 0.21, 2.0)) * (0.6 + inset * 0.4)
		var wing := 0.055 * roll * (1.0 - 0.54 * smoothstep(0.60, 0.96, t))
		var hollow := 0.018 * inset * exp(-pow((t - 0.65) / 0.29, 2.0))
		var stuffing := 0.049 * face + exposed * (lumbar + wing - hollow - inset * channel - welt - crease)
		var y := 0.296 + t * 0.413
		var spine := 0.286 + slide + t * 0.131
		return Vector3(x + side * width, y, spine - stuffing * cap)
	var thigh := 0.021 * exp(-pow((t - 0.19) / 0.20, 2.0))
	var hip := 0.024 * exp(-pow((t - 0.72) / 0.24, 2.0))
	var bolster := roll * (0.028 + 0.019 * sin(PI * t))
	var padding := 0.053 * face + exposed * (inset * (thigh - hip - channel) + bolster - welt - crease)
	return Vector3(x + side * width, 0.266 + padding * cap, -0.111 + 0.501 * t + slide)


func _seat_normal(x: float, kind: SeatPad, rear: bool, angle: float, t: float) -> Vector3:
	if t == 0.0 or t == 1.0:
		var axis := Vector3.BACK if kind == SeatPad.BASE else Vector3.UP
		return axis if t == 1.0 else -axis
	var along := _seat_point(x, kind, rear, angle, t + 0.0005) - _seat_point(x, kind, rear, angle, t - 0.0005)
	var around := _seat_point(x, kind, rear, angle + 0.001, t) - _seat_point(x, kind, rear, angle - 0.001, t)
	return along.cross(around).normalized()


func _sewn_pad(x: float, kind: SeatPad, rear := false) -> void:
	var rows: Array = HEAD_ROWS if kind == SeatPad.HEAD else SEAT_ROWS
	var segments := SEAT_SEGMENTS
	var angles := PackedFloat32Array()
	for col in segments + 1:
		var a := TAU * col / segments - PI
		# Add a narrow ring on each side of the pressed rear panel joints.
		if rear and absi(col - segments / 2) in [2, 7]:
			angles.append(a - 0.022)
			angles.append(a - 0.008)
			angles.append(a)
			angles.append(a + 0.008)
			angles.append(a + 0.022)
		else:
			angles.append(a)
	segments = angles.size() - 1
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var last_ring := PackedVector3Array()
	# Unwrap along the length of each pattern piece. Rib spacing stays in
	# millimetres even where the normal changes direction around the side.
	for station in rows.size():
		var t: float = rows[station]
		var ring := PackedVector3Array()
		var across := 0.0
		for col in segments + 1:
			var angle := angles[col]
			var p := _seat_point(x, kind, rear, angle, t)
			ring.append(p)
			points.append(p)
			normals.append(_seat_normal(x, kind, rear, angle, t))
			if col > 0:
				across += p.distance_to(ring[col - 1])
			uvs.append(Vector2(across, 0.0))
		# Align the weave at the centre line rather than the shrinking end cap.
		var middle := ring.size() / 2
		var origin := uvs[station * (segments + 1) + middle].x
		var along := 0.0
		if station > 0:
			along = uvs[(station - 1) * (segments + 1) + middle].y + ring[middle].distance_to(last_ring[middle])
		for col in segments + 1:
			var idx := station * (segments + 1) + col
			uvs[idx] = Vector2(uvs[idx].x - origin, along)
		last_ring = ring
	for row in rows.size() - 1:
		var t: float = (rows[row] + rows[row + 1]) * 0.5
		for col in segments:
			var a := row * (segments + 1) + col
			var b := a + segments + 1
			var angle := (angles[col] + angles[col + 1]) * 0.5
			var facing := cos(angle)
			var insert := kind != SeatPad.HEAD and facing > 0.70 and t > 0.055 and t < 0.94
			if rear:
				insert = absf(angle) < 7.0 * PI / 24.0
			var backing := kind != SeatPad.HEAD and facing < 0.0
			if not rear and kind == SeatPad.BASE:
				backing = facing < 0.36
			var label := "jacquard" if insert else ("vinyl" if backing else "velour")
			# In a loft the station and angle order already define the outside.
			# A bolster can bend past the first corner's shading normal within
			# one quad; choosing winding from that normal opens holes in its flank.
			var indices := [a, a + 1, b + 1, a, b + 1, b]
			var surface := _surface(label)
			for i: int in indices:
				var cloth_uv := uvs[i]
				if insert:
					cloth_uv.x = points[i].x - x
				var dye := Color.WHITE
				if rear and facing > 0.0:
					var theta := absf(angles[i % angles.size()])
					var edge_distance := minf(absf(theta - PI / 12.0), absf(theta - 7.0 * PI / 24.0))
					dye = Color.WHITE.darkened(0.17 * exp(-pow(edge_distance / 0.007, 2.0)))
					if theta < PI / 12.0 or theta > 7.0 * PI / 24.0:
						cloth_uv += Vector2(0.017, 0.039)
				surface.set_uv(cloth_uv * 6.3)
				surface.set_normal(normals[i])
				surface.set_color(dye)
				surface.add_vertex(points[i])
	if rear or kind == SeatPad.HEAD:
		return
	_seat_pleat(x, kind, 0.653 if kind == SeatPad.BACK else 0.370)
	# A bound edge sits in the pressed trough between insert and bolster.
	for side: float in [-1.0, 1.0]:
		var angle := side * PI / 4.0
		var previous := _seat_point(x, kind, rear, angle, 0.055)
		for station in range(4, rows.size() - 3):
			var next := _seat_point(x, kind, rear, angle, rows[station])
			_tube(previous, next, 0.0012, 0.0012, "velour", Color("c2c2b9"), 5)
			previous = next


# A dark sewn groove and its adjacent row of short lock stitches follow the
# dip in the foam. Both conform to the real surface right up to the side welt.
func _seat_pleat(x: float, kind: SeatPad, seam: float) -> void:
	for col in 36:
		for stitch in [false, true]:
			var from_angle := lerpf(-PI / 4.0, PI / 4.0, col / 36.0)
			var end_angle := lerpf(-PI / 4.0, PI / 4.0, (col + (0.57 if stitch else 1.0)) / 36.0)
			var t := seam + (0.009 if stitch else 0.0)
			var half := 0.0009 if stitch else 0.0022
			var pts: Array[Vector3] = []
			var ns: Array[Vector3] = []
			for uv: Vector2 in [Vector2(from_angle, t - half), Vector2(end_angle, t - half),
					Vector2(end_angle, t + half), Vector2(from_angle, t + half)]:
				var n := _seat_normal(x, kind, false, uv.x, uv.y)
				# The cover is triangulated between adjacent rings. Interpolate
				# the identical stations so the thread always sits on that skin.
				var first := 0.354 if seam < 0.5 else 0.635
				var last := 0.386 if seam < 0.5 else 0.670
				var low := first if uv.y < seam else seam
				var high := seam if uv.y < seam else last
				var arc := (uv.x + PI) * SEAT_SEGMENTS / TAU
				var a := floorf(arc) * TAU / SEAT_SEGMENTS - PI
				var b := a + TAU / SEAT_SEGMENTS
				var f := arc - floorf(arc)
				var p0 := _seat_point(x, kind, false, a, low).lerp(_seat_point(x, kind, false, b, low), f)
				var p1 := _seat_point(x, kind, false, a, high).lerp(_seat_point(x, kind, false, b, high), f)
				pts.append(p0.lerp(p1, inverse_lerp(low, high, uv.y)) + n * 0.0007)
				ns.append(n)
			_smooth_quad(pts, ns, "velour", Color("d8d7c9") if stitch else Color("98988f"))


func _seat_hardware(x: float) -> void:
	var slide := _seat_slide(x)
	var outer := signf(x)
	for offset: float in [-0.142, 0.142]:
		var rail := Vector3(x + offset, 0.148, 0.112 + slide)
		_rounded_box(rail, Vector3(0.035, 0.032, 0.405), 0.007, "cabin_abs", Color("6c6d69"))
		_rounded_box(rail + Vector3(0, 0.043, 0.014), Vector3(0.027, 0.062, 0.286), 0.010, "cabin_abs", Color("484947"))
	for pin: float in [-0.060, 0.060]:
		var start := Vector3(x + pin, 0.696, 0.415 + slide)
		_tube(start, start + Vector3(0, 0.051, 0.003), 0.0044, 0.0044, "steel", Color("bec2c0"), 10)
		_tube(start, start + Vector3.UP * 0.008, 0.009, 0.008, "cabin_abs", Color("717471"), 12)
	for side: float in [-1.0, 1.0]:
		var pivot := Vector3(x + side * 0.203, 0.306, 0.304 + slide)
		var stem := Vector3(side * 0.019, 0, 0)
		_tube(pivot, pivot + stem, 0.025, 0.030, "cabin_abs", Color("747675"), 20)
		var radius := 0.031 if side == outer else 0.015
		_tube(pivot + stem, pivot + stem * 1.36, radius, radius * 0.87, "grip", Color("b2b4ae"), 24)
	_sewn_pad(x, SeatPad.HEAD)


func _rear_lap_belts() -> void:
	# Slack webbing follows the cushion, emerging from the crease below the backrest.
	for side: float in [-1.0, 1.0]:
		var previous := Vector3.ZERO
		var end := Vector3.ZERO
		for j in 9:
			var f := j / 8.0
			var lateral := side * (0.22 - 0.086 * f + 0.012 * sin(TAU * f))
			var t := 0.90 - 0.24 * f
			end = _rear_seat_point(SeatPad.BASE, asin(lateral / 0.60), t)
			end.y += 0.003 + 0.012 * pow(sin(PI * f), 2.0)
			if j > 0:
				_shut_line(previous, end, Vector3.UP, 0.041, Color("363837"))
			previous = end
		var buckle := end + Vector3(0, 0.008, -0.010)
		_rounded_box(buckle, Vector3(0.040, 0.020, 0.053), 0.005, "cabin_abs", Color("535450"))
		_rounded_box(buckle + Vector3(0, 0.005, -0.025), Vector3(0.030, 0.010, 0.006), 0.002, "bumper", Color("ac5946"))


# The whole fascia is one pressing. The bezels, hinges and shutters sit inside
# actual apertures so the door-side and centre controls retain depth from either seat.
func _dashboard_face(x: float, y: float, depth := 0.0) -> Vector3:
	var outer := smoothstep(0.43, 0.73, absf(x))
	var centre := 1.0 - smoothstep(0.116, 0.151, absf(x - 0.002))
	var driver := 1.0 - smoothstep(0.10, 0.25, absf(x + 0.341))
	var knee := driver * (1.0 - smoothstep(0.251, 0.414, y))
	var shoulder := smoothstep(0.30, 0.478, y)
	var front := -0.271 - (y - 0.315) * 0.23 + centre * 0.052 - outer * 0.041
	front += 0.012 * sin(PI * clampf((y - 0.251) / 0.224, 0, 1)) - 0.046 * knee
	# A continuous padded roll above the passenger shelf. Its lower return folds
	# away from the occupants while the upper shoulder rolls into the dash top.
	var passenger := smoothstep(0.123, 0.169, x) * (1.0 - smoothstep(0.51, 0.553, x))
	# The removable fascia carrier stands proud of the pad around the outer
	# outlets, then turns under towards the kick panels.
	var end_pod := smoothstep(0.525, 0.548, absf(x)) * (1.0 - smoothstep(0.663, 0.699, absf(x)))
	var pod_lip := smoothstep(0.276, 0.300, y) * (1.0 - smoothstep(0.449, 0.473, y))
	front += end_pod * (0.019 * pod_lip - 0.003 * exp(-pow((y - 0.362) / 0.0034, 2)))
	# The passenger crash pad has a broad ruled face, a crisp shoulder at
	# the top and an undercut above the parcel shelf.
	var bolster := smoothstep(0.349, 0.374, y) * (1.0 - smoothstep(0.451, 0.477, y))
	front += passenger * (0.024 * bolster - 0.016 * (1.0 - smoothstep(0.352, 0.375, y)))
	front -= 0.035 * knee
	# The dash pressing steps down underneath the separate instrument housing.
	var under_cluster := 1.0 - smoothstep(0.172, 0.199, absf(x - Cockpit.DIAL_CENTER.x))
	return _fit_dash_end(Vector3(x, y + (centre * 0.027 - outer * 0.016 - under_cluster * 0.043) * shoulder + knee * 0.060, front + depth))


func _fit_dash_end(point: Vector3) -> Vector3:
	# Follow the door card below the sill and clear the rubber channel above
	# it. The front and top of the pressing must meet on this same curved cut.
	const POD_EDGE := 0.672
	if absf(point.x) <= POD_EDGE:
		return point
	var on_card := _door_skin_x(point.z, minf(point.y, 0.435)) - 0.003
	var end := maxf(POD_EDGE + 0.001, lerpf(on_card, 0.701, smoothstep(0.431, 0.457, point.y)))
	var original_span := 0.727 - POD_EDGE
	var u := (absf(point.x) - POD_EDGE) / original_span
	# Preserve spacing at the vent, rolling the outside few millimetres under.
	point.x = signf(point.x) * (POD_EDGE + original_span * u / (1.0 + u * (original_span / (end - POD_EDGE) - 1.0)))
	return point


func _fascia_normal(x: float, y: float) -> Vector3:
	var across := _dashboard_face(x + 0.0008, y) - _dashboard_face(x - 0.0008, y)
	var up := _dashboard_face(x, y + 0.0008) - _dashboard_face(x, y - 0.0008)
	return across.cross(up).normalized()


func _dashboard() -> void:
	var left_vent := Rect2(-0.660, 0.375, 0.103, 0.070)
	var right_vent := Rect2(0.550, 0.375, 0.105, 0.069)
	var vent_a := Rect2(-0.111, 0.393, 0.111, 0.067)
	var vent_b := Rect2(0.004, 0.393, 0.111, 0.067)
	var heater := Rect2(-0.110, 0.330, 0.225, 0.053)
	var blanking_plate := Rect2(-0.110, 0.267, 0.225, 0.055)
	var pocket := Rect2(0.158, 0.265, 0.383, 0.091)
	var holes: Array[Rect2] = [left_vent, right_vent, vent_a, vent_b, heater, blanking_plate, pocket]
	var xs: Array[float] = [-0.727, -0.707, -0.540, -0.354, -0.220, -0.156, -0.122, -0.111,
		-0.099, -0.092, 0.095, 0.102, 0.114, 0.125, 0.153, 0.193, 0.214, 0.480, 0.512, 0.529, 0.551, 0.707, 0.727]
	var ys: Array[float] = [0.251, 0.256, 0.270, 0.286, 0.302, 0.318, 0.340, 0.356, 0.370, 0.399, 0.420, 0.445, 0.470, 0.475]
	# Stations for the rolled corners and the valley between the outlet and fuse cover.
	for side: float in [-1, 1]:
		for edge: float in [0.525, 0.535, 0.548, 0.663, 0.678, 0.699]:
			xs.append(side * edge)
	ys.append_array([0.276, 0.300, 0.359, 0.362, 0.366, 0.375, 0.449, 0.459])
	xs.append_array([-0.113, 0.113, -0.553, -0.132])
	for hole in holes:
		for x: float in [hole.position.x, hole.end.x]:
			if not xs.has(x):
				xs.append(x)
		for y: float in [hole.position.y, hole.end.y]:
			if not ys.has(y):
				ys.append(y)
	for span: Vector4 in DEMISTER_SPANS:
		xs.append_array([span.x, span.y])
	# Keep the occlusion gradients smooth on the broad unbroken areas.
	for i in 33:
		var x := lerpf(-0.720, 0.720, i / 32.0)
		if not xs.has(x):
			xs.append(x)
	xs.sort()
	ys.sort()
	for i in xs.size() - 1:
		var x := xs[i]
		var next := xs[i + 1]
		for j in ys.size() - 1:
			var center := Vector2((x + next) * 0.5, (ys[j] + ys[j + 1]) * 0.5)
			if _inside_aperture(center, holes):
				continue
			var a := _dashboard_face(x, ys[j])
			var b := _dashboard_face(next, ys[j])
			var c := _dashboard_face(next, ys[j + 1])
			var d := _dashboard_face(x, ys[j + 1])
			var ns: Array[Vector3] = [_fascia_normal(x, ys[j]), _fascia_normal(next, ys[j]),
				_fascia_normal(next, ys[j + 1]), _fascia_normal(x, ys[j + 1])]
			# One dark carrier holds the blanking plate, sliders and paired fresh-air registers.
			if center.x > -0.115 and center.x < 0.119 and center.y > blanking_plate.position.y and center.y < vent_a.end.y:
				_smooth_quad([a, b, c, d], ns, "cabin_abs", Color("777873"))
			elif center.x > -0.553 and center.x < -0.132 and center.y < 0.445:
				_smooth_quad([a, b, c, d], ns, "vinyl", Color("96978f"))
			else:
				_smooth_quad([a, b, c, d], ns, "dashpad", Color("eae9e5"))
		for row in DASH_PROFILE.size() - 1:
			if _over_demister((x + next) * 0.5, row) or (x >= -0.113 and next <= 0.113 and row >= 3 and row < 9):
				continue
			var positions: Array[Vector3] = []
			var normals: Array[Vector3] = []
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var col := i + corner.x
				var idx := row + corner.y
				var along := _pad_section(xs[col], mini(idx + 1, DASH_PROFILE.size() - 1)) - _pad_section(xs[col], maxi(0, idx - 1))
				var across := _pad_section(xs[mini(xs.size() - 1, col + 1)], idx) - _pad_section(xs[maxi(0, col - 1)], idx)
				positions.append(_pad_section(xs[col], idx))
				normals.append(along.cross(across).normalized())
			_smooth_quad(positions, normals, "dashpad", Color.WHITE)
		var knee_a := _dashboard_face(x, ys[0])
		var knee_b := _dashboard_face(next, ys[0])
		var lower_material := "vinyl" if x >= -0.553 and next <= -0.132 else "dashpad"
		_quad(knee_a, knee_b, knee_b + Vector3(0, -0.007, -0.044), knee_a + Vector3(0, -0.007, -0.044),
			lower_material, Color("aaa9a3"), Vector3.DOWN)
	for side: float in [-1.0, 1.0]:
		var corner := side * 0.727
		# Close the fascia end against the door with the same contour as the
		# crown. A straight cap leaves daylight along the rolled front edge.
		var pivot := _fit_dash_end(Vector3(corner, 0.330, -0.478))
		var contour := PackedVector3Array()
		for y in ys:
			contour.append(_dashboard_face(corner, y))
		for k in range(DASH_PROFILE.size() - 2, -1, -1):
			contour.append(_pad_section(corner, k))
		contour.append(_fit_dash_end(Vector3(corner, 0.242, -0.610)))
		for i in contour.size():
			_triangle(pivot, contour[i], contour[(i + 1) % contour.size()],
				"dashpad", Color("b6b6b0"), Vector3.RIGHT * side)
	# The left hand fuse cover and the passenger parcel tray each latch into
	# a thin recessed bezel in the original injection-moulded fascia.
	_dashboard_tray(xs)
	var fuse_rect := Rect2(-0.663, 0.279, 0.111, 0.078)
	var fuse_center := fuse_rect.get_center()
	var socket := _glove_contour(fuse_center, fuse_rect.size, 0.005, 0.0006)
	var cover := _glove_contour(fuse_center, fuse_rect.size - Vector2.ONE * 0.004, 0.004, 0.0026)
	_control_band(socket, cover, "cabin_abs", Color("666862"))
	# Subdivide the cover across the pod's curvature. The rectangular lid
	# and all eight grip ribs have the same surface clearance.
	for i in 12:
		var x0 := fuse_rect.position.x + 0.002 + i * 0.107 / 12.0
		var x1 := x0 + 0.107 / 12.0
		for j in 10:
			var y0 := fuse_rect.position.y + 0.002 + j * 0.074 / 10.0
			var y1 := y0 + 0.074 / 10.0
			var pts: Array[Vector3] = []
			var ns: Array[Vector3] = []
			for xy: Vector2 in [Vector2(x0,y0), Vector2(x1,y0), Vector2(x1,y1), Vector2(x0,y1)]:
				var x := clampf(xy.x, fuse_center.x - 0.0535, fuse_center.x + 0.0535)
				var corner := maxf(absf(xy.y - fuse_center.y) - 0.033, 0.0)
				var half := 0.0495 + sqrt(maxf(0.0, 0.004 * 0.004 - corner * corner))
				x = clampf(x, fuse_center.x - half, fuse_center.x + half)
				pts.append(_dashboard_face(x, xy.y, 0.0026))
				ns.append(_fascia_normal(x, xy.y))
			_smooth_quad(pts, ns, "dashpad", Color("c8c8c2"))
		for row in 8:
			var y := fuse_rect.position.y + 0.010 + 0.0028 * row
			var a := lerpf(fuse_center.x - 0.049, fuse_center.x + 0.049, i / 12.0)
			var b := lerpf(fuse_center.x - 0.049, fuse_center.x + 0.049, (i + 1) / 12.0)
			var ridge := PackedVector3Array([_dashboard_face(a, y - 0.0006, 0.0026), _dashboard_face(a, y, 0.0034),
				_dashboard_face(a, y + 0.0006, 0.0026)])
			var next := PackedVector3Array([_dashboard_face(b, y - 0.0006, 0.0026), _dashboard_face(b, y, 0.0034),
				_dashboard_face(b, y + 0.0006, 0.0026)])
			for k in 2:
				_quad(ridge[k], next[k], next[k + 1], ridge[k + 1], "dashpad", Color("bebeb7"), Vector3.BACK)
	var tab := _console_frame(Rect2(fuse_center.x - 0.032, fuse_center.y + 0.009, 0.053, 0.018))
	_control_button(tab.translated_local(Vector3.BACK * 0.0028), Vector2(0.053, 0.018), 0.0034, 0.0018, Color("92938b"))
	for vent in [left_vent, right_vent, vent_a, vent_b]:
		_fascia_insert(vent, 0)
	_fascia_insert(heater, 2)
	_fascia_insert(blanking_plate, 1)
	_glove_box(pocket)
	_defrosters()
	_instrument_hood()
	_column_controls()


func _inside_aperture(point: Vector2, holes: Array[Rect2]) -> bool:
	for hole in holes:
		if hole.has_point(point):
			return true
	return false


func _pad_section(x: float, row: int) -> Vector3:
	var section: Vector2 = DASH_PROFILE[row]
	var lip := _dashboard_face(x, 0.475)
	var crown := smoothstep(-0.622, -0.32, section.x)
	# The shadow proxy samples the same recess as the visible tray.
	var tray := (1.0 - smoothstep(0.102, 0.113, absf(x))) * smoothstep(-0.529, -0.511, section.x)
	tray *= 1.0 - smoothstep(-0.363, -0.346, section.x)
	var top := section.y + (lip.y - 0.475) * crown
	var floor_y := 0.446 + 0.013 * inverse_lerp(-0.529, -0.346, section.x)
	return _fit_dash_end(Vector3(x, lerpf(top, floor_y, tray), section.x + (lip.z + 0.2918) * crown))


func _dashboard_tray(grid: Array[float]) -> void:
	# Join the opening to the same top-pad vertices. The mould has a rolled
	# edge, steep wall and flat floor, with a small radius along the four corners.
	var perimeter := PackedVector3Array()
	for x in grid:
		if x >= -0.113 and x <= 0.113:
			perimeter.append(_pad_section(x, 3))
	for row in range(4, 10):
		perimeter.append(_pad_section(0.113, row))
	for i in range(grid.size() - 1, -1, -1):
		var x := grid[i]
		if x >= -0.113 and x < 0.113:
			perimeter.append(_pad_section(x, 9))
	for row in range(8, 3, -1):
		perimeter.append(_pad_section(-0.113, row))
	perimeter.reverse()
	var center := (_pad_section(0, 3) + _pad_section(0, 9)) * 0.5
	var span := (_pad_section(0, 9).z - _pad_section(0, 3).z) * 0.5
	var previous := perimeter
	for profile: Vector3 in [Vector3(0.0015, 0.0015, 0.0), Vector3(0.0035, 0.0035, 0.06),
			Vector3(0.010, 0.017, 0.90), Vector3(0.0125, 0.020, 0.98), Vector3(0.015, 0.023, 1.0)]:
		var ring := PackedVector3Array()
		for point in perimeter:
			var u := clampf(point.x / 0.113, -1, 1)
			var v := clampf((point.z - center.z) / span, -1, 1)
			var corner := smoothstep(0.80, 1.0, absf(u)) * smoothstep(0.80, 1.0, absf(v))
			var floor_y := 0.446 + 0.013 * (v + 1.0) * 0.5
			ring.append(Vector3(point.x - u * (profile.x + corner * 0.004), lerpf(point.y, floor_y, profile.z),
				point.z - v * (profile.y + corner * 0.004)))
		_control_band(previous, ring, "dashpad", Color("e7e6de"))
		previous = ring
	var floor_center := Vector3(0, 0.4525, center.z)
	for i in previous.size():
		_triangle(previous[i], previous[(i + 1) % previous.size()], floor_center, "dashpad", Color("d7d6ce"), Vector3.UP)


func _console_frame(rect: Rect2) -> Transform3D:
	# Orient each injection-moulded assembly to its own section of the dashboard.
	var c := rect.get_center()
	var u := (_dashboard_face(rect.end.x, c.y) - _dashboard_face(rect.position.x, c.y)) / rect.size.x
	var v := (_dashboard_face(c.x, rect.end.y) - _dashboard_face(c.x, rect.position.y)) / rect.size.y
	return Transform3D(Basis(u, v, u.cross(v).normalized()), _dashboard_face(c.x, c.y))


func _fascia_insert(rect: Rect2, component: int) -> void:
	var frame := _console_frame(rect)
	var size := rect.size
	var front := -0.0025
	# Square openings in the pressing blend into a radiused flange at the parting line.
	var outer := _control_loop(frame, size, 0, 0)
	var shoulder := _control_loop(frame, size - Vector2.ONE * 0.002, 0.004, 0.0024)
	var rim := _control_loop(frame, size - Vector2.ONE * 0.006, 0.0045, 0.0038)
	var inner := _control_loop(frame, size - Vector2.ONE * 0.011, 0.0032, front)
	_control_band(outer, shoulder, "cabin_abs", Color("5e6060"))
	_control_band(shoulder, rim, "cabin_abs", Color("7b7d78"))
	_control_band(rim, inner, "cabin_abs", Color("4c504e"))
	if component == 0:
		_air_register(frame, size - Vector2.ONE * 0.011, inner)
	elif component == 1:
		# The lower DIN opening has a plain recessed cover and a raised lower lip.
		var inside := _control_loop(frame, size - Vector2(0.018, 0.017), 0.0026, -0.009)
		_control_band(inner, inside, "cabin_abs", Color("505451"))
		_control_cap(frame, inside, -0.009, "cabin_abs", Color("757872"))
		var lip := frame.translated_local(Vector3(0, -size.y * 0.31, -0.0085))
		_control_button(lip, Vector2(size.x - 0.026, 0.0035), 0.0028, 0.0009, Color("767a73"))
	else:
		_heater_panel(frame, size - Vector2.ONE * 0.007, front - 0.0003)


func _control_uv(uv: Vector2, tile: int) -> Vector2:
	return (Vector2(tile % 2, tile / 2) + (Vector2(6, 6) + uv * 500.0) / 512.0) * 0.5


func _control_loop(frame: Transform3D, size: Vector2, radius: float, z: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	var radius_safe := minf(radius, minf(size.x, size.y) * 0.48)
	for corner in 4:
		var sx := 1.0 if corner in [0, 3] else -1.0
		var sy := 1.0 if corner in [0, 1] else -1.0
		var center := Vector2(sx, sy) * (size * 0.5 - Vector2.ONE * radius_safe)
		for j in 4:
			var a := (corner + j / 3.0) * PI * 0.5
			var xy := center + Vector2(cos(a), sin(a)) * radius_safe
			ring.append(frame * Vector3(xy.x, xy.y, z))
	return ring


func _control_band(outer: PackedVector3Array, inner: PackedVector3Array, mat: String, color: Color) -> void:
	for i in outer.size():
		var j := (i + 1) % outer.size()
		# The first ring may have sharp corners while the second is rounded.
		var n := (outer[j] - outer[i]).cross(inner[i] - outer[i]) + (inner[j] - outer[i]).cross(inner[i] - outer[i])
		if n.length_squared() > 1.0e-16:
			_quad(outer[i], outer[j], inner[j], inner[i], mat, color, n.normalized())


func _control_cap(frame: Transform3D, ring: PackedVector3Array, z: float, mat: String, color: Color) -> void:
	var center := frame * Vector3(0, 0, z)
	for i in ring.size():
		_triangle(center, ring[i], ring[(i + 1) % ring.size()], mat, color, frame.basis.z)


func _control_button(frame: Transform3D, size: Vector2, thickness: float, radius: float, color: Color) -> void:
	var bevel := minf(radius * 0.58, thickness * 0.37)
	var base := _control_loop(frame, size, radius, 0)
	var wall := _control_loop(frame, size, radius, thickness - bevel)
	var cap := _control_loop(frame, size - Vector2.ONE * bevel * 2.0, maxf(radius - bevel, 0.0002), thickness)
	_control_band(base, wall, "cabin_abs", color.darkened(0.18))
	_control_band(wall, cap, "cabin_abs", color)
	_control_cap(frame, cap, thickness, "cabin_abs", color)


func _air_register(frame: Transform3D, size: Vector2, front: PackedVector3Array) -> void:
	var rear := _control_loop(frame, size - Vector2(0.009, 0.006), 0.004, -0.033)
	_control_band(front, rear, "cabin_abs", Color("444743"))
	_control_cap(frame, rear, -0.033, "cabin_abs", Color("343935"))
	# A movable carrier pivots inside the fixed socket. The opening leaves a
	# separate slot for the flow-control drum on the left of each register.
	var outlet := frame.translated_local(Vector3(0.0046, 0, -0.005))
	var angle := -0.09 if frame.origin.x < -0.13 else 0.07
	outlet = outlet.rotated_local(Vector3.RIGHT, angle)
	var cartridge := size - Vector2(0.014, 0.006)
	var back := _control_loop(outlet, cartridge, 0.0043, -0.0085)
	var crest := _control_loop(outlet, cartridge, 0.0043, 0.0012)
	var mouth := _control_loop(outlet, cartridge - Vector2.ONE * 0.004, 0.0034, 0.0016)
	var throat := _control_loop(outlet, cartridge - Vector2.ONE * 0.0055, 0.0028, -0.010)
	_control_band(back, crest, "cabin_abs", Color("727670"))
	_control_band(crest, mouth, "cabin_abs", Color("898c84"))
	_control_band(mouth, throat, "cabin_abs", Color("676a65"))
	var span := cartridge.x - 0.005
	for k in 5:
		var x := lerpf(-span * 0.39, span * 0.39, k / 4.0)
		var blade := outlet.translated_local(Vector3(x, 0, -0.014)).rotated_local(Vector3.BACK, PI * 0.5)
		_airfoil(blade.rotated_local(Vector3.RIGHT, -0.15), cartridge.y - 0.004, 0.015, Color("535850"))
	for k in 3:
		var y := (k - 1) * (cartridge.y - 0.004) * 0.30
		var blade := outlet.translated_local(Vector3(0, y, 0.0003)).rotated_local(Vector3.RIGHT, 0.12 + angle)
		_airfoil(blade, span, 0.017, Color("5e615b"))
	var slider := outlet.translated_local(Vector3(0.012, 0, 0.0004))
	_control_button(slider, Vector2(0.012, 0.006), 0.0037, 0.0016, Color("7d8078"))
	for i in 3:
		var x := (i - 1) * 0.0021
		_line(slider * Vector3(x, -0.0011, 0.0038), slider * Vector3(x, 0.0011, 0.0038), 0.00075, "cabin_abs", Color("5e625d"))
	# Only the leading arc of the thumbwheel protrudes through this slot.
	var thumb := frame.translated_local(Vector3(-size.x * 0.5 + 0.0039, 0, -0.010))
	var trim := _control_loop(thumb, Vector2(0.0087, 0.038), 0.0031, 0.005)
	_control_cap(thumb, trim, 0.005, "cabin_abs", Color("353a36"))
	var axle := thumb.translated_local(Vector3(-0.0025, 0, -0.006)).rotated_local(Vector3.UP, PI * 0.5)
	_knurled_dial(axle, 0.016, 0.005, Color("83867f"))


func _airfoil(frame: Transform3D, span: float, chord: float, color: Color) -> void:
	# A flattened teardrop section, with a radiused leading edge. The vertical
	# and horizontal rows are separately closed solids with air between them.
	var section := PackedVector2Array([Vector2(0.0001, 0.0011), Vector2(0.0011, 0.0007),
		Vector2(0.0015, -0.0023), Vector2(0.00045, -chord), Vector2(-0.00045, -chord),
		Vector2(-0.0013, -0.0022), Vector2(-0.0010, 0.0007)])
	for i in section.size():
		var j := (i + 1) % section.size()
		var pts: Array[Vector3] = []
		var ns: Array[Vector3] = []
		for pair: Vector2i in [Vector2i(-1, i), Vector2i(1, i), Vector2i(1, j), Vector2i(-1, j)]:
			var p := section[pair.y]
			var tangent := section[(pair.y + 1) % section.size()] - section[posmod(pair.y - 1, section.size())]
			pts.append(frame * Vector3(pair.x * span * 0.5, p.x, p.y))
			ns.append((frame.basis * Vector3(0, -tangent.y, tangent.x)).normalized())
		_smooth_quad(pts, ns, "vent_vanes", color)
		for side: float in [-1, 1]:
			var x := side * span * 0.5
			_triangle(frame * Vector3(x, 0, -chord * 0.28), frame * Vector3(x, section[i].x, section[i].y),
				frame * Vector3(x, section[j].x, section[j].y), "vent_vanes", color, frame.basis.x * side)


func _knurled_dial(frame: Transform3D, radius: float, depth: float, color: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	for profile: Vector3 in [Vector3(0.85, 0, 0), Vector3(1, 0.16, 0.075), Vector3(0.975, 0.79, 0.075), Vector3(0.85, 1.0, 0)]:
		var ring := PackedVector3Array()
		for i in 48:
			var a := i * TAU / 48
			var r := radius * (profile.x - profile.z * (i % 2))
			ring.append(frame * Vector3(r * cos(a), r * sin(a), profile.y * depth))
		rings.append(ring)
	for i in rings.size() - 1:
		# Forward extrusion with a corrugated barrel and a solid bevelled cap.
		_control_band(rings[i], rings[i + 1], "cabin_abs", color)
	_control_cap(frame, rings[-1], depth, "cabin_abs", color.lightened(0.06))


func _cut_panel_face(frame: Transform3D, size: Vector2, holes: Array[Rect2], z: float) -> void:
	var xs: Array[float] = [-size.x * 0.5, size.x * 0.5]
	var ys: Array[float] = [-size.y * 0.5, size.y * 0.5]
	for hole in holes:
		xs.append_array([hole.position.x, hole.end.x])
		ys.append_array([hole.position.y, hole.end.y])
	xs.sort()
	ys.sort()
	for col in xs.size() - 1:
		for row in ys.size() - 1:
			if is_equal_approx(xs[col], xs[col + 1]) or is_equal_approx(ys[row], ys[row + 1]):
				continue
			if _inside_aperture(Vector2(xs[col] + xs[col + 1], ys[row] + ys[row + 1]) * 0.5, holes):
				continue
			_quad(frame * Vector3(xs[col], ys[row], z), frame * Vector3(xs[col + 1], ys[row], z),
				frame * Vector3(xs[col + 1], ys[row + 1], z), frame * Vector3(xs[col], ys[row + 1], z),
				"cabin_abs", Color("575a55"), frame.basis.z)


func _console_well(frame: Transform3D, rect: Rect2, front_z: float, depth: float) -> Transform3D:
	var c := rect.get_center()
	var well := frame.translated_local(Vector3(c.x, c.y, front_z))
	var lip := _control_loop(well, rect.size, 0, 0)
	var rear := _control_loop(well, rect.size - Vector2.ONE * 0.0018, 0.0014, -depth)
	_control_band(lip, rear, "cabin_abs", Color("323733"))
	_control_cap(well, rear, -depth, "cabin_abs", Color("161b19"))
	return well


func _control_print(frame: Transform3D, size: Vector2, ink: Rect2) -> void:
	var uv := PackedVector2Array()
	var pts: Array[Vector3] = []
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		var p := (corner - Vector2.ONE * 0.5) * size * Vector2(1, -1)
		pts.append(frame * Vector3(p.x, p.y, 0))
		uv.append((ink.position + corner * ink.size) / Vector2(1024, 256))
	var n := frame.basis.z.normalized()
	_smooth_quad(pts, [n, n, n, n], "control_ink", Color.WHITE, [], uv)


func _heater_panel(frame: Transform3D, size: Vector2, z: float) -> void:
	var holes: Array[Rect2] = []
	for h: float in [0.09, -0.34]:
		holes.append(Rect2(-size.x * 0.37, size.y * h - 0.0028, size.x * 0.77, 0.0056))
	_cut_panel_face(frame, size, holes, z)
	_control_print(frame.translated_local(Vector3(0, 0, z + 0.00045)), size * Vector2(0.93, 0.97), Rect2(0, 0, 760, 124))
	for i in holes.size():
		var well := _console_well(frame, holes[i], z, 0.0065)
		var slider := well.translated_local(Vector3((-0.32 if i == 0 else -0.28) * size.x, 0, -0.005))
		_control_button(slider, Vector2(0.013, 0.0033), 0.007, 0.001, Color("686961"))
		var cap := slider.translated_local(Vector3(0, 0, 0.0068))
		_control_button(cap, Vector2(0.019, 0.008), 0.006, 0.0024, Color("767871"))
		for k in range(-2, 3):
			var x := k * 0.0028
			_line(cap * Vector3(x, -0.0021, 0.0062), cap * Vector3(x, 0.0021, 0.0062), 0.00072, "cabin_abs", Color("41443e"))


func _glove_box(rect: Rect2) -> void:
	var frame := _console_frame(rect)
	var size := rect.size
	var center := rect.get_center()
	# The separate passenger bolster ends at a dark rolled return above the
	# opening. Its convex face catches the windows while the underside stays in shade.
	var previous := PackedVector3Array()
	for col in 37:
		var t := col / 36.0
		var x := lerpf(rect.position.x - 0.004, rect.end.x + 0.004, t)
		var runout := smoothstep(0, 0.032, t) * (1.0 - smoothstep(0.954, 1, t))
		var section := PackedVector3Array()
		for yz: Vector2 in [Vector2(0.004, 0.0004), Vector2(0.002, 0.0022),
				Vector2(-0.0006, 0.0026), Vector2(-0.0033, 0.0017), Vector2(-0.0054, -0.001)]:
			section.append(_dashboard_face(x, rect.end.y + yz.x * runout, yz.y * runout))
		if not previous.is_empty():
			for j in section.size() - 1:
				_quad(previous[j], previous[j+1], section[j+1], section[j], "vinyl",
					Color("acafa6") if j < 2 else Color("6c716a"), Vector3.BACK)
		previous = section
	var aperture := _glove_contour(center, size, 0, 0)
	var lip := _glove_contour(center, size - Vector2.ONE * 0.006, 0.011, 0.001)
	var return_edge := _glove_contour(center, size - Vector2.ONE * 0.012, 0.012, -0.0038)
	var lid_edge := _glove_contour(center, size - Vector2.ONE * 0.014, 0.009, -0.003)
	var lid_face := _glove_contour(center, size - Vector2.ONE * 0.018, 0.008, -0.001)
	_control_band(aperture, lip, "dashpad", Color("d1d0ca"))
	_control_band(lip, return_edge, "dashpad", Color("b0b0a9"))
	_control_band(return_edge, lid_edge, "cabin_abs", Color("565856"))
	_control_band(lid_edge, lid_face, "dashpad", Color("a7a7a5"))
	_control_cap(frame, lid_face, -0.001, "dashpad", Color("c9c9c5"))
	var latch_rect := Rect2(center.x - 0.031, rect.end.y - 0.031, 0.062, 0.018)
	var latch := _console_frame(latch_rect)
	_control_button(latch, latch_rect.size, 0.0018, 0.0022, Color("373837"))
	_control_button(latch.translated_local(Vector3(0, 0.003, 0.0018)),
		Vector2(0.046, 0.007), 0.003, 0.0015, Color("787877"))


func _glove_contour(center: Vector2, size: Vector2, radius: float, depth: float) -> PackedVector3Array:
	# Subdivide the long edges so the door and its opening follow the passenger
	# fascia all the way around its curved end.
	var local := _control_loop(Transform3D.IDENTITY, size, radius, 0)
	var out := PackedVector3Array()
	for i in local.size():
		var next := (i + 1) % local.size()
		var steps := 10 if i % 4 == 3 else 1
		for k in steps:
			var p := local[i].lerp(local[next], k / float(steps))
			out.append(_dashboard_face(center.x + p.x, center.y + p.y, depth))
	return out


func _over_demister(x: float, row: int) -> bool:
	for span: Vector4 in DEMISTER_SPANS:
		if row >= int(span.z) and row < int(span.w) and x > span.x and x < span.y:
			return true
	return false


func _defrosters() -> void:
	# Each top outlet opens into the dash itself. Smoothly follow the camber
	# of the pad so the scuttle does not cut across the slots at the corners.
	for span: Vector4 in DEMISTER_SPANS:
		var row := int(span.z)
		var corners := PackedVector3Array([_pad_section(span.x, row), _pad_section(span.y, row),
			_pad_section(span.y, int(span.w)), _pad_section(span.x, int(span.w))])
		var across := corners[1] - corners[0]
		var fore := corners[3] - corners[0]
		var normal := fore.cross(across).normalized()
		var frame := Transform3D(Basis(across.normalized(), -fore.normalized(), normal),
			(corners[0] + corners[2]) * 0.5)
		var size := Vector2(across.length(), fore.length())
		var lip := _control_loop(frame, size, 0, 0)
		var edge := _control_loop(frame, size - Vector2(0.007, 0.006), 0.002, -0.0014)
		var well := _control_loop(frame, size - Vector2(0.010, 0.010), 0.002, -0.018)
		_control_band(lip, edge, "dashpad", Color("efeee8"))
		_control_band(edge, well, "cabin_abs", Color("74746f"))
		_control_cap(frame, well, -0.018, "cabin_abs", Color("333531"))
		var count := maxi(3, roundi(size.x / 0.021))
		for i in count:
			var x := (size.x - 0.012) * ((i + 0.5) / count - 0.5)
			var blade := frame.translated_local(Vector3(x, 0, -0.003)).rotated_local(Vector3.BACK, PI * 0.5)
			var tilt := 0.58 * signf(span.x) if row == 6 else 0.24
			_airfoil(blade.rotated_local(Vector3.RIGHT, tilt), size.y - 0.009, 0.010, Color("737671"))


func _column_controls() -> void:
	# Two moulded halves taper from the instrument panel into the wheel hub.
	var profiles: Array[Vector4] = [Vector4(0.175, 0.074, 0.447, -0.293),
		Vector4(0.173, 0.072, 0.452, -0.258), Vector4(0.147, 0.069, 0.459, -0.245),
		Vector4(0.112, 0.068, 0.471, -0.226), Vector4(0.090, 0.066, 0.480, -0.204),
		Vector4(0.084, 0.063, 0.482, -0.201)]
	var previous := PackedVector3Array()
	for k in profiles.size():
		var profile := profiles[k]
		var frame := Transform3D(Basis.IDENTITY, Vector3(Cockpit.DIAL_CENTER.x, profile.z, profile.w))
		var ring := _control_loop(frame, Vector2(profile.x, profile.y), 0.012, 0)
		if k > 0:
			_control_band(previous, ring, "vinyl", Color("c4c5bf"))
			for side: float in [-1.0, 1.0]:
				var prev := profiles[k - 1]
				var a := Vector3(Cockpit.DIAL_CENTER.x + side * prev.x * 0.5, prev.z - 0.009, prev.w)
				var b := Vector3(Cockpit.DIAL_CENTER.x + side * profile.x * 0.5, profile.z - 0.009, profile.w)
				_tube(a, b, 0.0014, 0.0014, "cabin_abs", Color("515451"), 6)
		if k == profiles.size() - 1:
			_control_cap(frame, ring, 0, "vinyl", Color("acafa8"))
		previous = ring
	var hub := Vector3(-0.34, 0.502, -0.196)
	var axis := Basis(Vector3.RIGHT, -0.29).z
	_tube(hub - axis * 0.039, hub - axis * 0.021, 0.034, 0.033, "vinyl", Color("91958f"), 28)
	_tube(hub - axis * 0.021, hub + axis * 0.020, 0.032, 0.028, "grip", Color("a9aaa3"), 28)
	for side: float in [-1, 1]:
		var pivot := Vector3(-0.34 + side * 0.033, 0.480, -0.250)
		var frame := Transform3D(Basis.from_scale(Vector3(side, 1, 1)), pivot)
		var lift := 0.037 if side > 0 else 0.024
		_moulded_bar(frame, [Vector4(0, 0.007, -0.006, 0.001),
			Vector4(0.022, 0.010, -0.004, 0.004), Vector4(0.037, lift * 0.65, lift * 0.30, 0.010),
			Vector4(0.045, lift * 0.84, lift * 0.49, 0.015), Vector4(0.062, lift, lift - 0.010, 0.022),
			Vector4(0.102, lift + 0.005, lift - 0.004, 0.027), Vector4(0.125, lift + 0.011, lift - 0.003, 0.030),
			Vector4(0.131, lift + 0.013, lift - 0.004, 0.031), Vector4(0.151, lift + 0.013, lift - 0.004, 0.031),
			Vector4(0.153, lift + 0.011, lift - 0.002, 0.0295)], 0.012, 0.0028, "vinyl", Color("c6c7c1"))
		var legend := frame.translated_local(Vector3(0.141, lift + 0.0045, 0.0311))
		if side > 0:
			_stalk_ink(legend, PackedVector2Array([Vector2(-5, 2.0), Vector2(-2, 3.2), Vector2(2, 3.2),
				Vector2(5, 2.0), Vector2(2.4, -2.3), Vector2(-2.4, -2.3), Vector2(-5, 2.0)]))
			_stalk_ink(legend, PackedVector2Array([Vector2(0, -3.8), Vector2(-2.6, 0.8)]))
		else:
			for arrow: float in [-1.0, 1.0]:
				var tip := Vector2(arrow * 5.5, 0)
				_stalk_ink(legend, PackedVector2Array([Vector2(arrow * 0.7, 0), tip]))
				_stalk_ink(legend, PackedVector2Array([Vector2(arrow * 2.8, 2.3), tip, Vector2(arrow * 2.8, -2.3)]))
	_ignition_key()


func _ignition_key() -> void:
	# A die-cast boss meets the column shroud, then a stepped polished lip
	# surrounds the lock. Model the steel blade, moulded bow and open split ring.
	var mount := Cockpit.ignition_mount()
	for pair: Vector4 in [Vector4(-0.011, 0.001, 0.019, 0.018), Vector4(0.001, 0.0047, 0.018, 0.017)]:
		_tube(mount * (Vector3.BACK * pair.x), mount * (Vector3.BACK * pair.y), pair.z, pair.w, "cabin_abs", Color("858781"), 28)
	var escutcheon := mount.translated_local(Vector3.BACK * Cockpit.IGNITION_LIP_DEPTH)
	_tube(escutcheon.origin, escutcheon * Vector3(0, 0, 0.0021), 0.014, 0.0133, "chrome", Color("bdbcb4"), 36)
	var key := Cockpit.ignition_key()
	_control_button(key, Vector2(0.012, 0.0030), 0.0008, 0.0008, Color("292b29"))
	_moulded_bar(key.rotated_local(Vector3.UP, -PI * 0.5),
		[Vector4(0.0008, 0.0037, -0.0037, 0.001), Vector4(0.011, 0.0037, -0.0037, 0.001),
		Vector4(0.014, 0.0054, -0.0054, 0.001)], 0.0022, 0.0004, "steel", Color("b5b6ac"))
	# Build the flat faces around the keyring hole so it remains an opening
	# when seen from either side of the car.
	var bow := Cockpit.ignition_bow()
	var eye := bow.translated_local(Cockpit.KEY_RING_EYE)
	var rim := _control_loop(bow, Vector2(0.028, 0.023), 0.0055, 0.0035)
	var back := _control_loop(bow, Vector2(0.028, 0.023), 0.0055, -0.0035)
	var hole := _control_loop(eye, Vector2(0.005, 0.011), 0.0022, 0.0035)
	var exit_ring := _control_loop(eye, Vector2(0.005, 0.011), 0.0022, -0.0035)
	_control_band(back, rim, "vinyl", Color("888c85"))
	_control_band(rim, hole, "vinyl", Color("a4a69b"))
	_control_band(hole, exit_ring, "cabin_abs", Color("686b65"))
	_control_band(exit_ring, back, "vinyl", Color("9a9c94"))
	var ring_radius := 0.0104
	# The moving ring is authored around the top of its loop, at the key's eye.
	var center := Vector3.DOWN * ring_radius
	for i in 28:
		var t := TAU * i / 28.0
		var t_next := TAU * (i + 1) / 28.0
		var a := center + (Vector3.UP * cos(t) + bow.basis.z * sin(t)) * ring_radius
		var b := center + (Vector3.UP * cos(t_next) + bow.basis.z * sin(t_next)) * ring_radius
		_tube(a, b, 0.00065, 0.00065, "key_ring", Color("bbb9ae"), 6)


# Millimetre-scale pad printing on the flat of each switch paddle.
func _stalk_ink(frame: Transform3D, path: PackedVector2Array) -> void:
	for i in path.size() - 1:
		var a := path[i] * 0.001
		var b := path[i + 1] * 0.001
		var dir := (b - a).normalized()
		var width := Vector2(-dir.y, dir.x) * 0.00055
		var points: Array[Vector3] = []
		for xy: Vector2 in [a - width, a + width, b + width, b - width]:
			points.append(frame * Vector3(xy.x, xy.y, 0))
		_smooth_quad(points, [frame.basis.z, frame.basis.z, frame.basis.z, frame.basis.z], "visor_trim", Color("e0dfd5"))


func _instrument_hood() -> void:
	var sides := 72
	# Outside pressing, narrow lip, detachable black fascia, then the tunnel to
	# the gauge glass. The lower half of the same fascia carries the switches.
	var shells: Array[Vector4] = [Vector4(0.198, 0.072, 0.428, -0.568),
		Vector4(0.212, 0.100, 0.473, -0.505), Vector4(0.215, 0.128, 0.498, -0.433),
		Vector4(0.213, 0.139, 0.505, -0.341), Vector4(0.212, 0.142, 0.507, -0.283),
		Vector4(0.209, 0.142, 0.507, -0.271), Vector4(0.203, 0.137, 0.507, -0.269),
		Vector4(0.201, 0.135, 0.507, -0.272), Vector4(0.199, 0.133, 0.507, -0.271),
		Vector4(0.179, 0.077, 0.546, -0.271), Vector4(0.176, 0.075, 0.546, -0.274),
		Vector4(0.170, 0.069, 0.546, -0.304), Vector4(0.163, 0.064, 0.546, -0.345),
		Vector4(0.160, 0.061, 0.546, -0.363)]
	for ring in shells.size() - 1:
		for segment in sides:
			var pts: Array[Vector3] = []
			var ns: Array[Vector3] = []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var theta := TAU * (segment + c.x) / sides
				var k := ring + c.y
				var tangent := _hood_station(shells[k], theta + 0.003) - _hood_station(shells[k], theta - 0.003)
				var depth := _hood_station(shells[mini(k + 1, shells.size() - 1)], theta) - _hood_station(shells[maxi(k - 1, 0)], theta)
				pts.append(_hood_station(shells[k], theta))
				# The removable face is planar. Its bevels have their own light break.
				ns.append(Vector3(0, -0.075, 1).normalized() if k in [8, 9] else tangent.cross(depth).normalized())
			var material := "dashpad" if ring < 6 else "cabin_abs"
			var color := Color("efece5")
			# Below the wheel the housing is finished by the dark knee liner.
			# Keep the light-coloured pad on the visible brow and cheeks.
			if ring < 6 and sin(TAU * (segment + 0.5) / sides) < -0.78:
				material = "vinyl"
				color = Color("91948e")
			elif ring == 6:
				color = Color("424440")
			elif ring >= 7:
				material = "cabin_abs"
				color = Color("797c75") if ring < 10 else Color("6b6d66")
			_smooth_quad(pts, ns, material, color)
	for segment in sides:
		var near_scuttle := _hood_station(shells[0], TAU * segment / sides)
		var next_scuttle := _hood_station(shells[0], TAU * (segment + 1) / sides)
		_triangle(near_scuttle, next_scuttle, Vector3(Cockpit.DIAL_CENTER.x, shells[0].z, shells[0].w),
			"dashpad", Color("dfded7"), Vector3.FORWARD)
		var a := _hood_station(shells[-1], TAU * segment / sides)
		var b := _hood_station(shells[-1], TAU * (segment + 1) / sides)
		_triangle(a, b, Vector3(Cockpit.DIAL_CENTER.x, 0.546, -0.370), "cabin_abs", Color("393c38"), Vector3.BACK)
	# The mounting screws live in the underside of the shroud above the glass.
	for side: float in [-1, 1]:
		var normal := Vector3(0, -0.93, 0.37).normalized()
		var front := Vector3(Cockpit.DIAL_CENTER.x + side * 0.104, 0.6145, -0.316)
		_tube(front - normal * 0.0016, front + normal * 0.0007, 0.005, 0.004, "cabin_abs", Color("777871"), 16)
		_tube(front + normal * 0.0007, front + normal * 0.0014, 0.0032, 0.0029, "steel", Color("827f75"), 16)
		var axis := Vector3.RIGHT * 0.002
		for j in 2:
			var center := front + normal * 0.0015
			_shut_line(center - axis, center + axis, normal, 0.0007, Color("393a36"))
			axis = normal.cross(axis)
	_cluster_switches()


func _cluster_switches() -> void:
	var mount := Basis(Vector3.RIGHT, -atan(0.17))
	for side: float in [-1, 1]:
		var y := 0.428
		var panel := Transform3D(mount, Vector3(Cockpit.DIAL_CENTER.x + side * 0.158, y, -0.270 - 0.17 * (y - 0.497)))
		_control_button(panel, Vector2(0.065, 0.085), 0.0022, 0.0030, Color("353734"))
		for row in 3:
			var socket := panel.translated_local(Vector3(0, 0.027 - 0.026 * row, 0.0022))
			var height := 0.004 if row > 0 else 0.008
			var rocker := socket.rotated_local(Vector3.RIGHT, -0.09 if row == 0 else 0.0)
			_control_button(rocker, Vector2(0.061, 0.023), height, 0.0018, Color("656966") if row == 0 else Color("555955"))
			if row == 0 and side > 0:
				var hazard := rocker.translated_local(Vector3(0.014, 0, height))
				var cap := _control_loop(hazard, Vector2(0.028, 0.023), 0.0026, 0.003)
				_control_band(_control_loop(hazard, Vector2(0.031, 0.025), 0.003, 0), cap, "bumper", Color("cd493f"))
				_control_cap(hazard, cap, 0.003, "bumper", Color("fa5542"))
				var triangle := PackedVector2Array([Vector2(-0.008, -0.005), Vector2(0, 0.007), Vector2(0.008, -0.005)])
				for i in 3:
					var a := triangle[i]
					var b := triangle[(i + 1) % 3]
					_line(hazard * Vector3(a.x, a.y, 0.0036), hazard * Vector3(b.x, b.y, 0.0036),
						0.0012, "horn_lettering", Color("e7ddcc"))


func _hood_station(section: Vector4, angle: float) -> Vector3:
	# The Gol's binnacle is folded from a trapezoid with flat cheeks and
	# a narrow radius at the brow. Keep the four flats even on the inner lip.
	var dx := cos(angle)
	var dy := sin(angle)
	var quadrant := atan2(absf(dy), absf(dx)) / (PI * 0.5)
	var point: Vector2
	if quadrant < 0.40:
		point = Vector2(1, 0.89 * quadrant / 0.40)
	elif quadrant < 0.56:
		var fillet := (quadrant - 0.40) / 0.16 * PI * 0.5
		point = Vector2(0.946 + 0.054 * cos(fillet), 0.89 + 0.11 * sin(fillet))
	else:
		point = Vector2(0.946 * (1.0 - quadrant) / 0.44, 1.0)
	var y := point.y * signf(dy)
	# The upper crown tapers toward the glass. Down at switch height
	# the shoulders flatten and tuck into the kick trim.
	var taper := 0.105 * smoothstep(-0.35, 1.0, y) - 0.014 * (1.0 - smoothstep(-1.0, -0.45, y))
	var x := point.x * signf(dx) * (1.0 - taper)
	var height := section.z + y * section.y
	# The lower return rises around the column and drops under the switch
	# banks on either side. This also breaks up the highlight across the knees.
	height += 0.035 * (1.0 - smoothstep(0.105, 0.153, absf(x * section.x))) * (1.0 - smoothstep(0.378, 0.440, height))
	var brow := smoothstep(0.485, 0.635, height) * 0.034
	return Vector3(Cockpit.DIAL_CENTER.x + x * section.x, height, section.w - 0.17 * (height - 0.497) + brow)


func _printed_face(center: Vector3, size: Vector2, label: String, side := 1.0) -> void:
	var points: Array[Vector3] = []
	var uv := PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	for corner in uv:
		points.append(center + Vector3(side * (corner.x - 0.5) * size.x, (0.5 - corner.y) * size.y, 0))
	var normal := Vector3.BACK * side
	_smooth_quad(points, [normal, normal, normal, normal], label, Color.WHITE, [], uv)


# The card, waist pad and window ledge are a single pressing. The optical
# texture here is just vinyl grain: moving across the car changes every highlight.
func _door_skin_x(z: float, y: float) -> float:
	var u := inverse_lerp(-0.641, 0.555, z)
	var v := (0.435 + u * 0.019 - y) / 0.344
	var front := 0.039 * (1.0 - smoothstep(0.15, 0.41, u)) * smoothstep(0.0, 0.14, v)
	var roll := 0.031 * (1.0 - smoothstep(-0.025, 0.09, v))
	roll -= 0.009 * exp(-pow((v - 0.094) / 0.070, 2.0))
	var welt := 0.0028 * exp(-pow((v - 0.201) / 0.018, 2.0))
	var foot := -0.011 * exp(-pow((v - 0.89) / 0.065, 2.0))
	return 0.684 + front + roll + welt + foot + 0.005 * cos(PI * u)


func _door_surface(u: float, v: float, side: float) -> Vector3:
	var z := lerpf(-0.641, 0.555, u)
	var y := 0.435 + u * 0.019 - v * 0.344
	return Vector3(side * (_door_skin_x(z, y) + _door_release_depth(z, y)), y, z)


func _door_release_depth(z: float, y: float) -> float:
	var radius := Vector2((z + 0.073) / 0.068, (y - 0.324) / 0.030)
	var contour := pow(absf(radius.x), 4) + pow(absf(radius.y), 4)
	return 0.025 * (1.0 - smoothstep(0.68, 1.52, contour))


# Subdivide in physical space. Sharing the sampled normals across quads also
# preserves the rolled shoulders where the panel is seen almost edge-on.
func _door_grid(sample: Callable, columns: int, rows: PackedFloat32Array, orientation: float,
		finish: String, tint: Color, uv_extent := Vector2.ZERO) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var coords := PackedVector2Array()
	for v in rows:
		for col in columns + 1:
			var u := float(col) / columns
			var p: Vector3 = sample.call(u, v)
			var along: Vector3 = sample.call(u + 0.0007, v) - sample.call(u - 0.0007, v)
			var across: Vector3 = sample.call(u, v + 0.0007) - sample.call(u, v - 0.0007)
			points.append(p)
			normals.append(along.cross(across).normalized() * orientation)
			coords.append(Vector2(p.z, -p.y) * 7.0 if uv_extent == Vector2.ZERO else Vector2(u, v) * uv_extent)
	for row in rows.size() - 1:
		for col in columns:
			var a := row * (columns + 1) + col
			var b := a + columns + 1
			_smooth_quad([points[a], points[a + 1], points[b + 1], points[b]],
				[normals[a], normals[a + 1], normals[b + 1], normals[b]], finish, tint, [],
				PackedVector2Array([coords[a], coords[a + 1], coords[b + 1], coords[b]]))


func _door_insert(u: float, v: float, side: float) -> Vector3:
	var edge := clampf(minf(v, 1.0 - v) / 0.085, 0.0, 1.0)
	var corner := (1.0 - sqrt(maxf(0.0, 1.0 - pow(1.0 - edge, 2.0)))) * 0.010
	var z := lerpf(-0.419 + corner + 0.089 * v, 0.508 - corner - 0.009 * v, u)
	var y := lerpf(0.365 + 0.013 * u, 0.277 + 0.012 * u, v)
	var hem := minf(minf(u, 1.0 - u) * 0.82, minf(v, 1.0 - v) * 0.088)
	# A heat-stamped bead surrounds the trapezoidal vinyl panel and latch.
	var height := 0.0008 + 0.0028 * smoothstep(0.002, 0.009, hem)
	height += 0.0023 * exp(-pow((hem - 0.0019) / 0.0015, 2))
	return Vector3(side * (_door_skin_x(z, y) + _door_release_depth(z, y) - height), y, z)


func _door_pull_ring(side: float, span: Vector2, depth: float, height: float, radius: float) -> PackedVector3Array:
	var loop := _control_loop(Transform3D.IDENTITY, span, radius, 0)
	var ring := PackedVector3Array()
	for point in loop:
		var z := 0.088 + side * point.x
		var y := height + (z - 0.088) * 0.036
		ring.append(Vector3(side * (_door_skin_x(z, y) - depth + point.y), y, z))
	return ring


func _door_pull(side: float) -> void:
	# The Gol's pull is a bolted, hollow polypropylene armrest. Its broad
	# front rail turns into the mounting posts at either end of the recess.
	var rings: Array[PackedVector3Array] = []
	for shape: Vector4 in [Vector4(0.261, 0.039, 0.021, 0.204), Vector4(0.277, 0.053, 0.023, 0.211),
			Vector4(0.282, 0.061, 0.026, 0.237), Vector4(0.280, 0.064, 0.027, 0.251),
			Vector4(0.276, 0.062, 0.027, 0.255), Vector4(0.248, 0.035, 0.022, 0.255),
			Vector4(0.243, 0.033, 0.022, 0.252), Vector4(0.226, 0.024, 0.020, 0.225),
			Vector4(0.221, 0.021, 0.020, 0.223)]:
		rings.append(_door_pull_ring(side, Vector2(shape.x, shape.y), shape.z, shape.w, 0.010))
	for k in rings.size() - 1:
		var shade := Color("787b75") if k < 6 else Color("585c56")
		_control_band(rings[k], rings[k + 1], "cabin_abs", shade)
	for end: int in [0, rings.size() - 1]:
		var ring := rings[end]
		var center := (ring[0] + ring[8]) * 0.5
		for i in ring.size():
			_triangle(center, ring[i], ring[(i + 1) % ring.size()], "cabin_abs", Color("50534f"),
				Vector3.DOWN if end == 0 else Vector3.UP)


func _door_pocket(u: float, v: float, side: float) -> Vector3:
	var z := lerpf(-0.265, 0.415, u)
	var mouth := 0.192 + 0.022 * smoothstep(0.22, 0.73, u)
	var y := lerpf(mouth, 0.113 + 0.005 * u, v)
	var ends := smoothstep(0.0, 0.085, u) * (1.0 - smoothstep(0.88, 1.0, u))
	var depth := ends * (0.022 * (1.0 - smoothstep(0.47, 1.0, v)) + 0.002
		+ 0.003 * exp(-pow((v - 0.07) / 0.07, 2.0)))
	return Vector3(side * (_door_skin_x(z, y) - depth), y, z)


# Nested rounded rims follow the card's curvature. Their signed depth is
# measured from the pressing, so a bowl can sit behind its surrounding flange.
func _door_bezel(side: float, center: Vector2, radii: Vector2, section: PackedVector2Array,
		power: float, finish: String, color: Color, close: bool) -> void:
	var previous := PackedVector3Array()
	var toward := Vector3.LEFT * side
	for row in section.size():
		var ring := PackedVector3Array()
		for i in 32:
			var angle := i * TAU / 32.0
			var yz := center + radii * section[row].x * Vector2(signf(cos(angle)) * pow(absf(cos(angle)), power),
				signf(sin(angle)) * pow(absf(sin(angle)), power))
			ring.append(Vector3(side * (_door_skin_x(yz.x, yz.y) - section[row].y), yz.y, yz.x))
		if row > 0:
			var rise := section[row].y - section[row - 1].y
			var run := (section[row - 1].x - section[row].x) * radii.y
			for i in ring.size():
				var j := (i + 1) % ring.size()
				var radial_a := Vector3(0, (ring[i].y - center.y) / radii.y, (ring[i].z - center.x) / radii.x).normalized()
				var radial_b := Vector3(0, (ring[j].y - center.y) / radii.y, (ring[j].z - center.x) / radii.x).normalized()
				var a := (toward * run + radial_a * rise).normalized()
				var b := (toward * run + radial_b * rise).normalized()
				_smooth_quad([previous[i], previous[j], ring[j], ring[i]], [a, b, b, a], finish, color)
		previous = ring
	if close:
		var p := Vector3(side * (_door_skin_x(center.x, center.y) - section[-1].y), center.y, center.x)
		for i in previous.size():
			_triangle(previous[i], previous[(i + 1) % previous.size()], p, finish, color, toward)


func _door_lever(side: float, a: Vector2, b: Vector2, depths: Vector2, widths: Vector2, tint: Color) -> void:
	var tangent := (b - a).normalized()
	var across := Vector2(-tangent.y, tangent.x)
	var rings: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for u: float in [0.0, 0.05, 0.19, 0.50, 0.84, 0.96, 1.0]:
		var center := a.lerp(b, u)
		var end_curve := 0.68 + 0.32 * smoothstep(0.0, 0.075, minf(u, 1.0 - u))
		var width := lerpf(widths.x, widths.y, u) * end_curve
		var thickness := (0.0045 + 0.0015 * sin(PI * u)) * end_curve
		var depth := lerpf(depths.x, depths.y, u) + 0.003 * sin(PI * u)
		var ring := PackedVector3Array()
		var ns := PackedVector3Array()
		for i in 12:
			var angle := i * TAU / 12.0
			var yz := center + across * width * sin(angle)
			ring.append(Vector3(side * (_door_skin_x(yz.x, yz.y) - depth - thickness * cos(angle)), yz.y, yz.x))
			ns.append(Vector3(-side * cos(angle) / thickness, across.y * sin(angle) / width, across.x * sin(angle) / width).normalized())
		rings.append(ring)
		normals.append(ns)
	for row in rings.size() - 1:
		for i in 12:
			var j := (i + 1) % 12
			_smooth_quad([rings[row][i], rings[row][j], rings[row + 1][j], rings[row + 1][i]],
				[normals[row][i], normals[row][j], normals[row + 1][j], normals[row + 1][i]], "cabin_abs", tint)
	for end in [0, -1]:
		var ring := rings[end]
		var outward := Vector3(0, tangent.y, tangent.x) * (-1.0 if end == 0 else 1.0)
		for i in range(1, ring.size() - 1):
			_triangle(ring[0], ring[i], ring[i + 1], "cabin_abs", tint, outward)


func _rear_quarter_lining(u: float, v: float, side: float) -> Vector3:
	# The rear card closes over the wheel housing and joins the bottom of
	# the fixed quarter-light. Its lower edge climbs over the wheel arch.
	var z := lerpf(0.565 + 0.036 * v, 1.674 - 0.064 * v, u)
	var arch := exp(-pow((z - REAR_AXLE) / 0.32, 2.0))
	var top := 0.444 + 0.009 * u
	var y := lerpf(top, 0.107 + 0.144 * arch, v)
	var roll := 0.030 * (1.0 - smoothstep(0.0, 0.11, v))
	roll -= 0.019 * exp(-pow((v - 0.14) / 0.10, 2.0))
	var emboss := 0.007 * smoothstep(0.22, 0.30, v) * (1.0 - smoothstep(0.71, 0.82, v))
	var x := 0.687 + roll + emboss + 0.012 * u - 0.028 * arch * smoothstep(0.55, 1.0, v)
	return Vector3(side * x, y, z)


func _door_trim(side: float) -> void:
	var waist := PackedFloat32Array([0, 0.025, 0.052, 0.08, 0.108, 0.145, 0.178, 0.199, 0.215,
		0.232, 0.265, 0.31, 0.36, 0.42, 0.51, 0.63, 0.74, 0.82, 0.86, 0.90, 0.94, 1])
	_door_grid(_door_surface.bind(side), 64, waist, -side, "door_card", Color("b4b5ad"))
	var cloth_rows := PackedFloat32Array([0, 0.018, 0.035, 0.052, 0.074, 0.10, 0.16, 0.42, 0.66, 0.84, 0.90, 0.926, 0.948, 0.965, 0.982, 1])
	_door_grid(_door_insert.bind(side), 56, cloth_rows, -side, "door_card", Color("aeb0a8"))
	_door_pull(side)
	_door_grid(_door_pocket.bind(side), 24, PackedFloat32Array([0, 0.07, 0.14, 0.31, 0.53, 0.72, 0.90, 1]),
		-side, "door_card", Color("bbc0c0"))
	# The inner return and the rolled lip leave a visible opening to the map bin.
	for i in 24:
		var a := _door_pocket(i / 24.0, 0, side)
		var b := _door_pocket((i + 1) / 24.0, 0, side)
		var drop := Vector3(side * 0.005, -0.044, 0)
		_quad(a, b, b + drop, a + drop, "vinyl", Color("90928e"), Vector3.RIGHT * side)
		_tube(a, b, 0.0023, 0.0023, "grip", Color("bfc2be"), 8)
	# Flocked belt seal and inner wiping lip sit at the lower edge of the glass.
	for i in 8:
		var a := _door_surface(i / 8.0, 0, side)
		var b := _door_surface((i + 1) / 8.0, 0, side)
		var toe := Vector3(side * 0.004, 0.008, 0)
		_quad(a, b, b + toe, a + toe, "cabin_abs", Color("565b5b"), Vector3.LEFT * side)
		_tube(a + toe, b + toe, 0.0028, 0.0028, "cabin_abs", Color("646763"), 8)

	var latch := Vector2(-0.073, 0.324)
	_door_bezel(side, latch, Vector2(0.067, 0.029), PackedVector2Array([Vector2(1.0, 0.0036), Vector2(0.97, 0.0052),
		Vector2(0.90, 0.0065), Vector2(0.84, 0.0055), Vector2(0.77, -0.007), Vector2(0.60, -0.012)]),
		0.24, "cabin_abs", Color("737671"), true)
	_door_lever(side, latch + Vector2(-0.049, 0.007), latch + Vector2(0.034, -0.005),
		Vector2(-0.006, 0.003), Vector2(0.009, 0.006), Color("888c85"))
	# Splined boss, pressed arm and freely spinning finger knob on the winder.
	var crank := Vector2(-0.334, 0.279)
	var knob := crank + Vector2(-0.061, -0.053)
	_door_bezel(side, crank, Vector2(0.027, 0.027), PackedVector2Array([Vector2(1, 0.014),
		Vector2(0.93, 0.019), Vector2(0.71, 0.020), Vector2(0.64, 0.030), Vector2(0.57, 0.032)]),
		1.0, "cabin_abs", Color("757973"), true)
	_door_lever(side, crank, knob, Vector2(0.029, 0.043), Vector2(0.013, 0.008), Color("787b74"))
	_door_bezel(side, knob, Vector2(0.014, 0.014), PackedVector2Array([Vector2(0.64, 0.041),
		Vector2(0.76, 0.048), Vector2(1.0, 0.051), Vector2(0.97, 0.061), Vector2(0.81, 0.065)]),
		1.0, "grip", Color("d1d3cc"), true)
	var lock := _door_surface(0.911, 0.012, side)
	_tube(lock, lock + Vector3.UP * 0.004, 0.008, 0.0068, "cabin_abs", Color("676963"), 16)
	_tube(lock + Vector3.UP * 0.002, lock + Vector3.UP * 0.022, 0.0034, 0.0036, "cabin_abs", Color("686b66"))
	_tube(lock + Vector3.UP * 0.021, lock + Vector3.UP * 0.025, 0.0049, 0.0039, "cabin_abs", Color("868780"))
	_door_grid(_rear_quarter_lining.bind(side), 18, PackedFloat32Array([0, 0.04, 0.09, 0.14, 0.19, 0.23, 0.29, 0.34, 0.51, 0.70, 0.77, 0.84, 1]),
		-side, "door_card", Color("b4b6ad"))


func _tube(a: Vector3, b: Vector3, r0: float, r1: float, label: String, color: Color, sides := 14) -> void:
	var axis := (b - a).normalized()
	var right := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := right.cross(axis)
	for i in sides:
		var t := TAU * i / sides
		var next := TAU * (i + 1) / sides
		var n0 := right * cos(t) + up * sin(t)
		var n1 := right * cos(next) + up * sin(next)
		_smooth_quad([a + n0 * r0, a + n1 * r0, b + n1 * r1, b + n0 * r1], [n0, n1, n1, n0], label, color)
		_triangle(b, b + n1 * r1, b + n0 * r1, label, color, axis)
		_triangle(a, a + n1 * r0, a + n0 * r0, label, color, -axis)


func _visor(x: float) -> void:
	var side := signf(x)
	# The thin welded visor tapers against the A-pillar. Its inner pivot pin
	# crosses the notch at the leading edge where the spring clip catches it.
	var corners := PackedVector2Array([Vector2(-0.184, -0.057), Vector2(-0.154, -0.060),
		Vector2(-0.151, -0.051), Vector2(-0.128, -0.051), Vector2(-0.125, -0.061),
		Vector2(0.148, -0.067), Vector2(0.169, -0.057), Vector2(0.184, 0.043),
		Vector2(0.174, 0.061), Vector2(-0.143, 0.068), Vector2(-0.181, 0.052)])
	var outline := PackedVector2Array()
	for i in corners.size():
		var prev := corners[posmod(i - 1, corners.size())]
		var next := corners[(i + 1) % corners.size()]
		var radius := 0.003 if i in [1, 2, 3, 4] else 0.011
		var first := corners[i].move_toward(prev, radius)
		var last := corners[i].move_toward(next, radius)
		for k in 5:
			var t := k / 4.0
			outline.append(first.lerp(corners[i], t).lerp(corners[i].lerp(last, t), t))
	var rings: Array[PackedVector3Array] = []
	for section: Vector2 in [Vector2(0.006, -0.005), Vector2(0.0033, -0.0048), Vector2(0.0024, -0.0023),
			Vector2(0.0005, -0.0020), Vector2(0, -0.0011), Vector2(0, 0.0007), Vector2(0.003, 0.004)]:
		var ring := PackedVector3Array()
		for i in outline.size():
			var tangent := ((outline[i] - outline[posmod(i - 1, outline.size())]).normalized()
				+ (outline[(i + 1) % outline.size()] - outline[i]).normalized()).normalized()
			var xy := outline[i] + Vector2(-tangent.y, tangent.x) * section.x
			ring.append(_visor_point(x, xy, section.y))
		rings.append(ring)
	for row in rings.size() - 1:
		for i in outline.size():
			var j := (i + 1) % outline.size()
			var a := rings[row][i]
			var b := rings[row][j]
			var c := rings[row + 1][j]
			var d := rings[row + 1][i]
			_quad(a, b, c, d, "door_card", Color("d6d5c8") if row != 2 else Color("a4a59b"),
				(d - a).cross(b - a) * side)
	var indices := Geometry2D.triangulate_polygon(outline)
	for end: int in [0, rings.size() - 1]:
		var normal := Vector3.DOWN if end == 0 else Vector3.UP
		for i in range(0, indices.size(), 3):
			var ring := rings[end]
			_triangle(ring[indices[i]], ring[indices[i + 1]], ring[indices[i + 2]], "door_card", Color("d8d6ca"), normal)
	var pivot := _visor_point(x, Vector2(0.151, -0.056), 0)
	var joint := pivot + Vector3(side * 0.031, 0, -0.004)
	_tube(pivot, joint, 0.0043, 0.0043, "steel", Color("a6a399"), 12)
	_tube(joint, joint + Vector3(side * 0.005, 0.012, -0.004), 0.0045, 0.0055, "visor_trim", Color("bfc0b3"), 12)
	_rounded_box(joint + Vector3(side * 0.005, 0.014, -0.003), Vector3(0.025, 0.007, 0.027), 0.0033, "visor_trim", Color("bebdb2"))
	var pin := _visor_point(x, Vector2(-0.140, -0.057), 0)
	_tube(pin - Vector3.RIGHT * 0.016, pin + Vector3.RIGHT * 0.016, 0.0025, 0.0025, "steel", Color("a19e94"), 12)
	_rounded_box(pin + Vector3(0, 0.012, -0.002), Vector3(0.017, 0.008, 0.017), 0.0035, "visor_trim", Color("c4c4b6"))
	_rounded_box(pin + Vector3(0, 0.004, -0.004), Vector3(0.010, 0.015, 0.008), 0.0032, "visor_trim", Color("c4c4b6"))
	_rounded_box(pin + Vector3(0, -0.002, -0.001), Vector3(0.010, 0.004, 0.009), 0.0018, "visor_trim", Color("c4c4b6"))


func _visor_point(x: float, xy: Vector2, thickness: float) -> Vector3:
	var width := x + signf(x) * xy.x
	var depth := -0.066 + xy.y
	var v := clampf(inverse_lerp(FRONT_GLASS_TOP.z, HATCH_GLASS_TOP.z, depth), 0, 1)
	var lining := _roof_point(width / lerpf(FRONT_GLASS_TOP.x, HATCH_GLASS_TOP.x, v), v).y - 0.018
	var clearance := lerpf(0.014, 0.006, smoothstep(-0.067, 0.068, xy.y))
	return Vector3(width, lining - clearance + thickness, depth)


func _shift_knob() -> void:
	# The elongated shift handle tapers into the stalk. The inset legend
	# follows the rounded crown and tips slightly towards the driver's seat.
	var center := Vector3(0, 0.466, 0.040)
	var plane := Basis(Vector3.RIGHT, 0.19)
	var profile := PackedVector2Array([Vector2(0.009, -0.048), Vector2(0.011, -0.046),
		Vector2(0.013, -0.037), Vector2(0.016, -0.018), Vector2(0.0198, 0.000),
		Vector2(0.021, 0.010), Vector2(0.0199, 0.016), Vector2(0.017, 0.0205),
		Vector2(0.0149, 0.0223), Vector2(0.0143, 0.0222), Vector2(0.009, 0.0237), Vector2(0.0, 0.0243)])
	for row in profile.size() - 1:
		for i in 36:
			var pts: Array[Vector3] = []
			var ns: Array[Vector3] = []
			var uv := PackedVector2Array()
			var crown := row >= 9
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var k := row + c.y
				var angle := TAU * (i + c.x) / 36.0
				var radial := Vector3(cos(angle), 0, sin(angle))
				var section := profile[k]
				var tangent := profile[mini(k + 1, profile.size() - 1)] - profile[maxi(k - 1, 0)]
				pts.append(center + plane * (radial * Vector3(1.10, 0, 1.17) * section.x + Vector3.UP * section.y))
				ns.append(plane * (radial * tangent.y - Vector3.UP * tangent.x).normalized())
				uv.append(_control_uv(Vector2(0.50, 0.49) + Vector2(radial.x, radial.z) * (section.x / 0.0143) * 0.40, 3))
			_smooth_quad(pts, ns, "controls" if crown else "grip", Color("d0d2cf") if crown else Color("b1b3af"), [], uv if crown else PackedVector2Array())


# Each station describes the lateral position, upper and lower edge and the
# height of the crown towards the driver. Both the horn bar and the stalks
# have rolled edges and a slightly convex face left by the mould.
func _moulded_bar(frame: Transform3D, sections: Array[Vector4], thickness: float, bevel: float,
		label: String, tint: Color, flank_cut := 0.0) -> void:
	var rings: Array[PackedVector3Array] = []
	var unwrap: Array[PackedFloat32Array] = []
	for section in sections:
		var top := section.y
		var bottom := section.z
		var front := section.w
		var back := front - thickness
		var mid := (top + bottom) * 0.5
		var lip := minf(bevel, (top - bottom) * 0.23)
		var ring := PackedVector3Array()
		# Cut the UV sleeve on the back of the switch. The crown and its
		# rounded edges share tangents across every adjacent mould station.
		for yz: Vector2 in [Vector2(top - lip, back), Vector2(bottom + lip, back),
				Vector2(bottom + lip * 0.13, back + lip), Vector2(bottom, front - lip * 1.28),
				Vector2(bottom + lip * 0.28, front - lip * 0.50), Vector2(bottom + lip, front - lip * 0.21),
				Vector2(lerpf(mid, bottom + lip, 0.53), front - lip * 0.054), Vector2(mid, front),
				Vector2(lerpf(mid, top - lip, 0.53), front - lip * 0.054), Vector2(top - lip, front - lip * 0.21),
				Vector2(top - lip * 0.28, front - lip * 0.50), Vector2(top, front - lip * 1.28),
				Vector2(top - lip * 0.13, back + lip)]:
			# The outer ends of the horn pad follow the inside radius of the rim.
			var x := section.x + (yz.x - mid) * flank_cut * signf(section.x) * smoothstep(0.085, 0.125, absf(section.x))
			ring.append(frame * Vector3(x, yz.x, yz.y))
		rings.append(ring)
		var distance := PackedFloat32Array([0.0])
		for k in ring.size():
			distance.append(distance[k] + ring[k].distance_to(ring[(k + 1) % ring.size()]))
		unwrap.append(distance)
	var perimeter := rings[0].size()
	var normals: Array[PackedVector3Array] = []
	for col in rings.size():
		var ring_normals := PackedVector3Array()
		var ring := rings[col]
		for row in perimeter:
			var along := rings[mini(col + 1, rings.size() - 1)][row] - rings[maxi(col - 1, 0)][row]
			var before := (ring[row] - ring[posmod(row - 1, perimeter)]).normalized()
			var after := (ring[(row + 1) % perimeter] - ring[row]).normalized()
			ring_normals.append(along.cross(before + after).normalized() * signf(frame.basis.determinant()))
		normals.append(ring_normals)
	for col in rings.size() - 1:
		for i in perimeter:
			var j := (i + 1) % perimeter
			var uv := PackedVector2Array()
			if label in ["grip", "vinyl"]:
				uv = PackedVector2Array([Vector2(sections[col].x, unwrap[col][i]) * 14.0,
					Vector2(sections[col + 1].x, unwrap[col + 1][i]) * 14.0,
					Vector2(sections[col + 1].x, unwrap[col + 1][i + 1]) * 14.0,
					Vector2(sections[col].x, unwrap[col][i + 1]) * 14.0])
			_smooth_quad([rings[col][i], rings[col + 1][i], rings[col + 1][j], rings[col][j]],
				[normals[col][i], normals[col + 1][i], normals[col + 1][j], normals[col][j]], label, tint, [], uv)
	for k: int in [0, rings.size() - 1]:
		var outward := frame.basis.x * (-1.0 if k == 0 else 1.0)
		var ring := rings[k]
		for i in range(1, perimeter - 1):
			_triangle(ring[0], ring[i], ring[i + 1], label, tint, outward)


func _build_steering_wheel() -> void:
	var plane := Basis(Vector3.RIGHT, -0.29)
	_cabin_finish("grip", "aro-moldado", Color("caccc9"), 0.42)
	materials["grip"].metallic_specular = 0.28
	_steering_wheel(Vector3.ZERO)
	_tube(-plane.z * 0.012, plane.z * 0.014, 0.037, 0.041, "grip", Color("818580"), 48)
	# The two spokes sweep down to the rim at four and eight o'clock. Their
	# inner edges form the arch above the open lower third of the wheel.
	for side: float in [-1.0, 1.0]:
		var joint := Transform3D(plane * Basis.from_scale(Vector3(side, 1, 1)), Vector3.ZERO)
		_moulded_bar(joint, [Vector4(0.000, 0.032, -0.050, 0.020),
			Vector4(0.049, 0.033, -0.050, 0.019), Vector4(0.075, 0.014, -0.058, 0.017),
			Vector4(0.100, -0.011, -0.072, 0.014), Vector4(0.122, -0.036, -0.086, 0.012),
			Vector4(0.137, -0.052, -0.100, 0.009), Vector4(0.147, -0.056, -0.111, 0.008),
			Vector4(0.153, -0.054, -0.119, 0.007), Vector4(0.159, -0.047, -0.117, 0.006)],
			0.027, 0.006, "grip", Color("c1c2bc"), 0.44)
	# Raised horn pad with clipped shoulders. Its oblique end walls make
	# separate seams against the two spokes on the face of the wheel.
	var half: Array[Vector4] = [Vector4(0.0, 0.038, -0.0470, 0.044),
		Vector4(0.040, 0.038, -0.0470, 0.043), Vector4(0.047, 0.037, -0.0465, 0.042),
		Vector4(0.050, 0.036, -0.0440, 0.041), Vector4(0.055, 0.033, -0.0360, 0.040),
		Vector4(0.064, 0.024, -0.0170, 0.038), Vector4(0.073, 0.015, -0.0015, 0.035)]
	var stations: Array[Vector4] = []
	for i in range(half.size() - 1, 0, -1):
		var opposite := half[i]
		opposite.x = -opposite.x
		stations.append(opposite)
	stations.append_array(half)
	_horn_pad(plane, stations)
	_horn_badge(plane)


func _horn_pad(plane: Basis, sections: Array[Vector4]) -> void:
	# Closely spaced rings preserve the clipped profile of the mould. UVs
	# wrap around the pad with their seam under the key.
	var rings: Array[PackedVector3Array] = []
	var uv_distances: Array[PackedFloat32Array] = []
	for station in sections:
		var top := station.y
		var bottom := station.z
		var front := station.w
		var middle := (top + bottom) * 0.5
		var ring := PackedVector3Array()
		for yz: Vector2 in [
			Vector2(top - 0.003, front - 0.022), Vector2(bottom + 0.003, front - 0.022),
			Vector2(bottom, front - 0.018), Vector2(bottom, front - 0.0056),
			Vector2(bottom + 0.0008, front - 0.0041), Vector2(bottom + 0.0039, front - 0.0008),
			Vector2(bottom + 0.0054, front - 0.0003), Vector2(middle, front),
			Vector2(top - 0.0063, front - 0.0003), Vector2(top - 0.0052, front - 0.0008),
			Vector2(top - 0.0008, front - 0.0054), Vector2(top, front - 0.0068),
			Vector2(top, front - 0.019), Vector2(top - 0.0012, front - 0.021)]:
			ring.append(plane * Vector3(station.x, yz.x, yz.y))
		var distance := PackedFloat32Array([0.0])
		for row in ring.size():
			distance.append(distance[row] + ring[row].distance_to(ring[(row + 1) % ring.size()]))
		uv_distances.append(distance)
		rings.append(ring)
	var perimeter := rings[0].size()
	for col in rings.size() - 1:
		for row in perimeter:
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			var uvs := PackedVector2Array()
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var i := col + corner.x
				var j := (row + corner.y) % perimeter
				var along := rings[mini(i + 1, rings.size() - 1)][j] - rings[maxi(i - 1, 0)][j]
				var previous := (rings[i][j] - rings[i][posmod(j - 1, perimeter)]).normalized()
				var next := (rings[i][(j + 1) % perimeter] - rings[i][j]).normalized()
				points.append(rings[i][j])
				normals.append(along.cross(previous + next).normalized())
				uvs.append(Vector2(sections[i].x, uv_distances[i][row + corner.y]) * 12.0)
			_smooth_quad(points, normals, "grip", Color("d9dcdb"), [], uvs)
	for col: int in [0, rings.size() - 1]:
		for row in range(1, perimeter - 1):
			_triangle(rings[col][0], rings[col][row], rings[col][row + 1],
				"grip", Color("a3a7a5"), plane.x * signf(sections[col].x))


func _horn_badge(plane: Basis) -> void:
	var center := plane * Vector3(0, 0.0025, 0.0443)
	for rad in 4:
		for seg in 56:
			var pts: Array[Vector3] = []
			var ns: Array[Vector3] = []
			var uv := PackedVector2Array()
			for c: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var a := TAU * (seg+c.y) / 56.0
				var xy := Vector2(cos(a),sin(a)) * ((rad+c.x)/4.0)
				pts.append(center + plane * Vector3(xy.x*0.021,xy.y*0.021,(1.0-xy.length_squared())*0.00045))
				ns.append(plane * Vector3(xy.x*0.07,xy.y*0.07,1.0).normalized())
				uv.append(Vector2(0.5,0.5)+xy*Vector2(0.495,-0.495))
			_smooth_quad(pts,ns,"horn_badge",Color("c4c6c5"),[],uv)
	var field := center + plane * Vector3.BACK * 0.00092
	for k in 56:
		for row in 6:
			var pts: Array[Vector3] = []
			var ns: Array[Vector3] = []
			for c: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var a := TAU * (k+c.x)/56.0
				var b := PI * (row+c.y)/6.0
				var r := Vector3(cos(a),sin(a),0)
				pts.append(field + plane * (r*(0.0193+0.00135*cos(b)) + Vector3.BACK*0.00082*sin(b)))
				ns.append(plane * (r*cos(b) + Vector3.BACK*sin(b)).normalized())
			_smooth_quad(pts,ns,"horn_lettering",Color("292b2a"))
	_horn_ribbon(plane,field,PackedVector2Array([Vector2(-0.46,0.83), Vector2(0,0.17), Vector2(0.46,0.83)]))
	_horn_ribbon(plane,field,PackedVector2Array([Vector2(-0.815,0.36),Vector2(-0.38,-0.68),
		Vector2(0,-0.17),Vector2(0.38,-0.68),Vector2(0.815,0.36)]))


func _horn_ribbon(plane: Basis, origin: Vector3, stroke: PackedVector2Array) -> void:
	var previous: Array[Vector3] = []
	for k in stroke.size():
		var incoming := stroke[k] - stroke[maxi(0,k-1)]
		var outgoing := stroke[mini(k+1,stroke.size()-1)] - stroke[k]
		var direction := (incoming.normalized()+outgoing.normalized()).normalized()
		var normal := Vector2(-direction.y,direction.x)
		var width := 0.00197 / maxf(0.38,absf(direction.dot(outgoing.normalized() if k < stroke.size()-1 else incoming.normalized())))
		var ring: Array[Vector3] = []
		for profile: Vector2 in [Vector2(-1,0),Vector2(-0.75,0.00135),Vector2(0.75,0.00135),Vector2(1,0)]:
			var q := stroke[k]*0.0201 + normal*profile.x*width
			ring.append(origin + plane * Vector3(q.x,q.y,profile.y+0.00028))
		if not previous.is_empty():
			for i in 3:
				_quad(previous[i],previous[i+1],ring[i+1],ring[i],"horn_lettering",Color("343735"),plane.z)
		previous = ring


func _rim_point(angle: float, section: float) -> Vector3:
	var radial := Vector3(cos(angle), sin(angle), 0)
	var hold := pow(absf(cos(angle)), 3.0)
	var inner := maxf(-cos(section), 0.0)
	var back := maxf(-sin(section), 0.0)
	# The circular wire core carries an oval foam sleeve. The inside reaches
	# into the spoke shoulders and four finger hollows sit behind either grip.
	var shoulder := exp(-pow((sin(angle) + 0.49) / 0.18, 2.0)) * hold
	var finger := hold * back * back * (0.5 + 0.5 * cos(30.0 * angle))
	var parting_line := 0.00045 * pow(inner, 75.0)
	var radial_gauge := 0.0124 + 0.0012 * hold + 0.0052 * shoulder * inner + parting_line
	var depth_gauge := 0.0142 + 0.0014 * hold - 0.0028 * finger
	return radial * (0.1775 + radial_gauge * cos(section)) + Vector3.BACK * (depth_gauge * sin(section))


func _steering_wheel(center: Vector3) -> void:
	var plane := Basis(Vector3.RIGHT, -0.29)
	for segment in 128:
		for section in 20:
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			var uv := PackedVector2Array()
			var colors: Array[Color] = []
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var turn := (segment + corner.x) / 128.0
				var around := (section + corner.y) / 20.0
				var angle := TAU * turn
				var cross_section := TAU * around
				var along := _rim_point(angle + 0.001, cross_section) - _rim_point(angle - 0.001, cross_section)
				var across := _rim_point(angle, cross_section + 0.001) - _rim_point(angle, cross_section - 0.001)
				points.append(center + plane * _rim_point(angle, cross_section))
				normals.append(plane * along.cross(across).normalized())
				uv.append(Vector2(turn * 10.0, around))
				colors.append(Color("c4c6c2").lerp(Color("e3e3de"), pow(absf(cos(angle)), 4.0)))
			_smooth_quad(points, normals, "grip", Color.WHITE, colors, uv)


func _rounded_box(center: Vector3, size: Vector3, radius: float, label: String, color: Color) -> void:
	var half := size * 0.5
	radius = minf(radius, minf(half.x, minf(half.y, half.z)) * 0.95)
	var core := half - Vector3.ONE * radius
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var coords_u := _bevel_samples(half[u], radius)
		var coords_v := _bevel_samples(half[v], radius)
		for side in [-1.0, 1.0]:
			for row in range(coords_v.size() - 1):
				for column in range(coords_u.size() - 1):
					var points: Array[Vector3] = []
					var normals: Array[Vector3] = []
					for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]:
						var point := Vector3.ZERO
						point[axis] = side * half[axis]
						point[u] = coords_u[column + corner.x]
						point[v] = coords_v[row + corner.y]
						var inset := point.clamp(-core, core)
						var normal := (point - inset).normalized()
						points.append(center + inset + normal * radius)
						normals.append(normal)
					_smooth_quad(points, normals, label, color)


func _bevel_samples(half: float, radius: float) -> PackedFloat32Array:
	var flat := half - radius
	if radius < 0.012:
		return PackedFloat32Array([-half, -flat, flat, half])
	var curve := half - radius * 0.3
	return PackedFloat32Array([-half, -curve, -flat, flat, curve, half])


func _panel_details() -> void:
	for side: float in [-1, 1]:
		var a := _hood_point(FRONT_WING_END + 0.002, side * 0.93) + Vector3.UP * 0.0018
		for segment in range(1, 17):
			var z := lerpf(FRONT_WING_END + 0.002, -0.755, segment / 16.0)
			var b := _hood_point(z, side * 0.93) + Vector3.UP * 0.0018
			_shut_line(a, b, Vector3.UP, 0.004, Color("777771"))
			a = b
		for segment in 16:
			var t := lerpf(0.93, 0.0, (segment + 1) / 16.0)
			var b := _hood_point(lerpf(-0.748, -0.755, t), side * t) + Vector3.UP * 0.0018
			_shut_line(a, b, Vector3.UP, 0.004, Color("777771"))
			a = b
	for i in 2:
		_front_wiper(_wiper_mount(WIPER_PINS[i]), i)
	for slot in 31:
		var x := (slot - 15) * 0.022
		var z := -0.723 - 0.021 * absf(x)
		var a := _hood_point(z, x / 0.77) + Vector3.UP * 0.002
		var b := _hood_point(z - 0.018, x / 0.77) + Vector3.UP * 0.002
		_line(a, b, 0.005, "dark", Color("3c3c38"))


func _windshield_point(x: float, t: float) -> Vector3:
	var edge := FRONT_GLASS_BOTTOM.lerp(FRONT_GLASS_TOP, t)
	return Vector3(x, edge.y + 0.004, edge.z - 0.013)


# The two parallel arms park toward the passenger side. In this frame X
# runs across the pane, Y up its slope and positive Z lifts away from it.
func _wiper_mount(x: float) -> Transform3D:
	var rise := (FRONT_GLASS_TOP - FRONT_GLASS_BOTTOM) * Vector3(0, 1, 1)
	rise = rise.normalized()
	return Transform3D(Basis(Vector3.RIGHT, rise, rise.cross(Vector3.RIGHT)),
		Vector3(x, FRONT_GLASS_BOTTOM.y, FRONT_GLASS_BOTTOM.z) - rise * 0.012)


func _front_wiper(mount: Transform3D, pin: int) -> void:
	var normal := mount.basis.z
	_ellipsoid(mount.origin + normal * 0.009, Vector3(0.017, 0.011, 0.018), "dark", Color("30332f"))
	_round_face(mount.origin + normal * 0.023, 0.010, normal, "dark", Color("50534d"), 6)
	# Alpha identifies the spindle in the shared moving surface.
	var arm := Color(Color("343937"), float(pin))
	var spring := Color(Color("4c504c"), float(pin))
	var rubber := Color(Color("212522"), float(pin))
	var first := WIPER_BLADE_START
	var last := WIPER_BLADE_END
	var lip := Vector3(0, 0, 0.004)
	_wiper_link(mount, first, last, Vector2(0.008, 0.008), 0.0075, rubber)
	_wiper_link(mount, first + lip, last + lip, Vector2(0.012, 0.012), 0.003, spring)
	# Two secondary yokes distribute the spring load to four claws. The
	# centre bridge and the folded end of the arm sit above the rubber.
	var hinge := Vector3(0, 0, 0.012)
	for u: float in [0.25, 0.75]:
		_wiper_bow(mount, first.lerp(last, u - 0.205) + lip, first.lerp(last, u + 0.205) + lip, hinge.z, spring)
	_wiper_bow(mount, first.lerp(last, 0.25) + lip + hinge, first.lerp(last, 0.75) + lip + hinge, 0.014, arm)
	var elbow := Vector3(0.180, 0.026, 0.023)
	var clasp := first.lerp(last, 0.5) + Vector3(0, 0, 0.033)
	_wiper_link(mount, Vector3(0, 0, 0.016), elbow, Vector2(0.024, 0.014), 0.011, arm)
	_wiper_link(mount, elbow, clasp, Vector2(0.014, 0.009), 0.0055, spring)
	_wiper_link(mount, clasp - Vector3.RIGHT * 0.015, clasp + Vector3.RIGHT * 0.015, Vector2(0.014, 0.014), 0.012, arm)


func _wiper_bow(mount: Transform3D, a: Vector3, b: Vector3, height: float, color: Color) -> void:
	var near_pin := a.lerp(b, 0.30) + Vector3.BACK * height
	var far_pin := a.lerp(b, 0.70) + Vector3.BACK * height
	_wiper_link(mount, a, near_pin, Vector2(0.008, 0.012), 0.0045, color)
	_wiper_link(mount, near_pin, far_pin, Vector2(0.012, 0.012), 0.0045, color)
	_wiper_link(mount, far_pin, b, Vector2(0.012, 0.008), 0.0045, color)


func _wiper_link(mount: Transform3D, a: Vector3, b: Vector3, widths: Vector2, thickness: float, color: Color) -> void:
	var run := (b - a).normalized()
	var side := Vector3(-run.y, run.x, 0).normalized()
	var top := run.cross(side) * thickness * 0.5
	var root: Array[Vector3] = []
	var tip: Array[Vector3] = []
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(0.72, 1), Vector2(-0.72, 1)]:
		root.append(mount * (a + side * widths.x * 0.5 * corner.x + top * corner.y))
		tip.append(mount * (b + side * widths.y * 0.5 * corner.x + top * corner.y))
	for k in 4:
		var n := (k + 1) % 4
		var outward := root[k].lerp(root[n], 0.5) - mount * a
		_quad(root[k], root[n], tip[n], tip[k], "wiper", color, outward)
	_quad(root[0], root[1], root[2], root[3], "wiper", color, mount.basis * -run)
	_quad(tip[0], tip[1], tip[2], tip[3], "wiper", color, mount.basis * run)


func _coachwork_details() -> void:
	for side: float in [-1, 1]:
		var handle_x := side * (_side_width(0.467, 0.348) + 0.012)
		_rounded_box(Vector3(handle_x - side * 0.009, 0.350, 0.455), Vector3(0.019, 0.052, 0.132), 0.008, "paint", Color("a5a098"))
		_rounded_box(Vector3(handle_x, 0.354, 0.468), Vector3(0.027, 0.024, 0.146), 0.006, "dark", Color("2d2c2a"))
		_round_face(Vector3(handle_x + side * 0.015, 0.352, 0.520), 0.007, Vector3.RIGHT * side, "chrome", CHROME, 12)
	var filler := _side_point(1.579, 0.182, 1.0) + Vector3.RIGHT * 0.004
	_round_face(filler, 0.050, Vector3.RIGHT, "bumper", Color("363533"), 24)
	_round_face(filler + Vector3.RIGHT * 0.002, 0.011, Vector3.RIGHT, "dark", Color("212220"), 12)
	_line(filler + Vector3(0.003, 0, -0.007), filler + Vector3(0.003, 0, 0.007), 0.002, "chrome", Color("8b8881"))
	var antenna := Vector3(0.617, 0.426, -0.836)
	_ellipsoid(antenna, Vector3(0.012, 0.011, 0.015), "dark", Color("3b3b36"))
	_line(antenna + Vector3.UP * 0.005, antenna + Vector3(0.015, 0.191, 0.058), 0.003, "dark", Color("51534c"))


func _street_coachwork() -> void:
	for side: float in [-1.0, 1.0]:
		_side_molding(side, -1.72, -1.469, 0.126)
		_side_molding(side, -0.895, -0.652, 0.126)
		_side_molding(side, -0.606, 0.614, 0.126)
		_side_molding(side, 0.663, 0.894, 0.126)
		_side_molding(side, 1.461, 1.680, 0.126)
		var bolt := _fascia_point(Vector2(side * 0.241, 0.198), 1, 0.010)
		_round_face(bolt, 0.005, Vector3.BACK, "dark", Color("59554d"), 12)
		_shut_line(bolt + Vector3(-0.0035, 0, 0.001), bolt + Vector3(0.0035, 0, 0.001),
			Vector3.BACK, 0.0015, Color("242520"))
	var pivot := _backlight_point(-0.018, 0.115, 0.005)
	var arm_elbow := _backlight_point(0.127, 0.218, 0.015)
	var blade_pin := _backlight_point(0.192, 0.235, 0.015)
	var hinge := _backlight_point(0.192, 0.235, 0.022)
	var lower_tip := _backlight_point(-0.038, 0.200, 0.013)
	var upper_tip := _backlight_point(0.407, 0.269, 0.013)
	var normal := _hatch_normal()
	_round_face(pivot, 0.018, normal, "dark", Color("282b2a"), 18)
	_ellipsoid(pivot + normal * 0.002, Vector3(0.012, 0.009, 0.010), "dark", Color("383c3a"))
	_shut_line(pivot + normal * 0.007, arm_elbow, normal, 0.015, Color("2f3330"))
	_shut_line(arm_elbow, hinge, normal, 0.010, Color("373a37"))
	_shut_line(lower_tip, upper_tip, normal, 0.011, Color("202321"))
	_shut_line(lower_tip.lerp(blade_pin, 0.20) + normal * 0.003, hinge, normal, 0.006, Color("4b4e49"))
	_shut_line(hinge, upper_tip.lerp(blade_pin, 0.23) + normal * 0.003, normal, 0.006, Color("474a45"))


func _hatch_normal() -> Vector3:
	return Vector3.RIGHT.cross(HATCH_GLASS_TOP - HATCH_GLASS_BOTTOM).normalized()


func _backlight_point(x: float, height: float, lift: float) -> Vector3:
	var edge := HATCH_GLASS_BOTTOM.lerp(HATCH_GLASS_TOP, height)
	var crown := 0.012 * (1.0 - pow(x / edge.x, 2.0))
	return Vector3(x, edge.y, edge.z) + _hatch_normal() * (lift + crown)


func _side_molding(side: float, start: float, finish: float, height: float) -> void:
	var silhouette := PackedVector2Array([Vector2(-0.017, 0.001), Vector2(-0.015, 0.005),
		Vector2(-0.010, 0.009), Vector2(0.009, 0.010), Vector2(0.015, 0.007), Vector2(0.017, 0.001)])
	for segment in 20:
		var points: Array[Vector3] = []
		for column in 2:
			var t := (segment + column) / 20.0
			var distance := lerpf(start, finish, t)
			var taper := 0.75 + 0.25 * smoothstep(0.0, 0.058, minf(t, 1.0 - t))
			for profile in silhouette:
				var on_panel := _side_point(distance, height + profile.x * taper, side)
				points.append(on_panel + Vector3.RIGHT * (profile.y * taper * side))
		for row in silhouette.size() - 1:
			var color := Color("616562") if row == 3 else Color("3a3e3c")
			var shift := silhouette.size()
			_quad(points[row], points[row + 1], points[shift + row + 1], points[shift + row], "rub_strip", color, Vector3.RIGHT * side)


func _sill_fold(side: float) -> void:
	var normal := Vector3.RIGHT * side
	for segment in 24:
		var a := _side_point(lerpf(-0.826, 0.843, segment / 24.0), -0.195, side)
		var b := _side_point(lerpf(-0.826, 0.843, (segment + 1) / 24.0), -0.195, side)
		_shut_line(a + normal * 0.002, b + normal * 0.002, normal, 0.004, Color("97958b"))


func _build_body_shadow() -> void:
	# Inset the caster behind the sheet metal. The visible shell still receives
	# tree shadows, while thin trim and coplanar faces cannot stripe the hood.
	_material("shadow", 1.0, 0.0)
	var parcel_shelf := 1.38 # Behind the rear seat back.
	var stations: Array[float] = [FRONT_END + 0.034, -1.77, FRONT_GLASS_BOTTOM.z, 0.0,
		parcel_shelf, 1.65, REAR_END - 0.037]
	for axle: float in AXLES:
		for i in 15:
			stations.append(axle + _arch_width(axle) * cos(PI * i / 14.0))
	stations.sort()
	var previous := PackedVector3Array()
	for z in stations:
		var top := _body_height(z) - 0.043
		var width := _side_width(z, top) - 0.029
		var bottom := maxf(-0.173, _arch_bottom(z) + 0.018)
		var top_z := z - 0.057 * smoothstep(1.67, REAR_END - 0.037, z)
		var ring := PackedVector3Array([Vector3(-width, top, top_z), Vector3(width, top, top_z),
			Vector3(width, bottom, z), Vector3(-width, bottom, z)])
		if previous.is_empty() or z == stations[-1]:
			_quad(ring[0], ring[1], ring[2], ring[3], "shadow", Color.WHITE, Vector3.FORWARD if previous.is_empty() else Vector3.BACK)
		if not previous.is_empty():
			for i in 4:
				# The beltline is opaque at the doors, hood and boot only. A
				# continuous upper face here would cast a lid across the seats.
				if i == 0 and z > FRONT_GLASS_BOTTOM.z and z <= parcel_shelf:
					continue
				var j := (i + 1) % 4
				var normal: Vector3 = [Vector3.UP, Vector3.RIGHT, Vector3.DOWN, Vector3.LEFT][i]
				_quad(previous[i], previous[j], ring[j], ring[i], "shadow", Color.WHITE, normal)
		previous = ring
	# Stop light at the dash top and front return before it reaches the
	# pedals. Follow the authored centre tray and cluster recess inside the
	# pressing so its own bevels and vent vanes still receive direct light.
	var dash_x := [-0.69, -0.55, -0.48, -0.19, -0.13, -0.085, 0.085, 0.13, 0.20, 0.53, 0.69]
	var rows := [0, 2, 4, 6, 8, 10, 14]
	var previous_section := PackedVector3Array()
	for x: float in dash_x:
		var section := PackedVector3Array()
		for row: int in rows:
			section.append(_pad_section(x, row) + Vector3(0, -0.021, -0.009))
		section.append(_dashboard_face(x, 0.356, -0.035))
		section.append(_dashboard_face(x, 0.265, -0.035))
		if not previous_section.is_empty():
			for j in section.size() - 1:
				var normal := Vector3.UP if j < rows.size() - 1 else Vector3.BACK
				_quad(previous_section[j], section[j], section[j+1], previous_section[j+1],
					"shadow", Color.WHITE, normal)
		previous_section = section
	# Only the outer wheel wells rise over the tires. A solid underpan runs
	# between them, below the passenger floor. The engine bay and cargo box
	# close the two ends underneath the hood and the rear parcel shelf.
	_box(Vector3(0, -0.136, -0.010), Vector3(1.45, 0.122, 3.57), "shadow", Color.WHITE)
	_box(Vector3(0, 0.026, -1.265), Vector3(1.42, 0.42, 1.13), "shadow", Color.WHITE)
	_box(Vector3(0, 0.090, 1.422), Vector3(1.45, 0.51, 0.78), "shadow", Color.WHITE)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 0.700, 0.064, 0.20), Vector3(0.115, 0.43, 2.42), "shadow", Color.WHITE)
	_box(Vector3(0, 0.875, (FRONT_GLASS_TOP.z + HATCH_GLASS_TOP.z) * 0.5),
		Vector3(1.145, 0.016, HATCH_GLASS_TOP.z - FRONT_GLASS_TOP.z - 0.06), "shadow", Color.WHITE)
	for side: float in [-1.0, 1.0]:
		for station: float in [0.017, POST_SILL, 0.951]:
			var inset := Vector3(-side * 0.026, -0.016, 0)
			_line(_cabin_edge(station, 0, side) + inset, _cabin_edge(POST_ROOF if station == POST_SILL else station, 1, side) + inset,
				0.033, "shadow", Color.WHITE)
		_box(Vector3(side * 0.847, 0.488, -0.544), Vector3(0.148, 0.078, 0.066), "shadow", Color.WHITE)


func _build_wheel() -> void:
	# The wheel is saved separately. Its silver paint has a softer finish
	# than the steel hardware already saved with the body.
	var wheel_steel: StandardMaterial3D = materials["steel"]
	wheel_steel.metallic = 0.15
	wheel_steel.roughness = 0.52
	wheel_steel.metallic_specular = 0.31
	# The narrow 145 R13 tire has a 568 mm outside diameter and a tall sidewall.
	var profile: Array[Vector2] = [Vector2(-0.063, 0.176), Vector2(-0.071, 0.211), Vector2(-0.075, 0.245),
		Vector2(-0.066, 0.270), Vector2(-0.049, 0.282), Vector2(-0.033, 0.283), Vector2(-0.026, 0.282),
		Vector2(-0.022, 0.280), Vector2(-0.018, 0.283), Vector2(0.0, 0.284), Vector2(0.018, 0.283),
		Vector2(0.022, 0.280), Vector2(0.026, 0.282), Vector2(0.033, 0.283), Vector2(0.049, 0.282),
		Vector2(0.066, 0.270), Vector2(0.075, 0.245), Vector2(0.071, 0.211), Vector2(0.063, 0.176)]
	var segments := WHEEL_SEGMENTS * 2
	for row in range(profile.size() - 1):
		for segment in segments:
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			var colors: Array[Color] = []
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]:
				var index := row + corner.x
				var turn := (segment + corner.y) / float(segments)
				var angle := TAU * turn
				var tangent := profile[mini(index + 1, profile.size() - 1)] - profile[maxi(index - 1, 0)]
				var section := profile[index]
				var groove := _tread_cut(section, turn)
				var tangent_cut := (_tread_cut(section, turn + 0.0007) - _tread_cut(section, turn - 0.0007)) / (TAU * section.y * 0.0014)
				section.y -= 0.0048 * groove
				colors.append(Color("30312f").lerp(Color("161715"), groove))
				points.append(_wheel_point(section, angle, 1.0))
				var normal := Vector3(tangent.x * cos(angle), -tangent.y, tangent.x * sin(angle)).normalized()
				var around := Vector3(-sin(angle), 0, cos(angle))
				normals.append((normal + around * 0.0048 * tangent_cut * absf(tangent.normalized().x)).normalized())
			var axial_midpoint := absf((profile[row].x + profile[row + 1].x) * 0.5)
			var is_groove := axial_midpoint > 0.018 and axial_midpoint < 0.026
			if absf(profile[row].x) > 0.055 and absf(profile[row+1].x) > 0.055:
				var uv := PackedVector2Array()
				var sidewall_colors: Array[Color] = []
				for point in points:
					var radius := Vector2(point.x, point.z).length()
					var light := lerpf(0.76, 1.0, smoothstep(0.177, 0.255, radius))
					sidewall_colors.append(Color(light, light, light))
					uv.append(Vector2(0.5 + signf(point.y) * point.z / 0.568, 0.5 - point.x / 0.568))
				_smooth_quad(points, normals, "sidewall", Color.WHITE, sidewall_colors, uv)
			else:
				_smooth_quad(points, normals, "rubber", Color("252724") if is_groove else Color("333530"), colors)
	for side: float in [-1, 1]:
		_wheel_face(side)
		# The printed sidewall sits between two fine raised moulding lines.
		_wheel_ring(Vector2(0.067, 0.189), Vector2(0.068, 0.192), side, "rubber", Color("3c3f3b"))
		_wheel_ring(Vector2(0.0752, 0.244), Vector2(0.0758, 0.2455), side, "rubber", Color("434641"))


func _tread_cut(section: Vector2, turn: float) -> float:
	var distance := absf(section.x)
	var side := signf(section.x)
	var phase := fposmod(turn * 40.0 + distance * 12.8 + side * 0.31 + 0.11 * sin(turn * TAU * 5.0), 1.0)
	var cross_cut := 1.0 - smoothstep(0.07, 0.24, absf(phase - 0.5))
	var edge := smoothstep(0.270, 0.282, section.y)
	var groove := 1.0 - smoothstep(0.0014, 0.0042, absf(distance - 0.022))
	return maxf(edge * cross_cut * (0.90 if distance > 0.026 else 0.48), groove * 0.91)


func _wheel_face(side: float) -> void:
	var silver := Color("c1c4c2")
	var normal := Vector3.UP * side
	var origin := Vector3.ZERO
	# The rolled edge stands proud of the deep channel around the stamped disc.
	_wheel_profile(origin, side, PackedVector2Array([Vector2(0.048, 0.184), Vector2(0.065, 0.184),
		Vector2(0.074, 0.179), Vector2(0.075, 0.174), Vector2(0.070, 0.169), Vector2(0.052, 0.164),
		Vector2(0.043, 0.158), Vector2(0.048, 0.154)]), "steel",
		[Color("898d90"), silver, Color("d5d8d5"), silver, Color("a8aba9"), Color("646968"), Color("747976"), silver], 48)
	_round_face(normal * 0.022, 0.155, normal, "dark", Color("232725"), 32)
	for slot in 6:
		_steel_vent(TAU * (slot + 0.5) / 6, side, silver)
	# The small black cap leaves both the 4 × 100 bolt circle and the service holes exposed.
	_wheel_profile(origin, side, PackedVector2Array([Vector2(0.057, 0.074), Vector2(0.051, 0.068),
		Vector2(0.052, 0.063), Vector2(0.054, 0.056), Vector2(0.054, 0.032)]), "steel",
		[Color("b1b4b1"), Color("797d7c"), Color("a3a5a3"), silver, silver], 40)
	for bolt in 4:
		var angle := TAU * bolt / 4 + PI * 0.125
		_wheel_bolt(_wheel_point(Vector2(0.0541, 0.050), angle, side), angle, side)
		var drain := _wheel_point(Vector2(0.0547, 0.061), angle + PI * 0.25, side)
		_round_face(drain, 0.0048, normal, "dark", Color("262925"), 10)
	_wheel_hubcap(side)
	var valve := _wheel_point(Vector2(0.053, 0.163), PI * 1.15, side)
	var valve_tip := valve + normal * 0.016 + Vector3(-0.002, 0, -0.004)
	_tube(valve, valve_tip, 0.0044, 0.0028, "dark", Color("3a3c3a"), 8)
	_tube(valve_tip - normal * 0.003, valve_tip + normal * 0.004, 0.0034, 0.0034, "dark", Color("555653"), 8)
	var weight := _wheel_point(Vector2(0.072, 0.178), PI * 1.41, side)
	_rounded_box(weight, Vector3(0.022, 0.007, 0.009), 0.002, "steel", Color("999a94"))


func _wheel_profile(center: Vector3, side: float, profile: PackedVector2Array, label: String,
		colors: Array[Color], segments: int) -> void:
	# Each point stores the axial offset and radius, from the outer edge towards the hub.
	for row in profile.size() - 1:
		for segment in segments:
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			var tints: Array[Color] = []
			for corner: Vector2i in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,1),Vector2i(1,0)]:
				var index := row + corner.x
				var angle := TAU * (segment + corner.y) / segments
				var tangent := (profile[mini(index + 1, profile.size() - 1)] - profile[maxi(0, index - 1)]).normalized()
				points.append(center + _wheel_point(profile[index], angle, side))
				normals.append(_wheel_point(Vector2(-tangent.y, tangent.x), angle, side))
				tints.append(colors[index])
			_smooth_quad(points, normals, label, Color.WHITE, tints)


func _steel_vent(angle: float, side: float, silver: Color) -> void:
	# Rolled oblong holes are punched into the curved dish. Their short return
	# catches light at grazing angles and leaves the dark brake assembly visible.
	var angles := PackedFloat32Array([-TAU/12, -0.365, -0.255, -0.244, -0.205, -0.140, 0, 0.140, 0.205, 0.244, 0.255, 0.365, TAU/12])
	for segment in angles.size() - 1:
		for rim: float in [-1.0, 1.0]:
			var anchor := 0.074 if rim < 0 else 0.154
			var previous_points: Array[Vector3] = []
			var previous_normals: Array[Vector3] = []
			for row in 4:
				var points: Array[Vector3] = []
				var normals: Array[Vector3] = []
				for i in 2:
					var local := angles[segment+i]
					var cut := maxf(absf(local) - 0.14, 0.0) / 0.115
					var lip := 0.121 + rim * 0.0148 * sqrt(maxf(0.0, 1.0 - cut * cut))
					var radius := lerpf(anchor, lip, [0.0, 0.49, 0.85, 1.0][row])
					var spin := angle + local
					var offset := _dish_offset(radius, local)
					var dr := (_dish_offset(radius + 0.0003, local) - _dish_offset(radius - 0.0003, local)) / 0.0006
					var da := (_dish_offset(radius, local + 0.002) - _dish_offset(radius, local - 0.002)) / (0.004 * radius)
					points.append(_wheel_point(Vector2(offset, radius), spin, side))
					normals.append(Vector3(-dr*cos(spin) + da*sin(spin), side, -dr*sin(spin) - da*cos(spin)).normalized())
				if row > 0:
					_smooth_quad([previous_points[0], previous_points[1], points[1], points[0]],
						[previous_normals[0], previous_normals[1], normals[1], normals[0]], "steel", silver)
				previous_points = points
				previous_normals = normals
			if absf((angles[segment] + angles[segment+1]) * 0.5) < 0.255:
				var normal := Vector3.UP * side
				var a := previous_points[0]
				var b := previous_points[1]
				_quad(a, b, b - normal * 0.006, a - normal * 0.006, "steel", Color("7c8080"),
					normal * 0.08 - Vector3(cos(angle), 0, sin(angle)) * rim)


func _dish_offset(radius: float, angle: float) -> float:
	var crown := 0.057 + 0.017 * smoothstep(0.074, 0.097, radius) - 0.026 * smoothstep(0.130, 0.154, radius)
	var distance := Vector2(maxf(absf(angle) - 0.14, 0.0) * 0.129, radius - 0.121).length() - 0.0148
	return crown - 0.005 * (1.0 - smoothstep(-0.005, 0.009, distance))


func _wheel_ring(inner: Vector2, outer: Vector2, side: float, label: String, color: Color) -> void:
	for segment in 48:
		var a := TAU * segment / 48.0
		var b := TAU * (segment + 1) / 48.0
		_quad(_wheel_point(inner, a, side), _wheel_point(inner, b, side), _wheel_point(outer, b, side),
			_wheel_point(outer, a, side), label, color, Vector3.UP * side)


func _wheel_bolt(center: Vector3, rotation: float, side: float) -> void:
	var normal := Vector3.UP * side
	_round_face(center + normal * 0.0008, 0.0118, normal, "dark", Color("484a47"), 14)
	var profile := PackedVector2Array([Vector2(0.0011, 0.0098), Vector2(0.0074, 0.0098), Vector2(0.0092, 0.0078)])
	for i in 6:
		var a := rotation + TAU * i / 6
		var b := rotation + TAU * (i + 1) / 6
		var radial := Vector3(cos((a + b) * 0.5), 0, sin((a + b) * 0.5))
		for row in 2:
			_quad(center + _wheel_point(profile[row], a, side), center + _wheel_point(profile[row], b, side),
				center + _wheel_point(profile[row+1], b, side), center + _wheel_point(profile[row+1], a, side),
				"steel", Color("93958e") if row == 0 else Color("b3b4ac"), radial + normal * 0.25)
		_triangle(center + normal * profile[2].x, center + _wheel_point(profile[2], a, side),
			center + _wheel_point(profile[2], b, side), "steel", Color("9fa097"), normal)


func _wheel_hubcap(side: float) -> void:
	var normal := Vector3.UP * side
	_wheel_profile(Vector3.ZERO, side, PackedVector2Array([Vector2(0.053, 0.035), Vector2(0.059, 0.036),
		Vector2(0.063, 0.033), Vector2(0.081, 0.0305), Vector2(0.084, 0.0285), Vector2(0.085, 0.026)]),
		"dark", [Color("282b2a"), Color("434541"), Color("393c39"), Color("424641"), Color("545751"), Color("383b38")], 28)
	_round_face(normal * 0.085, 0.026, normal, "dark", Color("383b38"), 28)
	_wheel_ring(Vector2(0.0858, 0.023), Vector2(0.0854, 0.025), side, "dark", Color("565a54"))
	# Raised moulding on black plastic, shaped to read when the cap turns in profile.
	for stroke in [PackedVector2Array([Vector2(-0.48,0.87),Vector2(0,0.16),Vector2(0.48,0.87)]),
			PackedVector2Array([Vector2(-0.86,0.35),Vector2(-0.38,-0.72),Vector2(0,-0.17),Vector2(0.38,-0.72),Vector2(0.86,0.35)])]:
		for i in stroke.size() - 1:
			var a: Vector2 = stroke[i] * 0.022
			var b: Vector2 = stroke[i+1] * 0.022
			_line(Vector3(a.y, side * 0.0865, a.x * side), Vector3(b.y, side * 0.0865, b.x * side),
				0.0024, "dark", Color("585b56"))


func _wheel_point(section: Vector2, angle: float, side: float) -> Vector3:
	return Vector3(section.y * cos(angle), side * section.x, section.y * sin(angle))


func _save_key_ring() -> bool:
	var surface: SurfaceTool = surfaces["key_ring"]
	surfaces.erase("key_ring")
	surface.index()
	var error := ResourceSaver.save(surface.commit(), OUTPUT.path_join("key_ring.res"), ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not save the Gol key ring: %s" % error_string(error))
	return error == OK


func _save_mesh(filename: String) -> bool:
	var mesh := ArrayMesh.new()
	for label: String in surfaces:
		var surface: SurfaceTool = surfaces[label]
		surface.index()
		if label in LENS_MATERIALS or label in ["dashpad", "grip", "jacquard", "velour", "headlining", "door_card",
				"vinyl", "carpet", "floor_rubber", "visor_trim", "headlight_glass", "reflex_lens"]:
			surface.generate_tangents()
		surface.commit(mesh)
	if filename == "body_street.res":
		_occlusion.collect_shell(mesh)
		mesh = _occlusion.apply(mesh)
	elif filename == "steering.tres":
		mesh = _occlusion.apply(mesh, Vector3(-0.34, 0.502, -0.196))
	# Keep the translucent surfaces exact at every distance. The tires,
	# sheet metal and trim can switch index buffers as they shrink on screen.
	mesh = MeshLods.bake(mesh, PackedStringArray(["Hatch1000_glass", "Hatch1000_headlight_glass"]))
	if filename in ["body_street.res", "steering.tres"]:
		mesh = Occlusion.pack_bounce(mesh)
		var depth_name := "cabin_body_depth.res" if filename == "body_street.res" else "cabin_steering_depth.res"
		var depth_error := Occlusion.save_depth_mesh(mesh, OUTPUT.path_join(depth_name))
		if depth_error != OK:
			push_error("Could not save the cabin depth mesh: %s" % error_string(depth_error))
			return false
	var error := ResourceSaver.save(mesh, OUTPUT.path_join(filename), ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not save Hatch 1000: %s" % error_string(error))
		return false
	print("Hatch 1000 saved: %s · %d surfaces · %d triangles" % [filename, mesh.get_surface_count(), mesh.get_faces().size() / 3])
	surfaces.clear()
	return true

func _hood_point(z: float, t: float) -> Vector3:
	var edge := _body_height(z)
	var crown := 0.018 * maxf(0.0, 1.0 - t * t) + 0.006 * (1.0 - smoothstep(0.87, 1.0, absf(t)))
	var waist := absf(t)
	var pressed := (smoothstep(0.49, 0.68, waist) - smoothstep(0.68, 0.89, waist)) * 0.006
	var lengthwise := smoothstep(FRONT_WING_END, -1.65, z) * (1.0 - smoothstep(-0.84, -0.68, z))
	return Vector3(_side_width(z, edge) * t, edge + crown + pressed * lengthwise, z)


func _hood_normal(z: float, t: float) -> Vector3:
	var across := _hood_point(z, minf(t + 0.001, 1)) - _hood_point(z, maxf(t - 0.001, -1))
	var along := _hood_point(z + 0.001, t) - _hood_point(z - 0.001, t)
	return along.cross(across).normalized()


func _arch_bottom(z: float, scale: float = 1.0) -> float:
	for axle: float in AXLES:
		var run := absf(z - axle)
		var width := _arch_width(axle) * scale
		if run <= width:
			var radius := run / width
			return WHEEL_Y + _arch_top(axle) * scale * sqrt(1.0 - radius * radius)
		if run < width + ARCH_FOOT_RUN:
			return lerpf(WHEEL_Y, SILL_Y, (run - width) / ARCH_FOOT_RUN)
	return SILL_Y


func _side_width(z: float, y: float) -> float:
	var y_shoulder := _shoulder_height(z)
	var shoulder := 0.014 * smoothstep(y_shoulder - 0.017, y_shoulder + 0.004, y)
	# A recessed lower return catches shade directly below the pressed belt.
	shoulder -= 0.004 * smoothstep(y_shoulder - 0.038, y_shoulder - 0.017, y)
	shoulder -= 0.002 * smoothstep(y_shoulder + 0.004, y_shoulder + 0.024, y)
	var roll := 0.023 * smoothstep(y_shoulder + 0.008, _body_height(z), y)
	var sill := 0.023 * smoothstep(-0.102, -0.136, y) + 0.020 * smoothstep(-0.138, SILL_Y, y)
	var flare := 0.0
	for axle: float in AXLES:
		flare += 0.016 * (1.0 - smoothstep(1.035, 1.174, _arch_radius(axle, z, y)))
	# Stamped door skins bow between the sill and the belt crease.
	var door_crown := 0.011 * sin(PI * clampf(inverse_lerp(-0.138, y_shoulder, y), 0.0, 1.0))
	return _body_width(z) - 0.020 + shoulder - roll - sill + flare + door_crown


func _side_point(z: float, y: float, side: float) -> Vector3:
	return Vector3(side * _side_width(z, y), y, z)


func _side_normal(point: Vector3, side: float) -> Vector3:
	var dy := (_side_width(point.z, point.y + 0.001) - _side_width(point.z, point.y - 0.001)) / 0.002
	var dz := (_side_width(point.z + 0.001, point.y) - _side_width(point.z - 0.001, point.y)) / 0.002
	return Vector3(side, -dy, -dz).normalized()


func _smooth_quad(points: Array[Vector3], normals: Array[Vector3], label: String, color: Color,
		corner_colors: Array[Color] = [], coordinates: PackedVector2Array = PackedVector2Array()) -> void:
	for ids in [[0, 1, 2], [0, 2, 3]]:
		var face := (points[ids[1]] - points[ids[0]]).cross(points[ids[2]] - points[ids[0]])
		# The gauge details and vent vanes contain valid sub-millimetre faces.
		if face.length_squared() < 1.0e-16:
			continue
		if face.dot(normals[ids[0]]) > 0:
			ids.reverse()
		var surface := _surface(label)
		for index: int in ids:
			surface.set_normal(normals[index])
			if not coordinates.is_empty():
				surface.set_uv(coordinates[index])
			elif label in ["vinyl", "velour", "jacquard", "carpet", "dashpad", "grip", "headlining", "door_card", "visor_trim"]:
				surface.set_uv(_trim_uv(points[index], face.normalized(), label))
			var tint := color if corner_colors.is_empty() else corner_colors[index]
			surface.set_color(_vertex_color(label, tint, points[index]))
			surface.add_vertex(points[index])


func _trim_uv(point: Vector3, normal: Vector3, label: String) -> Vector2:
	var uv := Vector2(point.x, -point.y)
	match normal.abs().max_axis_index():
		Vector3.AXIS_X:
			uv.x = point.z
		Vector3.AXIS_Y:
			uv.y = point.z
	var scale := 4.75
	if label in ["vinyl", "dashpad"]:
		scale = 8.0
	elif label == "grip":
		scale = 14.0
	elif label == "headlining":
		scale = 6.5
	elif label == "carpet":
		scale = 7.0
	return uv * scale


func _vertex_color(label: String, color: Color, point: Vector3) -> Color:
	if label != "paint":
		return color
	# Baked shading anchors sill folds and arches, including with shadows disabled.
	var low := 1.0 - smoothstep(SILL_Y, 0.054, point.y)
	var side := smoothstep(0.52, 0.76, absf(point.x))
	var arch := 0.0
	for axle: float in AXLES:
		var distance := _arch_radius(axle, point.z, point.y)
		arch = maxf(arch, 1.0 - smoothstep(1.01, 1.16, distance))
	var crease := exp(-pow((point.y - _shoulder_height(point.z) + 0.010) / 0.010, 2))
	var shading := low * 0.24 + arch * side * 0.12 + crease * side * 0.48
	return color.lerp(Color("756b58"), shading).srgb_to_linear()

func _ellipsoid(center: Vector3, radii: Vector3, label: String, color: Color) -> void:
	for ring in 8:
		for segment in 16:
			var points: Array[Vector3] = []
			var normals: Array[Vector3] = []
			for corner: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]:
				var a := PI * (ring + corner.x) / 8
				var b := TAU * (segment + corner.y) / 16
				var direction := Vector3(sin(a) * cos(b), cos(a), sin(a) * sin(b))
				points.append(center + direction * radii)
				normals.append((direction / radii).normalized())
			_smooth_quad(points, normals, label, color)

func _door_cut(side: float, top: Vector2, near_top: Vector2, near_bottom: Vector2, bottom: Vector2) -> void:
	var a := top
	for segment in range(1, 21):
		var b := top.bezier_interpolate(near_top, near_bottom, bottom, segment / 20.0)
		_side_seam_segment(side, a, b)
		a = b


func _panel_seam(side: float, start: Vector2, end: Vector2) -> void:
	for segment in 8:
		var a := start.lerp(end, segment / 8.0)
		var b := start.lerp(end, (segment + 1) / 8.0)
		_side_seam_segment(side, a, b)


func _side_seam_segment(side: float, a: Vector2, b: Vector2) -> void:
	var normal := Vector3.RIGHT * side
	var outward := normal * 0.0055
	_shut_line(_side_point(a.x, a.y, side) + outward, _side_point(b.x, b.y, side) + outward,
		normal, 0.0052, Color("482d28"))


func _shut_line(a: Vector3, b: Vector3, normal: Vector3, width: float, color := Color("53514a")) -> void:
	var offset := (b - a).cross(normal).normalized() * width * 0.5
	_quad(a - offset, b - offset, b + offset, a + offset, "dark", color, normal)


func _hatch_badge() -> void:
	# The Gol 1000 graphic on the first-generation liftgate has the amber
	# displacement digits stacked across the italic model name.
	var dark := Color("282928")
	var amber := Color("eaa337")
	_badge_stroke([Vector2(-45, 6), Vector2(-62, 6), Vector2(-67, 2), Vector2(-67, -7),
		Vector2(-65, -9), Vector2(-47, -9), Vector2(-47, -3), Vector2(-53, -3)], 3.0, dark, 0.001)
	_badge_stroke([Vector2(-40, 6), Vector2(-23, 6), Vector2(-21, 4), Vector2(-21, -6),
		Vector2(-24, -9), Vector2(-41, -9), Vector2(-43, -7), Vector2(-43, 3), Vector2(-40, 6)], 3.0, dark, 0.001)
	_badge_stroke([Vector2(5, 12), Vector2(2, -8), Vector2(0, -9), Vector2(-15, -9)], 3.0, dark, 0.001)
	for i in 4:
		var y := 18.5 - i * 10.3
		var x := -24.0
		var path: Array[Vector2]
		if i == 0:
			path = [Vector2(x - 3, y), Vector2(x, y + 1.5), Vector2(x, y - 4.0)]
		else:
			path = [Vector2(x - 4.5, y + 1.5), Vector2(x + 3.5, y + 1.5), Vector2(x + 5, y),
				Vector2(x + 4, y - 3), Vector2(x + 2.5, y - 4.0), Vector2(x - 5.0, y - 4.0),
				Vector2(x - 6.5, y - 2.5), Vector2(x - 5.7, y), Vector2(x - 4.5, y + 1.5)]
		_badge_stroke(path, 4.3, dark, 0.0017)
		_badge_stroke(path, 2.8, amber, 0.0024)


func _badge_stroke(path: Array[Vector2], width_mm: float, color: Color, relief: float) -> void:
	for i in path.size() - 1:
		var previous := path[maxi(0, i - 1)]
		var next := path[mini(path.size() - 1, i + 2)]
		var a := path[i]
		var b := path[i + 1]
		var axis := (b - a).normalized()
		var start_n := (axis + (a - previous).normalized()).normalized().orthogonal()
		var end_n := (axis + (next - b).normalized()).normalized().orthogonal()
		var corners := PackedVector3Array()
		for point: Vector2 in [a - start_n * width_mm * 0.5, b - end_n * width_mm * 0.5, b + end_n * width_mm * 0.5, a + start_n * width_mm * 0.5]:
			var raised := _hatch_point(0.637 + (point.x + 0.32 * point.y) * 0.00155, 0.404 + point.y * 0.00155)
			corners.append(raised + Vector3.BACK * relief)
		_quad(corners[0], corners[1], corners[2], corners[3], "lens", color, Vector3.BACK)
