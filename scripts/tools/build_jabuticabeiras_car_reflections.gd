extends SceneTree

# Bake the view from car height along the driving route. The player shaders blend
# adjacent panoramas without rendering a second scene while driving.
const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const OUTPUT := "res://assets/textures/hatch_1000/reflexos-da-rua.jpg"
const IRRADIANCE := "res://assets/textures/hatch_1000/luz-da-cabine.png"
const STATIONS := [13.0, 37.0, 61.0, 85.0, 109.0, 133.0, 157.0, 181.0]
const ATLAS_COLUMNS := 2
const ATLAS_ROWS := 4
const FACE_SIZE := 512
const WIDTH := 1536
const HEIGHT := WIDTH / 2

func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("A rendered window is required to bake the car reflections.")
		quit(1)
		return
	# Only load the offline scenery. The car and the HUD never enter the probe.
	var scene: PackedScene = load("res://scenes/city/jabuticabeiras/drive_jabuticabeiras.tscn")
	var state := scene.get_state()
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i.ONE * FACE_SIZE
	root.add_child(viewport)
	for index in state.get_node_count():
		var label := state.get_node_name(index)
		if label == &"Street":
			viewport.add_child(state.get_node_instance(index).instantiate())
		elif label == &"WorldEnvironment" or label == &"Sun":
			var node: Node = ClassDB.instantiate(state.get_node_type(index))
			node.name = label
			for property in state.get_node_property_count(index):
				node.set(state.get_node_property_name(index, property), state.get_node_property_value(index, property))
			viewport.add_child(node)
	var sun := viewport.get_node("Sun") as DirectionalLight3D
	sun.look_at(-Layout.SUN_DIRECTION, Vector3.UP)
	var env: Environment = viewport.get_node("WorldEnvironment").environment
	env.sky.sky_material.set_shader_parameter("sun_direction", Layout.SUN_DIRECTION.normalized())
	var eye := Camera3D.new()
	eye.fov = 90.0
	eye.far = 350.0
	viewport.add_child(eye)
	var atlas := Image.create_empty(WIDTH * ATLAS_COLUMNS, HEIGHT * ATLAS_ROWS, false, Image.FORMAT_RGB8)
	var panorama := Image.create_empty(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)
	for station in STATIONS.size():
		eye.position = Layout.position_at(STATIONS[station], 0.0, 1.2)
		await capture_panorama(viewport, eye, panorama, 0)
		atlas.blit_rect(panorama, Rect2i(0, 0, WIDTH, HEIGHT),
			Vector2i(station % ATLAS_COLUMNS * WIDTH, station / ATLAS_COLUMNS * HEIGHT))
	var result := atlas.save_jpg(ProjectSettings.globalize_path(OUTPUT), 0.93)
	if result == OK:
		result = bake_irradiance(atlas)
	if result != OK:
		push_error(error_string(result))
	viewport.queue_free()
	await process_frame
	quit(int(result != OK))

# Six square views share the same orientation for all vehicle reflection bakes.
static func capture_panorama(viewport: SubViewport, eye: Camera3D, atlas: Image, top: int) -> void:
	var width := atlas.get_width()
	var height := width / 2
	var face_size := viewport.size.x
	var directions := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	var faces: Array[Image] = []
	var axes: Array[Basis] = []
	for forward: Vector3 in directions:
		eye.look_at(eye.position + forward, Vector3.BACK if absf(forward.y) > 0.5 else Vector3.UP)
		axes.append(eye.basis.transposed())
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		faces.append(viewport.get_texture().get_image())
	for y in height:
		var latitude := PI * (0.5 - (y + 0.5) / height)
		for x in width:
			var longitude := TAU * ((x + 0.5) / width - 0.5)
			var ray := Vector3(sin(longitude) * cos(latitude), sin(latitude), -cos(longitude) * cos(latitude))
			var axis := ray.abs().max_axis_index()
			var face := axis * 2 + int(ray[axis] < 0)
			var local := axes[face] * ray
			var u := clampi(int((0.5 - 0.5 * local.x / local.z) * face_size), 0, face_size - 1)
			var v := clampi(int((0.5 + 0.5 * local.y / local.z) * face_size), 0, face_size - 1)
			atlas.set_pixel(x, top + y, faces[face].get_pixel(u, v))


# Diffuse trim receives light from the whole visible hemisphere, unlike the
# narrow lacquer reflection. Integrate the capture in linear light offline.
static func bake_irradiance(atlas: Image) -> Error:
	const COLUMNS := 32
	const ROWS := 16
	const SAMPLES := 384
	var field := Image.create_empty(COLUMNS * ATLAS_COLUMNS, ROWS * ATLAS_ROWS, false, Image.FORMAT_RGB8)
	var rays := PackedVector3Array()
	var uv := PackedVector2Array()
	for i in SAMPLES:
		var y := (i + 0.5) * 2.0 / SAMPLES - 1.0
		var longitude := fposmod(i * 2.39996323, TAU) - PI
		var radius := sqrt(1.0 - y * y)
		rays.append(Vector3(sin(longitude) * radius, y, -cos(longitude) * radius))
		uv.append(Vector2(longitude / TAU + 0.5, 0.5 - asin(y) / PI))
	for station in STATIONS.size():
		var radiance := PackedVector3Array()
		var cell := Vector2i(station % ATLAS_COLUMNS, station / ATLAS_COLUMNS)
		for coord in uv:
			var color := atlas.get_pixel((cell.x + coord.x) * WIDTH, (cell.y + coord.y) * HEIGHT).srgb_to_linear()
			radiance.append(Vector3(color.r, color.g, color.b))
		for row in ROWS:
			var latitude := PI * (0.5 - (row + 0.5) / ROWS)
			for column in COLUMNS:
				var longitude := TAU * ((column + 0.5) / COLUMNS - 0.5)
				var normal := Vector3(sin(longitude) * cos(latitude), sin(latitude), -cos(longitude) * cos(latitude))
				var accumulated := Vector3.ZERO
				var total := 0.0
				for i in SAMPLES:
					var weight := maxf(0.0, normal.dot(rays[i]))
					accumulated += radiance[i] * weight
					total += weight
				var light := accumulated / total
				field.set_pixel(cell.x * COLUMNS + column, cell.y * ROWS + row, Color(light.x, light.y, light.z).linear_to_srgb())
	return field.save_png(ProjectSettings.globalize_path(IRRADIANCE))
