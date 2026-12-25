extends "res://scripts/tools/street/offline_scene_builder.gd"

const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const Ground = preload("res://scripts/tools/build_jabuticabeiras_ground.gd")
const Facades = preload("res://scripts/tools/build_jabuticabeiras_facades.gd")
const Ends = preload("res://scripts/tools/build_jabuticabeiras_ends.gd")
const Stairs = preload("res://scripts/tools/build_jabuticabeiras_stairs.gd")
const ShadowBake = preload("res://scripts/tools/build_jabuticabeiras_shadows.gd")
const Backdrop = preload("res://scripts/tools/build_jabuticabeiras_backdrop.gd")
const Landscape = preload("res://scripts/tools/build_jabuticabeiras_landscape.gd")
const Masonry = preload("res://scripts/tools/build_jabuticabeiras_masonry.gd")
const Architecture = preload("res://scripts/tools/build_jabuticabeiras_architecture.gd")
const Streetscape = preload("res://scripts/tools/build_jabuticabeiras_streetscape.gd")
const StreetMeshes = preload("res://scripts/tools/street/street_meshes.gd")
const CanopyLight = preload("res://scripts/tools/street/canopy_light.gd")
const PlantedTreeMesh = preload("res://scripts/tools/street/planted_tree_mesh.gd")
const TreeClearance = preload("res://scripts/tools/street/tree_clearance.gd")
const TreeMesh = preload("res://scripts/tools/build_jabuticabeiras_trees.gd")
const Roadside = preload("res://scripts/tools/street/roadside_equipment.gd")
const VerandaPlants = preload("res://scripts/tools/street/veranda_plants.gd")
const ParkedCar = preload("res://scripts/tools/street/parked_car_mesh.gd")
const F = Facades.Facade

# Station, frontage, eaves, facade, setback beyond the walk and tiled roof.
const LEFT := [
	[5.6, 8.35, 4.02, F.IVORY, 1.05, true], [15.7, 7.8, 5.72, F.GARAGE, 0.56, false],
	[25.0, 8.7, 5.49, F.WORKSHOP, 0.90, false],
	[35.6, 8.8, 5.86, F.AZUL_COLONIAL, 0.38, true],
	[45.6, 9.6, 5.73, F.OCRE_COLONIAL, 0.47, true],
	[55.6, 7.2, 5.42, F.OCRE_COLONIAL, 1.62, true],
	[67.5, 8.8, 3.58, F.CASA_DA_PERGOLA, 4.88, true],
	[87.0, 8.6, 5.47, F.VILA_DO_CAIS, 4.91, true],
]
const RIGHT := [
	[5.4, 8.6, 4.8, F.BRICK, 0.82, true], [15.9, 8.0, 6.75, F.BAKERY, 1.80, true],
	[24.5, 7.1, 5.45, F.HARDWARE, 0.84, true],
	[39.6, 8.6, 5.79, F.SOBRADO_DA_ESCADA, 0.62, true],
	[63.5, 9.1, 5.67, F.VILA_DO_CAIS, 4.83, true],
	[84.5, 9.8, 3.81, F.CASA_COM_VARANDA, 4.62, true],
	[106.0, 8.6, 3.87, F.CASA_DA_PERGOLA, 4.96, true],
	[132.5, 9.8, 6.06, F.MERCEARIA_DA_BAIA, 2.65, true],
	[149.0, 8.6, 3.38, F.CASA_DO_PATAMAR, 4.12, true],
	[166.0, 11.6, 5.95, F.VILA_DO_CAIS, 4.79, true],
]
const STUCCO = preload("res://assets/textures/neighborhood/stucco-albedo.res")
const STONE = preload("res://assets/textures/neighborhood/limestone-albedo.res")
const STONE_NORMAL = preload("res://assets/textures/neighborhood/limestone-normal.res")
const BASALT = preload("res://assets/textures/jabuticabeiras/basalto-assentado.png")
const ROOF = preload("res://assets/textures/jabuticabeiras/telha-colonial.png")
const LEAVES = preload("res://assets/textures/jabuticabeiras/jabuticaba-spray.png")
const HYDRANGEA = preload("res://assets/textures/jabuticabeiras/hortensia-serra.png")
const FERN = preload("res://assets/textures/jabuticabeiras/samambaia.png")
const SPRING_VINE = preload("res://assets/textures/jabuticabeiras/primavera-em-flor.png")
const XANADU = preload("res://assets/textures/jabuticabeiras/xanadu.png")
const FOLIAGE = preload("res://assets/shaders/jabuticabeiras/leaves.gdshader")
const HALO = preload("res://assets/shaders/jabuticabeiras/lamp_halo.gdshader")
const BARK = preload("res://assets/models/trees/textures/jabuticabeira-casca.png")
const BARK_NORMAL = preload("res://assets/models/trees/jabuticabeira-casca-normal.res")
const TREE_LIBRARY := "res://assets/models/trees/"

var tree_clearance := TreeClearance.new()
var _random := RandomNumberGenerator.new()
var _leaf_litter_trees: Array[Vector3] = []
var _canopy_shadows: Array[Vector4] = []
var _catalog_plant_finishes: Dictionary[String, ShaderMaterial] = {}
var _lamps: Array[Vector4] = []


func build() -> Node3D:
	tree_clearance.clear()
	_random.seed = 982733
	_leaf_litter_trees.clear()
	_canopy_shadows.clear()
	_catalog_plant_finishes.clear()
	_lamps.clear()
	batch_size = 38.0
	center_batches_vertically = true
	begin("RuaDasJabuticabeiras", "StreetObjects")
	StreetMeshes.install(meshes)
	meshes["bakery_customer"] = ParkedCar.build()
	meshes["service_car"] = meshes["bakery_customer"]
	_setup_finishes()
	_install_plant_meshes()
	var ground := Ground.new()
	ground.build(scene_root)
	var masonry := Masonry.new()
	var facades := Facades.new(self, masonry)
	_frontage(facades, LEFT, -1.0)
	_frontage(facades, RIGHT, 1.0)
	_terraced_gardens(masonry)
	Ends.new(self).build(facades, masonry)
	Stairs.new(self, masonry).build(facades)
	var landscape := Landscape.new(masonry, tree_clearance)
	landscape.build(scene_root)
	Streetscape.new(self, masonry).build()
	_utilities(masonry)
	Roadside.signs(self, masonry)
	facades.finish(scene_root)
	tree_clearance.capture_architecture(scene_root)
	landscape.plant_groves(scene_root)
	Backdrop.new().build(scene_root)
	_plants()
	_verge_detail()
	_street_furniture()
	_parked_car()
	var max_bar_radius := 0.0
	for batch: String in _batches:
		if batch.begins_with("beam:"):
			for placement: Transform3D in _batches[batch]:
				max_bar_radius = maxf(max_bar_radius, maxf(placement.basis.x.length(), placement.basis.z.length()))
	meshes["beam"] = StreetMeshes.round_bar(max_bar_radius)
	ground.set_surface_bake(ShadowBake.new().bake(_colliders, _canopy_shadows, _lamps), ShadowBake.BOUNDS)
	finish()
	_finish_plant_materials()
	_finish_lights()
	_finish_street_materials()
	scene_root.set_meta("tree_clearance_volumes", tree_clearance.volumes)
	scene_root.set_meta("street_length", Layout.LENGTH)
	scene_root.set_meta("facade_count", LEFT.size() + RIGHT.size())
	return scene_root


