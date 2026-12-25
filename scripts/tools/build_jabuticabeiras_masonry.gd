extends RefCounted

# All opaque construction within a sector shares one atlas and draw.
# UV2.x selects the finish and UV2.y carries the occlusion at the joint.
enum Finish {
	PLASTER, BRICK, STONE, TILE, WOOD, CERAMIC, METAL, GLASS, LIGHT, CURTAIN_GLASS, SHUTTER, FASCIA,
	RUBBLE, WORN_LIME, PAINTED_JOINERY, AGED_TILE, SHOP_TILE, SHOP_CONCRETE, PRODUCE, ROOM, PAINTED_SIGN,
	CUT_STONE, CANVAS, GLAZED_TILE,
}

const SHADER = preload("res://assets/shaders/jabuticabeiras/masonry.gdshader")
const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const CLOUDS = preload("res://assets/textures/jabuticabeiras/ceu-velado-da-serra.png")
const TEXTURES := "res://assets/textures/neighborhood/"
const TILE = preload("res://assets/textures/jabuticabeiras/ladrilho-hidraulico.png")
const WALL = preload("res://assets/textures/jabuticabeiras/reboco-mineral.png")
const BRICK = preload("res://assets/textures/jabuticabeiras/tijolo-aparente.png")
const ROOF = preload("res://assets/textures/jabuticabeiras/telha-colonial.png")
const SHOP_FINISHES = preload("res://assets/textures/jabuticabeiras/materiais-do-comercio.png")
const FRONTAGE_REFLECTION = preload("res://assets/textures/jabuticabeiras/sobrados.png")
const CONSTRUCTION = preload("res://assets/textures/jabuticabeiras/materiais-da-encosta.png")
const TEXTURE_SIZE := 384
const PADDING := 12
const SECTOR_LENGTH := 26.0
const REPEATS := [0.64, 0.76, 0.68, 0.51, 0.86, 1.25, 1.1, 1.0, 1.0, 0.64, 0.91, 0.82,
	0.60, 0.55, 0.73, 0.60, 2.63, 0.76, 4.5, 1.0, 1.0, 1.65, 1.0, 5.75]

var _surface: SurfaceTool
var _frame := Transform3D.IDENTITY
var _sectors: Dictionary[Vector2i, SurfaceTool] = {}
var _material := ShaderMaterial.new()
var _contact_faces := PackedVector3Array()
var _contact_frame := Transform3D.IDENTITY
var _capture_front := false
var _contact_depth := 0.0
var _solid_boxes: Array[AABB] = []
var _grain_axis := Vector3.ZERO
var _grain_phase := Vector2.ZERO


func _init() -> void:
	_material.resource_name = "AlvenariaDasJabuticabeiras"
	_material.shader = SHADER
	_material.set_shader_parameter("atlas_tile", Vector2(TEXTURE_SIZE, PADDING))
	_material.set_shader_parameter("street_sky", CLOUDS)
	_material.set_shader_parameter("sun_direction", Layout.SUN_DIRECTION.normalized())
	_material.set_shader_parameter("shop_finishes", SHOP_FINISHES)
	_material.set_shader_parameter("rooms", preload("res://assets/textures/jabuticabeiras/comodos-da-serra.png"))
	_material.set_shader_parameter("signs", preload("res://assets/textures/jabuticabeiras/letreiros-pintados.png"))
	_material.set_shader_parameter("opposite_frontage", FRONTAGE_REFLECTION)
	_material.set_shader_parameter("construction_surfaces", CONSTRUCTION)
	var construction_normal := CONSTRUCTION.get_image()
	if construction_normal.is_compressed():
		construction_normal.decompress()
	construction_normal.clear_mipmaps()
	construction_normal.bump_map_to_normal_map(1.28)
	construction_normal.generate_mipmaps(true)
	_material.set_shader_parameter("construction_normal", ImageTexture.create_from_image(construction_normal))
	_material.set_shader_parameter("finishes", _atlas_of([
		WALL, BRICK,
		preload("res://assets/textures/jabuticabeiras/basalto-assentado.png"),
		ROOF, preload("res://assets/textures/jabuticabeiras/madeira-serrada.jpg"), TILE,
	]))
	_material.set_shader_parameter("relief", _atlas_of([
		WALL, BRICK,
		load(TEXTURES + "limestone-normal.res"), ROOF,
		preload("res://assets/textures/jabuticabeiras/madeira-serrada-normal.jpg"), load(TEXTURES + "limestone-normal.res"),
	], {0: 1.44, 1: 2.25, 3: 1.90}))
	_material.set_shader_parameter("weathering", _weather_map())
	_material.set_shader_parameter("has_weathering", true)


