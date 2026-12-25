extends SceneTree

const ReflectionBake = preload("res://scripts/tools/build_jabuticabeiras_car_reflections.gd")
const YARD = preload("res://scenes/garage/gol_yard.tscn")
const OUTPUT := "res://assets/textures/hatch_1000/reflexo-do-patio.jpg"


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("A rendered viewport is required to capture the yard.")
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.world_3d = World3D.new()
	viewport.size = Vector2i(768, 768)
	viewport.msaa_3d = Viewport.MSAA_2X
	root.add_child(viewport)
	var yard := YARD.instantiate()
	viewport.add_child(yard)
	var probe: ReflectionProbe = yard.get_node("YardReflection")
	probe.visible = false
	var eye := Camera3D.new()
	eye.fov = 90.0
	eye.far = probe.max_distance
	viewport.add_child(eye)
	eye.position = probe.to_global(probe.origin_offset)
	var panorama := Image.create_empty(2048, 1024, false, Image.FORMAT_RGB8)
	await ReflectionBake.capture_panorama(viewport, eye, panorama, 0)
	var result := panorama.save_jpg(ProjectSettings.globalize_path(OUTPUT), 0.94)
	if result != OK:
		push_error(error_string(result))
	viewport.queue_free()
	await process_frame
	quit(int(result != OK))
