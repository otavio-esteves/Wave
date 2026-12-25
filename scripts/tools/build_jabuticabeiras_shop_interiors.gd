extends RefCounted

const Masonry = preload("res://scripts/tools/build_jabuticabeiras_masonry.gd")
const M = Masonry.Finish
const MarketStock = preload("res://scripts/tools/build_jabuticabeiras_market_stock.gd")
const IVORY := Color("e1d7bd")
const STEEL := Color("576162")
const RUBBER := Color("313938")
const TIMBER := Color("a27d55")
const IRON := Color("37464a")
const PAPER := Color("dacba2")

var _street
var _mass: Masonry


func _init(street, masonry: Masonry) -> void:
	_street = street
	_mass = masonry


func bakery(frame: Transform3D, opening: Rect2, green: Color) -> void:
	var center := opening.get_center().x
	var cabinet_width := opening.size.x * 0.87
	var cabinet := Vector3(center, 1.52, -2.41)
	_mass.box(cabinet - Vector3.BACK * 0.20, Vector3(cabinet_width, 1.61, 0.065), M.WOOD, TIMBER.darkened(0.27), 0.60)
	for x: float in [center - cabinet_width * 0.48, center, center + cabinet_width * 0.48]:
		_mass.eased_box(Vector3(x, cabinet.y, cabinet.z), Vector3(0.058, 1.59, 0.43), 0.008, M.WOOD, TIMBER, 0.74)
	for row in 4:
		var y := 0.83 + row * 0.43
		var lip := Vector3(center, y, -2.23)
		_mass.box(lip, Vector3(cabinet_width, 0.065, 0.42), M.WOOD, TIMBER, 0.84)
		_mass.box(lip + Vector3(0, -0.040, 0.214), Vector3(cabinet_width, 0.038, 0.031), M.METAL, Color("a8874e"))
		_mass.box(lip + Vector3(0, -0.049, 0.147), Vector3(cabinet_width * 0.92, 0.016, 0.020), M.LIGHT, Color("d6a676"))
		for item in 10:
			var x := center + ((item + 0.5) / 10.0 - 0.5) * cabinet_width * 0.91
			var at := Vector3(x, y + 0.103, -2.16 - (item % 2) * 0.081)
			if row < 3:
				var longer := (row + item) % 4 == 0
				var size := Vector3(0.236 if longer else 0.161 + (item % 3) * 0.017, 0.092 + row * 0.008, 0.108)
				at.y = y + 0.0325 + size.y * 0.385
				_street.add_instance("bread_roll", "baked_bread", frame * at, size,
					frame.basis.get_euler().y + sin(float(item + row * 3)) * 0.49, false)
			elif item % 3 != 1:
				_mass.eased_box(at, Vector3(0.14, 0.22, 0.123), 0.012, M.WOOD,
					PAPER.lerp(Color("bb8754"), 0.17 * (item % 4)), 0.78)
				_mass.box(at + Vector3(0, -0.008, 0.065), Vector3(0.11, 0.056, 0.011), M.METAL, green)
	var counter := Vector3(opening.end.x - 0.51, 1.31, -1.51)
	_mass.eased_box(counter, Vector3(0.91, 0.37, 0.52), 0.044, M.METAL, Color("9e9c8d"))
	_mass.eased_box(counter + Vector3(0, -0.081, 0.247), Vector3(0.87, 0.19, 0.12), 0.026, M.METAL, IRON)
	for x: float in [-0.24, 0.23]:
		var brew := counter + Vector3(x, -0.15, 0.318)
		_round(brew, 0.082, 0.052, 0.050, M.METAL, Color("b4b09b"))
		_mass.box(brew + Vector3(0, -0.015, 0.095), Vector3(0.054, 0.031, 0.143), M.METAL, IRON)
	for x: float in [-0.28, 0.0, 0.27]:
		var cup := counter + Vector3(x, 0.205, -0.036)
		_round(cup, 0.061, 0.048, 0.087, M.SHOP_TILE, IVORY)
		_round(cup + Vector3.UP * 0.043, 0.038, 0.039, 0.005, M.METAL, TIMBER.darkened(0.46))
	_street.add_lamp(frame * Vector3(center, 2.44, -1.47), 2.8, 0.88, 0.10)


