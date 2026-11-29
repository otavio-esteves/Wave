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
		var planting := _frame * Vector3(x * 1.21, 0.13, -0.12)
		_street.planter(planting, 1.38, yaw + x * 0.72)
		_street.xanadu(planting + Vector3.UP * 0.59, 1.16, yaw)
	for blade in 24:
		var x := -1.94 + blade * 0.165
		_masonry.eased_box(Vector3(x, 1.65, -0.78), Vector3(0.076, 1.56, 0.127), 0.014,
			M.PAINTED_JOINERY, iron.lightened((blade % 4) * 0.034))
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