func _setup_finishes() -> void:
	var paints := {
		"coping": "999183", "window_sill": "aea396", "zinc": "808481", "armature": "515653",
		"dark_iron": "353936", "cable": "555650", "steel_gate": "48625b", "grate": "45433c",
		"address_plate": "404a42", "shop_sign_green": "314a3b", "shop_sign_gray": "4d5151", "awning_cloth": "e2dfce",
		"water_tank": "333f4d", "planter": "9d634e", "soil": "514638", "wood": "97704e",
		"lens": "e0dbc9", "sign_green": "355247", "brick_wall": "a3977b", "parked_car": "ffffff",
		"basalt_wall": "a3a39a", "ceramic": "a07556", "tile_green": "314f3e", "plaster_trim": "aca08a",
		"awning_metal": "354749", "awning_market": "ad5840", "shop_reveal": "686854", "drain_recess": "222423",
		"baked_compressor": "a45d3b", "service_car": "eae7db",
	}
	for name: String in paints:
		var material := StandardMaterial3D.new()
		material.resource_name = name
		material.albedo_color = Color(paints[name])
		material.roughness = 0.86
		materials[name] = material
	for name in ["window_sill", "coping", "armature"]:
		var material := materials[name]
		material.albedo_texture = STONE
		material.normal_texture = STONE_NORMAL
		material.normal_enabled = true
		material.normal_scale = 0.36
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3.ONE * 0.56
	materials["zinc"].metallic = 0.38
	materials["zinc"].roughness = 0.57
	materials["grate"].metallic = 0.56
	materials["grate"].roughness = 0.64
	materials["drain_recess"].shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	materials["steel_gate"].metallic = 0.32
	materials["steel_gate"].roughness = 0.65
	materials["awning_metal"].metallic = 0.27
	materials["awning_metal"].roughness = 0.67
	materials["wood"].albedo_texture = preload("res://assets/textures/neighborhood/timber-albedo.res")
	materials["wood"].uv1_triplanar = true
	materials["wood"].uv1_world_triplanar = true
	materials["wood"].uv1_scale = Vector3.ONE * 0.92
	materials["planter"].albedo_texture = STUCCO
	materials["planter"].uv1_triplanar = true
	materials["planter"].uv1_scale = Vector3.ONE * 1.1
	materials["planter"].roughness = 0.88
	materials["brick_wall"].albedo_texture = STUCCO
	materials["brick_wall"].uv1_triplanar = true
	materials["brick_wall"].uv1_world_triplanar = true
	materials["brick_wall"].uv1_scale = Vector3.ONE * 0.40
	materials["basalt_wall"].albedo_texture = BASALT
	materials["basalt_wall"].uv1_triplanar = true
	materials["basalt_wall"].uv1_world_triplanar = true
	materials["basalt_wall"].uv1_scale = Vector3(0.38, 0.58, 0.38)
	materials["basalt_wall"].texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	materials["plaster_trim"].albedo_texture = STUCCO
	materials["plaster_trim"].uv1_triplanar = true
	materials["plaster_trim"].uv1_world_triplanar = true
	materials["plaster_trim"].uv1_scale = Vector3.ONE * 0.68
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color("a59b92")
	roof.albedo_texture = ROOF
	roof.roughness = 0.94
	roof.uv1_scale = Vector3(5.4, 5.0, 1.0)
	roof.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	materials["roof_tile"] = roof
	var bark := StandardMaterial3D.new()
	bark.resource_name = "casca-jabuticabeira"
	bark.roughness = 0.96
	bark.albedo_color = Color("b1a8a0")
	bark.albedo_texture = BARK
	bark.normal_enabled = true
	bark.normal_texture = BARK_NORMAL
	bark.normal_scale = 0.58
	bark.vertex_color_use_as_albedo = true
	bark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	materials["tree_bark"] = bark
	var post := materials["wood"].duplicate() as StandardMaterial3D
	post.resource_name = "poste-de-madeira"
	post.albedo_color = Color("716653")
	post.uv1_scale = Vector3(0.93, 0.28, 0.93)
	materials["utility_timber"] = post
	# The shared builder batches by a standard material palette. Replace this
	# entry after batching so the generated canopy can use its own shader.
	materials["tree_leaves"] = StandardMaterial3D.new()
	materials["hydrangea"] = StandardMaterial3D.new()
	materials["fern"] = StandardMaterial3D.new()
	materials["climbing_flowers"] = StandardMaterial3D.new()
	materials["xanadu"] = StandardMaterial3D.new()
	materials["street_halo"] = StandardMaterial3D.new()
	var lamp := StandardMaterial3D.new()
	lamp.resource_name = "amber_light"
	lamp.albedo_color = Color("efd4a1")
	lamp.emission_enabled = true
	lamp.emission = Color("ffd28a")
	lamp.emission_energy_multiplier = 1.8
	materials["amber_light"] = lamp
	var bread := StandardMaterial3D.new()
	bread.vertex_color_use_as_albedo = true
	bread.roughness = 0.84
	materials["baked_bread"] = bread
	var roll := SphereMesh.new()
	roll.radial_segments = 12
	roll.rings = 4
	meshes["compressor_tank"] = roll
	meshes["bread_roll"] = preload("res://scripts/tools/street/bakery_loaf.gd").build()
	var halo := QuadMesh.new()
	halo.size = Vector2.ONE
	meshes["lamp_halo"] = halo
	var pole := CylinderMesh.new()
	pole.top_radius = 0.73
	pole.bottom_radius = 1.0
	pole.height = 1.0
	pole.radial_segments = 8
	# The sides taper linearly, so a middle ring only adds coplanar triangles.
	pole.rings = 0
	meshes["pole"] = pole
	var tank := pole.duplicate() as CylinderMesh
	tank.top_radius = 0.47
	tank.bottom_radius = 0.50
	tank.radial_segments = 16
	meshes["tank"] = tank


func _finish_plant_materials() -> void:
	var finishes := {
		materials["tree_leaves"]: _foliage_material("street_leaves", LEAVES),
		materials["hydrangea"]: _foliage_material("hydrangea", HYDRANGEA, true, Color("e8f3ff")),
		materials["fern"]: _foliage_material("fern", FERN),
		materials["climbing_flowers"]: _foliage_material("climbing_flowers", SPRING_VINE, true, Color("fff0eb")),
		materials["xanadu"]: _foliage_material("xanadu", XANADU),
	}
	for family in _catalog_plant_finishes:
		finishes[materials[family]] = _catalog_plant_finishes[family]
	for instance in scene_root.get_children():
		if not instance is MultiMeshInstance3D:
			continue
		var finish: Material = instance.material_override
		if finishes.has(finish):
			instance.material_override = finishes[finish]
			instance.visibility_range_end = 0.0
		elif finish == materials["tree_bark"] or String(instance.name).begins_with("bark_"):
			instance.visibility_range_end = 0.0


func _foliage_material(label: String, texture: Texture2D, flowers := false, flower_tint := Color("fff2d6")) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.resource_name = label
	material.shader = FOLIAGE
	material.set_shader_parameter("leaf_spray", texture)
	material.set_shader_parameter("flowers", flowers)
	material.set_shader_parameter("flower_tint", flower_tint)
	material.set_shader_parameter("sun_direction", Layout.SUN_DIRECTION.normalized())
	return material


