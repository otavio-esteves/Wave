extends RefCounted

const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const Ground = preload("res://scripts/tools/build_jabuticabeiras_ground.gd")
const Masonry = preload("res://scripts/tools/build_jabuticabeiras_masonry.gd")
const Architecture = preload("res://scripts/tools/build_jabuticabeiras_architecture.gd")
const ShopInteriors = preload("res://scripts/tools/build_jabuticabeiras_shop_interiors.gd")
const M = Masonry.Finish
const BAKERY_INTERIOR = preload("res://assets/textures/jabuticabeiras/interior-padaria.png")
const SHOP_GLASS = preload("res://assets/shaders/jabuticabeiras/shop_glass.gdshader")
const SKY = preload("res://assets/textures/jabuticabeiras/ceu-velado-da-serra.png")

enum Facade { BAKERY, WORKSHOP, GARAGE, HARDWARE, OLIVE, IVORY, BRICK, BLUE, MARKET,
	AZUL_COLONIAL, OCRE_COLONIAL, SOBRADO_DA_ESCADA, CASA_COM_VARANDA, VILA_DO_CAIS, CASA_DA_PERGOLA, MERCEARIA_DA_BAIA, CASA_DO_PATAMAR }

const WALL := ["d7c5a5", "a3907f", "b5a38e", "a78c78", "8d9979", "dfcbb0", "b18c7c", "779eac", "dcb47b",
	"7495bc", "e0b566", "91b4be", "dfd3b7", "dfcfaf", "cfbfa2", "e3b49b", "e2c286"]
const JOINERY := ["33504a", "394746", "435155", "5e4d3f", "3d5042", "695042", "483d35", "3a4d5b", "863c32",
	"65503a", "554f43", "3c667d", "705038", "645444", "706657", "406356", "50725f"]
const LIGHT_INK := Color("f2e1b5")
const BLACK_STEEL := Color("353f41")
const STONE := Color("969089")
const MORTAR := Color("c0b398")
const LIGHT := Color("ffd092")

var _contacts := StaticBody3D.new()
var _street
var _mass: Masonry
var _architecture: Architecture
var _interiors: ShopInteriors
var _shop_glass := ShaderMaterial.new()
var _shop_back := StandardMaterial3D.new()
var _occluder_vertices := PackedVector3Array()
var _occluder_indices := PackedInt32Array()


func _init(street, masonry: Masonry) -> void:
	_street = street
	_mass = masonry
	_architecture = Architecture.new(street, masonry)
	_interiors = ShopInteriors.new(street, masonry)
	_shop_glass.shader = SHOP_GLASS
	_shop_glass.set_shader_parameter("sky_panorama", SKY)
	_shop_glass.set_shader_parameter("opposite_frontage", Masonry.FRONTAGE_REFLECTION)
	_shop_back.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shop_back.albedo_color = Color("988774")
	_shop_back.albedo_texture = BAKERY_INTERIOR
	_shop_back.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func add(origin: Vector3, width: float, height: float, depth: float, yaw: float, facade: int, pitched: bool, number: int) -> void:
	var frame := Transform3D(Basis(Vector3.UP, yaw), origin)
	# Reserve the building shell, then the projections at their actual heights.
	_street.tree_clearance.add(frame, AABB(Vector3(-width * 0.5 - 0.24, -0.63, -depth - 0.62),
		Vector3(width + 0.48, height + 2.75, depth + 1.05)))
	_street.tree_clearance.add(frame, AABB(Vector3(-width * 0.5 - 0.50, height - 0.36, -depth - 0.62),
		Vector3(width + 1.00, 2.62, depth + 1.60)))
	if facade in [Facade.BAKERY, Facade.MARKET]:
		var projection := 2.41 if facade == Facade.BAKERY else 2.15
		_street.tree_clearance.add(frame, AABB(Vector3(-width * 0.46, -0.15, 0.0),
			Vector3(width * 0.92, 4.32, projection)))
	_mass.begin(frame)
	var pattern := floori(float(number) / 6.0) + (number % 2) * 3
	var wall := Color(WALL[facade])
	var joinery := Color(JOINERY[facade])
	if facade == Facade.BLUE:
		joinery = joinery.lerp(Color("5b8590"), 0.46)
	if facade in [Facade.IVORY, Facade.OLIVE, Facade.BLUE, Facade.GARAGE]:
		var paints := [Color("e8c28c"), Color("afc9b8"), Color("d99576"), Color("8fb6c5"), Color("f1dbad")]
		wall = wall.lerp(paints[pattern % paints.size()], 0.52)
	if facade in [Facade.VILA_DO_CAIS, Facade.CASA_DA_PERGOLA]:
		# Individual garden houses punctuate the longer gaps along the bay.
		var coats := {39: Color("d3ba90"), 50: Color("b0bdb2"), 51: Color("d99a78"),
			56: Color("98b9ba"), 69: Color("d4c095")}
		wall = coats.get(number, wall)
	if facade == Facade.CASA_COM_VARANDA:
		var garden_paints := [Color("b3c6c5"), Color("d7b778"), Color("d7cdbc"), Color("e0c5a7")]
		wall = garden_paints[floori(number / 6.0) % garden_paints.size()]
		if number == 63:
			wall = Color("c28e63")
	var finish := M.BRICK if facade == Facade.BRICK else M.WORN_LIME
	var store := facade in [Facade.BAKERY, Facade.WORKSHOP, Facade.HARDWARE, Facade.MARKET]
	var contact_depth := -0.29
	if facade == Facade.WORKSHOP:
		contact_depth = -4.51
	elif facade in [Facade.MARKET, Facade.MERCEARIA_DA_BAIA]:
		contact_depth = -3.84
	_mass.start_front_collision(contact_depth)
	_shell(frame, width, height, depth, finish, wall, contact_depth, facade, number)
	if facade == Facade.BAKERY:
		_bakery(frame, width, height, wall, joinery)
	elif facade == Facade.WORKSHOP:
		_workshop(frame, width, height, wall, joinery)
	elif facade == Facade.HARDWARE and height >= 4.0:
		_hardware(frame, width, height, wall, joinery)
	elif facade == Facade.MARKET:
		_market(frame, width, height, wall, joinery)
	elif facade in [Facade.AZUL_COLONIAL, Facade.OCRE_COLONIAL, Facade.SOBRADO_DA_ESCADA]:
		_colonial_house(frame, width, height, wall, joinery, facade, number)
	elif facade == Facade.MERCEARIA_DA_BAIA:
		_corner_grocer(frame, width, height, depth, wall, joinery)
	elif facade == Facade.CASA_DO_PATAMAR:
		_stepped_cottage(frame, width, height, depth, wall, joinery)
	elif facade in [Facade.VILA_DO_CAIS, Facade.CASA_DA_PERGOLA]:
		_coastal_house(frame, width, height, wall, joinery, number, facade == Facade.VILA_DO_CAIS)
	elif facade == Facade.CASA_COM_VARANDA:
		_veranda_house(frame, width, height, wall, joinery, number)
	else:
		_residence(frame, width, height, finish, wall, joinery, facade, number, pattern)
	if facade in [Facade.VILA_DO_CAIS, Facade.MERCEARIA_DA_BAIA]:
		_architecture.hipped_roof(width, depth, height, joinery, facade == Facade.MERCEARIA_DA_BAIA)
	elif pitched or facade in [Facade.BAKERY, Facade.HARDWARE]:
		_roof(frame, width, height, depth, wall, joinery, pattern, store)
	else:
		_parapet(frame, width, height, depth, wall, joinery, pattern)
	if facade == Facade.BAKERY:
		_architecture.street_gable(-width * 0.053, width * 0.81, height, 0.89, 3.9, 1.73,
			Color("dfcda8"), Color("d3c3a7"))
	elif facade == Facade.WORKSHOP:
		_workshop_roof(width, height, wall, joinery)
	elif facade < Facade.AZUL_COLONIAL and number in [14, 44, 62, 80, 87, 104, 118]:
		_architecture.street_gable(width * 0.08, width * 0.71, height - 0.05, 0.84, 3.7,
			1.45 + width * 0.031, wall, Color("b9b09c"))
	_side_openings(frame, width, height, depth, wall, joinery, facade, store, number)
	if number == 33:
		_stair_mural(frame, width, depth)
	if pitched and pattern % 3 == 1:
		_downspout(frame, width * (0.463 if pattern % 2 == 0 else -0.463), height, joinery)
	if not store and facade < Facade.AZUL_COLONIAL:
		_yard_details(frame, width, height, depth, wall, joinery, number)
	_mass.finish_front_collision(_contacts)


func finish(parent: Node3D) -> void:
	_contacts.name = "ColisoesDasFachadas"
	parent.add_child(_contacts)
	_mass.finish(parent)
	var walls := ArrayOccluder3D.new()
	walls.set_arrays(_occluder_vertices, _occluder_indices)
	var instance := OccluderInstance3D.new()
	instance.name = "ParedesOclusoras"
	instance.occluder = walls
	parent.add_child(instance)


func _shell(frame: Transform3D, width: float, height: float, depth: float, finish: int, wall: Color,
		contact_depth: float, facade: int, number: int) -> void:
	var edge := width * 0.5
	for x: float in [-edge + 0.16, edge - 0.16]:
		if not _has_feature_wall(facade, number, signf(x)):
			continue
		_mass.box(Vector3(x, height * 0.5 - 0.30, -depth * 0.5 - 0.015),
			Vector3(0.32, height + 0.60, depth - 0.03), finish, wall.darkened(0.10))
	_mass.box(Vector3(0, height * 0.5 - 0.28, -depth + 0.14),
		Vector3(width, height + 0.56, 0.28), finish, wall.darkened(0.12))
	_mass.box(Vector3(0, height - 0.09, -depth * 0.5), Vector3(width, 0.18, depth), M.PLASTER, wall.darkened(0.17))
	# Four quads sit inside the solid side walls, back wall and ceiling.
	# The open front lets the camera see into the workshop and bakery.
	var start := _occluder_vertices.size()
	for z: float in [-depth + 0.14, -0.16]:
		for y: float in [-0.27, height - 0.09]:
			for x: float in [-edge + 0.46, edge - 0.46]:
				_occluder_vertices.append(frame * Vector3(x, y, z))
	for index: int in [0, 1, 3, 0, 3, 2, 0, 2, 6, 0, 6, 4, 1, 5, 7, 1, 7, 3, 2, 3, 7, 2, 7, 6]:
		_occluder_indices.append(start + index)
	_street.add_collision(frame * Vector3(0, height * 0.5 - 0.20, (contact_depth - depth) * 0.5),
		Vector3(width, height + 0.40, depth + contact_depth), frame.basis.get_euler().y)


func _front(width: float, height: float, openings: Array[Rect2], finish: int, tone: Color, depth := 0.0,
		plinth_height := 0.0, plinth_finish := M.RUBBLE, plinth_tone := Color("909081")) -> void:
	var solid: Array[Rect2] = [Rect2(-width * 0.5, -0.56, width, height + 0.56)]
	if plinth_height > 0.0:
		solid = [Rect2(-width * 0.5, -0.56, width, plinth_height + 0.56),
			Rect2(-width * 0.5, plinth_height, width, height - plinth_height)]
	for opening in openings:
		var remainder: Array[Rect2] = []
		for piece in solid:
			var hole := piece.intersection(opening)
			if not hole.has_area():
				remainder.append(piece)
				continue
			for strip in [
				Rect2(piece.position, Vector2(piece.size.x, hole.position.y - piece.position.y)),
				Rect2(piece.position.x, hole.end.y, piece.size.x, piece.end.y - hole.end.y),
				Rect2(piece.position.x, hole.position.y, hole.position.x - piece.position.x, hole.size.y),
				Rect2(hole.end.x, hole.position.y, piece.end.x - hole.end.x, hole.size.y),
			]:
				if strip.has_area():
					remainder.append(strip)
		solid = remainder
	for piece in solid:
		var footing := plinth_height > 0.0 and piece.end.y <= plinth_height + 0.001
		var material := plinth_finish if footing else finish
		var color := plinth_tone if footing else tone
		_mass.box(Vector3(piece.get_center().x, piece.get_center().y, depth - 0.13),
			Vector3(piece.size.x, piece.size.y, 0.30 if footing else 0.26), material, color, 1.0, openings)