func workshop(frame: Transform3D, bay: Rect2, steel: Color) -> void:
	var center := bay.get_center().x
	var width := bay.size.x
	for x: float in [bay.position.x + 0.10, bay.end.x - 0.10]:
		_mass.box(Vector3(x, 0.82, -2.31), Vector3(0.065, 1.46, 4.32), M.SHOP_TILE, Color("b1b0a0"), 0.72)
		_mass.box(Vector3(x, 1.55, -2.31), Vector3(0.076, 0.146, 4.32), M.WORN_LIME, Color("72908b"))
	_mass.box(Vector3(center, 0.82, -4.39), Vector3(width - 0.23, 1.46, 0.05), M.SHOP_TILE, Color("a9aca0"), 0.79)
	_mass.box(Vector3(center, 1.55, -4.37), Vector3(width - 0.23, 0.144, 0.059), M.WORN_LIME, Color("719185"))
	for depth: float in [-0.66, -2.10, -3.54]:
		_mass.box(Vector3(center, 2.837, depth), Vector3(width - 0.09, 0.15, 0.145), M.METAL, steel.darkened(0.19), 0.69)
	for x: float in [center - width * 0.30, center + width * 0.30]:
		for depth: float in [-0.72, -2.16, -3.62]:
			var channel := Vector3(x, 2.764, depth - 0.43)
			_mass.box(channel, Vector3(0.128, 0.054, 0.96), M.METAL, Color("a5a597"))
			_mass.box(channel - Vector3.UP * 0.038, Vector3(0.069, 0.029, 0.88), M.LIGHT, Color("dfd9be"))
	for depth: float in [-0.42, -3.76]:
		var trench := Vector3(center, 0.104, depth)
		_mass.box(trench, Vector3(width * 0.65, 0.014, 0.139), M.METAL, RUBBER)
		for index in 18:
			var x := center + (index - 8.5) * width * 0.034
			_mass.box(Vector3(x, 0.117, depth), Vector3(0.022, 0.017, 0.119), M.METAL, STEEL)
	for x: float in [center - width * 0.255, center + width * 0.255]:
		_mass.box(Vector3(x, 0.102, -2.36), Vector3(0.053, 0.012, 2.34), M.METAL, Color("b99853"), 0.87)
	_compressor(Vector3(bay.position.x + 0.61, 0.14, -2.38), frame)
	_shelving(Vector3(bay.end.x - 0.68, 0.14, -3.94))
	var car_frame := frame * Transform3D(Basis(Vector3.UP, PI), Vector3(center, 0.54, -1.85))
	_street.add_transformed_instance("service_car", "service_car", car_frame)
	_street.add_parked_collision(car_frame, _street.meshes["service_car"].get_aabb())
	var door := Vector3(bay.position.x + 1.04, 1.32, -4.41)
	_mass.eased_box(door, Vector3(1.16, 2.37, 0.114), 0.027, M.METAL, steel.darkened(0.28))
	_mass.eased_box(door + Vector3.BACK * 0.068, Vector3(0.99, 2.26, 0.048), 0.013, M.FASCIA, Color("576a60"))
	_mass.box(door + Vector3(0.005, 0.62, 0.100), Vector3(0.68, 0.29, 0.016), M.GLASS, Color("858c79"), 0.58)
	_mass.box(door + Vector3(0.33, -0.185, 0.127), Vector3(0.08, 0.044, 0.108), M.METAL, Color("b39b72"))


func market(frame: Transform3D, width: float, opening: Rect2, joinery: Color, stock: MarketStock = null) -> void:
	var goods := stock if stock != null else MarketStock.new()
	var rear := -3.84
	var floor := Color("b5a187")
	_mass.box(Vector3(0, 0.015, -1.55), Vector3(width - 0.16, 0.17, 4.68), M.SHOP_TILE, floor)
	_mass.box(Vector3(0, 1.49, rear), Vector3(width - 0.18, 2.98, 0.16), M.WORN_LIME, Color("9c9b7c"), 0.75)
	_mass.box(Vector3(0, 2.86, -1.83), Vector3(width - 0.17, 0.16, 3.84), M.WOOD, Color("9b8f72"), 0.63)
	for side: float in [-1.0, 1.0]:
		var x := side * (opening.size.x * 0.5 - 0.074)
		_mass.box(Vector3(x, 1.43, -1.86), Vector3(0.16, 2.92, 3.88), M.WORN_LIME, Color("a8ab89"), 0.79)
		_mass.box(Vector3(x - side * 0.087, 0.77, -1.84), Vector3(0.037, 1.29, 3.80),
			M.SHOP_TILE, Color("afae96"), 0.73)
	for x: float in [-1.5, 0.0, 1.5]:
		for depth: float in [-0.90, -2.83]:
			var light := Vector3(x, 2.71, depth)
			_mass.box(light, Vector3(0.68, 0.082, 0.134), M.METAL, IRON)
			_mass.box(light - Vector3.UP * 0.049, Vector3(0.59, 0.044, 0.089), M.LIGHT, Color("e5d3aa"))
	for x: float in [-1.35, 0.0, 1.35]:
		_shelving(Vector3(x, 0.13, rear + 0.34))
	_street.add_lamp(frame * Vector3(-1.37, 2.61, -1.41), 3.25, 0.79, 0.12)
	_street.add_lamp(frame * Vector3(1.23, 2.62, -2.28), 3.11, 1.0, 0.12)
	for side: float in [-1.0, 1.0]:
		var table := Vector3(side * opening.size.x * 0.30, 0.12, 0.67 if side < 0.0 else 1.04)
		_produce_table(table, opening.size.x * 0.32, int(side > 0.0), joinery, frame, goods)
		_slatted_crate(table + Vector3(side * 0.34, 0.032, -0.50), 0.55, Color("6d6450"))
		_slatted_crate(table + Vector3(side * 0.30, 0.24, -0.58), 0.52, Color("75827a"))
	if stock == null:
		goods.install(_street.scene_root)