func _finish_lights() -> void:
	var glow := ShaderMaterial.new()
	glow.shader = HALO
	for instance in scene_root.get_children():
		if instance is MultiMeshInstance3D and instance.material_override == materials["street_halo"]:
			instance.material_override = glow
			instance.visibility_range_end = 105.0


func _finish_street_materials() -> void:
	var canvas := ShaderMaterial.new()
	canvas.shader = preload("res://assets/shaders/jabuticabeiras/awning.gdshader")
	canvas.set_shader_parameter("shop_finishes", Masonry.SHOP_FINISHES)
	var enamel := ShaderMaterial.new()
	enamel.shader = preload("res://assets/shaders/jabuticabeiras/parked_car.gdshader")
	enamel.set_shader_parameter("sky", Masonry.CLOUDS)
	enamel.set_shader_parameter("frontage", Masonry.FRONTAGE_REFLECTION)
	enamel.set_shader_parameter("enamel", Color("43716f"))
	enamel.set_shader_parameter("headlamp", preload("res://assets/textures/hatch_1000/farol.jpg"))
	enamel.set_shader_parameter("taillamp", preload("res://assets/textures/hatch_1000/lanterna.jpg"))
	enamel.set_shader_parameter("indicator", preload("res://assets/textures/hatch_1000/seta.jpg"))
	enamel.set_shader_parameter("plate", preload("res://assets/textures/hatch_1000/placa.png"))
	enamel.set_shader_parameter("reverse_light", preload("res://assets/textures/hatch_1000/re.jpg"))
	enamel.set_shader_parameter("tire", preload("res://assets/textures/hatch_1000/pneu.png"))
	var service_enamel := enamel.duplicate() as ShaderMaterial
	service_enamel.set_shader_parameter("enamel", Color("c5baa0"))
	var market_canvas := canvas.duplicate() as ShaderMaterial
	market_canvas.set_shader_parameter("colored_canvas", true)
	market_canvas.set_shader_parameter("fabric_dye", Color("963c31"))
	for node in scene_root.get_children():
		if node is MultiMeshInstance3D:
			if node.material_override == materials["awning_cloth"]:
				node.material_override = canvas
			elif node.material_override == materials["awning_market"]:
				node.material_override = market_canvas
			elif node.material_override == materials["parked_car"]:
				node.material_override = enamel
			elif node.material_override == materials["service_car"]:
				node.material_override = service_enamel


func _frontage(facades: RefCounted, lots: Array, side: float) -> void:
	for index in lots.size():
		var lot: Array = lots[index]
		var station: float = lot[0]
		var width: float = lot[1]
		var height: float = lot[2]
		var setback: float = lot[4]
		var curb := maxf(Layout.half_width(station), maxf(Layout.half_width(station - width * 0.5), Layout.half_width(station + width * 0.5)))
		var offset := side * (curb + Layout.SIDEWALK_WIDTH + setback)
		# Level shop floors span several metres of rising ground behind the walk.
		var floor_lift := 0.13
		if lot[3] == F.WORKSHOP:
			floor_lift += 0.12
		elif lot[3] == F.MARKET:
			floor_lift += 0.52
		if lot[3] in [F.CASA_COM_VARANDA, F.VILA_DO_CAIS, F.CASA_DA_PERGOLA, F.MERCEARIA_DA_BAIA, F.CASA_DO_PATAMAR]:
			floor_lift = maxf(Ground.surface_lift(station, offset), Ground.surface_lift(station, offset - side * 2.3)) + 0.19
		if lot[3] == F.CASA_DO_PATAMAR:
			floor_lift += 1.09
		var land := _edge(station, offset, floor_lift)
		var depth := 6.6 + float(index % 4) * 0.77
		facades.add(land, width, height, depth, _facade_yaw(station, side), lot[3], lot[5], 14 + index * 6 + int(side > 0.0))
	# The rear walls end with the contiguous shops. Beyond these lots the
	# detached houses have individual garden walls and an open view downhill.
	for station: float in [5.0, 22.0, 39.0]:
		var here := _edge(station, 17.0 * side, 1.11)
		add_box(here, Vector3(17.6, 2.5, 0.42), "brick_wall", true, _facade_yaw(station, side))


func _edge(station: float, offset: float, lift: float) -> Vector3:
	return Layout.position_at(station, offset, lift)


func _facade_yaw(station: float, side: float) -> float:
	var inward := Layout.right(station) * -side
	return atan2(inward.x, inward.y)


func _terraced_gardens(masonry: Masonry) -> void:
	var structure := Architecture.new(self, masonry)
	for plot: Vector4 in [Vector4(53.8, -1, 2.81, 0.85), Vector4(59.1, -1, 2.59, 0.66),
			Vector4(56.3, 1, 2.38, 0.61), Vector4(93.5, -1, 2.67, 0.67),
			Vector4(126.2, 1, 2.76, 0.82), Vector4(69.3, 1, 2.02, 0.56)]:
		var setback := plot.y * (Layout.half_width(plot.x) + Layout.SIDEWALK_WIDTH + 0.48)
		var yaw := _facade_yaw(plot.x, plot.y)
		var frame := Transform3D(Basis(Vector3.UP, yaw), _surface_position(plot.x, setback))
		masonry.begin(frame)
		structure.rubble_wall(Vector3(0, plot.w * 0.36, 0), plot.z, plot.w, 0.38, int(plot.x * 121.0))
		masonry.box(Vector3(0, plot.w * 0.29, -0.51), Vector3(plot.z - 0.10, plot.w * 0.62, 0.90),
			Masonry.Finish.RUBBLE, Color("8b8879"))
		add_box(frame * Vector3(0, plot.w * 0.70, -0.52), Vector3(plot.z - 0.10, 0.08, 0.87), "soil", false, yaw, false)
		add_collision(frame * Vector3(0, plot.w * 0.28, -0.11), Vector3(plot.z, plot.w * 0.88, 0.62), yaw)
		for plant in 3:
			var x := (plant - 1.0) * (plot.z / 3.11)
			var at := frame * Vector3(x, plot.w * 0.72, -0.56 - (plant % 2) * 0.21)
			if plant == 1:
				understory(at, 1.08, yaw + plot.x, false)
			else:
				xanadu(at, 1.17 + 0.19 * (plant % 2), yaw - plot.x + plant)


func _install_plant_meshes() -> void:
	var builder := TreeMesh.new()
	for index in 3:
		meshes["distant_bark_%d" % index] = builder.build_distant_bark(index)
		meshes["distant_crown_%d" % index] = builder.build_forest_crown(index)
	meshes["shrub"] = builder.build_shrub()
	meshes["fern"] = builder.build_understory(true)
	meshes["hydrangea"] = builder.build_understory(false)
	meshes["climber"] = builder.build_climber()
	meshes["xanadu"] = builder.build_xanadu()
	meshes["bananeira"] = builder.build_banana()
	meshes["jeriva"] = builder.build_jeriva()
	meshes["bromelia"] = builder.build_bromeliad()
	var balcony := VerandaPlants.new()
	meshes["primavera_varanda"] = balcony.build(false)
	meshes["avenca_pendente"] = balcony.build(true)
	var blades := StandardMaterial3D.new()
	blades.vertex_color_use_as_albedo = true
	blades.cull_mode = BaseMaterial3D.CULL_DISABLED
	blades.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	blades.roughness = 0.71
	materials["folha_bananeira"] = blades