func _window(opening: Rect2, trim: Color, pane: Color, arch := 0.0, shutter := false, curtains := false, room := -1) -> void:
	var left := opening.position.x
	var right := opening.end.x
	var bottom := opening.position.y
	var top := opening.end.y
	var center := opening.get_center()
	var inset := -0.245
	if room < 0:
		var glazing := M.CURTAIN_GLASS if curtains else M.GLASS
		_mass.box(Vector3(center.x, center.y, inset), Vector3(opening.size.x, opening.size.y, 0.055), glazing, pane, 0.61)
	else:
		_mass.picture(Vector3(center.x, center.y, inset + 0.029), opening.size, M.ROOM, room)
	for x: float in [left + 0.025, right - 0.025]:
		_mass.box(Vector3(x, center.y, -0.10), Vector3(0.066, opening.size.y, 0.27), M.WOOD, trim, 0.65)
	for y: float in [bottom + 0.025, top - arch, bottom + opening.size.y * 0.56]:
		_mass.box(Vector3(center.x, y, -0.13), Vector3(opening.size.x, 0.061, 0.15), M.WOOD, trim)
	_mass.box(Vector3(center.x, center.y, -0.15), Vector3(0.055, opening.size.y - 0.09, 0.14), M.WOOD, trim)
	# A pitched stone sill sheds water past the front of the plaster. Its
	# lower drip and the dark glazing rebate give the opening a readable edge.
	var sill_width := opening.size.x * 0.5 + 0.095
	_mass.eased_box(Vector3(center.x, bottom - 0.056, 0.076), Vector3(sill_width * 2.0, 0.069, 0.38),
		0.014, M.CUT_STONE, MORTAR)
	_mass.quad(Vector3(center.x - sill_width, bottom - 0.026, 0.259),
		Vector3(center.x + sill_width, bottom - 0.026, 0.259), Vector3(center.x + sill_width, bottom + 0.012, -0.117),
		Vector3(center.x - sill_width, bottom + 0.012, -0.117), M.CUT_STONE, MORTAR.lightened(0.045))
	_mass.box(Vector3(center.x, bottom - 0.092, 0.214), Vector3(sill_width * 2.0 - 0.041, 0.014, 0.043),
		M.CUT_STONE, STONE)
	if shutter:
		for direction: float in [-1.0, 1.0]:
			var x := center.x + direction * (opening.size.x * 0.5 + 0.158)
			var shutter_height := opening.size.y * 0.95
			_mass.box(Vector3(x, center.y, 0.049), Vector3(0.31, shutter_height, 0.085), M.WOOD, trim.darkened(0.40))
			for stile: float in [-0.136, 0.136]:
				_mass.box(Vector3(x + stile, center.y, 0.092), Vector3(0.038, shutter_height, 0.10), M.PAINTED_JOINERY, trim)
			var blade_count := maxi(4, roundi(shutter_height / 0.127))
			var pitch := (shutter_height - 0.088) / blade_count
			for index in blade_count:
				var y := center.y - shutter_height * 0.5 + 0.044 + pitch * index
				var foot := Vector3(x - 0.122, y, 0.148)
				var head := foot + Vector3(0.0, pitch * 0.85, -0.060)
				var across := Vector3.RIGHT * 0.244
				_mass.quad(foot, foot + across, head + across, head, M.PAINTED_JOINERY, trim.lightened(0.055))
				_mass.quad(foot - Vector3.UP * 0.013, foot + across - Vector3.UP * 0.013,
					foot + across, foot, M.PAINTED_JOINERY, trim.darkened(0.15))
			for rail: float in [-0.5, 0.5]:
				_mass.box(Vector3(x, center.y + rail * (shutter_height - 0.045), 0.099),
					Vector3(0.31, 0.045, 0.093), M.PAINTED_JOINERY, trim)


func _arch(opening: Rect2, rise: float, wall: Color, rim: Color, finish: int) -> void:
	var center := Vector2(opening.get_center().x, opening.end.y - rise - 0.075)
	var half := opening.size.x * 0.5
	for segment in 14:
		var first := float(segment) * PI / 14.0
		var next := float(segment + 1) * PI / 14.0
		var a := center + Vector2(-cos(first) * half, sin(first) * rise)
		var b := center + Vector2(-cos(next) * half, sin(next) * rise)
		var edge_a := a + Vector2(-cos(first), sin(first)) * 0.118
		var edge_b := b + Vector2(-cos(next), sin(next)) * 0.118
		_mass.quad(Vector3(a.x, a.y, 0.079), Vector3(b.x, b.y, 0.079),
			Vector3(edge_b.x, edge_b.y, 0.079), Vector3(edge_a.x, edge_a.y, 0.079), M.STONE, rim.darkened(0.09 * (segment % 3)))
		_mass.quad(Vector3(edge_a.x, edge_a.y, 0.006), Vector3(edge_b.x, edge_b.y, 0.006),
			Vector3(b.x, opening.end.y + 0.064, 0.006), Vector3(a.x, opening.end.y + 0.064, 0.006), finish, wall)
		_mass.quad(Vector3(b.x, b.y, -0.25), Vector3(a.x, a.y, -0.25),
			Vector3(a.x, a.y, 0.079), Vector3(b.x, b.y, 0.079), finish, wall, 0.53)
	for x: float in [opening.position.x, opening.end.x]:
		_mass.box(Vector3(x, (center.y + opening.position.y) * 0.5, 0.052),
			Vector3(0.125, center.y - opening.position.y, 0.28), M.STONE, rim)


func _bakery(frame: Transform3D, width: float, height: float, wall: Color, green: Color) -> void:
	var display := Rect2(-width * 0.396, 0.69, width * 0.56, 2.05)
	var door := Rect2(width * 0.235, 0.12, width * 0.172, 2.62)
	var upper_left := Rect2(-width * 0.36, height - 2.39, width * 0.26, 1.67)
	var upper_right := Rect2(width * 0.095, height - 2.39, width * 0.26, 1.67)
	_front(width, height, [display, door, upper_left, upper_right], M.WORN_LIME, wall, 0.0, 0.71)
	_window(upper_left, green, Color("b68d68"), 0.29, true, true, 0)
	_window(upper_right, green, Color("839189"), 0.29, true, true, 3)
	_arch(upper_left, 0.33, wall, MORTAR, M.PLASTER)
	_arch(upper_right, 0.33, wall, MORTAR, M.PLASTER)
	_arch(display, 0.39, wall, MORTAR, M.PLASTER)
	_window(door, green, Color("aa7045"), 0.23)
	_arch(door, 0.29, wall, MORTAR, M.PLASTER)
	_threshold(door.get_center().x, door.size.x + 0.24, 0.115)
	_mass.box(Vector3(display.get_center().x, 0.35, 0.070), Vector3(display.size.x + 0.15, 0.66, 0.25), M.CERAMIC, green)
	_mass.eased_box(Vector3(display.get_center().x, 0.685, 0.156), Vector3(display.size.x + 0.19, 0.09, 0.44),
		0.016, M.STONE, MORTAR)
	_display(frame, display, green)
	_architecture.arcade(frame, width * 0.84, 1.97, 0.12, 3.24, 3, Color("cdba93"), MORTAR, true)
	_architecture.iron_balcony(frame, 0.0, height - 2.70, width * 0.81, 1.73, green, false)
	_painted_sign(Vector3(0, 3.64, 2.24), width * 0.65, 0.98, green, 0)
	_bakery_awning(frame, width * 0.83)
	for x: float in [-width * 0.29, width * 0.26]:
		var ledge := Vector3(x, height - 2.44, 1.52)
		_mass.eased_box(ledge, Vector3(0.84, 0.28, 0.36), 0.026, M.CERAMIC, Color("9c6849"))
		_mass.box(ledge + Vector3.UP * 0.145, Vector3(0.74, 0.018, 0.29), M.WOOD, Color("574737"))
		var plant := "avenca_pendente" if x < 0.0 else "primavera_varanda"
		_street.add_instance(plant, "folha_bananeira", frame * (ledge + Vector3(0.0, 0.15, 0.05)), Vector3.ONE * 1.27, frame.basis.get_euler().y)
	_blade_sign(frame, Vector3(width * 0.405, 3.71, 2.01), "PÃO\n& CAFÉ", green)
	_coffee_terrace(frame, width, green)
	for x: float in [-width * 0.465, width * 0.189, width * 0.465]:
		_mass.box(Vector3(x, 1.52, 0.097), Vector3(0.19, 2.92, 0.31), M.CERAMIC, green)
	_mass.box(Vector3(0, 0.10, 0.64), Vector3(width * 0.94, 0.12, 1.29), M.CERAMIC, MORTAR, 0.83)
	for x: float in [-width * 0.32, width * 0.26]:
		_fixture(frame, Vector3(x, 2.79, 0.91), 3.5, 0.87)
	_street.planter(frame * Vector3(-width * 0.42, 0.16, 1.15), 0.82, 0.4)
	_street.planter(frame * Vector3(width * 0.465, 0.17, 0.86), 0.62, 1.1)


func _bakery_awning(frame: Transform3D, width: float) -> void:
	var panels := 13
	var step := width / panels
	for panel in panels:
		var x := -width * 0.5 + panel * step
		var cloth := Color("df9c45").lerp(Color("f5bf62"), (panel % 3) * 0.19)
		for seam in 4:
			var a := seam * 0.25
			var b := (seam + 1) * 0.25
			var ax := x + a * step
			var bx := x + b * step
			var edge_a := Vector3(ax, 2.84 - sin(a * PI) * 0.026, 2.90)
			var edge_b := Vector3(bx, 2.84 - sin(b * PI) * 0.026, 2.90)
			var inner_a := Vector3(ax, 3.24, 1.86)
			var inner_b := Vector3(bx, 3.24, 1.86)
			_mass.quad(inner_a, edge_a, edge_b, inner_b, M.CANVAS, cloth)
			_mass.quad(inner_b - Vector3.UP * 0.008, edge_b - Vector3.UP * 0.008,
				edge_a - Vector3.UP * 0.008, inner_a - Vector3.UP * 0.008, M.CANVAS, cloth, 0.88)
			var hem_a := edge_a - Vector3.UP * (0.11 + 0.125 * sin(a * PI))
			var hem_b := edge_b - Vector3.UP * (0.11 + 0.125 * sin(b * PI))
			_mass.quad(hem_a, hem_b, edge_b, edge_a, M.CANVAS, cloth)
		if panel % 4 == 0 or panel == panels - 1:
			_street.beam(frame * Vector3(x, 2.58, 1.88), frame * Vector3(x, 2.86, 2.85), 0.018, "awning_metal")


func _painted_sign(center: Vector3, span: float, height: float, backing: Color, row: int) -> void:
	_mass.eased_box(center, Vector3(span, height, 0.15), 0.026, M.PAINTED_JOINERY, backing)
	_mass.picture(center + Vector3.BACK * 0.078, Vector2(span - 0.08, height - 0.065), M.PAINTED_SIGN, row)
	for side: float in [-1.0, 1.0]:
		var x := center.x + side * span * 0.42
		_mass.box(Vector3(x, center.y + height * 0.42, center.z - 0.15), Vector3(0.075, 0.22, 0.32), M.METAL, BLACK_STEEL)


func _coffee_terrace(frame: Transform3D, width: float, green: Color) -> void:
	var yaw := frame.basis.get_euler().y
	for fraction: float in [-0.30, -0.035]:
		var at := Vector3(width * fraction, 0.14, 1.19)
		_street.add_instance("tank", "wood", frame * (at + Vector3.UP * 0.75), Vector3(0.69, 0.056, 0.69), yaw)
		_mass.box(at + Vector3.UP * 0.37, Vector3(0.063, 0.72, 0.063), M.METAL, green)
		for side: float in [-1.0, 1.0]:
			var seat := at + Vector3(side * 0.50, 0.0, -0.04)
			_mass.eased_box(seat + Vector3.UP * 0.41, Vector3(0.34, 0.061, 0.35), 0.012, M.PAINTED_JOINERY, green)
			for z: float in [-0.14, 0.14]:
				for x: float in [-0.14, 0.14]:
					var y := 0.77 if is_equal_approx(signf(x), side) else 0.42
					_mass.box(seat + Vector3(x, y * 0.5, z), Vector3(0.024, y, 0.024), M.METAL, green)
			_mass.eased_box(seat + Vector3(side * 0.14, 0.73, 0), Vector3(0.041, 0.09, 0.32), 0.009, M.PAINTED_JOINERY, green)
	# A short roll-down canvas hides the interior side of the first bay.
	_street.add_instance("striped_canvas", "awning_cloth", frame * Vector3(-width * 0.27, 2.77, 0.42),
		Vector3(width * 0.22, 0.43, 0.78), yaw)


func _display(frame: Transform3D, opening: Rect2, green: Color) -> void:
	var center := opening.get_center()
	var width := opening.size.x
	var depth := 2.74
	_panel("PadariaVitrine", frame, Vector3(center.x, center.y, -0.115), opening.size + Vector2(-0.06, 0), _shop_glass)
	_panel("PadariaPrateleiras", frame, Vector3(center.x, center.y + 0.05, -depth), opening.size + Vector2(0.30, 0), _shop_back)
	for x: float in [opening.position.x - 0.08, opening.end.x + 0.08]:
		_mass.box(Vector3(x, center.y, -depth * 0.5), Vector3(0.17, opening.size.y, depth), M.PLASTER, Color("b7a888"), 0.70)
	for y: float in [opening.position.y, opening.end.y]:
		_mass.box(Vector3(center.x, y, -depth * 0.5), Vector3(width + 0.27, 0.07, depth), M.WOOD, Color("81705c"), 0.68)
	for x: float in [center.x - width / 6.0, center.x + width / 6.0]:
		_mass.box(Vector3(x, center.y, -0.066), Vector3(0.041, opening.size.y, 0.095), M.METAL, green)
	_mass.box(Vector3(center.x - 0.28, 0.89, -0.67), Vector3(width * 0.73, 0.44, 0.45), M.WOOD, Color("886340"))
	_mass.box(Vector3(center.x - 0.28, 1.15, -0.67), Vector3(width * 0.77, 0.053, 0.54), M.STONE, Color("ead7ad"))
	for tray in 3:
		var tray_x := center.x + (tray - 1.3) * 0.81
		_mass.eased_box(Vector3(tray_x, 1.185, -0.61), Vector3(0.69, 0.05, 0.37), 0.009, M.FASCIA, Color("8c5b35"))
		for roll in 6:
			var x := tray_x - 0.23 + (roll % 3) * 0.218
			var z := -0.71 + floorf(roll / 3.0) * 0.171
			var size := Vector3(0.156 + (roll % 3) * 0.015, 0.088 + (tray % 2) * 0.032, 0.097 + tray * 0.016)
			_street.add_instance("bread_roll", "baked_bread", frame * Vector3(x, 1.23, z), size,
				frame.basis.get_euler().y + sin(float(tray * 6 + roll)) * 0.43, false)
	for x: float in [center.x - 0.81, center.x + 0.66]:
		_mass.box(Vector3(x, 2.39, -0.54), Vector3(0.32, 0.07, 0.29), M.LIGHT, LIGHT)
		_mass.box(Vector3(x, 2.51, -0.54), Vector3(0.031, 0.23, 0.037), M.METAL, BLACK_STEEL)
	_interiors.bakery(frame, opening, green)


func _panel(name: String, frame: Transform3D, site: Vector3, size: Vector2, material: Material) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = material
	var mesh := MeshInstance3D.new()
	mesh.name = name
	mesh.mesh = quad
	mesh.transform = Transform3D(frame.basis, frame * site)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_street.scene_root.add_child(mesh)