# Work on a rotated return or a projecting bay without moving it into a
# different street-side draw batch.
func reorient(frame: Transform3D) -> void:
	_frame = frame
	_solid_boxes.clear()


func begin(frame: Transform3D) -> void:
	reorient(frame)
	var side := -1 if frame.basis.z.x > 0.0 else 1
	var key := Vector2i(side, floori(frame.origin.z / SECTOR_LENGTH))
	if not _sectors.has(key):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(_material)
		_sectors[key] = surface
	_surface = _sectors[key]


# Only the reachable frontage is needed for precise car contacts. The deeper
# body of the lot has a box, including its side walls and rear boundary.
func start_front_collision(back: float) -> void:
	_contact_frame = _frame
	_contact_depth = back
	_capture_front = true
	_contact_faces.clear()


func finish_front_collision(parent: StaticBody3D) -> void:
	_capture_front = false
	if _contact_faces.is_empty():
		return
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(_contact_faces)
	var instance := CollisionShape3D.new()
	instance.shape = shape
	instance.transform = _contact_frame
	parent.add_child(instance)
	_contact_faces.clear()


func picture(center: Vector3, size: Vector2, finish: Finish, cell: int) -> void:
	var half := size * 0.5
	for uv: Vector2 in [Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0), Vector2(1, 0)]:
		var offset := Vector3((2.0 * uv.x - 1.0) * half.x, (1.0 - 2.0 * uv.y) * half.y, 0.0)
		_surface.set_uv(uv)
		_surface.set_uv2(Vector2(finish, 1.0))
		_surface.set_color(Color(1, 1, 1, cell / 3.0))
		_surface.set_normal(_frame.basis.z)
		_surface.add_vertex(_frame * (center + offset))


func box(center: Vector3, size: Vector3, finish: Finish, color: Color, occlusion := 1.0,
		openings: Array[Rect2] = []) -> void:
	if finish == Finish.WOOD:
		_grain_axis = Vector3.ZERO
		_grain_axis[size.max_axis_index()] = 1.0
		_grain_phase = Vector2(fposmod(center.y * 1.84 + center.z * 1.15, 1.0), fposmod(center.x * 0.21 + center.y * 2.61, 1.0))
	var low := center - size * 0.5
	var high := center + size * 0.5
	var a := Vector3(low.x, low.y, high.z)
	var b := Vector3(high.x, low.y, high.z)
	var c := Vector3(high.x, high.y, high.z)
	var d := Vector3(low.x, high.y, high.z)
	var e := Vector3(low.x, low.y, low.z)
	var f := Vector3(high.x, low.y, low.z)
	var g := Vector3(high.x, high.y, low.z)
	var h := Vector3(low.x, high.y, low.z)
	if finish == Finish.WORN_LIME and not openings.is_empty():
		_plaster_below_sills(a, c, color, occlusion, openings)
	else:
		quad(a, b, c, d, finish, color, occlusion)
	quad(f, e, h, g, finish, color, occlusion)
	quad(b, f, g, c, finish, color, occlusion)
	quad(e, a, d, h, finish, color, occlusion)
	quad(d, c, g, h, finish, color, occlusion)
	quad(e, f, b, a, finish, color, occlusion * 0.75)
	_grain_axis = Vector3.ZERO
	_grain_phase = Vector2.ZERO
	# Only record solid, previously emitted boxes in the same local frame.
	# The inset protects faces that share a plane or form a visible seam.
	if size[size.min_axis_index()] > 0.002:
		_solid_boxes.append(AABB(low, size).grow(-0.001))