func _plants() -> void:
	# Signed setback from the curb, crown width, total height and length along the road.
	# The large trees at the stair and in the gardens frame different parts of the drive.
	for tree: Array in [
		["jabuticabeira-aberta", 11.9, -0.55, Vector3(10.1, 9.15, 8.7), 3.18, 180, 1.8, 0.18],
		["jabuticabeira-alta", 32.1, 0.62, Vector3(8.6, 9.15, 7.7), 3.18, 0, 2.30, 0.14],
		["jabuticabeira-bifurcada", 49.2, -0.48, Vector3(8.9, 7.9, 7.5), 3.12, 300, 1.16, 0.105],
		["jabuticabeira-torta", 63.7, -0.85, Vector3(7.4, 7.8, 6.8), 3.4, 60, 2.8, 0.06],
		["jabuticabeira-redonda", 75.6, 4.70, Vector3(6.5, 7.1, 6.3), 2.75, 180, 3.1],
		["jabuticabeira-de-dois-bracos", 82.0, -1.05, Vector3(10.2, 9.15, 8.5), 3.48, 0, 2.35],
		["jabuticabeira-vistosa", 95.4, 6.60, Vector3(7.4, 8.4, 6.9), 2.9, 300, 3.65],
		["jabuticabeira-jovem", 109.8, -5.24, Vector3(7.0, 7.45, 6.1), 3.45, 270, 2.75, -0.05],
		["jabuticabeira-estreita", 119.8, 5.60, Vector3(8.4, 8.65, 7.1), 3.2, 30, 2.5],
		["jabuticabeira-copa-baixa", 146.0, -5.72, Vector3(10.8, 9.4, 8.1), 4.30, 270, 4.2, 0.12],
		["jabuticabeira-copa-irregular", 157.1, 20.4, Vector3(6.9, 8.2, 6.7), 2.8, 180, 3.4],
		["jabuticabeira-levemente-curva", 169.8, -6.08, Vector3(8.0, 8.8, 7.4), 4.10, 60, 3.6],
		["ipe-amarelo-ereto", -9.0, 7.50, Vector3(9.3, 8.2, 8.8), 1.8, 0, 4.50],
		["ipe-amarelo-inclinado", 51.7, 27.15, Vector3(8.0, 8.6, 8.3), 2.6, 30, 3.9],
		["ipe-amarelo-de-leque", 148.7, 21.80, Vector3(8.1, 8.4, 9.0), 2.7, 30, 4.1],
		# Mature stems stand on the bank beyond the walk. The high, spreading
		# forks reach over the curb; stagger the crowns to leave windows onto the bay.
		["jabuticabeira-de-dois-bracos", 98.8, -4.85, Vector3(11.4, 10.4, 8.8), 4.8, 204, 4.0, 0.09],
		["jabuticabeira-bifurcada", 125.4, -5.18, Vector3(15.8, 13.2, 12.9), 5.4, 127, 4.6, 0.11],
		["jabuticabeira-torta", 158.3, -4.90, Vector3(11.0, 10.7, 9.2), 4.8, 248, 3.9, 0.07],
	]:
		var station: float = tree[1]
		var setback: float = tree[2]
		var side := signf(setback)
		var offset := side * Layout.half_width(station) + setback
		var in_walk := absf(setback) <= Layout.SIDEWALK_WIDTH
		var lean: float = tree[7] if tree.size() > 7 else 0.0
		var site := _catalog_tree(tree[0], station, offset, tree[3], tree[4], tree[5], tree[6],
			true, in_walk, lean)
		if in_walk:
			_leaf_litter_trees.append(site)
			_tree_pit(site, station, side)

	# Grove edges belong to the inland gardens and to the nursery behind the start.
	var distant_sites: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		var count := 10 if side < 0.0 else 18
		var end_station := 66.0 if side < 0.0 else 149.0
		for index in count:
			var station := lerpf(-12.0, end_station, float(index) / (count - 1)) + _random.randf_range(-2.1, 2.1)
			var offset := side * _random.randf_range(21.0, 39.0)
			var site := _surface_position(station, offset)
			_distant_tree(_tree_frame(site, _random.randf_range(7.2, 11.3)), index % 3, distant_sites)
	# The gate opens into a farm lane. Keep the tree line on its inland edge.
	for tree: Vector4 in [Vector4(188.1, 11.5, 6.7, 0), Vector4(192.8, 15.6, 8.2, 1),
			Vector4(196.6, 0.6, 6.0, 2), Vector4(200.5, 7.7, 7.3, 0), Vector4(203.0, 17.9, 8.8, 2)]:
		var site := _surface_position(tree.x, tree.y)
		_distant_tree(_tree_frame(site, tree.z), int(tree.w), distant_sites)
	_garden_palms()
	_terminal_banks()
	for plant: Vector3 in [Vector3(17.8, 1, 0.70), Vector3(18.7, 1, 0.42), Vector3(35.1, 1, 1.0)]:
		var site := _surface_position(plant.x, plant.y * (Layout.half_width(plant.x) + 1.65))
		planter(site, plant.z, plant.x)
	for yard: Vector2 in [Vector2(72.0, 9.6), Vector2(77.7, -10.4)]:
		var scale := 1.10 if yard.y > 0.0 else 0.81
		add_instance("bananeira", "folha_bananeira", _surface_position(yard.x, yard.y), Vector3.ONE * scale, yard.x)
	for bed: Vector3 in [Vector3(10.73, -1, 0.63), Vector3(11.70, -1, 0.54), Vector3(50.74, 1, 0.57),
			Vector3(61.45, -1, 0.69), Vector3(81.28, -1, 0.57)]:
		var offset := bed.y * (Layout.half_width(bed.x) + 0.80)
		understory(_surface_position(bed.x, offset), bed.z, bed.x, true)


func _garden_palms() -> void:
	var mesh: ArrayMesh = meshes["jeriva"]
	var crown_and_trunk := TreeClearance.mesh_bounds(mesh, 48)
	# Plant behind the front garden walls, with open sky above the roofs.
	for lot: Vector3 in [Vector3(36, -16, 1.12), Vector3(62, 16, 1.24),
			Vector3(87, -15, 1.03), Vector3(111, 18, 1.25), Vector3(147, 16, 1.10)]:
		for attempt in 18:
			var separation := float(attempt / 3) * 1.75
			var station: float = lot.x + [0.0, -2.9, 3.4][attempt % 3]
			var offset := lot.y + signf(lot.y) * separation
			var frame := Transform3D(Basis(Vector3.UP, lot.x * 0.49).scaled_local(Vector3.ONE * lot.z),
				_surface_position(station, offset))
			if tree_clearance.fits(frame, mesh.get_aabb(), crown_and_trunk):
				var palm := MeshInstance3D.new()
				palm.name = "JerivaDoQuintal_%d" % int(lot.x)
				palm.mesh = mesh
				palm.material_override = materials["folha_bananeira"]
				palm.transform = frame
				palm.set_meta("bake_occluder", true)
				scene_root.add_child(palm)
				break