func _workshop(frame: Transform3D, width: float, height: float, wall: Color, steel: Color) -> void:
	var bay := Rect2(-width * 0.38, 0.04, width * 0.66, 2.98)
	var office := Rect2(width * 0.326, 0.11, width * 0.114, 2.36)
	var loft := Rect2(-width * 0.37, height - 2.0, width * 0.74, 1.18)
	_front(width, height, [bay, office, loft], M.BRICK, wall)
	for pier: Vector2 in [Vector2(-0.438, 0.105), Vector2(0.302, 0.038), Vector2(0.469, 0.052)]:
		var span := width * pier.y
		_mass.box(Vector3(width * pier.x, 0.76, 0.036), Vector3(span, 1.58, 0.13), M.SHOP_TILE, Color("96b2a5"))
		_mass.box(Vector3(width * pier.x, 1.61, 0.045), Vector3(span, 0.14, 0.15), M.SHOP_TILE, Color("38736d"))
	_window(loft, steel, Color("879595"))
	_window(office, steel, Color("a2724c"))
	_threshold(office.get_center().x, office.size.x, 0.115)
	# The drive apron meets the level shop slab across the street's grade.
	var front_z := 0.28
	var left := bay.position.x
	var right := bay.end.x
	_mass.quad(_apron_toe(frame, left), _apron_toe(frame, right), Vector3(right, 0.095, front_z),
		Vector3(left, 0.095, front_z), M.SHOP_CONCRETE, Color("b5af9f"))
	_mass.box(Vector3(bay.get_center().x, 0.035, -2.13), Vector3(bay.size.x, 0.12, 4.82), M.SHOP_CONCRETE, Color("9d9484"))
	_mass.box(Vector3(bay.get_center().x, 1.49, -4.52), Vector3(bay.size.x + 0.09, 2.98, 0.15), M.PLASTER, Color("a29880"), 0.59)
	for x: float in [bay.position.x, bay.end.x]:
		_mass.box(Vector3(x, 1.60, -2.24), Vector3(0.17, 3.14, 4.52), M.BRICK, wall, 0.57)
		_mass.box(Vector3(x, 1.54, 0.052), Vector3(0.17, 3.03, 0.24), M.METAL, steel)
	_mass.box(Vector3(bay.get_center().x, 2.95, -2.23), Vector3(bay.size.x, 0.16, 4.49), M.PLASTER, wall, 0.57)
	_interiors.workshop(frame, bay, steel)
	_workbench(bay.position.x + 0.84, bay.size.x * 0.48, -3.88)
	_workshop_equipment(bay.position.x + 0.52, bay.end.x - 0.51)
	_workshop_lift(frame, bay.get_center().x, bay.size.x)
	_roller(Rect2(bay.position.x, 2.44, bay.size.x, 0.57), -0.14, steel)
	_canopy(frame, width * 0.93, 3.33, 1.21, steel)
	_painted_sign(Vector3(0, 3.55, 1.26), width * 0.65, 1.05, steel, 1)
	_fixture(frame, Vector3(bay.get_center().x, 2.78, 0.55), 4.25, 0.94)
	_street.add_lamp(frame * Vector3(bay.get_center().x, 2.70, -2.54), 3.95, 1.13, 0.18)


func _apron_toe(frame: Transform3D, x: float) -> Vector3:
	var z := 1.04
	var site := frame * Vector3(x, 0, z)
	var road := Layout.coordinates(Vector2(site.x, site.z))
	var pavement := Layout.position_at(road.y, road.x, Ground.surface_lift(road.y, road.x))
	return Vector3(x, pavement.y - frame.origin.y + 0.009, z)


func _workshop_roof(width: float, height: float, wall: Color, steel: Color) -> void:
	var bay := (width - 0.88) * 0.5
	for index in 2:
		var center := (index - 0.5) * (bay + 0.12)
		var wide := bay * 0.5
		var base := height - 0.12
		var high := base + (1.74 if index == 0 else 1.35)
		var left := Vector3(center - wide, base + 0.39, 0.24)
		var right := Vector3(center + wide, base + 0.39, 0.24)
		var crown := Vector3(center - wide + 0.24, high, 0.24)
		var back := Vector3.FORWARD * 4.6
		_mass.triangle(left, right, crown, M.BRICK, wall.lightened(0.09))
		_mass.quad(crown, right, right + back, crown + back, M.AGED_TILE, Color("a69883"))
		_mass.quad(left, crown, crown + back, left + back, M.METAL, steel)
		var strip_y := base + 0.31
		_mass.eased_box(Vector3(center, strip_y, 0.27), Vector3(bay + 0.05, 0.57, 0.24), 0.023, M.METAL, steel)
		for pane in 5:
			var x := center + (pane - 2) * bay * 0.168
			_mass.box(Vector3(x, strip_y + 0.017, 0.402), Vector3(bay * 0.163, 0.39, 0.025),
				M.GLASS, Color("879396") if pane != 1 else Color("b18f57"), 0.81)
		for y: float in [strip_y - 0.22, strip_y + 0.21]:
			_mass.box(Vector3(center, y, 0.443), Vector3(bay + 0.19, 0.050, 0.14), M.RUBBLE, Color("9e9b88"))
	for side: float in [-1.0, 1.0]:
		var edge := width * 0.472 * side
		_mass.eased_box(Vector3(edge, 2.71, 0.14), Vector3(0.29, 5.53, 0.39), 0.048, M.BRICK, wall)
		for y: float in [0.29, 3.13, height - 0.03]:
			_mass.eased_box(Vector3(edge, y, 0.18), Vector3(0.43, 0.18, 0.45), 0.029, M.RUBBLE, Color("999786"))


func _workbench(x: float, width: float, depth: float) -> void:
	_mass.box(Vector3(x + 0.32, 0.51, depth), Vector3(width * 0.62, 0.92, 0.56), M.METAL, Color("924c37"), 0.74)
	_mass.box(Vector3(x + 0.32, 0.99, depth + 0.01), Vector3(width * 0.67, 0.085, 0.65), M.WOOD, Color("9f7f58"), 0.83)
	for row in 4:
		_mass.box(Vector3(x + 0.32, 0.34 + row * 0.176, depth + 0.30),
			Vector3(width * 0.59, 0.021, 0.05), M.METAL, Color("c2a790"))
	for index in 8:
		var item_x := x + (float(index) - 3.5) * width * 0.081
		var size := 0.10 + 0.049 * (index % 3)
		var ink := Color("ceaa64") if index % 3 == 0 else Color("6f827e")
		_mass.box(Vector3(item_x, 1.07, depth - 0.01), Vector3(size, 0.22, size), M.METAL, ink)
	var board := Vector3(x + 0.44, 1.74, depth - 0.41)
	_mass.box(board, Vector3(width * 0.42, 0.91, 0.064), M.WOOD, Color("89806b"), 0.81)
	_mass.box(board + Vector3.UP * 0.46, Vector3(width * 0.43, 0.050, 0.084), M.METAL, BLACK_STEEL)
	for index in 13:
		var handle := 0.17 + 0.05 * (index % 5)
		var tool := board + Vector3((index - 6.0) * width * 0.028, 0.09 - 0.26 * (index % 2), 0.061)
		_mass.box(tool, Vector3(0.025, handle, 0.020), M.METAL, Color("a1a495"))
		_mass.box(tool + Vector3.UP * handle * 0.51, Vector3(0.060, 0.064, 0.025), M.METAL, Color("a1a495"))
		_mass.box(tool + Vector3.DOWN * handle * 0.36, Vector3(0.045, 0.084, 0.031), M.METAL,
			Color("89523c") if index % 3 == 0 else BLACK_STEEL)


func _workshop_lift(frame: Transform3D, center: float, width: float) -> void:
	var paint := Color("45666a")
	var safety := Color("af8a49")
	for side: float in [-1.0, 1.0]:
		var x := center + side * width * 0.211
		var foot := Vector3(x, 0.123, -1.69)
		_mass.box(foot, Vector3(0.42, 0.078, 0.45), M.METAL, BLACK_STEEL)
		_mass.box(foot + Vector3.UP * 1.16, Vector3(0.184, 2.33, 0.235), M.METAL, paint)
		_mass.box(foot + Vector3(0, 1.21, 0.122), Vector3(0.105, 1.83, 0.019), M.METAL, BLACK_STEEL)
		_mass.box(foot + Vector3(0, 0.42, 0.140), Vector3(0.262, 0.27, 0.063), M.METAL, safety)
		_mass.box(foot + Vector3(side * 0.11, 1.17, 0.13), Vector3(0.078, 0.27, 0.154), M.METAL, BLACK_STEEL)
		var hinge := foot + Vector3(-side * 0.085, 0.245, 0.0)
		var tip := hinge + Vector3(-side * 0.56, 0, 0.45)
		_street.beam(frame * hinge, frame * tip, 0.057, "awning_metal")
		_mass.box(tip + Vector3.UP * 0.037, Vector3(0.196, 0.065, 0.215), M.METAL, BLACK_STEEL)
		for stripe in 3:
			_mass.box(foot + Vector3(0, 0.315 + stripe * 0.083, 0.174),
				Vector3(0.238, 0.028, 0.013), M.METAL, BLACK_STEEL)


func _workshop_equipment(left: float, right: float) -> void:
	for height: float in [0.10, 0.73, 1.36]:
		_mass.box(Vector3(left, height, -1.02), Vector3(0.91, 0.069, 0.49), M.METAL, BLACK_STEEL)
	for side: float in [-1.0, 1.0]:
		_mass.box(Vector3(left + side * 0.423, 0.79, -0.80), Vector3(0.048, 1.57, 0.052), M.METAL, BLACK_STEEL)
	for y: float in [0.395, 1.025]:
		_tire(Vector3(left - 0.078, y, -0.91), 0.285, 0.159, 0.163)
		_tire(Vector3(left + 0.105, y, -1.083), 0.274, 0.154, 0.149)
	_mass.box(Vector3(right, 0.39, -1.25), Vector3(0.42, 0.65, 0.47), M.METAL, Color("94643c"))
	_mass.box(Vector3(right, 0.744, -1.25), Vector3(0.51, 0.066, 0.57), M.METAL, Color("a48d56"))
	_mass.box(Vector3(right, 0.399, -0.998), Vector3(0.23, 0.038, 0.057), M.METAL, Color("bdb29f"))
	for x: float in [left + 1.48, right - 1.44]:
		_mass.box(Vector3(x, 0.106, -1.73), Vector3(0.21, 0.033, 2.21), M.METAL, Color("b9994d"))


func _tire(site: Vector3, outer: float, inner: float, depth: float) -> void:
	var front := site + Vector3.BACK * depth * 0.5
	var back := site - Vector3.BACK * depth * 0.5
	for section in 14:
		var first := TAU * section / 14.0
		var next := TAU * (section + 1) / 14.0
		var a := Vector3(cos(first), sin(first), 0)
		var b := Vector3(cos(next), sin(next), 0)
		_mass.quad(front + a * outer, front + b * outer, front + b * inner, front + a * inner,
			M.METAL, Color("383b38"))
		_mass.quad(back + a * outer, back + b * outer, front + b * outer, front + a * outer,
			M.METAL, Color("343633"))
		_mass.quad(back + b * inner, back + a * inner, front + a * inner, front + b * inner,
			M.METAL, Color("242927"), 0.73)


func _hardware(frame: Transform3D, width: float, height: float, wall: Color, wood: Color) -> void:
	var display := Rect2(-width * 0.40, 0.67, width * 0.53, 1.95)
	var slider := Rect2(width * 0.17, 0.04, width * 0.27, 2.59)
	var upstairs := Rect2(-width * 0.31, height - 1.76, width * 0.62, 1.12)
	_front(width, height, [display, slider, upstairs], M.BRICK, wall)
	for jamb: Vector2 in [Vector2(-0.451, 0.087), Vector2(0.152, 0.037), Vector2(0.466, 0.048)]:
		_mass.eased_box(Vector3(jamb.x * width, 1.37, 0.045), Vector3(jamb.y * width, 2.78, 0.17),
			0.026, M.SHOP_TILE, Color("518782"))
	_mass.eased_box(Vector3(display.get_center().x, 0.33, 0.052), Vector3(display.size.x, 0.63, 0.18),
		0.016, M.CERAMIC, Color("a6b7a1"))
	_street.tree_clearance.add(frame, AABB(Vector3(upstairs.position.x - 0.18, upstairs.end.y - 0.34, 0.0),
		Vector3(upstairs.size.x + 0.36, 0.55, 0.80)))
	_architecture.fabric_awning(upstairs, Color("97564a"))
	_window(upstairs, wood, Color("7e6952"), 0.0, true)
	_arch(display, 0.33, wall, MORTAR, M.BRICK)
	var center := display.get_center()
	_panel("FerragensVitrine", frame, Vector3(center.x, center.y, -0.15), display.size - Vector2(0.04, 0.014), _shop_glass)
	for x: float in [display.position.x + 0.033, display.end.x - 0.033]:
		_mass.eased_box(Vector3(x, center.y, -0.01), Vector3(0.084, display.size.y, 0.23), 0.010, M.FASCIA, wood)
	_mass.eased_box(Vector3(center.x, display.position.y, 0.084), Vector3(display.size.x + 0.19, 0.117, 0.38),
		0.018, M.RUBBLE, MORTAR)
	_mass.box(Vector3(center.x, center.y, -0.11), Vector3(0.048, display.size.y, 0.14), M.FASCIA, wood)
	_mass.box(Vector3(center.x, display.position.y + 0.17, -0.057), Vector3(display.size.x, 0.045, 0.15), M.FASCIA, wood)
	_interiors.hardware(frame, display, wood)
	_roller(slider, -0.10, wood)
	_canopy(frame, width * 0.90, 2.94, 1.11, wood)
	_painted_sign(Vector3(0, 3.30, 1.16), width * 0.71, 0.97, wood, 2)
	_fixture(frame, Vector3(center.x, 2.76, 0.51), 3.1, 0.73)


