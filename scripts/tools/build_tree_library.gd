extends SceneTree

const TreeMesh = preload("res://scripts/tools/street/catalog_tree_mesh.gd")
const WOOD = preload("res://assets/shaders/jabuticabeiras/bark.gdshader")
const FOLIAGE = preload("res://assets/shaders/jabuticabeiras/leaves.gdshader")
const BARK = preload("res://assets/models/trees/textures/jabuticabeira-casca-fina.png")
const IPE_BARK = preload("res://assets/models/trees/textures/ipe-casca-sulcada.png")
const LEAVES = preload("res://assets/models/trees/textures/jabuticabeira-folhagem.png")
const FLOWERS = preload("res://assets/models/trees/textures/ipe-amarelo-floracao.png")
const LEAF_BRANCH = preload("res://assets/textures/jabuticabeiras/jabuticaba-spray.png")
const FLOWER_BRANCH = preload("res://assets/textures/jabuticabeiras/ipe-amarelo.png")
const DIRECTORY := "res://assets/models/trees/"

# ID, seed, crown width / base height / depth, horizontal lean, trunk radius,
# first fork, low double leader, primary limbs, sprays per twig, spray size.
const JABUTICABEIRAS := [
	["jabuticabeira-aberta",   104, Vector3(0.418, 0.60, 0.354), Vector2(-0.051, 0.017), 0.038, 0.30, true,  10, 10, 0.044],
	["jabuticabeira-alta",     311, Vector3(0.237, 0.68, 0.235), Vector2( 0.024,-0.019), 0.028, 0.44, false, 10, 12, 0.039],
	["jabuticabeira-bifurcada",449, Vector3(0.346, 0.57, 0.276), Vector2( 0.032, 0.055), 0.041, 0.25, true,  11, 14, 0.043],
	["jabuticabeira-redonda",  503, Vector3(0.318, 0.58, 0.324), Vector2(-0.018,-0.009), 0.034, 0.32, false, 14, 15, 0.044],
	["jabuticabeira-torta",    626, Vector3(0.335, 0.62, 0.265), Vector2( 0.104,-0.048), 0.036, 0.32, false, 12, 13, 0.042],
	["jabuticabeira-jovem",    752, Vector3(0.263, 0.63, 0.226), Vector2(-0.024, 0.031), 0.025, 0.37, false, 10, 11, 0.035],
	["jabuticabeira-copa-baixa",816,Vector3(0.350, 0.54, 0.312), Vector2(-0.036, 0.024), 0.039, 0.27, true,  13, 14, 0.045],
	["jabuticabeira-vistosa",  927, Vector3(0.379, 0.65, 0.355), Vector2(-0.053,-0.030), 0.042, 0.37, true,  15, 13, 0.046],
	["jabuticabeira-estreita", 1087,Vector3(0.213, 0.67, 0.281), Vector2( 0.017, 0.038), 0.032, 0.40, false, 11, 11, 0.038],
	["jabuticabeira-levemente-curva", 1153, Vector3(0.307, 0.63, 0.293), Vector2(-0.067, 0.053), 0.035, 0.34, false, 12, 12, 0.041],
	["jabuticabeira-copa-irregular",  1330, Vector3(0.371, 0.59, 0.246), Vector2( 0.076, 0.029), 0.035, 0.31, true,  11, 14, 0.046],
	["jabuticabeira-de-dois-bracos",  1477, Vector3(0.325, 0.60, 0.269), Vector2(-0.041,-0.061), 0.039, 0.22, true,  13, 13, 0.043],
]
# Per-tree habits control asymmetric reach, how far branches dip before
# rising, and the height difference between the main lobes of the crown.
const HABITS := {
	"jabuticabeira-aberta": Vector3(0.23, 0.061, 0.035),
	"jabuticabeira-alta": Vector3(0.05, -0.013, 0.012),
	"jabuticabeira-bifurcada": Vector3(0.34, 0.021, 0.063),
	"jabuticabeira-redonda": Vector3(0.08, 0.034, 0.011),
	"jabuticabeira-torta": Vector3(0.32, 0.066, 0.049),
	"jabuticabeira-jovem": Vector3(0.14, -0.015, 0.028),
	"jabuticabeira-copa-baixa": Vector3(0.18, 0.066, 0.027),
	"jabuticabeira-vistosa": Vector3(0.17, 0.040, 0.042),
	"jabuticabeira-estreita": Vector3(0.11, -0.009, 0.023),
	"jabuticabeira-levemente-curva": Vector3(0.16, 0.019, 0.028),
	"jabuticabeira-copa-irregular": Vector3(0.39, 0.052, 0.069),
	"jabuticabeira-de-dois-bracos": Vector3(0.37, 0.033, 0.052),
	"ipe-amarelo-de-leque": Vector3(0.24, 0.049, 0.026),
	"ipe-amarelo-ereto": Vector3(0.12, -0.007, 0.029),
	"ipe-amarelo-inclinado": Vector3(0.33, 0.031, 0.061),
}
# S-shaped deflection, basal fluting, and maturity of the trunk.
const TRUNKS := {
	"jabuticabeira-aberta": Vector3(0.023, 0.64, 0.73),
	"jabuticabeira-alta": Vector3(0.013, 0.28, 0.26),
	"jabuticabeira-bifurcada": Vector3(0.019, 0.72, 0.78),
	"jabuticabeira-redonda": Vector3(0.022, 0.47, 0.52),
	"jabuticabeira-torta": Vector3(0.044, 0.71, 0.78),
	"jabuticabeira-jovem": Vector3(0.012, 0.15, 0.06),
	"jabuticabeira-copa-baixa": Vector3(0.027, 0.74, 0.84),
	"jabuticabeira-vistosa": Vector3(0.032, 0.89, 0.97),
	"jabuticabeira-estreita": Vector3(0.016, 0.40, 0.34),
	"jabuticabeira-levemente-curva": Vector3(0.031, 0.52, 0.57),
	"jabuticabeira-copa-irregular": Vector3(0.038, 0.67, 0.76),
	"jabuticabeira-de-dois-bracos": Vector3(0.027, 0.81, 0.91),
	"ipe-amarelo-de-leque": Vector3(0.017, 0.92, 0.90),
	"ipe-amarelo-ereto": Vector3(0.011, 0.44, 0.32),
	"ipe-amarelo-inclinado": Vector3(0.035, 0.77, 0.76),
}
const FRUITING := [
	"jabuticabeira-aberta", "jabuticabeira-bifurcada",
	"jabuticabeira-copa-baixa", "jabuticabeira-vistosa",
]
# Fraction of shoots carrying a copper flush in this planting.
const NEW_GROWTH := {
	"jabuticabeira-jovem": 0.67,
	"jabuticabeira-alta": 0.29,
	"jabuticabeira-levemente-curva": 0.36,
	"jabuticabeira-copa-irregular": 0.48,
}
const IPES := [
	["ipe-amarelo-de-leque", 1841, Vector3(0.405, 0.62, 0.286), Vector2( 0.022,-0.018), 0.040, 0.34, true,  13, 10, 0.047],
	["ipe-amarelo-ereto",    1949, Vector3(0.275, 0.68, 0.243), Vector2(-0.021, 0.022), 0.031, 0.43, false, 10,  9, 0.043],
	["ipe-amarelo-inclinado",2063, Vector3(0.347, 0.61, 0.276), Vector2( 0.121,-0.051), 0.037, 0.32, true,  11,  9, 0.045],
]


