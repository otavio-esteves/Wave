extends RefCounted

const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const BOUNDS := Rect2(-6.35, 0.0, 12.70, Layout.LENGTH)
const SIZE := Vector2i(224, 2400)

# Station, crossfall offset, length and width. The main lane drains into the
# crown gutters while the two turning areas retain larger shallow pools.
const POOLS := [
	Vector4(4.65, -2.45, 3.9, 1.12), Vector4(9.38, 3.76, 2.7, 0.98),
	Vector4(16.55, 2.88, 4.9, 0.68), Vector4(18.6, -2.83, 2.55, 0.77),
	Vector4(25.75, -1.62, 2.52, 0.61), Vector4(27.8, -3.10, 4.87, 0.41),
	Vector4(35.18, 2.92, 5.4, 0.49), Vector4(44.55, -2.74, 3.2, 0.68),
	Vector4(49.6, 2.83, 2.25, 0.39), Vector4(53.0, 3.14, 5.8, 0.34),
	Vector4(60.05, 0.18, 2.08, 0.61), Vector4(67.42, -2.94, 3.9, 0.64),
	Vector4(73.5, 2.80, 2.85, 0.57), Vector4(82.78, 2.89, 4.46, 0.52),
	Vector4(93.97, 2.70, 3.10, 0.66), Vector4(97.43, -2.91, 4.51, 0.43),
	Vector4(107.4, 0.32, 3.24, 0.74), Vector4(115.21, -2.93, 5.40, 0.44),
	Vector4(121.67, 2.68, 2.10, 0.59), Vector4(133.7, 2.87, 3.8, 0.46),
	Vector4(141.67, -3.65, 3.7, 0.92), Vector4(146.8, 4.24, 3.35, 0.92),
	Vector4(178.2, -2.48, 3.91, 1.55), Vector4(182.2, 3.10, 3.26, 0.97),
	Vector4(23.9, 1.06, 2.71, 1.19), Vector4(41.9, -0.99, 3.24, 0.97),
	Vector4(57.1, 1.24, 2.81, 0.69), Vector4(91.8, -1.08, 3.02, 0.94),
	Vector4(135.8, 0.64, 2.65, 0.86),
]
const REPAIRS := [
	Rect2(-3.16, 12.5, 0.56, 11.0), Rect2(1.83, 24.7, 1.26, 2.9),
	Rect2(-1.27, 14.0, 1.85, 5.6), Rect2(0.68, 29.0, 0.67, 9.8),
	Rect2(-1.59, 42.0, 2.65, 1.19), Rect2(-2.24, 47.1, 0.51, 18.68),
	Rect2(0.19, 76.22, 2.82, 5.23), Rect2(-2.96, 94.82, 1.29, 3.26),
	Rect2(-0.66, 91.08, 2.14, 1.9), Rect2(1.91, 102.2, 1.13, 6.5),
	Rect2(1.82, 106.14, 0.51, 14.03), Rect2(-0.67, 123.29, 2.85, 1.11),
	Rect2(-3.11, 135.8, 1.28, 4.90), Rect2(1.47, 148.08, 2.68, 1.52), Rect2(-2.9, 167.3, 1.1, 4.2),
]

var _coarse := FastNoiseLite.new()
var _fine := FastNoiseLite.new()