func _market(frame: Transform3D, width: float, height: float, wall: Color, wine: Color) -> void:
	var opening := Rect2(-width * 0.365, 0.10, width * 0.73, 2.74)
	var jamb := Color("dfc49c")
	var dark := wine.darkened(0.34)
	var yaw := frame.basis.get_euler().y
	_front(width, height, [opening], M.WORN_LIME, wall, 0.0, 0.58)
	# Basalt plinth and broad steps connect the level market terrace to the walk.
	_mass.box(Vector3(0, -0.37, 0.93), Vector3(width - 0.19, 0.77, 2.08), M.RUBBLE, STONE)
	for tread in 4:
		var top := -0.51 + 0.163 * tread
		var z := 2.15 + (3 - tread) * 0.30
		_mass.eased_box(Vector3(0, top - 0.16, z), Vector3(width * 0.76, 0.32, 0.33), 0.017, M.RUBBLE, STONE)
		_mass.eased_box(Vector3(0, top - 0.020, z + 0.013), Vector3(width * 0.77, 0.045, 0.345),
			0.011, M.STONE, MORTAR)
	_mass.eased_box(Vector3(0, 0.069, 0.93), Vector3(width - 0.13, 0.16, 2.09), 0.022, M.SHOP_TILE, Color("b9a189"))
	_mass.eased_box(Vector3(0, -0.047, 1.981), Vector3(width - 0.12, 0.119, 0.19),
		0.026, M.RUBBLE, Color("968477"))
	for x: float in [opening.position.x - 0.065, opening.end.x + 0.065]:
		_mass.eased_box(Vector3(x, 1.43, 0.11), Vector3(0.22, 2.82, 0.37), 0.033, M.RUBBLE, jamb)
		_mass.box(Vector3(x, 0.58, 0.307), Vector3(0.23, 1.1, 0.045), M.SHOP_TILE, Color("b47e59"))
	for x: float in [-width * 0.455, width * 0.455]:
		_mass.eased_box(Vector3(x, 1.28, 1.79), Vector3(0.104, 2.52, 0.107), 0.011, M.PAINTED_JOINERY, dark)
		_mass.eased_box(Vector3(x, 0.31, 1.79), Vector3(0.20, 0.44, 0.23), 0.028, M.RUBBLE, jamb)
		_street.beam(frame * Vector3(x, 1.89, 1.79), frame * Vector3(x, 2.52, 1.04), 0.027, "dark_iron")
		_mass.eased_box(Vector3(x, 2.75, 0.88), Vector3(0.118, 0.105, 1.91), 0.015, M.PAINTED_JOINERY, dark)
	_mass.eased_box(Vector3(0, 2.59, 1.81), Vector3(width - 0.22, 0.128, 0.102), 0.015, M.PAINTED_JOINERY, dark)
	_street.add_instance("striped_canvas", "awning_market", frame * Vector3(0, 2.87, 0.96),
		Vector3(width * 0.92, 0.46, 1.87), yaw, true)
	_painted_sign(Vector3(0, 3.17, 1.87), width * 0.68, 0.86, wine, 3)
	_interiors.market(frame, width, opening, wine)


func _yard_details(frame: Transform3D, width: float, height: float, depth: float,
		wall: Color, trim: Color, number: int) -> void:
	var side := -1.0 if number % 2 == 0 else 1.0
	var x := width * 0.5 * side
	var apron := minf(width * 0.35, 1.60)
	var tint := wall.lerp(Color("998d75"), 0.34)
	for band in 3:
		var z := 0.35 + band * 0.285
		var center := Vector3(x * 0.61, 0.040 - band * 0.022, z)
		_mass.eased_box(center, Vector3(apron, 0.12, 0.29), 0.014, M.SHOP_CONCRETE, tint.darkened(band * 0.06))
	var lattice_y := minf(height - 1.39, 3.14)
	var lattice_z := -minf(depth * 0.44, 3.45)
	var casing := Vector3(x + side * 0.044, lattice_y, lattice_z)
	_mass.eased_box(casing, Vector3(0.14, 0.38, 0.96), 0.021, M.WORN_LIME, tint)
	_mass.box(casing + Vector3(side * 0.076, 0, 0), Vector3(0.028, 0.285, 0.85), M.METAL, trim.darkened(0.33))
	for blade in 5:
		_mass.box(casing + Vector3(side * 0.108, (blade - 2.0) * 0.053, 0), Vector3(0.045, 0.023, 0.83),
			M.PAINTED_JOINERY, trim.lightened(0.09))
	if number % 5 in [1, 4]:
		var roof_y := minf(height - 0.20, 3.24)
		var near := Vector3(x, roof_y + 0.15, -0.45)
		var far := Vector3(x, roof_y + 0.15, -2.16)
		var lip := Vector3(side * 0.53, -0.15, 0)
		if side > 0:
			_mass.quad(far, near, near + lip, far + lip, M.METAL, trim)
		else:
			_mass.quad(near, far, far + lip, near + lip, M.METAL, trim)
		_mass.box(Vector3(x + side * 0.52, roof_y - 0.005, -1.31), Vector3(0.071, 0.117, 1.76),
			M.METAL, trim)
		for z: float in [-0.60, -1.99]:
			_street.beam(frame * Vector3(x, roof_y - 0.31, z), frame * Vector3(x + side * 0.49, roof_y - 0.025, z),
				0.022, "zinc")


# Tall timber sashes set into lime surrounds, with the iron gallery immediately
# above the entrance. The house beside the stair has a pair of blue carriage doors.
func _colonial_house(frame: Transform3D, width: float, height: float, wall: Color, timber: Color, facade: int, number: int) -> void:
	var cream := Color("e1d4b8")
	var carriage := facade == Facade.SOBRADO_DA_ESCADA
	var bay := width * 0.30
	var door_x := bay if carriage else -bay
	var door_width := 2.65 if carriage else 1.18
	var door := Rect2(door_x - door_width * 0.5, 0.11, door_width, 2.43)
	var openings: Array[Rect2] = [door]
	var windows: Array[Rect2] = []
	for x: float in [0.0, -door_x]:
		windows.append(Rect2(x - 0.47, 0.66, 0.94, 1.75))
	var floor_y := 2.91
	for x: float in [-bay, 0.0, bay]:
		windows.append(Rect2(x - 0.53, floor_y + 0.06, 1.06, height - floor_y - 0.50))
	openings.append_array(windows)
	var base_color := Color("9cabb1") if facade == Facade.AZUL_COLONIAL else Color("b4a081")
	_front(width, height, openings, M.WORN_LIME, wall, 0.0, 0.57,
		M.GLAZED_TILE if facade == Facade.AZUL_COLONIAL else M.RUBBLE, base_color)
	_dressed_opening(door, cream)
	if carriage:
		_architecture.carriage_doors(door, timber, true)
	else:
		_wood_door(door, timber)
		_threshold(door_x, door_width + 0.09, 0.12)
	for opening in windows:
		_dressed_opening(opening, cream)
		_window(opening, timber, Color("6a7472"), 0, false, false, (number + int(absf(opening.position.x))) % 4)
	for x: float in [-width * 0.5 + 0.08, width * 0.5 - 0.08]:
		_mass.box(Vector3(x, height * 0.5, 0.016), Vector3(0.17, height, 0.125), M.WORN_LIME, cream)
	_architecture.iron_balcony(frame, 0.0, floor_y, width * (0.83 if carriage else 0.79), 0.96,
		Color("394740"), false, true)
	_mass.eased_box(Vector3(0, height - 0.11, 0.055), Vector3(width + 0.15, 0.18, 0.35),
		0.025, M.WORN_LIME, cream)
	var pot := frame * Vector3(-door_x * 0.54, 0.0, 0.49)
	var site := Layout.coordinates(Vector2(pot.x, pot.z))
	pot.y = Layout.position_at(site.y, site.x, Ground.surface_lift(site.y, site.x)).y - 0.014
	if carriage:
		_street.planter(pot, 0.85, float(number), true)
	elif facade == Facade.OCRE_COLONIAL and number == 38:
		var box_center := Vector3(-door_x * 0.54, pot.y - frame.origin.y + 0.15, 0.43)
		_mass.eased_box(box_center, Vector3(1.37, 0.32, 0.47), 0.025, M.CUT_STONE, Color("dfd1b8"))
		_mass.box(box_center + Vector3.UP * 0.164, Vector3(1.25, 0.026, 0.34), M.PLASTER, Color("5e5140"))
		for shoot: float in [-0.34, 0.29]:
			_street.understory(frame * (box_center + Vector3(shoot, 0.17, 0)), 0.57, number + shoot, true)


func _dressed_opening(opening: Rect2, tint: Color) -> void:
	for edge: float in [opening.position.x - 0.075, opening.end.x + 0.075]:
		_mass.eased_box(Vector3(edge, opening.get_center().y, 0.043), Vector3(0.15, opening.size.y, 0.144),
			0.011, M.WORN_LIME, tint)
	_mass.eased_box(Vector3(opening.get_center().x, opening.end.y + 0.077, 0.057),
		Vector3(opening.size.x + 0.37, 0.155, 0.18), 0.016, M.WORN_LIME, tint)


# Two coastal frontage types share a garden boundary. The taller houses have
# shaded galleries; the smaller houses leave their climbing frame open to sky.
func _coastal_house(frame: Transform3D, width: float, height: float, wall: Color, timber: Color, number: int, two_storeys: bool) -> void:
	var handed := -1.0 if number in [39, 50] else 1.0
	var gate_x := handed * (width * 0.5 - 2.34)
	var door := Rect2(gate_x - 0.49, 0.12, 0.98, 2.13)
	var windows: Array[Rect2] = [
		Rect2(-handed * width * 0.22 - 0.92, 0.64, 1.84, 1.48),
	]
	var slab_y := 2.78
	if two_storeys:
		windows.append(Rect2(-handed * width * 0.23 - 0.94, slab_y + 0.08, 1.88, height - slab_y - 0.43))
		windows.append(Rect2(handed * width * 0.20 - 0.69, slab_y + 0.43, 1.38, height - slab_y - 0.83))
	var openings: Array[Rect2] = [door]
	openings.append_array(windows)
	_front(width, height, openings, M.WORN_LIME, wall, 0.0, 0.38)
	_wood_door(door, timber)
	_threshold(gate_x, 1.29, 0.12)
	for i in windows.size():
		_window(windows[i], timber, Color("72817f"), 0.0, i == 0, false, (number + i) % 4)
	# The slab cantilevers into the street view. It ends shy of the side wall.
	var gallery_width := width * (0.82 if two_storeys else 0.60)
	var gallery_x := -handed * (width - gallery_width) * 0.37
	var reach := 1.85 if two_storeys else 2.57
	_street.tree_clearance.add(frame, AABB(Vector3(gallery_x - gallery_width * 0.5 - 0.13, -0.19, 0.0),
		Vector3(gallery_width + 0.26, height + 0.45, reach + 0.32)))
	if two_storeys:
		_architecture.iron_balcony(frame, gallery_x, slab_y, gallery_width, reach, Color("514a40"), false, true)
		var cornice := Color("d8c6a8")
		_mass.eased_box(Vector3(gallery_x, slab_y - 0.19, reach * 0.51),
			Vector3(gallery_width * 1.12 + 0.19, 0.27, reach + 0.04), 0.026, M.WORN_LIME, cornice)
		for end: float in [-1.0, 1.0]:
			var x := gallery_x + end * gallery_width * 0.46
			_mass.box(Vector3(x, slab_y * 0.48, reach - 0.25), Vector3(0.27, slab_y, 0.31), M.WORN_LIME, cornice)
			_mass.box(Vector3(x, (slab_y + height) * 0.5, reach - 0.14), Vector3(0.16, height - slab_y, 0.16), M.WOOD, timber)
		_mass.quad(Vector3(gallery_x - gallery_width * 0.57, height - 0.17, reach + 0.24),
			Vector3(gallery_x + gallery_width * 0.57, height - 0.17, reach + 0.24),
			Vector3(gallery_x + gallery_width * 0.57, height + 0.31, -0.17),
			Vector3(gallery_x - gallery_width * 0.57, height + 0.31, -0.17), M.TILE, Color("af7553"))
		_mass.box(Vector3(gallery_x, height - 0.23, reach + 0.18), Vector3(gallery_width * 1.15, 0.18, 0.21), M.WOOD, timber)
	else:
		var beam_height := 2.59
		_mass.box(Vector3(gallery_x, beam_height, reach - 0.10), Vector3(gallery_width, 0.21, 0.18), M.WOOD, timber)
		for end: float in [-1.0, 1.0]:
			var x := gallery_x + end * (gallery_width * 0.5 - 0.23)
			_mass.box(Vector3(x, beam_height * 0.5, reach - 0.10), Vector3(0.16, beam_height, 0.16), M.WOOD, timber)
		for index in 10:
			var x := gallery_x + gallery_width * (index / 9.0 - 0.5)
			_mass.box(Vector3(x, beam_height + 0.16, reach * 0.52), Vector3(0.10, 0.17, reach + 0.48), M.WOOD, timber)
		var vine_x := gallery_x - handed * gallery_width * 0.47
		_street.climber(frame, PackedVector3Array([Vector3(vine_x, 0.14, reach), Vector3(vine_x, 1.49, reach),
			Vector3(vine_x, 2.55, reach), Vector3(vine_x + handed * 1.22, 2.77, reach),
			Vector3(vine_x + handed * 2.5, 2.69, reach - 0.31)]))
	_coastal_boundary(frame, width, gate_x, handed, two_storeys, number)