func understory(site: Vector3, size: float, yaw: float, fern: bool) -> void:
	var plant := "fern" if fern else "hydrangea"
	add_instance(plant, plant, site, Vector3.ONE * size, yaw, false)


func xanadu(site: Vector3, size: float, yaw: float) -> void:
	var phase := sin(site.x * 1.48 + site.z * 1.31)
	add_instance("xanadu", "xanadu", site, Vector3(0.82 + phase * 0.13, 0.91, 0.82 - phase * 0.13) * size, yaw, false)
	if phase > -0.13:
		var shift := Vector3(cos(yaw), 0, sin(yaw)) * size * 0.22
		add_instance("bromelia", "folha_bananeira", site + shift, Vector3.ONE * size * 0.52, yaw + phase, false)


func climber(frame: Transform3D, path: PackedVector3Array) -> void:
	var yaw := frame.basis.get_euler().y
	for index in range(1, path.size()):
		beam(frame * path[index - 1], frame * path[index], maxf(0.010, 0.027 - index * 0.002), "tree_bark")
		if index >= 2:
			var site := path[index - 1].lerp(path[index], 0.75)
			var size := Vector3(1.24 + 0.21 * sin(index * 2.3), 0.91 + 0.12 * cos(index * 3.74), 1.12)
			add_instance("climber", "climbing_flowers", frame * site, size, yaw + sin(index * 3.25) * 0.41, false)


func _terminal_banks() -> void:
	var bank_patches := [
		Vector4(99.5, -8.5, 1.4, 7.0), Vector4(112.6, -8.7, 1.15, 6.0),
		Vector4(124.2, -8.6, 1.75, 13.0), Vector4(132.7, -10.1, 2.40, 11.0),
		Vector4(151.0, -8.2, 1.25, 8.0), Vector4(159.4, -9.4, 2.1, 14.0),
		Vector4(173.0, -10.3, 2.15, 9.0), Vector4(183.0, -13.7, 2.2, 9.0),
		Vector4(-3.3, -9.38, 1.25, 5.0), Vector4(-8.1, 8.87, 1.40, 7.0),
		Vector4(-12.8, -8.82, 1.73, 6.0),
	]
	var natural := RandomNumberGenerator.new()
	natural.seed = 214293
	for row: Vector4 in bank_patches:
		for index in int(row.w):
			var azimuth := float(index) * 2.399963
			var shift := Vector2.from_angle(azimuth) * row.z * sqrt((index + 0.35) / row.w)
			var site := _surface_position(row.x + shift.x, row.y + shift.y)
			var scale := natural.randf_range(0.65, 1.16)
			if row.x > 95.0:
				scale *= lerpf(1.1, 1.82, 1.0 - shift.length() / row.z)
			if index % 3 == 0:
				understory(site, scale, azimuth, true)
			elif index % 4 == 1:
				understory(site, scale, azimuth, false)
			else:
				add_instance("shrub", "tree_leaves", site + Vector3.UP * scale * 0.38,
					Vector3(1.18, 0.71, 1.078) * scale, azimuth, false)

	# Wind-pruned scrub grows in small woody stools along the shoulder. The
	# taller clumps break the grass line between the three individual trees.
	for bush: Vector3 in [
		Vector3(101.5, -8.2, 2.2), Vector3(114.7, -7.8, 1.6), Vector3(119.1, -9.0, 2.75),
		Vector3(128.8, -8.05, 2.40), Vector3(132.6, -9.15, 2.95), Vector3(139.0, -7.9, 1.62),
		Vector3(153.5, -8.05, 2.65), Vector3(158.0, -9.0, 2.25), Vector3(162.4, -7.8, 1.55),
		Vector3(176.6, -10.1, 2.90), Vector3(184.0, -11.8, 2.40),
		Vector3(186.7, -6.4, 1.91), Vector3(189.9, -3.9, 1.55), Vector3(193.8, 1.7, 2.24),
		Vector3(196.0, 8.4, 1.98), Vector3(188.4, 9.55, 1.83), Vector3(198.1, 13.9, 2.17),
	]:
		var site := _surface_position(bush.x, bush.y)
		var h := bush.z
		var turn := bush.x * 1.2
		add_instance("distant_bark_%d" % (int(bush.x) % 3), "tree_bark", site, Vector3.ONE * h, turn, false)
		for shoot in 4:
			var angle := turn + shoot * 2.40
			var center := site + Vector3(cos(angle) * 0.23, 0.52 + 0.10 * (shoot % 3), sin(angle) * 0.23) * h
			var mass := Vector3(0.72 + 0.11 * sin(angle), 0.59, 0.67) * h
			add_instance("shrub", "tree_leaves", center, mass, angle, false)


func _verge_detail() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 682590
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	material.roughness = 1.0
	for sector in ceili(Layout.LENGTH / 32.0):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(material)
		for group in 33:
			var station := sector * 32.0 + random.randf_range(0.3, 31.7)
			if station >= Layout.LENGTH:
				continue
			var side := -1.0 if group % 2 == 0 else 1.0
			var offset := side * (Layout.paving_edge(station) + random.randf_range(0.15, 0.96))
			var group_site := _surface_position(station, offset)
			for blade in 8:
				var angle := random.randf_range(0.0, TAU)
				var outward := Vector3(cos(angle), 0.0, sin(angle))
				var hinge := group_site + outward * random.randf_range(0.018, 0.12)
				var width := random.randf_range(0.008, 0.017)
				var height := random.randf_range(0.066, 0.26)
				var across := outward.cross(Vector3.UP) * width
				var tip := hinge + outward * height * 0.57 + Vector3.UP * height
				var color := Color("3b4b30").lerp(Color("a19358"), random.randf())
				_ground_triangle(surface, hinge - across, hinge + across, tip, color)
		for sprout in 17:
			var station := sector * 32.0 + random.randf_range(0.3, 31.7)
			if station > Layout.LENGTH - 1.0:
				continue
			var side := -1.0 if sprout % 2 else 1.0
			var offset := side * (Layout.half_width(station) + random.randf_range(0.12, 0.20))
			var site := _surface_position(station, offset) + Vector3.UP * 0.024
			for blade in (3 + sprout % 4):
				var angle := random.randf_range(0.0, TAU)
				var wide := Vector3(cos(angle), 0.0, sin(angle)) * random.randf_range(0.009, 0.016)
				var bow := Vector3(wide.z, 0.0, -wide.x) * 3.2
				var tip := site + bow + Vector3.UP * random.randf_range(0.031, 0.099)
				var knuckle := site.lerp(tip, 0.53) + Vector3.UP * 0.009
				var tint := Color("64744a").lerp(Color("a6a06b"), random.randf() * 0.72)
				_ground_triangle(surface, site - wide, site + wide, knuckle + wide * 0.49, tint.darkened(0.12))
				_ground_triangle(surface, site - wide, knuckle + wide * 0.49, knuckle - wide * 0.49, tint.darkened(0.08))
				_ground_triangle(surface, knuckle - wide * 0.49, knuckle + wide * 0.49, tip, tint)
		for tree: Vector3 in _leaf_litter_trees:
			var coordinates := Layout.coordinates(Vector2(tree.x, tree.z))
			if floori(coordinates.y / 32.0) != sector:
				continue
			for leaf in 40:
				var station := coordinates.y + random.randf_range(-2.4, 2.4)
				var offset := signf(coordinates.x) * (Layout.half_width(station) + random.randf_range(-0.26, 1.07))
				var center := _surface_position(station, offset) + Vector3.UP * 0.026
				var direction := Vector2.from_angle(random.randf_range(0.0, TAU))
				var long := Vector3(direction.x, 0, direction.y) * random.randf_range(0.015, 0.042)
				var wide := Vector3(-direction.y, 0, direction.x) * random.randf_range(0.011, 0.025)
				var color := Color("917044").lerp(Color("b1a17a"), random.randf())
				_ground_triangle(surface, center - long, center + wide, center + long, color)
				_ground_triangle(surface, center - long, center + long, center - wide, color.darkened(0.14))
		var edge := MeshInstance3D.new()
		edge.name = "VegetacaoRasteira_%d" % sector
		edge.mesh = surface.commit()
		edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		scene_root.add_child(edge)
	_terminal_grass(material)