func hardware(frame: Transform3D, opening: Rect2, trim: Color) -> void:
	var center := opening.get_center()
	var width := opening.size.x
	_mass.box(Vector3(center.x, center.y, -1.22), Vector3(width, opening.size.y, 0.077),
		M.WORN_LIME, Color("ac9a73"), 0.67)
	for x: float in [opening.position.x - 0.02, opening.end.x + 0.02]:
		_mass.box(Vector3(x, center.y, -0.72), Vector3(0.14, opening.size.y, 1.20), M.BRICK, Color("867554"), 0.70)
	for y: float in [opening.position.y, opening.end.y]:
		_mass.box(Vector3(center.x, y, -0.73), Vector3(width + 0.14, 0.064, 1.27), M.WOOD, trim, 0.67)
	for shelf in 3:
		var y := 0.79 + shelf * 0.45
		_mass.box(Vector3(center.x, y, -0.91), Vector3(width - 0.17, 0.05, 0.46), M.WOOD, TIMBER)
		_mass.box(Vector3(center.x, y + 0.008, -0.665), Vector3(width - 0.17, 0.047, 0.045), M.METAL, trim)
		for item in 10:
			var x := opening.position.x + (item + 0.65) * width / 10.2
			var ink: Color = [Color("9e9060"), Color("b5aa8c"), Color("708c84"), Color("a8795d")][(item + shelf) % 4]
			var at := Vector3(x, y + 0.14, -0.77)
			if (item + shelf) % 3 == 0:
				_round(at, 0.115, 0.120, 0.233, M.METAL, ink)
				_round(at + Vector3.UP * 0.123, 0.129, 0.127, 0.029, M.METAL, Color("b6aea0"))
			else:
				_mass.eased_box(at, Vector3(0.25, 0.21, 0.21), 0.014, M.FASCIA, ink)
				_mass.box(at + Vector3(0, 0.017, 0.112), Vector3(0.173, 0.086, 0.018), M.FASCIA, PAPER)
	_mass.box(Vector3(center.x, 2.44, -0.55), Vector3(width * 0.82, 0.047, 0.081), M.LIGHT, Color("dfc893"))
	_street.add_lamp(frame * Vector3(center.x, 2.37, -0.43), 2.24, 0.92, 0.12)