func _plaster_below_sills(a: Vector3, c: Vector3, color: Color, occlusion: float, openings: Array[Rect2]) -> void:
	# Add vertices only underneath sills. The same plaster receives the wash
	# in its shader so it stays continuous across wall panels and door reveals.
	var xs := PackedFloat32Array([a.x, c.x])
	var ys := PackedFloat32Array([a.y, c.y])
	var tracks: Array[Rect2] = []
	var wall := Rect2(a.x, a.y, c.x - a.x, c.y - a.y)
	for opening in openings:
		if opening.position.y < 0.56:
			continue
		var drop := clampf(opening.size.x * 0.41, 0.42, 0.95)
		for x: float in [opening.position.x, opening.end.x]:
			var strip := Rect2(x - 0.12, opening.position.y - drop, 0.24, drop)
			if wall.intersects(strip):
				tracks.append(strip)
				for cut in [strip.position.x, strip.get_center().x, strip.end.x]:
					if cut > a.x and cut < c.x and not xs.has(cut):
						xs.append(cut)
				for cut in [strip.position.y, strip.end.y]:
					if cut > a.y and cut < c.y and not ys.has(cut):
						ys.append(cut)
	xs.sort()
	ys.sort()
	for column in xs.size() - 1:
		for row in ys.size() - 1:
			var p := Vector3(xs[column], ys[row], a.z)
			var q := Vector3(xs[column + 1], ys[row], a.z)
			var r := Vector3(xs[column + 1], ys[row + 1], a.z)
			var s := Vector3(xs[column], ys[row + 1], a.z)
			_face([p, r, q, p, s, r], Vector3.RIGHT, Vector3.UP, Finish.WORN_LIME, color, occlusion, tracks)


func eased_box(center: Vector3, size: Vector3, radius: float, finish: Finish, color: Color, occlusion := 1.0) -> void:
	var corners := [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]
	var half := size * 0.5
	var back := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var face := PackedVector3Array()
	for corner: Vector2 in corners:
		var outer := corner * Vector2(half.x, half.y)
		var inner := outer - corner * radius
		back.append(center + Vector3(outer.x, outer.y, -half.z))
		shoulder.append(center + Vector3(outer.x, outer.y, half.z - radius))
		face.append(center + Vector3(inner.x, inner.y, half.z))
	for edge in 4:
		var next := (edge + 1) % 4
		quad(back[edge], back[next], shoulder[next], shoulder[edge], finish, color, occlusion)
		quad(shoulder[edge], shoulder[next], face[next], face[edge], finish, color, occlusion)
	quad(face[0], face[1], face[2], face[3], finish, color, occlusion)
	quad(back[1], back[0], back[3], back[2], finish, color, occlusion)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, finish: Finish, color: Color, occlusion := 1.0) -> void:
	_face([a, c, b, a, d, c], (b - a).normalized(), d - a, finish, color, occlusion)


func triangle(a: Vector3, b: Vector3, c: Vector3, finish: Finish, color: Color, occlusion := 1.0) -> void:
	_face([a, c, b], (b - a).normalized(), c - a, finish, color, occlusion)


func _face(points: Array[Vector3], along: Vector3, rise: Vector3, finish: Finish, color: Color, occlusion: float,
		sill_tracks: Array[Rect2] = []) -> void:
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	for solid in _solid_boxes:
		if solid.encloses(bounds):
			return
	var normal := along.cross(rise).normalized()
	if normal.is_zero_approx():
		return
	if _capture_front and _frame == _contact_frame and bounds.position.y < 2.1 and bounds.end.z >= _contact_depth:
		_contact_faces.append_array(PackedVector3Array(points))
	var up := normal.cross(along)
	var repeats: float = REPEATS[finish]
	var grain := along
	var cross_grain := up
	if finish == Finish.WOOD and not _grain_axis.is_zero_approx():
		var projected := _grain_axis.slide(normal)
		if projected.length_squared() > 0.50:
			grain = projected.normalized()
			cross_grain = normal.cross(grain)
	for point: Vector3 in points:
		var uv := Vector2(point.dot(along), -point.dot(up)) * repeats
		if finish == Finish.WOOD:
			uv = Vector2(point.dot(grain) * 1.13, -point.dot(cross_grain) * 3.67) + _grain_phase
		var foundation := lerpf(0.78, 1.0, smoothstep(0.0, 1.05, point.y))
		var runoff := 0.0
		for track in sill_tracks:
			if point.y >= track.position.y and point.y <= track.end.y:
				var across := 1.0 - absf(point.x - track.get_center().x) / (track.size.x * 0.5)
				runoff = maxf(runoff, across * (point.y - track.position.y) / track.size.y)
		_surface.set_uv(uv)
		_surface.set_uv2(Vector2(float(finish) + runoff * 0.375, occlusion * foundation))
		_surface.set_color(Color(color.r, color.g, color.b, clampf((point.y + 0.4) / 8.0, 0.0, 1.0)))
		_surface.set_normal(_frame.basis * normal)
		_surface.add_vertex(_frame * point)


