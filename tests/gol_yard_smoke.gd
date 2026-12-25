extends SceneTree

const FixtureInput = preload("fixture_input.gd")

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed := load("res://scenes/garage/drive_gol.tscn") as PackedScene
	var yard := packed.instantiate()
	root.add_child(yard)
	current_scene = yard
	FixtureInput.isolate()
	var car: PlayerCar = yard.get_node("PlayerCar")
	await _frames(30)
	var start := car.global_transform
	_check(car.is_on_floor(), "the Gol settles on the yard at its starting position")
	var slab: BoxShape3D = yard.get_node("Ground/Collision").shape
	var asphalt: PlaneMesh = yard.get_node("Ground/Asphalt").mesh
	var footprint := Vector2(slab.size.x, slab.size.z)
	_check(footprint == Vector2(48.0, 64.0) and asphalt.size == footprint,
			"the asphalt and its collision both cover the 48 by 64 metre yard")
	_check_finish(car)
	_check_graphics(yard, car)
	var camera := root.get_camera_3d()
	if camera != null:
		var eye := car.to_local(camera.global_position)
		var angle := rad_to_deg(atan2(-eye.x, eye.z))
		_check(angle > 20.0 and angle < 65.0 and eye.y > 1.0,
				"the opening view is above the driver's side rear quarter")
		_check(camera.is_position_in_frustum(car.to_global(Vector3.FORWARD * 1.8))
				and camera.is_position_in_frustum(car.to_global(Vector3.BACK * 1.8)),
				"the front and rear of the Gol fit in the opening view")
	else:
		_check(false, "the yard has an active camera")

	Input.action_press("accelerate")
	await _frames(90)
	Input.action_release("accelerate")
	var travel := (car.global_position - start.origin).dot(-start.basis.z)
	_check(car.is_on_floor() and travel > 1.0 and car.get_speed_kmh() > 5.0,
			"the throttle moves the Gol forward across the yard")
	Input.action_press("reset_car")
	await _frames(2)
	Input.action_release("reset_car")
	await _frames(30)
	_check(car.global_position.distance_to(start.origin) < 0.15 and car.get_speed_kmh() < 0.5,
			"reset returns the Gol to rest at its departure point")
	await preload("fixture_audio.gd").drain(self)
	yard.queue_free()
	await process_frame
	print("Gol yard: %d failures" % _failures)
	quit(1 if _failures else 0)


func _check_finish(car: PlayerCar) -> void:
	var shell: MeshInstance3D = car.get_node("Visuals/Body")
	var probe := car.finish_probe
	_check(probe != null and car.finish_panorama != null, "the yard supplies its own reflection panorama")
	if probe == null or car.finish_panorama == null:
		return
	_check(bool(probe.reflection_mask & shell.layers) and not bool(probe.cull_mask & shell.layers),
			"the yard probe lights the Gol and excludes it from the capture")
	var checked := 0
	for index in shell.mesh.get_surface_count():
		var surface := shell.mesh.surface_get_material(index).resource_name
		if surface not in ["Hatch1000_paint", "Hatch1000_glass"]:
			continue
		var finish := shell.get_active_material(index) as ShaderMaterial
		_check(finish.get_shader_parameter("use_environment_finish") and
				finish.get_shader_parameter("sky_panorama") == car.finish_panorama and
				finish.get_shader_parameter("capture_origin") == probe.to_global(probe.origin_offset) and
				finish.get_shader_parameter("capture_half_size") == probe.size * 0.5,
				"%s reflects the yard from the authored capture position" % surface)
		if surface == "Hatch1000_paint":
			var enamel: Color = finish.get_shader_parameter("enamel_color")
			_check(enamel.r > 2.0 * maxf(enamel.g, enamel.b), "the body uses red enamel under the yard lighting")
		checked += 1
	_check(checked == 2, "the Gol has paint and exterior glazing")


func _check_graphics(yard: Node, car: PlayerCar) -> void:
	var settings := root.get_node("WaveSettings")
	var detail: bool = settings.graphics.material_detail
	var fill: DirectionalLight3D = yard.get_node("OpenSkyFill")
	var shell: MeshInstance3D = car.get_node("Visuals/Body")
	_check(not fill.shadow_enabled and fill.light_cull_mask == shell.layers,
			"the sky fill lights the car without casting a second shadow")
	settings.set_graphics("material_detail", false)
	_check(car.finish_probe != null and not car.finish_probe.visible and car.finish_panorama != null,
			"low detail keeps the baked yard available with the live probe disabled")
	settings.set_graphics("material_detail", detail)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _check(ok: bool, message: String) -> void:
	if ok:
		print("PASS: " + message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