func _coastal_boundary(frame: Transform3D, width: float, gate_x: float, handed: float, garage: bool, number: int) -> void:
	var front := 3.85
	var toe := frame * Vector3(gate_x, 0.0, front)
	var site := Layout.coordinates(Vector2(toe.x, toe.z))
	var sill := Layout.position_at(site.y, site.x, Ground.surface_lift(site.y, site.x)).y - frame.origin.y
	var opening := 3.64 if garage else 1.48
	var height := 2.22 if garage else 1.63
	var buff := Color("c7b79e")
	if garage:
		_architecture.sliding_gate(Vector3(gate_x, sill, front - 0.16))
		_mass.eased_box(Vector3(gate_x, sill + height, front), Vector3(opening + 0.8, 0.24, 0.66),
			0.033, M.WORN_LIME, buff)
	for side: float in [-1.0, 1.0]:
		var jamb := gate_x + side * (opening * 0.5 + 0.14)
		_mass.box(Vector3(jamb, sill + height * 0.44, front), Vector3(0.32, height * 1.13, 0.44), M.WORN_LIME, buff)
		if side == handed:
			continue
		var far := -handed * (width * 0.5 + 0.29)
		var span := absf(far - jamb) - 0.14
		var center := (jamb + far) * 0.5
		var wall_h := 1.28 if garage else 1.04
		_architecture.fieldstone_wall(Vector3(center, sill - 0.46, front), span, wall_h + 0.46, number)
		for i in 4:
			var x := center + span * (float(i + 0.6) / 4.4 - 0.5)
			var soil := frame * Vector3(x, sill + wall_h - 0.33, front - 0.47 - (i % 2) * 0.22)
			if i == 2:
				_street.xanadu(soil, 1.52, number * 0.3 + i)
			else:
				_street.understory(soil, 1.09 + 0.17 * (i % 2), float(number + i), true)
	# Backfill supports the planted ledge behind the stonework.
	var bed_span := width - opening - 0.80
	_mass.box(Vector3(gate_x - handed * (opening * 0.5 + bed_span * 0.5 + 0.31), sill + 0.21, front - 0.54),
		Vector3(bed_span, 1.27 if garage else 0.97, 0.90), M.RUBBLE, Color("847c68"))


func _veranda_house(frame: Transform3D, width: float, height: float, wall: Color, timber: Color, number: int) -> void:
	var half := width * 0.45
	var reach := 1.85 + width * 0.034
	var eaves := 2.62
	# At the two-storey villas the gallery floor also roofs the veranda.
	var gallery := height >= 4.9 and number % 2 == 1
	if gallery:
		eaves = 2.88
	var door := Rect2(-0.60, 0.11, 1.20, 2.13)
	var openings: Array[Rect2] = [door]
	for x: float in [-width * 0.32, width * 0.31]:
		openings.append(Rect2(x - 0.60, 0.77, 1.20, 1.39))
	if height > 4.7:
		for x: float in [-width * 0.26, width * 0.26]:
			var sill := 2.99 if gallery else 3.42
			openings.append(Rect2(x - 0.55, sill, 1.10, height - 0.34 - sill))
	_front(width, height, openings, M.WORN_LIME, wall)
	_wood_door(door, timber)
	for index in range(1, openings.size()):
		var window := openings[index]
		_dressed_opening(window, wall.lightened(0.26))
		_window(window, timber, Color("637472"), 0.0, true, false, (number + index) % 4)
	_street.tree_clearance.add(frame, AABB(Vector3(-half - 0.29, -0.18, 0.00),
		Vector3(half * 2.0 + 0.58, height + 0.56 if gallery else eaves + 0.86, reach + 0.37)))
	var foot := Color("a69b87")
	_mass.box(Vector3(0, -0.15, reach * 0.48), Vector3(half * 2.0 + 0.42, 0.47, reach + 0.29), M.RUBBLE, foot)
	_mass.eased_box(Vector3(0, 0.096, reach * 0.48), Vector3(half * 2.0 + 0.49, 0.085, reach + 0.36), 0.021, M.CUT_STONE, foot)
	_mass.eased_box(Vector3(0, -0.02, reach + 0.27), Vector3(1.92, 0.16, 0.46), 0.019, M.CUT_STONE, foot)
	var tile := Color("ac7652").darkened(float(number % 4) * 0.032)
	var roof_y := height - 0.39 if gallery else eaves
	var roof_rise := 0.35 if gallery else 0.62
	_tile_courses(half + 0.29, roof_y, reach + 0.30, -0.07, roof_rise, tile)
	_architecture.tile_eaves(half + 0.29, reach + 0.3, roof_y, tile)
	if gallery:
		_mass.box(Vector3(0, eaves - 0.016, reach * 0.49), Vector3(half * 2.0 + 0.32, 0.16, reach + 0.19), M.WOOD, timber)
		for x: float in [-half + 0.10, 0.0, half - 0.10]:
			_mass.box(Vector3(x, (roof_y + eaves) * 0.5, reach - 0.08), Vector3(0.115, roof_y - eaves, 0.115), M.WOOD, timber)
		for rail_y: float in [eaves + 0.24, eaves + 0.91]:
			_mass.box(Vector3(0, rail_y, reach - 0.08), Vector3(half * 2.0, 0.084, 0.10), M.WOOD, timber)
			for x: float in [-half + 0.1, half - 0.1]:
				_mass.box(Vector3(x, rail_y, reach * 0.49), Vector3(0.083, 0.084, reach - 0.07), M.WOOD, timber)
		for side: float in [-1.0, 1.0]:
			for index in range(1, 11):
				_mass.box(Vector3(side * (half - 0.10), eaves + 0.57, reach * index / 11.0),
					Vector3(0.044, 0.66, 0.046), M.WOOD, timber)
		var balusters := ceili(half * 2.0 / 0.22)
		for index in range(1, balusters):
			var x := lerpf(-half, half, float(index) / balusters)
			_mass.box(Vector3(x, eaves + 0.57, reach - 0.08), Vector3(0.044, 0.66, 0.046), M.WOOD, timber)
	_mass.box(Vector3(0, eaves - 0.10, reach + 0.02), Vector3(half * 2.0 + 0.54, 0.21, 0.21), M.WOOD, timber)
	var rafters := ceili(half * 2.0 / 0.65)
	for i in rafters + 1:
		var x := lerpf(-half, half, float(i) / rafters)
		# Each timber runs all the way back to the wall under the clay shed roof.
		_street.beam(frame * Vector3(x, roof_y - 0.075, reach + 0.22), frame * Vector3(x, roof_y + roof_rise - 0.11, 0),
			0.066, "wood")
	for x: float in [-half + 0.11, half - 0.11]:
		_mass.eased_box(Vector3(x, 0.25, reach - 0.04), Vector3(0.37, 0.45, 0.37), 0.019, M.CUT_STONE, foot)
		_mass.box(Vector3(x, eaves * 0.54, reach - 0.04), Vector3(0.19, eaves - 0.38, 0.19), M.WOOD, timber)
		var corner := Vector3(x, eaves - 0.2, reach - 0.04)
		_street.beam(frame * (corner - Vector3.UP * 0.57), frame * (corner - Vector3.RIGHT * signf(x) * 0.60),
			0.065, "wood")
	# The veranda floor and stairs lead to a break in the low garden wall.
	var wall_z := reach + 0.99
	for side: float in [-1.0, 1.0]:
		var span := half - 0.48
		var x := side * (half - span * 0.5 + 0.45)
		var jamb := side * 0.98
		if number == 63 and side > 0.0:
			_timber_gate(frame, wall_z - 0.32)
			continue
		var is_fenced := (number % 4 == 1 and side > 0.0) or number == 69
		if is_fenced:
			_mass.box(Vector3(x, -0.13, wall_z), Vector3(span, 0.65, 0.30), M.WORN_LIME, wall)
			for y: float in [0.37, 0.60]:
				_mass.box(Vector3(x, y, wall_z), Vector3(span, 0.12, 0.08), M.WOOD, timber)
			_mass.eased_box(Vector3(side * (half + 0.45), 0.18, wall_z), Vector3(0.34, 1.26, 0.38), 0.02, M.RUBBLE, foot)
		else:
			_architecture.rubble_wall(Vector3(x, 0.05, wall_z), span, 1.08, 0.31, number * 17 + int(side))
		_mass.eased_box(Vector3(jamb, 0.22, wall_z), Vector3(0.40, 1.22, 0.44), 0.022, M.RUBBLE, foot)
		_mass.eased_box(Vector3(jamb, 0.86, wall_z), Vector3(0.49, 0.095, 0.53), 0.021, M.CUT_STONE, foot)
		if side < 0.0:
			var ledge := Vector3(x, 0.24, wall_z - 0.51)
			_mass.box(ledge, Vector3(span - 0.21, 0.46, 0.68), M.RUBBLE, Color("958a70"))
			_mass.box(ledge + Vector3.UP * 0.235, Vector3(span - 0.29, 0.035, 0.60), M.PLASTER, Color("594a35"))
			_street.xanadu(frame * (ledge + Vector3(-span * 0.22, 0.23, 0.02)), 1.12, number * 0.41)
			_street.understory(frame * (ledge + Vector3(span * 0.19, 0.23, 0.07)), 0.76, number + 1.8, true)
		else:
			_street.understory(frame * Vector3(x, 0.22, wall_z - 0.31), 1.45, float(number), false)
	if number % 3 == 0 or number % 4 == 2:
		var x := half - 0.11
		_street.climber(frame, PackedVector3Array([
			Vector3(x, 0.22, reach), Vector3(x - 0.08, 1.04, reach + 0.10),
			Vector3(x + 0.03, 1.93, reach + 0.08), Vector3(x - 0.22, eaves - 0.09, reach + 0.11),
			Vector3(x - 1.21, eaves - 0.11, reach + 0.23), Vector3(x - 2.0, eaves - 0.27, reach + 0.21)]))


# The corner villa's garage and wicket share the street-facing boundary.
# The stone footings step with the downhill walk; each gate leaf is level.
func _timber_gate(frame: Transform3D, z: float) -> void:
	var limestone := Color("cab99c")
	var cedar := Color("bc915f")
	var jambs: Array[float] = [0.96, 3.64, 5.19, 9.32]
	var bases: Array[float] = []
	for x: float in jambs:
		var foot := frame * Vector3(x, 0.0, z)
		var site := Layout.coordinates(Vector2(foot.x, foot.z))
		var base := Layout.position_at(site.y, site.x, Ground.surface_lift(site.y, site.x)).y - frame.origin.y
		bases.append(base)
		_architecture.rubble_wall(Vector3(x, base + 0.62, z), 0.42, 1.53, 0.42, int(x * 500.0))
		_mass.eased_box(Vector3(x, base + 1.44, z + 0.015), Vector3(0.56, 0.10, 0.58),
			0.018, M.WORN_LIME, limestone)
	var fixed_x := (jambs[0] + jambs[1]) * 0.5
	var fixed_y := (bases[0] + bases[1]) * 0.5
	_mass.box(Vector3(fixed_x, fixed_y + 0.23, z - 0.52), Vector3(2.34, 0.75, 0.28), M.WORN_LIME, Color("c8a684"))
	_mass.eased_box(Vector3(fixed_x, fixed_y + 0.63, z - 0.52), Vector3(2.43, 0.087, 0.34), 0.013, M.WORN_LIME, limestone)
	for index in [0, 1]:
		_mass.box(Vector3(jambs[index], bases[index] + 0.26, z - 0.30),
			Vector3(0.27, 0.74, 0.62), M.WORN_LIME, Color("c8a684"))
	for entry in [1, 2]:
		var left: float = jambs[entry] + 0.225
		var right: float = jambs[entry + 1] - 0.225
		var base := maxf(bases[entry], bases[entry + 1]) + 0.038
		var count := 1 if entry == 1 else 2
		for leaf in count:
			var width := (right - left) / count - 0.021
			var near := left + leaf * (right - left) / count
			var center := near + width * 0.5
			for rail: float in [0.19, 1.015]:
				_mass.box(Vector3(center, base + rail, z - 0.045), Vector3(width, 0.097, 0.08), M.WOOD, cedar.darkened(0.18))
			var slats := maxi(5, roundi(width / 0.139))
			for picket in slats:
				var x := near + width * (picket + 0.5) / slats
				var height := 1.22 + 0.075 * absf((picket + 0.5) * 2.0 / slats - 1.0)
				var color := cedar.darkened(0.023 * ((picket * 5 + leaf + entry) % 6))
				_mass.eased_box(Vector3(x, base + height * 0.5, z + 0.035), Vector3(width / slats - 0.025, height, 0.078),
					0.012, M.WOOD, color)
		var latch_x := right - 0.12 if entry == 1 else (left + right) * 0.5
		_mass.box(Vector3(latch_x, base + 0.82, z + 0.083), Vector3(0.15, 0.049, 0.038), M.METAL, BLACK_STEEL)
	var spot := frame * Vector3(fixed_x, 0.0, z - 0.025)
	var site := Layout.coordinates(Vector2(spot.x, spot.z))
	spot.y = Layout.position_at(site.y, site.x, Ground.surface_lift(site.y, site.x)).y - 0.01
	_street.planter(spot, 0.84, frame.basis.get_euler().y, true)