func bake() -> ImageTexture:
	_coarse.seed = 96305
	_coarse.frequency = 0.68
	_coarse.fractal_octaves = 4
	_fine.seed = 739155
	_fine.frequency = 2.48
	_fine.fractal_octaves = 2
	var data := PackedByteArray()
	data.resize(SIZE.x * SIZE.y * 4)
	for row in SIZE.y:
		var station := (row + 0.5) / SIZE.y * Layout.LENGTH
		var width := Layout.half_width(station)
		var active_pools: Array[Vector4] = []
		var active_repairs: Array[Rect2] = []
		for pool: Vector4 in POOLS:
			if absf(station - pool.x) < pool.z + 0.8:
				active_pools.append(pool)
		for patch: Rect2 in REPAIRS:
			if station >= patch.position.y - 0.80 and station <= patch.end.y + 0.80:
				active_repairs.append(patch)
		var gutter_width := 0.32 + 0.09 * sin(station * 1.21) + 0.06 * cos(station * 2.69)
		for column in SIZE.x:
			var across := BOUNDS.position.x + (column + 0.5) / SIZE.x * BOUNDS.size.x
			var coarse := _coarse.get_noise_2d(across * 1.53, station * 0.44)
			var fine := _fine.get_noise_2d(across * 1.72, station)
			var curb := maxf(width - absf(across), 0.0)
			var gutter := (1.0 - smoothstep(0.085, gutter_width + 0.10, curb)) * (0.45 + coarse * 0.45)
			var wheel := _wheel_track(across - sin(station * 0.092) * 0.18, station)
			var water := 0.13 + 0.28 * coarse + 0.057 * fine + gutter * 0.45 - wheel * 0.10
			for site in active_pools:
				var meander := 0.11 * sin(station * 1.7 + site.x) + 0.086 * coarse
				var ellipse := Vector2((across - site.y - meander) / site.w, (station - site.x) / site.z)
				var edge := ellipse.length() + coarse * 0.31 + fine * 0.22
				var pool := 1.0 - smoothstep(0.42, 1.0, edge)
				water = maxf(water, pool * 0.86 + water * 0.23)
			var resurfaced := 0.0
			var tar := 0.0
			for patch in active_repairs:
				var local := Vector2(across, station) - patch.get_center()
				local.x += 0.09 * sin(station * 2.2 + patch.position.x * 3.2) + fine * 0.10
				local.y += local.x * sin(patch.position.y) * 0.34
				var edge := local.abs() - patch.size * 0.5 + Vector2.ONE * 0.12
				var distance := edge.max(Vector2.ZERO).length() + minf(maxf(edge.x, edge.y), 0.0) - 0.12
				resurfaced = maxf(resurfaced, (1.0 - smoothstep(-0.06, 0.055, distance)) * (0.83 + coarse * 0.14))
				tar = maxf(tar, (1.0 - smoothstep(0.011, 0.055, absf(distance))) * (0.51 + fine * 0.40))
			var separation := fposmod(station - across * 0.82 + coarse * 1.72, 21.6) - 3.89
			var fault := smoothstep(-0.06, 0.34, coarse + fine * 0.30)
			var crack := (1.0 - smoothstep(0.010, 0.044, absf(separation))) * fault
			var fissure := separation + sin(across * 2.1 + station * 0.17) * 0.17
			crack = maxf(crack, (1.0 - smoothstep(0.008, 0.038, absf(fissure))) * fault * 0.46)
			var dirt := gutter * (0.79 - 0.38 * fine) + wheel * 0.22 + 0.24 * smoothstep(0.0, 0.42, coarse)
			var i := (row * SIZE.x + column) * 4
			data[i] = _byte(water)
			data[i + 1] = _byte(resurfaced)
			data[i + 2] = _byte(maxf(tar, crack))
			data[i + 3] = _byte(dirt)
	var image := Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8, data)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _wheel_track(across: float, station: float) -> float:
	var center := 1.67 * signf(across)
	var tire := absf(absf(across - center) - 0.82)
	var track := 1.0 - smoothstep(0.07, 0.40 + 0.05 * cos(station * 0.32), tire)
	return track * smoothstep(6.0, 17.0, station) * (1.0 - smoothstep(Layout.LENGTH - 15.0, Layout.LENGTH - 2.0, station))


func _byte(value: float) -> int:
	return roundi(clampf(value, 0.0, 1.0) * 255.0)