func _terminal_grass(material: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	var rng := RandomNumberGenerator.new()
	rng.seed = 67741
	for bed: Vector4 in [Vector4(114.8, -11.8, 5.5, 2.1), Vector4(145.0, -14.3, 4.4, 3.25),
			Vector4(168.2, -10.9, 4.6, 2.8), Vector4(-9.9, 6.6, 3.8, 2.7), Vector4(-13.2, -6.1, 4.5, 2.5)]:
		for group in 49:
			var spread := sqrt(rng.randf()) * Vector2.from_angle(rng.randf_range(0.0, TAU))
			var site := _surface_position(bed.x + spread.x * bed.z, bed.y + spread.y * bed.w)
			for leaf in 7:
				var angle := rng.randf_range(0.0, TAU)
				var toward := Vector3(cos(angle), 0.0, sin(angle))
				var width := toward.cross(Vector3.UP) * rng.randf_range(0.012, 0.028)
				var foot := site + toward * rng.randf_range(0.025, 0.14)
				var height := rng.randf_range(0.12, 0.38) * (1.0 - spread.length() * 0.28)
				var tip := foot + (Vector3.UP + toward * 0.52) * height
				var color := Color("526045").lerp(Color("9d995e"), rng.randf())
				_ground_triangle(surface, foot - width, foot + width, tip, color)
	var bed_mesh := MeshInstance3D.new()
	bed_mesh.name = "VegetacaoRasteiraDosLargos"
	bed_mesh.mesh = surface.commit()
	bed_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene_root.add_child(bed_mesh)


func _ground_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	for point: Vector3 in [a, b, c]:
		surface.set_color(color.srgb_to_linear())
		surface.set_normal(Vector3.UP)
		surface.add_vertex(point)


func planter(site: Vector3, size: float, yaw: float, broadleaf := false) -> void:
	var center := site + Vector3.UP * size * 0.312
	add_collision(center, Vector3(0.58, 0.64, 0.58) * size, yaw)
	add_instance("planter", "planter", center, Vector3(0.85, 0.64, 0.85) * size, yaw)
	var rim := site + Vector3.UP * size * 0.573
	add_instance("planter", "soil", rim, Vector3(0.70, 0.032, 0.70) * size, yaw, false)
	if broadleaf:
		xanadu(rim, size * 0.88, yaw)
	else:
		understory(rim, size * 0.82, yaw, true)


func _surface_position(station: float, offset: float) -> Vector3:
	return _edge(station, offset, Ground.surface_lift(station, offset) - 0.018)


func _parked_car() -> void:
	var station := 5.4
	var offset := Layout.half_width(station) - 1.24
	# Park in the widened lower square. Align both axles to the grade.
	var rear := Layout.position_at(station - 1.14, offset, Ground.surface_lift(station - 1.14, offset))
	var front := Layout.position_at(station + 1.14, offset, Ground.surface_lift(station + 1.14, offset))
	var across := Layout.right(station)
	var right := Vector3(across.x, -0.014, across.y).normalized()
	var up := right.cross(front - rear).normalized()
	var forward := up.cross(right).normalized()
	var frame := Transform3D(Basis(right, up, -forward), (front + rear) * 0.5 + up * 0.345)
	add_transformed_instance("bakery_customer", "parked_car", frame)
	add_parked_collision(frame, meshes["bakery_customer"].get_aabb())


func add_parked_collision(frame: Transform3D, bounds: AABB) -> void:
	var indices: PackedInt32Array = _colliders.get_meta("parked_vehicle_shapes", PackedInt32Array())
	indices.append(_colliders.get_child_count())
	add_collision(frame * bounds.get_center(), bounds.size)
	var collider := _colliders.get_child(-1) as CollisionShape3D
	collider.basis = frame.basis.orthonormalized()
	_colliders.set_meta("parked_vehicle_shapes", indices)


func _tree_pit(site: Vector3, station: float, side: float) -> void:
	var basis := Basis(Vector3.UP, _facade_yaw(station, side))
	var offset := Layout.coordinates(Vector2(site.x, site.z)).x
	var uphill := _surface_position(station + 0.42, offset)
	var downhill := _surface_position(station - 0.42, offset)
	var along := (uphill - downhill).normalized() * -side
	var up := basis.z.cross(along).normalized()
	var frame := Transform3D(Basis(along, up, basis.z), site)
	for flank: float in [-1.0, 1.0]:
		var at := frame * Vector3(flank * 0.17, 0.029, flank * 0.35)
		add_instance("bromelia", "folha_bananeira", at, Vector3.ONE * (0.38 + 0.06 * sin(station + flank)), station + flank, false)
	add_transformed_instance("box", "soil",
		frame * Transform3D(Basis.from_scale(Vector3(0.84, 0.019, 1.10)), Vector3.UP * 0.012), false)
	for edge: float in [-1.0, 1.0]:
		add_transformed_instance("box", "basalt_wall",
			frame * Transform3D(Basis.from_scale(Vector3(0.065, 0.038, 1.16)), Vector3(edge * 0.43, 0.018, 0.0)))
		add_transformed_instance("box", "basalt_wall",
			frame * Transform3D(Basis.from_scale(Vector3(0.81, 0.038, 0.065)), Vector3(0.0, 0.018, edge * 0.55)))


func _tree_frame(site: Vector3, size: float) -> Transform3D:
	var turn := _random.randf_range(0.0, TAU)
	var scale := Vector3(_random.randf_range(0.86, 1.13), 1.0, _random.randf_range(0.85, 1.08)) * size
	return Transform3D(Basis(Vector3.UP, turn).scaled_local(scale), site)


func _distant_tree(frame: Transform3D, species: int, planted: Array[Vector3]) -> void:
	var bark_key := "distant_bark_%d" % species
	var crown_key := "distant_crown_%d" % species
	var bounds := meshes[bark_key].get_aabb().merge(meshes[crown_key].get_aabb())
	var parts := TreeClearance.mesh_bounds(meshes[bark_key])
	parts.append_array(TreeClearance.mesh_bounds(meshes[crown_key], 6))
	var site := Layout.coordinates(Vector2(frame.origin.x, frame.origin.z))
	# Search behind the frontage at the original scale. Moving along the row
	# or farther from the road keeps the lookout and nursery approaches open.
	for distance in range(0, 25, 2):
		var bearings := 1 if distance == 0 else 9
		for bearing in bearings:
			var direction := Vector2.from_angle(-PI * 0.5 + bearing * PI / 8.0)
			var offset := site.x + signf(site.x) * direction.x * distance
			var station := site.y + direction.y * distance
			if absf(offset) > Landscape.LATERAL_EDGE or station < Landscape.SOUTH_EDGE or station > Landscape.NORTH_EDGE:
				continue
			if distance > 0:
				frame.origin = _surface_position(station, offset)
			if planted.any(func(other: Vector3) -> bool: return frame.origin.distance_squared_to(other) < 3.24):
				continue
			if tree_clearance.fits(frame, bounds, parts):
				add_transformed_instance(bark_key, "tree_bark", frame, false)
				add_transformed_instance(crown_key, "tree_leaves", frame, false)
				planted.append(frame.origin)
				return
	push_error("No planting site for background tree at " + str(site))


func _catalog_tree(id: String, station: float, offset: float, span: Vector3, crown_bottom: float,
		heading: float, facade_reach: float, shadows: bool, solid: bool, lean := 0.0) -> Vector3:
	var site := _surface_position(station, offset)
	var right := Layout.right(station) * signf(offset)
	var outward := Vector3(right.x, 0, right.y)
	var frame := Transform3D(Basis(outward, Vector3.UP - outward * lean, outward.cross(Vector3.UP)).scaled(Vector3.ONE * span.y), site)
	var tree := (load(TREE_LIBRARY + id + ".scn") as PackedScene).instantiate()
	var trunk := tree.get_node("Tronco") as MeshInstance3D
	var canopy := tree.get_node("Copa") as MeshInstance3D
	var fruit := tree.get_node_or_null("Jabuticabas") as MeshInstance3D
	var form := PlantedTreeMesh.new(canopy.mesh, span, crown_bottom, heading, facade_reach)
	var sprays := form.bake_sprays(canopy.mesh, trunk.mesh)
	canopy.mesh = tree_clearance.trim_sprays(sprays, frame)
	var light := CanopyLight.new(canopy.mesh, frame.basis, Layout.SUN_DIRECTION)
	trunk.mesh = light.apply(form.bake(trunk.mesh))
	canopy.mesh = light.apply(canopy.mesh)
	if fruit != null:
		fruit.mesh = form.bake(fruit.mesh)
	var bark_finish := "ipe_catalog_bark" if id.begins_with("ipe-") else "jabuticabeira_catalog_bark"
	var leaf_finish := "ipe_catalog_leaves" if id.begins_with("ipe-") else "jabuticabeira_catalog_leaves"
	if not _catalog_plant_finishes.has(leaf_finish):
		materials[bark_finish] = StandardMaterial3D.new()
		var bark := trunk.material_override.duplicate() as ShaderMaterial
		bark.set_shader_parameter("has_canopy_light", true)
		_catalog_plant_finishes[bark_finish] = bark
		materials[leaf_finish] = StandardMaterial3D.new()
		var finish := canopy.material_override.duplicate() as ShaderMaterial
		finish.set_shader_parameter("sun_direction", Layout.SUN_DIRECTION.normalized())
		finish.set_shader_parameter("has_canopy_light", true)
		_catalog_plant_finishes[leaf_finish] = finish
	var specimen := id.replace("-", "_")
	# Each planting is shaped and pruned in place. Keep the first mesh when
	# another specimen of that variety is added in a different sector.
	if meshes.has("bark_" + specimen):
		specimen += "_%d" % roundi(station * 100.0)
	var bark_key := "bark_" + specimen
	var crown_key := "crown_" + specimen
	meshes[bark_key] = trunk.mesh
	meshes[crown_key] = canopy.mesh
	add_transformed_instance(bark_key, bark_finish, frame, shadows)
	add_transformed_instance(crown_key, leaf_finish, frame, shadows)
	if fruit != null:
		var fruit_key := "fruit_" + specimen
		meshes[fruit_key] = fruit.mesh
		materials["jabuticaba_fruit"] = fruit.material_override
		add_transformed_instance(fruit_key, "jabuticaba_fruit", frame, false)

	if shadows:
		for lobe: Vector4 in tree.get_meta("canopy_shade"):
			var local := Vector3(lobe.x, lobe.y, lobe.z)
			var center := frame * form.point(local)
			var spread := form.shade_radius(local, lobe.w) * span.y
			_canopy_shadows.append(Vector4(center.x, center.y, center.z, spread))
	if solid:
		var radius: float = tree.get_meta("trunk_radius")
		var width := span.y * radius * 1.75
		var depth := width * form.depth_scale
		var yaw := frame.basis.orthonormalized().get_euler().y
		add_collision(site + (Vector3.UP - outward * lean) * 0.88, Vector3(width, 1.84, depth), yaw)
		if lean > 0.0:
			var collider := _colliders.get_child(-1) as CollisionShape3D
			collider.basis = Basis(Quaternion(Vector3.UP, frame.basis.y.normalized())) * collider.basis
	tree.free()
	return frame.origin


func _utilities(masonry: Masonry) -> void:
	var previous := Vector3.INF
	for station: float in [4.8, 28.5, 53.0, 80.0, 108.0, 139.0, 171.0]:
		var side := -1.0 if station < 95.0 else 1.0
		var site := _edge(station, side * (Layout.half_width(station) + 0.58), 0.11)
		var height := 7.65 + 0.32 * sin(station * 0.19)
		var cap := site + Vector3.UP * (height - 0.39)
		var timber := is_equal_approx(station, 28.5) or is_equal_approx(station, 80.0)
		if timber:
			add_instance("pole", "utility_timber", site + Vector3.UP * (height * 0.5), Vector3(0.148, height, 0.148), PI * 0.25)
		else:
			Roadside.concrete_mast(masonry, Transform3D(Basis(Vector3.UP, rotation_for_cross(station) - 0.12), site), height)
		add_instance("tank", "window_sill", site + Vector3.UP * 0.095, Vector3(0.26, 0.20, 0.25), 0.0)
		add_collision(site + Vector3.UP, Vector3(0.26, 2.2, 0.26))
		var crossbar := Vector3(Layout.right(station).x, 0.0, Layout.right(station).y)
		beam(cap - crossbar * 0.75, cap + crossbar * 0.75, 0.041, "zinc")
		beam(cap - Vector3.UP * 0.38, cap + crossbar * 0.60, 0.020, "zinc")
		for run: float in [-0.59, -0.08, 0.51]:
			var connector := cap + crossbar * run + Vector3.UP * 0.125
			add_instance("pole", "lens", connector - Vector3.UP * 0.045, Vector3(0.065, 0.19, 0.065), 0.0, false)
			if previous.is_finite():
				_span(previous + crossbar * run + Vector3.UP * 0.125, connector, 0.68 + absf(run) * 0.28)
		previous = cap
		if timber and station < 120.0:
			_transformer(cap, crossbar, rotation_for_cross(station))
		var arm := cap - Vector3.UP * 1.67
		var light := arm - side * crossbar * 1.32 + Vector3.UP * 0.27
		beam(arm, light, 0.033, "zinc")
		add_box(light - side * crossbar * 0.10, Vector3(0.46, 0.12, 0.20), "zinc", false, rotation_for_cross(station))
		var emitter := light - side * crossbar * 0.10 - Vector3.UP * 0.061
		add_box(emitter, Vector3(0.39, 0.028, 0.16), "amber_light", false, rotation_for_cross(station), false)
		add_lamp(emitter - Vector3.UP * 0.11, 5.2, 0.85, 1.33)
		for frontage: float in [-1.0, 1.0]:
			if station >= 95.0 and frontage < 0.0:
				continue
			var connection := _edge(station - 1.7, frontage * (Layout.half_width(station) + 2.76), 4.82)
			_span(cap + Vector3.UP * 0.17, connection, 0.26)


func _transformer(cap: Vector3, crossbar: Vector3, yaw: float) -> void:
	var center := cap - crossbar * 0.31 - Vector3.UP * 0.87
	add_instance("tank", "zinc", center, Vector3(0.53, 0.61, 0.53), yaw)
	for ring: float in [-0.29, 0.28]:
		add_instance("tank", "dark_iron", center + Vector3.UP * ring, Vector3(0.57, 0.048, 0.57), yaw)
	for index in 12:
		var angle := TAU * index / 12.0
		var outward := Vector3(sin(angle), 0.0, cos(angle))
		add_box(center + outward * 0.255, Vector3(0.024, 0.43, 0.12), "zinc", false, angle, false)
	for side: float in [-1.0, 1.0]:
		var stud := center + Vector3.UP * 0.36 + crossbar * side * 0.13
		add_instance("pole", "lens", stud, Vector3(0.056, 0.15, 0.057), 0.0, false)
		beam(stud + Vector3.UP * 0.05, cap + crossbar * side * 0.43, 0.015, "cable")


func rotation_for_cross(station: float) -> float:
	var across := Layout.right(station)
	return -atan2(across.y, across.x)


func _span(first: Vector3, last: Vector3, sag: float) -> void:
	var span := last - first
	var axis := Basis.looking_at(-span.normalized()).scaled_local(Vector3(1.72, sag, span.length()))
	add_transformed_instance("sagging_wire", "cable", Transform3D(axis, (first + last) * 0.5), false)


func beam(first: Vector3, last: Vector3, radius: float, material: String) -> void:
	var run := last - first
	var axis := Basis(Quaternion(Vector3.UP, run.normalized())).scaled_local(Vector3(radius, run.length(), radius))
	add_transformed_instance("beam", material, Transform3D(axis, (first + last) * 0.5), false)


func _street_furniture() -> void:
	for inlet: Vector2 in [Vector2(19.1, 1), Vector2(27.6, -1), Vector2(35.1, 1), Vector2(66.5, -1),
			Vector2(83.5, 1), Vector2(115.2, -1), Vector2(135.7, 1)]:
		var yaw := rotation_for_cross(inlet.x)
		var site := _edge(inlet.x, inlet.y * (Layout.half_width(inlet.x) - 0.225), -0.009)
		add_box(site, Vector3(0.39, 0.019, 0.66), "drain_recess", false, yaw, false)
		for side: float in [-1.0, 1.0]:
			add_part(site, Vector3(side * 0.182, 0.014, 0.0), Vector3(0.040, 0.019, 0.668), "grate", yaw)
			add_part(site, Vector3(0.0, 0.014, 0.319 * side), Vector3(0.385, 0.019, 0.035), "grate", yaw)
		for bar in 10:
			add_part(site, Vector3(0.0, 0.013, (bar - 4.5) * 0.058), Vector3(0.344, 0.016, 0.019), "grate", yaw)
		for side: float in [-1.0, 1.0]:
			add_part(site, Vector3(side * 0.119, 0.023, side * 0.267), Vector3(0.022, 0.008, 0.022), "zinc", yaw, false, "beam")
	for cover: Vector2 in [Vector2(23.5, -0.68), Vector2(79.2, 1.03), Vector2(122.6, -0.63)]:
		var site := _edge(cover.x, cover.y, 0.011)
		add_instance("tank", "grate", site, Vector3(0.64, 0.023, 0.64), 0.0, false)
		for ring in 5:
			var length := 0.44 - absf(float(ring - 2)) * 0.06
			add_box(site + Vector3(0.0, 0.013, (ring - 2) * 0.071), Vector3(length, 0.012, 0.024), "dark_iron", false, 0.0, false)
	var street_sign := _edge(34.8, -Layout.half_width(34.8) - 0.52, 0.10)
	var facing := rotation_for_cross(34.8) - PI * 0.18
	add_instance("beam", "zinc", street_sign + Vector3.UP * 1.24, Vector3(0.044, 2.48, 0.044), 0.0)
	add_box(street_sign + Vector3.UP * 2.34, Vector3(1.06, 0.243, 0.059), "sign_green", false, facing)
	var normal := Basis(Vector3.UP, facing).z
	lettering("R. DAS JABUTICABEIRAS", street_sign + Vector3.UP * 2.345 + normal * 0.033, facing, 0.00186, Color("e0ddd0"))
	var bakery := _edge(13.6, Layout.half_width(13.6) + 1.52, 0.16)
	var yaw := _facade_yaw(13.6, 1.0)
	var frame := Basis(Vector3.UP, yaw)
	for side: float in [-1.0, 1.0]:
		for depth: float in [-1.0, 1.0]:
			var foot := bakery + frame * Vector3(side * 0.226, 0.015, depth * 0.17)
			var top := bakery + frame * Vector3(side * 0.226, 0.71, 0.0)
			beam(foot, top, 0.018, "wood")
	add_part(bakery, Vector3(0.0, 0.39, 0.13), Vector3(0.49, 0.48, 0.042), "wood", yaw)
	add_part(bakery, Vector3(0.0, 0.39, 0.161), Vector3(0.43, 0.42, 0.029), "dark_iron", yaw)
	lettering("PÃO\nQUENTE", bakery + frame.z * 0.181 + Vector3.UP * 0.408, yaw, 0.00217, Color("efdbab"))


func add_lamp(site: Vector3, radius: float, power: float, halo := 0.77) -> void:
	_lamps.append(Vector4(site.x, site.z, radius, power))
	add_instance("lamp_halo", "street_halo", site - Vector3.UP * 0.022, Vector3.ONE * halo, 0.0, false)
	if power >= 0.72:
		var lamp := OmniLight3D.new()
		lamp.name = "LuzRua_%d" % _lamps.size()
		lamp.position = site - Vector3.UP * 0.19
		lamp.light_color = Color("ffc783")
		lamp.light_energy = power * 1.17
		lamp.light_specular = 0.38
		lamp.light_bake_mode = Light3D.BAKE_DISABLED
		lamp.omni_range = radius * 1.43
		lamp.omni_attenuation = 1.23
		lamp.visible = false
		scene_root.add_child(lamp)


func lettering(message: String, position: Vector3, yaw: float, pixel_size: float, ink: Color, lit := false,
		font: Font = null) -> void:
	add_label(message, position, yaw, pixel_size)
	var label := scene_root.get_child(-1) as Label3D
	label.font = font
	label.modulate = ink
	label.outline_size = 0
	label.shaded = not lit
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end = clampf(pixel_size * 6800.0, 15.0, 70.0)
	label.visibility_range_end_margin = 3.0