func _residence(frame: Transform3D, width: float, height: float, finish: int, wall: Color, joinery: Color, facade: int,
		number: int, pattern: int) -> void:
	var style := pattern % 7
	var entry_left := pattern % 3 == 1
	var side := -1.0 if entry_left else 1.0
	var door := Rect2(-0.57 + width * side * 0.32, 0.18, 1.14, 2.21)
	var garage := Rect2(-width * side * 0.16 - width * 0.265, 0.055, width * 0.53, 2.36)
	var porch := facade == Facade.OLIVE or (facade == Facade.IVORY and style in [0, 2, 4, 5])
	if porch:
		garage = Rect2(garage.position.x + 0.11, 0.80, garage.size.x - 0.26, 1.56)
	var upper: Array[Rect2] = []
	if height >= 4.3:
		var window_height := minf(1.65, height - 3.11)
		var rhythm := [-0.238, 0.238]
		var sash := 0.236
		if style in [1, 5]:
			rhythm = [-0.282, 0.0, 0.282]
			sash = 0.174
		elif style in [3, 6]:
			rhythm = [-0.176, 0.275]
			sash = 0.287
		for center: float in rhythm:
			upper.append(Rect2(width * (center - sash * 0.5), height - window_height - 0.56, width * sash, window_height))
	var openings: Array[Rect2] = [door, garage]
	openings.append_array(upper)
	var intermediate: Array[Rect2] = []
	if height >= 7.24:
		for window in upper:
			intermediate.append(Rect2(window.position.x, 3.36, window.size.x, 1.53))
		openings.append_array(intermediate)
	_front(width, height, openings, finish, wall, 0.0, 0.77 if style not in [3, 6] else 0.28)
	_mass.box(Vector3(0, -0.05, 0.084), Vector3(width + 0.03, 0.27, 0.28), M.STONE, STONE)
	if porch:
		_window(garage, joinery, Color("b18a64"), 0.22, false, true, number % 4)
		_arch(garage, 0.28, wall, MORTAR, finish)
		var window_center := garage.get_center().x
		_mass.box(Vector3(window_center, 0.23, 0.29), Vector3(garage.size.x + 0.19, 0.44, 0.49), M.STONE, STONE)
		_mass.box(Vector3(window_center, 0.47, 0.29), Vector3(garage.size.x + 0.26, 0.08, 0.56), M.CERAMIC, MORTAR)
		for x: float in [garage.position.x + 0.23, window_center, garage.end.x - 0.23]:
			_street.add_instance("shrub", "tree_leaves", frame * Vector3(x, 0.80, 0.31), Vector3(0.72, 0.48, 0.43),
				frame.basis.get_euler().y + x, false)
	elif facade in [Facade.BRICK, Facade.IVORY] or style == 4:
		_architecture.carriage_doors(garage, joinery)
	elif style in [2, 3, 5]:
		_louver_gate(garage, joinery, style == 3)
	else:
		_roller(garage, -0.133, joinery)
	_wood_door(door, joinery)
	_threshold(door.get_center().x, door.size.x + 0.12, 0.18)
	for index in upper.size():
		var pane := Color("966f52") if (number + index * 3) % 7 < 3 else Color("546369")
		var arch := 0.22 if facade in [Facade.IVORY, Facade.BRICK] else 0.0
		var room := (pattern + index) % 4
		if intermediate.is_empty() and style in [3, 4] and arch == 0.0:
			_architecture.oriel(upper[index], joinery, room)
		else:
			_window(upper[index], joinery, pane, arch, height > 4.75 and facade != Facade.BLUE, false, room)
		if arch > 0.0:
			_arch(upper[index], arch + 0.04, wall, MORTAR, finish)
	if not intermediate.is_empty():
		for index in intermediate.size():
			_window(intermediate[index], joinery, Color("879183"), 0.0, false, false, (pattern + index + 2) % 4)
		_concrete_frame(frame, width, height, intermediate.front().position.y, wall, joinery)
		var loggia_floor := intermediate[0].position.y - 0.19
		for level: float in [loggia_floor, height - 2.43]:
			_street.tree_clearance.add(frame, AABB(Vector3(-width * 0.44, level - 0.21, 0.0),
				Vector3(width * 0.88, 1.48, 1.37)))
		_architecture.apartment_loggias(width, height, loggia_floor, wall, joinery, pattern)
		_balcony_planting(frame, width * 0.19, intermediate[0].position.y - 0.19, style)
	elif not upper.is_empty() and style in [0, 2, 6]:
		var level := upper[0].position.y - 0.29
		_architecture.iron_balcony(frame, -width * 0.053, level, width * (0.61 if style == 2 else 0.77),
			0.89 if style == 6 else 1.08, joinery, style == 2)
		if style in [0, 6]:
			_balcony_planting(frame, width * 0.205, level, style)
	elif not upper.is_empty() and style in [1, 5]:
		for window in upper:
			_street.tree_clearance.add(frame, AABB(Vector3(window.position.x - 0.18, window.end.y - 0.34, 0.0),
				Vector3(window.size.x + 0.36, 0.55, 0.80)))
			_architecture.fabric_awning(window, joinery)
	elif facade == Facade.GARAGE or height < 4.3:
		_canopy(frame, width * 0.66, 2.56, 0.92, joinery)
	else:
		var x := door.get_center().x
		_mass.box(Vector3(x, 2.57, 0.25), Vector3(door.size.x + 0.44, 0.13, 0.75), M.STONE, MORTAR)
	if number in [44, 45, 80, 87]:
		_architecture.arcade(frame, width * 0.73, 1.43, 0.052, 2.61, 2, wall.lightened(0.08), MORTAR, true)
	elif height < 7.24:
		_masonry_frame(width, height, wall, style)
	var sign_site := Vector3(door.get_center().x + side * 0.76, 1.64, 0.083)
	_mass.box(sign_site, Vector3(0.25, 0.18, 0.052), M.METAL, joinery)
	_street.lettering(str(number), frame * (sign_site + Vector3.BACK * 0.031),
		frame.basis.get_euler().y, 0.00255, LIGHT_INK)
	if style in [2, 4, 6]:
		var porch_lamp := Vector3(door.get_center().x, 2.51, 0.39)
		_fixture(frame, porch_lamp, 1.68, 0.53)
	if pattern % 5 in [0, 1]:
		_street.planter(frame * Vector3(width * 0.43 * side, 0.143, 0.52), 0.69, number)
	_residential_utilities(frame, width, door, side, style)
	if number in [33, 50, 81]:
		var x := width * 0.43 * side
		var crown := minf(height - 0.4, 3.70)
		_street.climber(frame, PackedVector3Array([
			Vector3(x, 0.02, 0.38), Vector3(x - side * 0.12, 1.26, 0.24),
			Vector3(x - side * 0.04, 2.26, 0.17), Vector3(x - side * 0.24, crown - 0.35, 0.19),
			Vector3(x - side * 0.85, crown - 0.07, 0.25), Vector3(x - side * 1.55, crown - 0.19, 0.32),
		]))


func _concrete_frame(frame: Transform3D, width: float, height: float, lower: float, wall: Color, joinery: Color) -> void:
	var edge := width * 0.448
	var top := height - 0.33
	var floor := lower - 0.23
	for side: float in [-1.0, 1.0]:
		_street.tree_clearance.add(frame, AABB(Vector3(edge * side - 0.18, floor, 0.0),
			Vector3(0.36, top - floor, 0.99)))
		_mass.eased_box(Vector3(edge * side, (top + floor) * 0.5, 0.45),
			Vector3(0.34, top - floor, 0.97), 0.052, M.WORN_LIME, wall.lightened(0.18))
		var screen := side * width * 0.375
		for bar in 6:
			_mass.box(Vector3(screen + side * (bar - 2.5) * 0.072, (floor + top) * 0.5, 0.895),
				Vector3(0.031, top - floor - 0.25, 0.168), M.PAINTED_JOINERY, joinery.lightened(0.16))
	for y: float in [floor, floor + 2.33, top]:
		_mass.eased_box(Vector3(0, y, 0.46), Vector3(edge * 2.0 + 0.41, 0.225, 0.98), 0.061, M.WORN_LIME, wall.lightened(0.16))


func _masonry_frame(width: float, height: float, wall: Color, style: int) -> void:
	if style in [3, 6]:
		return
	var color := wall.lerp(Color("d7c7aa"), 0.38)
	var belt := minf(2.88, height - 0.45)
	for x: float in [-width * 0.488, width * 0.488]:
		_mass.eased_box(Vector3(x, height * 0.53, 0.085), Vector3(0.28, height - 0.36, 0.26),
			0.032, M.WORN_LIME, color)
		for y: float in [0.34, belt, height - 0.31]:
			_mass.eased_box(Vector3(x, y, 0.12), Vector3(0.39, 0.125, 0.35), 0.023, M.STONE, STONE)
	if height > 4.22:
		_mass.eased_box(Vector3(0, belt, 0.088), Vector3(width - 0.20, 0.099, 0.234), 0.022, M.WORN_LIME, color)


func _residential_utilities(frame: Transform3D, width: float, door: Rect2, side: float, style: int) -> void:
	var edge := side * (width * 0.5 - 0.16)
	var warm_gray := Color("92918a")
	if style in [0, 2, 3, 5]:
		var meter := Vector3(edge, 1.62, 0.068)
		_mass.eased_box(meter, Vector3(0.22, 0.34, 0.135), 0.018, M.METAL, warm_gray)
		_mass.box(meter + Vector3(0, 0.047, 0.068), Vector3(0.124, 0.092, 0.016), M.GLASS, Color("809292"))
		_street.beam(frame * (meter + Vector3.UP * 0.16), frame * Vector3(edge, 3.06, 0.066), 0.019, "zinc")
		for y: float in [1.99, 2.44, 2.83]:
			_mass.box(Vector3(edge, y, 0.079), Vector3(0.064, 0.033, 0.043), M.METAL, warm_gray)
	else:
		var box := Vector3(door.get_center().x - side * 0.76, 1.29, 0.086)
		_mass.eased_box(box, Vector3(0.26, 0.23, 0.13), 0.019, M.METAL, Color("6a7470"))
		_mass.box(box + Vector3(0.0, 0.053, 0.066), Vector3(0.187, 0.025, 0.014), M.METAL, BLACK_STEEL)
		_mass.box(box + Vector3(0.069, -0.057, 0.068), Vector3(0.026, 0.029, 0.018), M.METAL, Color("bcab88"))


func _louver_gate(opening: Rect2, joinery: Color, ventilated: bool) -> void:
	var center := opening.get_center()
	var width := opening.size.x
	var height := opening.size.y
	var z := -0.107
	_mass.box(Vector3(center.x, center.y, z - 0.102), Vector3(width, height, 0.086),
		M.METAL, joinery.darkened(0.47), 0.64)
	for y: float in [opening.position.y + 0.11, opening.end.y - 0.08]:
		_mass.box(Vector3(center.x, y, z), Vector3(width, 0.154, 0.11), M.METAL, joinery)
	var fins := ceili(width / 0.17)
	for index in fins:
		var x := opening.position.x + (index + 0.5) * width / fins
		var shade := joinery.darkened((index % 5) * 0.029)
		var lift := -0.16 if ventilated else 0.0
		_mass.box(Vector3(x, center.y + lift * 0.49, z - 0.036), Vector3(width / fins * 0.79, height + lift - 0.14, 0.041),
			M.METAL, shade, 0.88)
		_mass.box(Vector3(x + 0.022, center.y + lift * 0.49, z - 0.005), Vector3(0.021, height + lift - 0.17, 0.027),
			M.METAL, joinery.lightened(0.052))
	for x: float in [opening.position.x + 0.034, center.x, opening.end.x - 0.034]:
		_mass.box(Vector3(x, center.y, z + 0.031), Vector3(0.097, height, 0.127), M.METAL, joinery.darkened(0.18))
	for x: float in [center.x - 0.151, center.x + 0.151]:
		_mass.box(Vector3(x, center.y - 0.06, z + 0.069), Vector3(0.032, 0.217, 0.042), M.METAL, Color("8c8d7d"))


func _balcony_planting(frame: Transform3D, spacing: float, level: float, style: int) -> void:
	var yaw := frame.basis.get_euler().y
	for side: float in [-1.0, 1.0]:
		var x := side * spacing
		_mass.box(Vector3(x, level + 0.27, 0.47), Vector3(0.78, 0.25, 0.34), M.CERAMIC, Color("996d55"))
		_mass.box(Vector3(x, level + 0.408, 0.47), Vector3(0.75, 0.04, 0.32), M.WOOD, Color("67594a"))
		var spot := frame * Vector3(x, level + 0.41, 0.49)
		if style == 0:
			var plant := "avenca_pendente" if side < 0.0 else "primavera_varanda"
			_street.add_instance(plant, "folha_bananeira", spot, Vector3.ONE * (1.05 if side < 0.0 else 0.83), yaw)
		else:
			_street.understory(spot, 0.70 if side < 0.0 else 0.61, yaw + x, false)


func _downspout(frame: Transform3D, x: float, height: float, tint: Color) -> void:
	var upper := Vector3(x, height - 0.031, 0.62)
	var elbow := Vector3(x, height - 0.32, 0.119)
	var ground := Vector3(x, 0.19, 0.119)
	var boot := Vector3(x, 0.094, 0.29)
	_street.beam(frame * upper, frame * elbow, 0.038, "zinc")
	_street.beam(frame * elbow, frame * ground, 0.037, "zinc")
	_street.beam(frame * ground, frame * boot, 0.037, "zinc")
	for fraction: float in [0.19, 0.48, 0.77]:
		_mass.box(Vector3(x, height * fraction, 0.075), Vector3(0.107, 0.042, 0.137), M.METAL, tint)


func _roller(opening: Rect2, depth: float, tint: Color) -> void:
	var center := opening.get_center()
	_mass.box(Vector3(center.x, center.y, depth - 0.041), Vector3(opening.size.x, opening.size.y, 0.13), M.SHUTTER, tint, 0.85)
	_mass.eased_box(Vector3(center.x, opening.position.y + 0.03, depth + 0.029),
		Vector3(opening.size.x - 0.12, 0.068, 0.052), 0.010, M.METAL, tint.darkened(0.12))
	if opening.size.y > 1.0:
		var latch := Vector3(center.x, opening.position.y + 0.19, depth + 0.037)
		_mass.eased_box(latch, Vector3(0.13, 0.082, 0.038), 0.008, M.METAL, Color("afa18a"))
		_mass.box(latch + Vector3.BACK * 0.024, Vector3(0.04, 0.024, 0.014), M.METAL, BLACK_STEEL)
	for x: float in [opening.position.x, opening.end.x]:
		_mass.box(Vector3(x, center.y, 0.03), Vector3(0.117, opening.size.y, 0.24), M.METAL, tint.darkened(0.16))
	_mass.box(Vector3(center.x, opening.end.y, 0.031), Vector3(opening.size.x + 0.17, 0.127, 0.27), M.STONE, STONE)


func _wood_door(opening: Rect2, tint: Color) -> void:
	var center := opening.get_center()
	_mass.box(Vector3(center.x, center.y, -0.166), Vector3(opening.size.x, opening.size.y, 0.07), M.WOOD, tint.darkened(0.14), 0.70)
	for x: float in [opening.position.x + 0.084, opening.end.x - 0.084]:
		_mass.box(Vector3(x, center.y, -0.015), Vector3(0.151, opening.size.y, 0.22), M.WOOD, tint)
	for y: float in [opening.position.y + 0.18, center.y - 0.11, opening.end.y - 0.084]:
		_mass.box(Vector3(center.x, y, -0.068), Vector3(opening.size.x - 0.19, 0.098, 0.125), M.WOOD, tint)
	_mass.box(Vector3(center.x, center.y + 0.45, -0.114), Vector3(opening.size.x * 0.56, 0.67, 0.031), M.GLASS, Color("7c6852"), 0.55)
	_mass.box(Vector3(center.x + 0.27, center.y - 0.16, -0.062), Vector3(0.13, 0.043, 0.09), M.METAL, Color("af9063"))