func _shelving(base: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		_mass.box(base + Vector3(side * 0.55, 0.97, 0.224), Vector3(0.041, 1.95, 0.043), M.METAL, IRON)
		_mass.box(base + Vector3(side * 0.55, 0.97, -0.224), Vector3(0.041, 1.95, 0.043), M.METAL, IRON)
	for shelf in 4:
		var position := base + Vector3.UP * (0.22 + shelf * 0.46)
		_mass.box(position, Vector3(1.13, 0.062, 0.44), M.WOOD, TIMBER)
		_mass.box(position + Vector3(0, -0.021, 0.225), Vector3(1.15, 0.062, 0.043), M.METAL, IRON)
		for item in 5:
			var at := position + Vector3((item - 2.0) * 0.196, 0.136, 0.098 - (item % 2) * 0.056)
			var ink := [Color("a28256"), Color("94714d"), Color("6d847c"), Color("8c7c65")][(item + shelf) % 4] as Color
			_mass.eased_box(at, Vector3(0.141 + (item % 2) * 0.023, 0.185, 0.158), 0.009, M.FASCIA, ink, 0.87)
			_mass.box(at + Vector3(0, -0.023, 0.084), Vector3(0.109, 0.066, 0.012), M.FASCIA, PAPER)


func _compressor(base: Vector3, frame: Transform3D) -> void:
	var tank := base + Vector3(0, 0.32, -0.017)
	var metal := Color("926039")
	var yaw := frame.basis.get_euler().y
	var hub := tank + Vector3(0.0, 1.03, -0.39)
	_street.add_instance("compressor_tank", "baked_compressor", frame * tank, Vector3(0.44, 0.44, 1.14), yaw, false)
	for depth: float in [-0.31, 0.30]:
		_mass.box(tank + Vector3(0.0, -0.22, depth), Vector3(0.37, 0.27, 0.15), M.METAL, IRON)
	_mass.eased_box(tank + Vector3(0, 0.32, 0.14), Vector3(0.32, 0.26, 0.41), 0.036, M.METAL, metal)
	for rib in 6:
		_mass.box(tank + Vector3(0.123, 0.31, (rib - 2.5) * 0.040 + 0.12),
			Vector3(0.19, 0.272, 0.014), M.METAL, IRON)
	_round(tank + Vector3(0.09, 0.28, -0.29), 0.054, 0.041, 0.21, M.METAL, STEEL)
	_mass.eased_box(hub - Vector3.BACK * 0.09, Vector3(0.27, 0.28, 0.12), 0.025, M.METAL, IRON)
	_street.beam(frame * (hub - Vector3(0.0, 0.24, 0.0)), frame * (tank + Vector3(0.0, 0.46, -0.30)),
		0.014, "dark_iron")
	for segment in 14:
		var a := TAU * segment / 14.0
		var b := TAU * (segment + 1.0) / 14.0
		_street.beam(frame * (hub + Vector3(cos(a), sin(a), 0) * 0.21),
			frame * (hub + Vector3(cos(b), sin(b), 0) * 0.21), 0.016, "grate")


func _produce_table(base: Vector3, width: float, style: int, color: Color, frame: Transform3D, stock: MarketStock) -> void:
	var counter := base + Vector3.UP * 0.72
	_mass.eased_box(counter, Vector3(width, 0.092, 0.79), 0.024, M.FASCIA, TIMBER)
	_mass.box(counter - Vector3(0, 0.147, -0.30), Vector3(width - 0.10, 0.21, 0.135), M.FASCIA, color)
	for side: float in [-1.0, 1.0]:
		for depth: float in [-0.29, 0.29]:
			_mass.box(base + Vector3(side * width * 0.42, 0.349, depth), Vector3(0.075, 0.698, 0.082),
				M.PAINTED_JOINERY, color)
	for index in 3:
		var x := (index - 1) * width * 0.31
		var crate := counter + Vector3(x, 0.049, 0.012)
		var contents := [MarketStock.Kind.ORANGE, MarketStock.Kind.TOMATO, MarketStock.Kind.POTATO] if style == 0 else [
			MarketStock.Kind.BANANA, MarketStock.Kind.ORANGE, MarketStock.Kind.TOMATO]
		_stocked_crate(stock, frame, crate, width * 0.30, contents[index], style * 791 + index * 151 + 37)


func _slatted_crate(base: Vector3, width: float, color: Color) -> void:
	_mass.box(base + Vector3.UP * 0.029, Vector3(width, 0.056, 0.56), M.WOOD, color.darkened(0.24))
	for side: float in [-1.0, 1.0]:
		for row in 2:
			var y := 0.062 + row * 0.084
			var shade := color.lightened(row * 0.13)
			_mass.box(base + Vector3(0, y, side * 0.269), Vector3(width, 0.064, 0.025), M.WOOD, shade)
			_mass.box(base + Vector3(side * (width - 0.026) * 0.5, y, 0), Vector3(0.027, 0.065, 0.53), M.WOOD, shade)
		for depth: float in [-0.25, 0.25]:
			var corner := base + Vector3(side * (width * 0.5 - 0.036), 0.105, depth)
			_mass.box(corner, Vector3(0.065, 0.21, 0.055), M.WOOD, color.darkened(0.17))
		# Small dark nail heads bind the thin fruit-box slats to the corner posts.
		for row in 2:
			for side_x: float in [-1.0, 1.0]:
				var tack := base + Vector3(side_x * (width * 0.5 - 0.037), 0.067 + row * 0.084, side * 0.283)
				_mass.box(tack, Vector3(0.011, 0.010, 0.003), M.METAL, Color("504c40"), 0.78)


func _round(center: Vector3, top_radius: float, lower_radius: float, height: float,
		finish: M, color: Color) -> void:
	var high := center + Vector3.UP * height * 0.5
	var low := center - Vector3.UP * height * 0.5
	for index in 10:
		var a := Vector3(cos(TAU * index / 10.0), 0.0, sin(TAU * index / 10.0))
		var b := Vector3(cos(TAU * (index + 1) / 10.0), 0.0, sin(TAU * (index + 1) / 10.0))
		_mass.quad(low + a * lower_radius, high + a * top_radius, high + b * top_radius,
			low + b * lower_radius, finish, color)
		_mass.triangle(high, high + b * top_radius, high + a * top_radius, finish, color.lightened(0.055))


# Slatted produce stand on the uphill return of the corner grocery.
func produce_stall(span: float, frame: Transform3D, stock: MarketStock) -> void:
	var timber := Color("8f7256")
	_mass.box(Vector3(0, 0.70, 0.57), Vector3(span - 0.13, 0.56, 0.76), M.WOOD, timber.darkened(0.22))
	var cell := (span - 0.32) / 4.0
	for i in 4:
		var x := (i - 1.5) * cell
		var contents := [MarketStock.Kind.TOMATO, MarketStock.Kind.POTATO, MarketStock.Kind.BANANA, MarketStock.Kind.ORANGE]
		_stocked_crate(stock, frame, Vector3(x, 1.01, 0.84), cell - 0.035, contents[i], 6271 + 931 * i)
	var bays := 3
	var bay_width := (span - 0.25) / bays
	for y: float in MarketStock.SHELF_HEIGHTS:
		_mass.box(Vector3(0, y, 0.36), Vector3(span - 0.17, 0.052, 0.55), M.WOOD, timber)
	stock.pantry(frame, span)
	for i in bays + 1:
		_mass.box(Vector3((i - 1.5) * bay_width, 2.02, 0.43), Vector3(0.042, 0.99, 0.16), M.WOOD, timber.darkened(0.15))


func begin_stock_display() -> MarketStock:
	return MarketStock.new()


func finish_stock_display(stock: MarketStock) -> void:
	stock.install(_street.scene_root)


func _stocked_crate(stock: MarketStock, frame: Transform3D, base: Vector3, width: float, kind: MarketStock.Kind, seed_value: int) -> void:
	_slatted_crate(base, width, TIMBER)
	var z_near := 0.247
	var z_far := -0.25
	var y_near := 0.18
	var y_far := 0.51
	for side: float in [-1.0, 1.0]:
		var near := base + Vector3(side * width * 0.47, y_near - 0.055, z_near)
		var far := base + Vector3(side * width * 0.47, y_far - 0.036, z_far)
		# The back stands higher than the retaining lip; the wedge is visible
		# between the wooden slats when viewed along the street.
		var side_x := Vector3.RIGHT * side * 0.032
		_mass.quad(near, far, far + Vector3.UP * 0.075, near + Vector3.UP * 0.075, M.WOOD, TIMBER)
		_mass.quad(near + Vector3.UP * 0.075, far + Vector3.UP * 0.075,
			far + Vector3.UP * 0.075 + side_x, near + Vector3.UP * 0.075 + side_x, M.WOOD, TIMBER)
	_mass.box(base + Vector3(0, y_far * 0.5, z_far - 0.014), Vector3(width, y_far, 0.041), M.WOOD, TIMBER.darkened(0.11))
	var across := Vector3.RIGHT * width * 0.94
	var depth := Vector3(0.0, 0.285, -0.49)
	var start := base + Vector3(-width * 0.47, 0.105, 0.245)
	var shades := [Color("927750"), Color("8c6945"), Color("a77d50"), Color("8c704c"), Color("9c7d52")]
	for slat in 5:
		var edge := start + depth * (slat / 5.0)
		var end := edge + depth * 0.193
		var tint: Color = shades[(slat + seed_value) % shades.size()]
		_mass.quad(edge, edge + across, end + across, end, M.WOOD, tint, 0.70)
		_mass.quad(edge - Vector3.UP * 0.015, edge + across - Vector3.UP * 0.015, edge + across, edge, M.WOOD, tint.darkened(0.27))
	stock.heap(frame, base, width, kind, seed_value)
