extends SceneTree

const STREET := "res://scenes/city/jabuticabeiras/drive_jabuticabeiras.tscn"
const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const CameraRig = preload("res://scripts/chase_camera.gd")
const Settings = preload("res://scripts/audio/wave_settings.gd")
const Capture = preload("res://scripts/tools/performance_capture.gd")
const START_MEASUREMENT := 34.0
const END_MEASUREMENT := 160.0
const TARGET_SPEED_KMH := 41.0

var _car: PlayerCar
var _preset := "medium"
var _view := CameraRig.View.COCKPIT
var _resolution := ""
var _fullscreen := false


func _initialize() -> void:
	_run.call_deferred()


func _configure() -> bool:
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		if arg.begins_with("--preset=") and Settings.GRAPHICS_PRESETS.has(value):
			_preset = value
		elif arg.begins_with("--resolution=") and Settings.RESOLUTIONS.has(value):
			_resolution = value
		elif arg.begins_with("--view=") and value.is_valid_int() and int(value) in CameraRig.View.values():
			_view = int(value) as CameraRig.View
		elif arg == "--fullscreen":
			_fullscreen = true
		else:
			printerr("Argumento de medição inválido: ", arg)
			return false
	var settings := root.get_node("WaveSettings") as Settings
	settings.set_graphics_preset(_preset)
	if not _resolution.is_empty():
		settings.set_graphics("resolution", _resolution)
	settings.set_graphics("fullscreen", _fullscreen)
	settings.set_graphics("vsync", false)
	settings.set_graphics("fps_limit", 0)
	return true


func _run() -> void:
	root.get_node("WaveSettings").set("persist_settings", false)
	if DisplayServer.get_name() == "headless":
		printerr("A medição requer uma janela com renderização 3D.")
		quit(2)
		return
	if not _configure() or change_scene_to_file(STREET) != OK:
		quit(2)
		return
	await scene_changed
	_car = current_scene.get_node("PlayerCar")
	var rig := current_scene.get_node("ChaseCamera") as CameraRig
	rig.view = _view
	rig.set_process_unhandled_input(false)
	for action in InputMap.get_actions():
		InputMap.action_erase_events(action)
	root.grab_focus()
	await create_timer(3.0, true, false, true).timeout
	_car.reset_car()
	_car.global_transform = Layout.spawn()
	_car.velocity = -_car.global_basis.z * (TARGET_SPEED_KMH / 3.6)
	_car.reset_physics_interpolation()
	rig.snap_to_target()
	rig.view = _view
	physics_frame.connect(_drive)

	var capture := current_scene.get_node("PerformanceCapture") as Capture
	var deadline := Time.get_ticks_msec() + 60000
	var station := Layout.SPAWN_STATION
	while station < END_MEASUREMENT and Time.get_ticks_msec() < deadline:
		await process_frame
		station = Layout.coordinates(Vector2(_car.global_position.x, _car.global_position.z)).y
		if capture.benchmark_metadata.is_empty() and station >= START_MEASUREMENT:
			capture.benchmark_metadata = {
				"route_id": "jabuticabeiras-coastal-descent-v2", "start_station": Layout.SPAWN_STATION,
				"measure_start_station": station, "end_station": END_MEASUREMENT,
				"target_speed_kmh": TARGET_SPEED_KMH, "lane": Layout.SPAWN_OFFSET, "actual_view": rig.view,
			}
			capture.start_segment(Time.get_ticks_usec(), Time.get_unix_time_from_system())
	physics_frame.disconnect(_drive)
	var result := 1
	if station >= END_MEASUREMENT and capture.recording:
		capture.finish_segment(Time.get_ticks_usec())
		capture.flush_segments()
		if not capture.last_capture_path.is_empty():
			var summary := capture.last_summary
			print("Trecho até %.1f m · %.2f FPS · p95 %.2f ms" % [station, summary.average_fps, summary.p95_frame_ms])
			result = 0
	else:
		printerr("Medição interrompida em %.1f m." % station)
	call_group("wave_audio", "stop_audio")
	await create_timer(0.13, true, false, true).timeout
	current_scene.queue_free()
	await process_frame
	quit(result)


func _drive() -> void:
	var point := Vector2(_car.global_position.x, _car.global_position.z)
	var ahead := Layout.coordinates(point).y + 6.5
	var aim := Layout.center(ahead) + Layout.right(ahead) * Layout.SPAWN_OFFSET
	var forward := Vector2(-_car.global_basis.z.x, -_car.global_basis.z.z).normalized()
	var turn := clampf(forward.angle_to(aim - point) * 2.8, -1.0, 1.0)
	var pedal := clampf((TARGET_SPEED_KMH - _car.get_speed_kmh()) * 0.19, -1.0, 1.0)
	Input.action_press("steer_right", maxf(turn, 0.0))
	Input.action_press("steer_left", maxf(-turn, 0.0))
	Input.action_press("accelerate", maxf(pedal, 0.0))
	Input.action_press("brake", maxf(-pedal, 0.0))