func _threshold(x: float, width: float, rise: float) -> void:
	_mass.eased_box(Vector3(x, rise * 0.23, 0.36), Vector3(width + 0.21, rise * 0.60, 0.60), 0.012, M.STONE, MORTAR)
	_mass.eased_box(Vector3(x, rise * 0.63, 0.20), Vector3(width, rise * 0.75, 0.41), 0.012, M.CERAMIC, MORTAR)


func _canopy(frame: Transform3D, span: float, y: float, reach: float, tint: Color) -> void:
	_street.tree_clearance.add(frame, AABB(Vector3(-span * 0.5 - 0.06, y - 0.41, 0.0),
		Vector3(span + 0.12, 0.58, reach + 0.10)))
	var half := span * 0.5
	_mass.quad(Vector3(-half, y, reach), Vector3(half, y, reach),
		Vector3(half, y + 0.20, -0.03), Vector3(-half, y + 0.20, -0.03), M.METAL, tint)
	_mass.box(Vector3(0, y - 0.012, reach), Vector3(span + 0.08, 0.148, 0.124), M.METAL, tint)
	var bays := ceili(span / 0.49)
	for index in range(1, bays):
		var x := span * (float(index) / bays - 0.5)
		_mass.box(Vector3(x, y + 0.097, reach * 0.49), Vector3(0.033, 0.102, reach + 0.04), M.METAL, tint.lightened(0.13))
	for x: float in [-half * 0.84, half * 0.84]:
		_mass.box(Vector3(x, y - 0.20, 0.05), Vector3(0.08, 0.39, 0.25), M.METAL, tint)
		_mass.box(Vector3(x, y - 0.08, reach * 0.43), Vector3(0.08, 0.081, reach * 0.86), M.METAL, tint)


func _blade_sign(frame: Transform3D, center: Vector3, title: String, tint: Color) -> void:
	var yaw := frame.basis.get_euler().y
	_mass.box(center, Vector3(0.088, 0.58, 0.78), M.METAL, tint)
	for height: float in [-0.26, 0.26]:
		_mass.box(center + Vector3(0, height, -0.66), Vector3(0.059, 0.062, 1.74), M.METAL, BLACK_STEEL)
	for side: float in [-1.0, 1.0]:
		_street.lettering(title, frame * (center + Vector3.RIGHT * side * 0.047), yaw + PI * side * 0.5,
			0.0031, LIGHT_INK, true)


func _fixture(frame: Transform3D, site: Vector3, radius: float, power: float) -> void:
	_mass.box(site + Vector3.UP * 0.073, Vector3(0.28, 0.105, 0.19), M.METAL, BLACK_STEEL)
	_mass.box(site, Vector3(0.22, 0.041, 0.133), M.LIGHT, LIGHT)
	_street.add_lamp(frame * site, radius, power)


func _roof(frame: Transform3D, width: float, height: float, depth: float, wall: Color, timber: Color, number: int, tiled_front: bool) -> void:
	var edge := width * 0.5 + 0.27
	var front := 0.75
	var back := -depth - 0.45
	var ridge := -depth * 0.49
	var rise := 1.16 + float(number % 5) * 0.154
	var tile := Color("a87457").lerp(Color("765a4c"), float(number % 6) * 0.13)
	_mass.quad(Vector3(edge, height, back), Vector3(-edge, height, back),
		Vector3(-edge, height + rise, ridge), Vector3(edge, height + rise, ridge), M.TILE, tile.darkened(0.10))
	if tiled_front:
		_tile_courses(edge, height, front, ridge, rise, tile)
	else:
		_mass.quad(Vector3(-edge, height, front), Vector3(edge, height, front),
			Vector3(edge, height + rise, ridge), Vector3(-edge, height + rise, ridge), M.TILE, tile)
	for side: float in [-1.0, 1.0]:
		var local := frame * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3((edge - 0.27) * side, 0.0, ridge))
		_mass.reorient(local)
		var ends := Vector2(-side * (front - ridge), -side * (back - ridge))
		_architecture.gable_return(ends, height, rise, wall, timber, tiled_front or number % 3 != 1)
		_mass.reorient(frame)
	_architecture.tile_eaves(edge, front, height, tile)
	_mass.box(Vector3(0, height + rise, ridge), Vector3(edge * 2.04, 0.112, 0.22), M.TILE, tile)
	_mass.box(Vector3(0, height - 0.14, 0.36), Vector3(edge * 2.0, 0.18, 0.88), M.WOOD, timber)
	_mass.box(Vector3(0, height - 0.015, front), Vector3(edge * 2.0 + 0.13, 0.109, 0.19), M.METAL, timber)
	var count := ceili(edge * 2.0 / 0.63)
	for index in count:
		var x := edge * (2.0 * (index + 0.5) / count - 1.0)
		_mass.box(Vector3(x, height - 0.29, 0.22), Vector3(0.11, 0.27, 0.54), M.WOOD, timber)
	if number % 4 == 1:
		_mass.box(Vector3(edge * 0.47, height + rise * 0.74, ridge - 0.99), Vector3(0.58, 1.02, 0.53), M.BRICK, wall.darkened(0.21))
		_mass.box(Vector3(edge * 0.47, height + rise * 0.74 + 0.54, ridge - 0.99), Vector3(0.69, 0.12, 0.64), M.STONE, STONE)


func _tile_courses(edge: float, y: float, front: float, ridge: float, rise: float, tile: Color) -> void:
	var columns := ceili(edge * 2.0 / 0.23)
	var courses := ceili((front - ridge) / 0.38)
	for row in courses:
		var t := float(row) / courses
		var t_end := float(row + 1) / courses
		for column in columns:
			var start := -edge + 2.0 * edge * column / columns
			var width := 2.0 * edge / columns
			var shade := float((column * 17 + row * 7) % 9) / 70.0
			for segment in 3:
				var a := float(segment) / 3.0
				var b := float(segment + 1) / 3.0
				var lip_a := sin(a * PI) * 0.067
				var lip_b := sin(b * PI) * 0.067
				_mass.quad(Vector3(start + width * a, y + rise * t + lip_a + 0.028, lerpf(front, ridge, t)),
					Vector3(start + width * b, y + rise * t + lip_b + 0.028, lerpf(front, ridge, t)),
					Vector3(start + width * b, y + rise * t_end + lip_b, lerpf(front, ridge, t_end)),
					Vector3(start + width * a, y + rise * t_end + lip_a, lerpf(front, ridge, t_end)),
					M.TILE, tile.darkened(shade + (1.0 - lip_a / 0.067) * 0.08))


func _parapet(frame: Transform3D, width: float, height: float, depth: float, wall: Color, edge: Color, number: int) -> void:
	var edge_x := width * 0.5
	_mass.box(Vector3(0, height + 0.105, 0.025), Vector3(width + 0.18, 0.23, 0.32), M.PLASTER, wall)
	_mass.box(Vector3(0, height + 0.25, 0.065), Vector3(width + 0.27, 0.085, 0.43), M.STONE, MORTAR)
	for x: float in [-edge_x, edge_x]:
		_mass.box(Vector3(x, height + 0.126, -depth * 0.5), Vector3(0.29, 0.28, depth), M.PLASTER, wall)
	if number % 3 == 0:
		_mass.box(Vector3(width * 0.20, height + 0.53, -depth * 0.56),
			Vector3(2.05, 1.08, 1.65), M.PLASTER, wall.darkened(0.15))
		_mass.box(Vector3(width * 0.20, height + 1.11, -depth * 0.56),
			Vector3(2.24, 0.15, 1.91), M.METAL, edge)
	var mast := frame * Vector3(-width * 0.27, height + 0.12, -depth * 0.59)
	if number % 4 == 2:
		_street.beam(mast, mast + Vector3.UP * 1.62, 0.021, "zinc")
		_street.beam(mast + Vector3(-0.44, 1.49, 0), mast + Vector3(0.49, 1.49, 0), 0.014, "zinc")


# The stairs and two corner businesses have their own artwork or shopfront
# on the uphill wall. Keep the masonry behind those fixtures.
func _has_feature_wall(facade: int, number: int, side: float) -> bool:
	return side > 0.0 and (number == 33 or facade in [Facade.MERCEARIA_DA_BAIA, Facade.CASA_DO_PATAMAR])


func _side_openings(frame: Transform3D, width: float, height: float, depth: float, wall: Color,
		trim: Color, facade: int, commercial: bool, number: int) -> void:
	var downhill_view := signf(frame.basis.x.z)
	var detached := facade in [Facade.VILA_DO_CAIS, Facade.CASA_DA_PERGOLA, Facade.CASA_COM_VARANDA,
		Facade.CASA_DO_PATAMAR, Facade.MERCEARIA_DA_BAIA]
	var colonial := facade in [Facade.AZUL_COLONIAL, Facade.OCRE_COLONIAL, Facade.SOBRADO_DA_ESCADA]
	for side: float in [-1.0, 1.0]:
		if _has_feature_wall(facade, number, side):
			continue
		var local := frame * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(side * (width * 0.5 + 0.012), 0, -depth * 0.5))
		_mass.reorient(local)
		var near := -side * depth * 0.238
		var far := side * depth * 0.245
		var upper := height >= 4.72
		var return_is_visible := side == downhill_view
		var service := (commercial and return_is_visible) or (detached and not return_is_visible and number % 3 == 0)
		var apron := 0.64 if colonial else 0.80
		var footing: int = M.RUBBLE
		var foot_tone := Color("9e9d8b")
		if commercial or (colonial and number % 4 == 0):
			footing = M.GLAZED_TILE
			foot_tone = Color("94a7a0") if commercial else Color("8494a3")
			apron = 0.88
		var lower_sill := 0.90 if detached else 1.03
		var front_window := Rect2(near - 0.72, lower_sill, 1.44, 1.13)
		if not upper and detached:
			front_window = Rect2(near - 0.84, 0.91, 1.68, 1.26)
		var rear_window := Rect2(far - 0.49, 1.35, 0.98, 0.70)
		if service:
			var landing := local * Vector3(near, 0, 0.30)
			var lot := Layout.coordinates(Vector2(landing.x, landing.z))
			var sill := clampf(Layout.position_at(lot.y, lot.x, Ground.surface_lift(lot.y, lot.x)).y - local.origin.y + 0.08, 0.04, 0.37)
			front_window = Rect2(near - 0.56, sill, 1.12, 2.12)
		var holes: Array[Rect2] = [front_window, rear_window]
		if upper:
			var proportion := 0.99 if colonial else 1.20
			var upper_y := height - 2.31
			holes.append(Rect2(near - proportion * 0.5, upper_y, proportion, 1.47))
			holes.append(Rect2(far - 0.55, upper_y + 0.07, 1.10, 1.40))
		_front(depth, height, holes, M.WORN_LIME, wall, 0.0, apron, footing, foot_tone)
		if service:
			_wood_door(front_window, trim)
			_architecture.service_hood(near, front_window.end.y + 0.19, 1.58,
				0.49 if commercial else 0.70, trim, commercial)
			# An exposed flank can fall away from a level shop floor downhill.
			# The threshold has a masonry foundation down into that slope.
			var toe := local * Vector3(near, 0, 0.50)
			var site := Layout.coordinates(Vector2(toe.x, toe.z))
			var ground := Layout.position_at(site.y, site.x, Ground.surface_lift(site.y, site.x)).y - local.origin.y
			var top := front_window.position.y
			var foot := minf(ground - 0.095, top - 0.16)
			_mass.eased_box(Vector3(near, (top + foot) * 0.5 - 0.035, 0.195), Vector3(1.35, top - foot, 0.47),
				0.014, M.RUBBLE, Color("a29f8d"))
			_mass.eased_box(Vector3(near, top - 0.021, 0.22), Vector3(1.40, 0.075, 0.53),
				0.012, M.CUT_STONE, Color("c4b9a0"))
		else:
			_window(front_window, trim, Color("83918c"), 0.0, detached and return_is_visible, false, number % 4)
			if not upper and return_is_visible:
				_architecture.service_hood(near, front_window.end.y + 0.14, 2.22, 0.60, trim, false)
		_architecture.tilted_sash(rear_window, trim, commercial)
		if upper:
			_window(holes[2], trim, Color("86928e"), 0.0, return_is_visible, false, (number + 1) % 4)
			_window(holes[3], trim, Color("768888"), 0.0, false, false, (number + 3) % 4)
			if return_is_visible and (colonial or (detached and number % 2 == 1)):
				_architecture.side_balconette(near, holes[2].position.y - 0.17, holes[2].size.x + 0.35,
					0.45 if detached else 0.29, trim)
		if return_is_visible and (commercial or detached):
			_architecture.service_risers(local, side * depth * 0.421, height, trim, commercial)
		if return_is_visible and (colonial or facade == Facade.BAKERY):
			var cream := wall.lerp(Color("dccdb3"), 0.64)
			var blocks := maxi(1, roundi((height - apron) / 0.36))
			var course := (height - apron) / blocks
			for i in blocks:
				var breadth := 0.36 if i % 2 == 0 else 0.23
				var x := -side * (depth * 0.5 - breadth * 0.5)
				_mass.eased_box(Vector3(x, apron + (i + 0.5) * course, 0.03),
					Vector3(breadth, course - 0.013, 0.105), 0.009, M.WORN_LIME, cream.darkened(0.018 * (i % 3)))
			_mass.eased_box(Vector3(0, height - 0.082, 0.040),
				Vector3(depth + 0.13, 0.15, 0.22), 0.021, M.WORN_LIME, cream)
		if colonial or commercial:
			# The stone cap follows the base and stops cleanly at a delivery door.
			for strip: Vector2 in [Vector2(-depth * 0.5, front_window.position.x), Vector2(front_window.end.x, depth * 0.5)]:
				_mass.box(Vector3((strip.x + strip.y) * 0.5, apron + 0.026, 0.031),
					Vector3(strip.y - strip.x, 0.065, 0.113), M.CUT_STONE, MORTAR)
			if not service:
				_mass.box(Vector3(near, apron + 0.026, 0.031), Vector3(front_window.size.x, 0.065, 0.113), M.CUT_STONE, MORTAR)
		_mass.reorient(frame)