static func relief_for(source: Texture2D, strength: float, width_limit := 1024) -> ImageTexture:
	var image := source.get_image()
	if image.is_compressed():
		image.decompress()
	image.clear_mipmaps()
	if image.get_width() > width_limit:
		var height := roundi(float(image.get_height()) * width_limit / image.get_width())
		image.resize(width_limit, height, Image.INTERPOLATE_LANCZOS)
	image.bump_map_to_normal_map(strength)
	image.generate_mipmaps(true)
	return ImageTexture.create_from_image(image)


# Two courses of the Portuguese pavement motif. Bake the cut edges and the
# shallow relief together so both disappear into the same mip level at a distance.
static func mosaic_stones() -> ImageTexture:
	const COLUMNS := 20
	const ROWS := 40
	const PIXELS := 24
	const WIDTH := COLUMNS * PIXELS
	const HEIGHT := ROWS * PIXELS
	var random := RandomNumberGenerator.new()
	random.seed = 903127
	var stones := PackedVector3Array()
	var offsets := PackedFloat32Array()
	for row in ROWS:
		var stagger := (row % 2) * 0.43 + random.randf_range(-0.14, 0.14)
		offsets.append(stagger)
		for column in COLUMNS:
			var across := fposmod(column + 0.5 - stagger, COLUMNS) * 1.92 / COLUMNS
			var along := (row + 0.5) * 3.76 / ROWS
			var diamond := absf(across - 1.02) + absf(fposmod(along, 1.88) - 0.94) * 0.67
			var basalt := absf(diamond - 0.44) < 0.060 or absf(across - 0.36) < 0.047 or absf(across - 1.69) < 0.046
			var mineral := random.randf_range(0.04, 0.19) if basalt else random.randf_range(0.73, 0.97)
			stones.append(Vector3(mineral, random.randf_range(0.15, 0.27), random.randf_range(-0.09, 0.09)))
	var relief := PackedByteArray()
	var shade := PackedByteArray()
	relief.resize(WIDTH * HEIGHT)
	shade.resize(WIDTH * HEIGHT)
	for y in HEIGHT:
		var v := (y + 0.5) / HEIGHT
		for x in WIDTH:
			var u := (x + 0.5) / WIDTH
			var py := v * ROWS + 0.10 * sin(TAU * (u * 3.0 + v * 2.0)) + 0.045 * sin(TAU * (u * 9.0 - v * 3.0))
			var row := posmod(floori(py), ROWS)
			var px := u * COLUMNS + offsets[row] + 0.15 * sin(TAU * (v * 9.0 + u)) + 0.06 * sin(TAU * (u * 5.0 + v * 3.0))
			var stone := stones[row * COLUMNS + posmod(floori(px), COLUMNS)]
			var local := Vector2(fposmod(px, 1.0) - 0.5, fposmod(py, 1.0) - 0.5)
			var corner := local.abs()
			var edge := minf(0.5 - maxf(corner.x, corner.y), (0.98 - stone.y * 0.5 - corner.x - corner.y) * 0.707)
			var crown := smoothstep(0.029, 0.128, edge)
			var seated := smoothstep(0.020, 0.063, edge)
			var index := y * WIDTH + x
			relief[index] = roundi((0.12 + crown * (0.40 + stone.y + stone.z * local.x)) * 255.0)
			shade[index] = roundi(lerpf(0.32, stone.x, seated) * 255.0)
	var height := Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_L8, relief)
	height.bump_map_to_normal_map(1.65)
	var normals := height.get_data()
	var stride := normals.size() / (WIDTH * HEIGHT)
	var data := PackedByteArray()
	data.resize(WIDTH * HEIGHT * 3)
	for index in shade.size():
		data[index * 3] = shade[index]
		data[index * 3 + 1] = normals[index * stride]
		data[index * 3 + 2] = normals[index * stride + 1]
	var texture := Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_RGB8, data)
	texture.generate_mipmaps()
	return ImageTexture.create_from_image(texture)