func finish(parent: Node3D) -> void:
	for key in _sectors:
		var sector := _sectors[key]
		sector.generate_tangents()
		sector.index()
		var node := MeshInstance3D.new()
		node.name = "Alvenaria_%d_%d" % [key.x + 1, -key.y]
		node.mesh = sector.commit()
		parent.add_child(node)


func _atlas_of(textures: Array[Texture2D], bump_strengths: Dictionary[int, float] = {}) -> ImageTexture:
	var stride := TEXTURE_SIZE + PADDING * 2
	var atlas := Image.create_empty(stride * 3, stride * 2, false, Image.FORMAT_RGBA8)
	var starts := [TEXTURE_SIZE - PADDING, 0, 0]
	var offsets := [0, PADDING, TEXTURE_SIZE + PADDING]
	var lengths := [PADDING, TEXTURE_SIZE, PADDING]
	for index in textures.size():
		var image := textures[index].get_image()
		if image.is_compressed():
			image.decompress()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(TEXTURE_SIZE, TEXTURE_SIZE, Image.INTERPOLATE_LANCZOS)
		if bump_strengths.has(index):
			image.bump_map_to_normal_map(bump_strengths[index])
			image.convert(Image.FORMAT_RGBA8)
		var cell := Vector2i((index % 3) * stride, (index / 3) * stride)
		for row in 3:
			for column in 3:
				var part := Rect2i(starts[column], starts[row], lengths[column], lengths[row])
				atlas.blit_rect(image, part, cell + Vector2i(offsets[column], offsets[row]))
	atlas.generate_mipmaps()
	return ImageTexture.create_from_image(atlas)


func _weather_map() -> ImageTexture:
	const RESOLUTION := 384
	var drips := FastNoiseLite.new()
	drips.seed = 12631
	drips.frequency = 1.0
	drips.fractal_octaves = 3
	var deposits := FastNoiseLite.new()
	deposits.seed = 51308
	deposits.frequency = 1.0
	deposits.fractal_octaves = 4
	var channels := PackedByteArray()
	channels.resize(RESOLUTION * RESOLUTION * 4)
	for row in RESOLUTION:
		for column in RESOLUTION:
			var uv := Vector2(column, row) / RESOLUTION
			var rain := _weather_sample(drips, uv, Vector2(36.0, 2.0))
			var broad := _weather_sample(deposits, uv, Vector2(7.0, 8.0))
			var pigment := _weather_sample(deposits, uv + Vector2(0.31, 0.14), Vector2(24.0, 21.0))
			var patina := _weather_sample(drips, uv + Vector2(0.12, 0.41), Vector2(70.0, 59.0))
			var byte := (row * RESOLUTION + column) * 4
			channels[byte] = roundi(smoothstep(-0.03, 0.43, rain + broad * 0.31) * 255.0)
			channels[byte + 1] = roundi(smoothstep(-0.12, 0.52, broad + pigment * 0.49) * 255.0)
			channels[byte + 2] = roundi(smoothstep(0.016, 0.44, pigment * 0.53 + broad * 0.57) * 255.0)
			channels[byte + 3] = roundi(smoothstep(0.22, 0.52, patina + broad * 0.23) * 255.0)
	var image := Image.create_from_data(RESOLUTION, RESOLUTION, false, Image.FORMAT_RGBA8, channels)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _weather_sample(noise: FastNoiseLite, uv: Vector2, frequency: Vector2) -> float:
	var sample := uv.posmodv(Vector2.ONE)
	var point := sample * frequency
	var first := lerpf(noise.get_noise_2dv(point), noise.get_noise_2dv(point - Vector2(frequency.x, 0.0)), sample.x)
	var last := lerpf(noise.get_noise_2dv(point - Vector2(0.0, frequency.y)), noise.get_noise_2dv(point - frequency), sample.x)
	return lerpf(first, last, sample.y)