func _initialize() -> void:
	var error := _build_family(JABUTICABEIRAS, false)
	if error == OK:
		error = _build_family(IPES, true)
	if error != OK:
		push_error("Could not save the tree library: " + error_string(error))
	else:
		print("Tree library: %d scenes saved at %s" % [JABUTICABEIRAS.size() + IPES.size(), DIRECTORY])
	quit(int(error != OK))


func _build_family(profiles: Array, flowering: bool) -> Error:
	var family := "ipe" if flowering else "jabuticabeira"
	var albedo: Texture2D = IPE_BARK if flowering else BARK
	var maps := _bark_maps(albedo, flowering)
	var albedo_path := DIRECTORY + family + "-casca-cor.res"
	var normal_path := DIRECTORY + family + "-casca-relevo.res"
	var response_path := DIRECTORY + family + "-casca-oclusao-rugosidade.res"
	var paths := {"albedo": albedo_path, "normal": normal_path, "response": response_path}
	for channel in paths:
		var map_error := ResourceSaver.save(maps[channel], paths[channel], ResourceSaver.FLAG_COMPRESS)
		if map_error != OK:
			return map_error
		maps[channel] = ResourceLoader.load(paths[channel], "Texture2D", ResourceLoader.CACHE_MODE_REPLACE)

	var bark_path := DIRECTORY + family + "-casca.res"
	var error := ResourceSaver.save(_bark_material(flowering, maps), bark_path, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		return error
	var bark := ResourceLoader.load(bark_path, "ShaderMaterial", ResourceLoader.CACHE_MODE_REPLACE) as ShaderMaterial
	var foliage := ShaderMaterial.new()
	foliage.shader = FOLIAGE
	foliage.resource_name = "Copa de ipê amarelo" if flowering else "Copa de jabuticabeira"
	foliage.set_shader_parameter("leaf_spray", FLOWERS if flowering else LEAVES)
	foliage.set_shader_parameter("branch_spray", FLOWER_BRANCH if flowering else LEAF_BRANCH)
	foliage.set_shader_parameter("flowers", flowering)
	foliage.set_shader_parameter("botanical_detail", true)
	foliage.set_shader_parameter("sun_direction", Vector3(0.46, 0.79, 0.40).normalized())
	var foliage_path := DIRECTORY + family + "-copa.tres"
	error = ResourceSaver.save(foliage, foliage_path)
	if error != OK:
		return error
	foliage = ResourceLoader.load(foliage_path, "ShaderMaterial", ResourceLoader.CACHE_MODE_REPLACE) as ShaderMaterial

	var berry := StandardMaterial3D.new()
	berry.resource_name = "Jabuticabas em maturação"
	berry.vertex_color_use_as_albedo = true
	berry.vertex_color_is_srgb = true
	berry.roughness = 0.31

	var builder := TreeMesh.new()
	for entry: Array in profiles:
		var id: String = entry[0]
		var lean: Vector2 = entry[3]
		var model := builder.build_catalog_tree({
			"seed": entry[1], "outline": entry[2], "lean": Vector3(lean.x, 0, lean.y),
			"base": entry[4], "fork": entry[5], "split": entry[6], "limbs": entry[7],
			"density": entry[8], "spray": entry[9], "flowers": flowering,
			"fruiting": id in FRUITING, "habit": HABITS[id], "wood": TRUNKS[id],
			"new_growth": NEW_GROWTH.get(id, 0.0),
		})
		var tree := Node3D.new()
		tree.name = id.to_pascal_case()
		tree.set_meta("trunk_radius", entry[4])
		tree.set_meta("canopy_shade", model.shade)
		_add_mesh(tree, "Tronco", model.bark, bark)
		_add_mesh(tree, "Copa", model.leaves, foliage)
		if model.fruit != null:
			_add_mesh(tree, "Jabuticabas", model.fruit, berry)
		var packed := PackedScene.new()
		error = packed.pack(tree)
		tree.free()
		if error == OK:
			error = ResourceSaver.save(packed, DIRECTORY + id + ".scn", ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			return error
	return OK


func _add_mesh(tree: Node3D, label: String, mesh: ArrayMesh, finish: Material) -> void:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = finish
	tree.add_child(node)
	node.owner = tree


func _bark_maps(source: Texture2D, fissured: bool) -> Dictionary:
	var detail := source.get_image()
	if detail.is_compressed():
		detail.decompress()
	detail.clear_mipmaps()
	detail.convert(Image.FORMAT_RGBA8)
	var size := mini(detail.get_width(), 1024)
	detail.resize(size, size, Image.INTERPOLATE_LANCZOS)
	_blend_bark_edges(detail)
	# Remove broad color changes before converting to relief. The gray patches
	# of exfoliating bark are pigment; the finer dark edges are the crevices.
	var local_tone := detail.duplicate() as Image
	local_tone.resize(53 if fissured else 41, 53 if fissured else 41, Image.INTERPOLATE_LANCZOS)
	local_tone.resize(size, size, Image.INTERPOLATE_CUBIC)
	var fine_tone := detail.duplicate() as Image
	fine_tone.resize(size / 3, size / 3, Image.INTERPOLATE_LANCZOS)
	fine_tone.resize(size, size, Image.INTERPOLATE_CUBIC)
	var height := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var response := Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var pixel := detail.get_pixel(x, y)
			var local := local_tone.get_pixel(x, y)
			var lightness := _luminance(pixel)
			var variation := lightness - _luminance(local)
			var pores := clampf(0.5 + (lightness - _luminance(fine_tone.get_pixel(x, y))) * 4.1, 0.0, 1.0)
			var crease := smoothstep(0.020, 0.22, -variation)
			var strength := 1.65 if fissured else 1.04
			var raised := clampf(0.5 + variation * strength - crease * (0.11 if fissured else 0.035), 0.0, 1.0)
			height.set_pixel(x, y, Color(raised, raised, raised))
			var occlusion := 1.0 - crease * (0.52 if fissured else 0.25)
			# Smoother living bark has more sheen than the corky ridges of the ipê.
			var rough := clampf((0.86 if fissured else 0.65) + crease * 0.15 - variation * 0.37, 0.55, 0.99)
			response.set_pixel(x, y, Color(occlusion, rough, pores))
	height.bump_map_to_normal_map(2.9 if fissured else 1.65)
	height.generate_mipmaps(true)
	response.generate_mipmaps()
	detail.generate_mipmaps()
	detail.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_SRGB)
	height.compress(Image.COMPRESS_BPTC, Image.COMPRESS_SOURCE_NORMAL)
	return {
		"albedo": ImageTexture.create_from_image(detail),
		"normal": ImageTexture.create_from_image(height),
		"response": ImageTexture.create_from_image(response),
	}


static func _blend_bark_edges(image: Image) -> void:
	# Join opposite edges before baking mipmaps and the lighting-response maps.
	var size := image.get_width()
	var band := maxi(2, roundi(size * 0.07))
	for axis in 2:
		for row in size:
			for column in band:
				var a := Vector2i(column, row) if axis == 0 else Vector2i(row, column)
				var b := Vector2i(size - 1 - column, row) if axis == 0 else Vector2i(row, size - 1 - column)
				var left := image.get_pixelv(a)
				var right := image.get_pixelv(b)
				var strength := (1.0 - smoothstep(0.0, band - 1.0, column)) * 0.5
				image.set_pixelv(a, left.lerp(right, strength))
				image.set_pixelv(b, right.lerp(left, strength))


static func _luminance(value: Color) -> float:
	return value.r * 0.2126 + value.g * 0.7152 + value.b * 0.0722


func _bark_material(flowering: bool, maps: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WOOD
	material.resource_name = "Casca fissurada de ipê amarelo" if flowering else "Casca fina de jabuticabeira"
	material.set_shader_parameter("bark_albedo", maps.albedo)
	material.set_shader_parameter("bark_normal", maps.normal)
	material.set_shader_parameter("bark_response", maps.response)
	material.set_shader_parameter("bark_tint", Color("e3e0d9") if flowering else Color("e7e5de"))
	material.set_shader_parameter("relief", 0.64 if flowering else 0.53)
	material.set_shader_parameter("surface_specular", 0.26 if flowering else 0.31)
	material.set_shader_parameter("pore_contrast", 0.12 if flowering else 0.30)
	material.set_shader_parameter("grain_scale", Vector3(16.5, 11.5, 16.5) if flowering else Vector3(13.0, 12.0, 13.0))
	return material
