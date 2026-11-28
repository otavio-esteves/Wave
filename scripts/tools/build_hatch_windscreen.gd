extends SceneTree

# Photograph the actual dash from above. The windscreen shader projects this
# small image along the reflection ray; no extra rendering occurs while driving.
const ReflectionBake = preload("res://scripts/tools/build_jabuticabeiras_car_reflections.gd")
const Occlusion = preload("res://scripts/tools/bake_hatch_cabin_occlusion.gd")
const CABIN_PANORAMA := "res://assets/textures/hatch_1000/reflexo-interior.png"
const OUTPUT := "res://assets/textures/hatch_1000/reflexo-painel.png"


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("A rendered viewport is required to capture the dashboard.")
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(512, 256)
	viewport.world_3d = World3D.new()
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_2X
	root.add_child(viewport)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d8dcde")
	env.ambient_light_energy = 0.8
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	viewport.world_3d.environment = env
	var body := load("res://assets/models/hatch_1000/body_street.res") as ArrayMesh
	var interior := ArrayMesh.new()
	for i in body.get_surface_count():
		var mat := body.surface_get_material(i)
		if mat.resource_name in ["Hatch1000_dashpad", "Hatch1000_cabin_abs", "Hatch1000_controls", "Hatch1000_grip", "Hatch1000_control_ink", "Hatch1000_vent_vanes"]:
			_add_trim(interior, body, i)
	var model := MeshInstance3D.new()
	model.mesh = interior
	viewport.add_child(model)
	var sun := DirectionalLight3D.new()
	viewport.add_child(sun)
	sun.rotation_degrees = Vector3(-56, -34, 0)
	sun.light_energy = 1.1
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 1.52
	camera.near = 0.014
	camera.far = 0.50
	camera.position = Vector3(0, 0.69, -0.30)
	camera.look_at(camera.position + Vector3.DOWN, Vector3.FORWARD)
	camera.current = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 4:
		await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	var error := picture.save_png(ProjectSettings.globalize_path(OUTPUT))
	if error == OK:
		# Include the seats, lining, wheel and door cards in the window reflections.
		# Transparent openings carry zero coverage into the panorama.
		var lining := ArrayMesh.new()
		for i in body.get_surface_count():
			var mat := body.surface_get_material(i)
			if mat.resource_name.trim_prefix("Hatch1000_") in Occlusion.TRIM:
				_add_trim(lining, body, i)
		model.mesh = lining
		var wheel := MeshInstance3D.new()
		wheel.mesh = load("res://assets/models/hatch_1000/steering.tres")
		wheel.position = Vector3(-0.34, 0.502, -0.196)
		viewport.add_child(wheel)
		viewport.size = Vector2i(256, 256)
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.position = Vector3(0.0, 0.63, 0.25)
		camera.fov = 90
		camera.far = 2.25
		var panorama := Image.create_empty(1024, 512, false, Image.FORMAT_RGBA8)
		await ReflectionBake.capture_panorama(viewport, camera, panorama, 0)
		error = panorama.save_png(ProjectSettings.globalize_path(CABIN_PANORAMA))
	viewport.queue_free()
	await process_frame
	quit(int(error != OK))


static func _add_trim(target: ArrayMesh, body: ArrayMesh, i: int) -> void:
	var arrays := body.surface_get_arrays(i)
	# These captures use studio lighting and StandardMaterial3D. The live
	# cabin shader owns the packed indirect transfer in the custom channel.
	arrays[Mesh.ARRAY_CUSTOM0] = null
	target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	target.surface_set_material(target.get_surface_count() - 1, body.surface_get_material(i))