func _stair_mural(frame: Transform3D, width: float, depth: float) -> void:
	var mural := frame * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(width * 0.5 + 0.021, 2.64, -depth * 0.41))
	var finish := StandardMaterial3D.new()
	finish.resource_name = "AzulejosDaEscadaria"
	finish.albedo_texture = preload("res://assets/textures/jabuticabeiras/azulejos-da-figueira.png")
	finish.roughness = 0.58
	finish.metallic_specular = 0.36
	finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_panel("MuralDaEscadaria", mural, Vector3.BACK * 0.059, Vector2(3.69, 2.30), finish)
	_mass.begin(mural)
	_mass.eased_box(Vector3.ZERO, Vector3(3.86, 2.46, 0.105), 0.022, M.RUBBLE, Color("a2a08d"))
	_mass.eased_box(Vector3(0, -1.22, 0.03), Vector3(3.99, 0.104, 0.212), 0.023, M.STONE, MORTAR)
	_mass.eased_box(Vector3(0, 1.232, 0.023), Vector3(3.94, 0.091, 0.19), 0.016, M.STONE, MORTAR)
	_mass.begin(frame)


# Looking downhill, the uphill return of the mercearia is visible before the
# street front. The shallow produce stall turns the display around that corner.
func _corner_grocer(frame: Transform3D, width: float, height: float, depth: float, wall: Color, green: Color) -> void:
	var open := Rect2(-width * 0.326, 0.10, width * 0.652, 2.66)
	var left := Rect2(-width * 0.35, 3.57, 1.55, 1.96)
	var right := Rect2(width * 0.13, 3.57, 1.76, 1.96)
	_front(width, height, [open, left, right], M.WORN_LIME, wall, 0.0, 0.68)
	for door: Rect2 in [left, right]:
		_dressed_opening(door, Color("d9c4a3"))
		_window(door, green, Color("85918c"), 0.0, true, false, 1)
	_architecture.iron_balcony(frame, 0, 3.46, width * 0.84, 1.02, Color("314b45"), false, true)
	_balcony_planting(frame, width * 0.27, 3.46, 0)
	var wall_end := width * 0.50
	_mass.eased_box(Vector3(0, -.08, 0.60), Vector3(width + 0.36, 0.32, 1.91), 0.025, M.SHOP_TILE, Color("c2b096"))
	var stock := _interiors.begin_stock_display()
	_interiors.market(frame, width - 0.32, open, green, stock)
	_shop_canvas(frame, "MERCEARIA DA BAÍA", width * 0.85, 3.20, 1.61, 1.17)
	for x: float in [-wall_end + 0.28, wall_end - 0.28]:
		_mass.eased_box(Vector3(x, 1.43, 0.099), Vector3(0.37, 2.93, 0.35), 0.018, M.WORN_LIME, Color("d5c5a1"))
		_mass.box(Vector3(x, 0.42, 0.21), Vector3(0.45, 0.91, 0.26), M.RUBBLE, STONE)
	_street.tree_clearance.add(frame, AABB(Vector3(-wall_end - 0.3, -.19, 0), Vector3(width + 0.6, 3.58, 1.72)))

	var return_frame := frame * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(wall_end + 0.005, 0.0, -depth * 0.35))
	_mass.begin(return_frame)
	var span := depth * 0.57
	# A lean-to counter sits against the end wall. Corner posts and the rear
	# shelves frame real depth as the player's viewing angle changes.
	_mass.box(Vector3(0, 0.12, 0.63), Vector3(span + 0.35, 0.44, 1.48), M.RUBBLE, Color("998d77"))
	_mass.eased_box(Vector3(0, 0.35, 0.65), Vector3(span + 0.46, 0.075, 1.55), 0.012, M.CUT_STONE, Color("dbd0ad"))
	_mass.box(Vector3(0, 1.58, 0.048), Vector3(span, 2.47, 0.091), M.PAINTED_JOINERY, green.darkened(0.30))
	_interiors.produce_stall(span, return_frame, stock)
	_interiors.finish_stock_display(stock)
	for end: float in [-1.0, 1.0]:
		_mass.box(Vector3(end * span * 0.50, 0.70, 0.60), Vector3(0.13, 0.83, 1.12), M.WOOD, Color("956f4c"))
		_mass.box(Vector3(end * span * 0.50, 1.37, 1.16), Vector3(0.12, 2.28, 0.12), M.PAINTED_JOINERY, green)
	var return_yaw := return_frame.basis.get_euler().y
	_street.add_collision(return_frame * Vector3(0, 0.48, 0.62), Vector3(span + 0.34, 1.14, 1.44), return_yaw)
	_shop_canvas(return_frame, "HORTIFRÚTI", span + 0.40, 2.95, 1.51)
	_louvered_return_window(return_frame, 0.38, 4.47, 2.38, green)
	_architecture.citrus_mural(Vector3(depth * 0.408, 2.70, 0.019))
	var wreath := Vector3(-span * 0.44, 3.79, 0.18)
	_mass.eased_box(wreath, Vector3(0.86, 0.27, 0.39), 0.020, M.CERAMIC, Color("96765b"))
	_street.add_instance("primavera_varanda", "folha_bananeira", return_frame * (wreath + Vector3.UP * 0.14),
		Vector3(1.04, 1.26, 0.91), return_frame.basis.get_euler().y)
	_street.climber(return_frame, PackedVector3Array([wreath + Vector3(-0.20, 0.12, 0.14),
		wreath + Vector3(-0.46, -0.19, 0.10), wreath + Vector3(-0.49, -0.54, 0.10)]))
	_mass.begin(frame)
	_street.tree_clearance.add(return_frame, AABB(Vector3(-span * 0.5 - 0.23, -0.25, 0.0), Vector3(span + 0.46, 3.73, 1.69)))


# Bows between the arms and stitched scallops change the canvas silhouette.
# The signed fascia has depth and the valance casts its own narrow shadow.
func _shop_canvas(frame: Transform3D, title: String, width: float, high: float, depth: float, board_z := 0.084) -> void:
	var green := Color("405d4d")
	var gold := Color("e0c28f")
	var face_y := high - 0.52
	_mass.eased_box(Vector3(0, high + 0.14, board_z), Vector3(width + 0.14, 0.49, 0.18),
		0.025, M.PAINTED_JOINERY, green.darkened(0.35))
	_mass.box(Vector3(0, high + 0.382, board_z + 0.096), Vector3(width + 0.22, 0.054, 0.15), M.PAINTED_JOINERY, gold)
	_street.lettering(title, frame * Vector3(0, high + 0.145, board_z + 0.103), frame.basis.get_euler().y,
		0.0093 if title.length() < 11 else 0.010, Color("f2ddb3"), true)
	var bays := ceili(width / 0.37)
	var pitch := width / bays
	for i in bays:
		var x := -width * 0.5 + i * pitch
		var dye := green.lightened(0.047 * (i % 2))
		var across := Vector3.RIGHT * pitch
		var near := Vector3(x, face_y, depth)
		var fold := Vector3(x, high - 0.30, depth * 0.53)
		var back := Vector3(x, high - 0.07, 0.10)
		_mass.quad(near, near + across, fold + across, fold, M.PLASTER, dye)
		_mass.quad(fold, fold + across, back + across, back, M.PLASTER, dye)
		var bottom := near - Vector3.UP * 0.115
		_mass.quad(bottom, bottom + across, near + across, near, M.PLASTER, dye.darkened(0.035))
		var tip := bottom + across * 0.5 - Vector3.UP * 0.075
		_mass.triangle(bottom, tip, bottom + across, M.PLASTER, dye.darkened(0.055))
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * (width * 0.5 - 0.08), high - 1.16, 0.09)
		_street.beam(frame * foot, frame * Vector3(foot.x, face_y, depth - 0.07), 0.023, "dark_iron")


# Louvered casements with a tiled apron project from the end wall, which the
# chase camera sees side-on. The awning window shadows its own threshold.
func _louvered_return_window(frame: Transform3D, x: float, y: float, span: float, trim: Color) -> void:
	var at := Vector3(x, y, 0.095)
	_mass.eased_box(at, Vector3(span + 0.29, 1.53, 0.27), 0.031, M.WORN_LIME, Color("d9c5a0"))
	_mass.picture(at + Vector3.BACK * 0.145, Vector2(span, 1.28), M.ROOM, 2)
	for i in 5:
		_mass.box(at + Vector3(span * (i / 4.0 - 0.5), 0, 0.20), Vector3(0.058, 1.33, 0.091), M.WOOD, trim)
	for side: float in [-1.0, 1.0]:
		_mass.box(at + Vector3(side * (span * 0.50 + 0.22), 0.0, 0.12), Vector3(0.36, 1.30, 0.13), M.WOOD, trim.darkened(0.40))
		for i in 8:
			var toe := at + Vector3(side * (span * 0.50 + 0.22) - 0.16, -0.52 + i * 0.14, 0.21)
			_mass.quad(toe, toe + Vector3.RIGHT * 0.32, toe + Vector3(0.32, 0.10, -0.059),
				toe + Vector3(0.0, 0.10, -0.059), M.PAINTED_JOINERY, trim)
	_mass.eased_box(at + Vector3(0, -0.73, 0.12), Vector3(span+0.44, 0.12, 0.55), 0.021, M.CUT_STONE, Color("dfceb3"))
	var pot := at + Vector3(-span * 0.19, -0.59, 0.24)
	_mass.eased_box(pot, Vector3(0.95, 0.27, 0.44), 0.020, M.CERAMIC, Color("a67959"))
	_street.understory(frame * (pot + Vector3.UP * 0.135), 0.77, 1.24, true)


func _stepped_cottage(frame: Transform3D, width: float, height: float, depth: float, wall: Color, green: Color) -> void:
	var cream := Color("ddd1ac")
	var landing_x := -width * 0.23
	var door := Rect2(landing_x - 0.52, 0.07, 1.04, 2.24)
	var sash := Rect2(0.09, 0.74, 2.20, 1.30)
	_front(width, height, [door, sash], M.WORN_LIME, wall)
	_dressed_opening(door, cream)
	_wood_door(door, green)
	_window(sash, green, Color("74817b"), 0.0, true, false, 2)
	_mass.box(Vector3(0, -0.88, -depth * 0.5), Vector3(width, 1.74, depth), M.RUBBLE, STONE)
	_mass.eased_box(Vector3(0, -0.12, 0.55), Vector3(width + 0.17, 0.28, 1.43), 0.025, M.CUT_STONE, cream)
	_architecture.fieldstone_wall(Vector3(width * 0.17, -1.61, 1.00), width * 0.54, 1.62, 149)
	var foot_z := 3.24
	var foot := frame * Vector3(landing_x, 0.0, foot_z)
	var coords := Layout.coordinates(Vector2(foot.x, foot.z))
	var ground := Layout.position_at(coords.y, coords.x, Ground.surface_lift(coords.y, coords.x)).y - frame.origin.y
	var steps := clampi(ceili((0.05 - ground) / 0.17), 4, 11)
	var tread := (foot_z - 1.08) / steps
	var rise := (0.05 - ground) / steps
	for i in steps:
		var z := foot_z - (i + 0.5) * tread
		var top := ground + (i + 1) * rise
		_mass.box(Vector3(landing_x, (ground + top) * 0.50 - 0.03, z),
			Vector3(1.53, top - ground + 0.06, tread + 0.012), M.RUBBLE, STONE)
		_mass.eased_box(Vector3(landing_x, top, z + 0.02), Vector3(1.58, 0.055, tread + 0.083), 0.009, M.CUT_STONE, cream)
		if i in [0, steps / 2, steps - 1]:
			_street.beam(frame * Vector3(landing_x - 0.68, top, z), frame * Vector3(landing_x - 0.68, top + 0.86, z), 0.022, "steel_gate")
	for rail: float in [0.51, 0.87]:
		_street.beam(frame * Vector3(landing_x - 0.68, ground + rise + rail, foot_z - tread * 0.5),
			frame * Vector3(landing_x - 0.68, 0.05 + rail, 1.08 + tread * 0.5), 0.024, "steel_gate")
	# Short tiled veranda above the stair, with visible timber beneath the laps.
	var half := width * 0.44
	_tile_courses(half, 2.57, 1.64, -0.17, 0.58, Color("b27b54"))
	_architecture.tile_eaves(half, 1.64, 2.57, Color("b27b54"))
	_mass.box(Vector3(0, 2.48, 1.53), Vector3(half * 2.03, 0.19, 0.14), M.WOOD, Color("8a6849"))
	for x: float in [-half + 0.13, half - 0.13]:
		_mass.box(Vector3(x, 1.23, 1.42), Vector3(0.18, 2.46, 0.19), M.PAINTED_JOINERY, green)
		_street.beam(frame * Vector3(x, 1.96, 1.42), frame * Vector3(x - signf(x) * 0.47, 2.46, 1.42), 0.047, "wood")
	_street.climber(frame, PackedVector3Array([Vector3(half - 0.13, -0.1, 1.48), Vector3(half, 1.1, 1.45),
		Vector3(half - 0.1, 2.03, 1.47), Vector3(half - 0.5, 2.53, 1.49), Vector3(half - 1.46, 2.51, 1.50)]))
	_timber_gate(frame, 3.17)
	_street.tree_clearance.add(frame, AABB(Vector3(-half, -.25, 0), Vector3(half * 2.0, 3.43, 1.84)))
	var return_frame := frame * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(width * 0.5, 0.0, -depth * 0.37))
	_mass.begin(return_frame)
	_louvered_return_window(return_frame, -0.16, 1.63, 1.86, green)
	_mass.begin(frame)
