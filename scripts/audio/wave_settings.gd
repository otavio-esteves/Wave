extends Node

# Keep the shared shader include alive across asynchronous map changes.
const CAR_REFLECTION_INCLUDE := preload("res://assets/shaders/hatch_reflections.gdshaderinc")
const SETTINGS_PATH := "user://wave-settings.cfg"
const GRAPHICS_REVISION := 1
const ROAD_VOICE_BUS := &"Gol"
const DEFAULTS := {"Master": 0.8, "Motor": 0.7, "Ambiente": 0.65, "Música": 0.45}
const GRAPHICS_DEFAULTS := {
	"fullscreen": false, "vsync": true, "shadows": false, "dynamic_sun": false,
	"antialiasing": false, "material_detail": false, "post_effects": false,
	"resolution": "1280x720", "adaptive_resolution": false, "fps_limit": 0,
}
const AdaptiveResolution = preload("res://scripts/ui/adaptive_resolution.gd")
const FPS_LIMITS := [0, 30, 60, 120]
const RESOLUTIONS := {"960x540": Vector2i(960, 540), "1280x720": Vector2i(1280, 720), "1600x900": Vector2i(1600, 900), "854x480": Vector2i(854, 480), "1920x1080": Vector2i(1920, 1080)}
const GRAPHICS_PRESETS := {
	"legacy": {"resolution": "1280x720", "shadows": false, "dynamic_sun": false, "antialiasing": false,
		"material_detail": false, "post_effects": false, "adaptive_resolution": false},
	"medium": {"resolution": "1280x720", "shadows": true, "dynamic_sun": false, "antialiasing": true,
		"material_detail": true, "post_effects": false, "adaptive_resolution": false},
	"high": {"resolution": "1920x1080", "shadows": true, "dynamic_sun": true, "antialiasing": true,
		"material_detail": true, "post_effects": true, "adaptive_resolution": false},
	"economy": {"resolution": "854x480", "shadows": false, "dynamic_sun": false, "antialiasing": false,
		"material_detail": false, "post_effects": false, "adaptive_resolution": false},
}
var volumes: Dictionary = DEFAULTS.duplicate()
var graphics: Dictionary = GRAPHICS_DEFAULTS.duplicate()
var persist_settings := true
var _save_timer: Timer
var _window_timer: Timer
var _quitting := false
var _project_3d_scale := 1.0
var _project_lod_threshold := 1.0
var _adaptive := AdaptiveResolution.new()
var _frame_usec := 0
var road_filter: AudioEffectLowPassFilter


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().set_auto_accept_quit(false)
	for bus: String in DEFAULTS:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	AudioServer.add_bus()
	var car_bus := AudioServer.bus_count - 1
	AudioServer.set_bus_name(car_bus, ROAD_VOICE_BUS)
	AudioServer.set_bus_send(car_bus, "Motor")
	road_filter = AudioEffectLowPassFilter.new()
	road_filter.cutoff_hz = 18000.0
	AudioServer.add_bus_effect(car_bus, road_filter)
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = 0.5
	add_child(_save_timer)
	_save_timer.timeout.connect(save_settings)
	_window_timer = Timer.new()
	_window_timer.one_shot = true
	_window_timer.wait_time = 0.2
	add_child(_window_timer)
	_window_timer.timeout.connect(_restore_window_size)
	var window := get_window()
	_project_3d_scale = window.scaling_3d_scale
	_project_lod_threshold = window.mesh_lod_threshold
	window.size_changed.connect(_apply_3d_scale)
	reload_settings()
	if "--quality" in OS.get_cmdline_user_args():
		set_quality_mode()


func reload_settings() -> void:
	var config := ConfigFile.new()
	var result := config.load(SETTINGS_PATH)
	if result != OK and result != ERR_FILE_NOT_FOUND:
		push_warning("Wave could not read volume settings: %s" % error_string(result))
	for bus: String in DEFAULTS:
		var stored: Variant = config.get_value("audio", bus, DEFAULTS[bus])
		var value: float = DEFAULTS[bus]
		if (stored is float or stored is int) and is_finite(float(stored)):
			value = clampf(float(stored), 0.0, 1.0)
		volumes[bus] = value
		_apply_volume(bus, value)
	var graphics_defaults := GRAPHICS_DEFAULTS.duplicate()
	# New desktop profiles see the authored materials and baked daylight at 720p.
	# Older profiles, including audio-only ones, retain their original fallbacks.
	if result == ERR_FILE_NOT_FOUND:
		var initial_preset := "economy" if OS.has_feature("mobile") else "medium"
		graphics_defaults.merge(GRAPHICS_PRESETS[initial_preset], true)
	for key: String in graphics_defaults:
		# Older settings coupled material detail to MSAA; migrate that look once.
		var fallback: Variant = graphics_defaults[key]
		if key == "material_detail" and result == OK:
			var old_aa: Variant = config.get_value("graphics", "antialiasing", false)
			fallback = old_aa if old_aa is bool else false
		var stored: Variant = config.get_value("graphics", key, fallback)
		if key == "resolution":
			graphics[key] = stored if stored is String and RESOLUTIONS.has(stored) else graphics_defaults[key]
		elif key == "fps_limit":
			graphics[key] = stored if stored is int and stored in FPS_LIMITS else graphics_defaults[key]
		else:
			graphics[key] = stored if stored is bool else graphics_defaults[key]
	if result == OK and config.get_value("graphics", "revision", 0) == 0:
		_migrate_quality(config)
	apply_graphics()


func _migrate_quality(config: ConfigFile) -> void:
	if not config.has_section_key("graphics", "dynamic_sun"):
		# Before this switch existed, the photographic profile used live shadows.
		graphics["dynamic_sun"] = graphics["shadows"] and graphics["post_effects"]
	elif (graphics.resolution == "1920x1080" and graphics.shadows and graphics.antialiasing
			and graphics.material_detail and graphics.post_effects and graphics.adaptive_resolution
			and not graphics.dynamic_sun):
		# Replace the defaults from the previous Quality preset on existing saves.
		graphics["adaptive_resolution"] = false
		graphics["dynamic_sun"] = true


func set_graphics(key: String, value: Variant) -> void:
	if not GRAPHICS_DEFAULTS.has(key):
		return
	if key == "resolution":
		if not value is String or not RESOLUTIONS.has(value):
			return
	elif key == "fps_limit":
		if not value is int or value not in FPS_LIMITS:
			return
	elif not value is bool:
		return
	if graphics[key] == value:
		return
	# Finish the current sample before changing its recorded graphics settings.
	get_tree().call_group("performance_capture", "finish")
	graphics[key] = value
	apply_graphics()
	_save_timer.start()


func set_economy_mode() -> void:
	set_graphics_preset("economy")


func set_graphics_preset(preset: String) -> void:
	if not GRAPHICS_PRESETS.has(preset):
		return
	# Save one capture with the old settings, then apply the entire preset once.
	get_tree().call_group("performance_capture", "finish")
	graphics["fullscreen"] = false
	for key: String in GRAPHICS_PRESETS[preset]:
		graphics[key] = GRAPHICS_PRESETS[preset][key]
	apply_graphics()
	_save_timer.start()


func get_graphics_preset() -> String:
	for preset: String in GRAPHICS_PRESETS:
		var matches := true
		for key: String in GRAPHICS_PRESETS[preset]:
			matches = matches and graphics[key] == GRAPHICS_PRESETS[preset][key]
		if matches:
			return preset
	return "custom"


func apply_graphics() -> void:
	# At low detail on the short street, CPU occlusion tests cost more
	# frame time than the small batches they hide.
	get_window().use_occlusion_culling = graphics.material_detail and ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling")
	_adaptive.reset()
	_frame_usec = 0
	set_process(graphics["adaptive_resolution"] and DisplayServer.get_name() != "headless")
	if DisplayServer.get_name() != "headless":
		Engine.max_fps = graphics["fps_limit"]
		var window := get_tree().root
		window.msaa_3d = Viewport.MSAA_2X if use_msaa() else Viewport.MSAA_DISABLED
		var mode := Window.MODE_FULLSCREEN if graphics["fullscreen"] else Window.MODE_WINDOWED
		if window.mode != mode:
			window.mode = mode
			if mode == Window.MODE_WINDOWED:
				# Desktop window managers can restore an old size asynchronously.
				_window_timer.start()
		if not graphics["fullscreen"]:
			window.size = RESOLUTIONS[graphics["resolution"]]
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if graphics["vsync"] else DisplayServer.VSYNC_DISABLED)
		_apply_3d_scale()
	get_tree().call_group("driving_world", "apply_graphics")


func use_msaa() -> bool:
	return graphics["antialiasing"]


func _process(_delta: float) -> void:
	if get_tree().paused or not get_window().has_focus():
		if _frame_usec != 0:
			_adaptive.restart_sampling()
			_frame_usec = 0
		return
	var now := Time.get_ticks_usec()
	var previous := _frame_usec
	_frame_usec = now
	if previous != 0 and _adaptive.observe(float(now - previous) / 1000000.0):
		_apply_3d_scale()


func viewport_pixel_size() -> Vector2i:
	var window := get_window()
	return Vector2i((window.get_visible_rect().size * window.get_stretch_transform().get_scale()).round())


func render_pixel_size() -> Vector2i:
	return Vector2i(Vector2(viewport_pixel_size()) * get_window().scaling_3d_scale).maxi(1)


func _apply_3d_scale() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var base_scale := _project_3d_scale
	if graphics["fullscreen"]:
		var viewport_size := Vector2(viewport_pixel_size())
		var target := Vector2(RESOLUTIONS[graphics["resolution"]])
		var fit := target / viewport_size.max(Vector2.ONE)
		base_scale = minf(base_scale, minf(fit.x, fit.y))
	var scale := base_scale
	if graphics["adaptive_resolution"]:
		scale *= _adaptive.get_scale()
	var window := get_window()
	if not is_equal_approx(window.scaling_3d_scale, scale):
		window.scaling_3d_scale = scale
	# Keep geometry LOD stable when the adaptive scale changes during a drive.
	var lod_threshold := _project_lod_threshold / base_scale
	if not is_equal_approx(window.mesh_lod_threshold, lod_threshold):
		window.mesh_lod_threshold = lod_threshold


func _restore_window_size() -> void:
	if not graphics["fullscreen"] and DisplayServer.get_name() != "headless":
		get_tree().root.size = RESOLUTIONS[graphics["resolution"]]


func apply_world_graphics(world: Node) -> void:
	var lights: Array = world.graphics_lights() if world.has_method("graphics_lights") else world.find_children("*", "DirectionalLight3D", true, false)
	for light: DirectionalLight3D in lights:
		light.shadow_enabled = graphics["shadows"]


func set_volume(bus: String, value: float) -> void:
	if not volumes.has(bus) or not is_finite(value):
		return
	value = clampf(value, 0.0, 1.0)
	volumes[bus] = value
	_apply_volume(bus, value)
	_save_timer.start()


func _apply_volume(bus: String, value: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index, is_zero_approx(value))
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))


func save_settings() -> void:
	if not persist_settings:
		return
	var config := ConfigFile.new()
	for bus: String in volumes:
		config.set_value("audio", bus, volumes[bus])
	for key: String in graphics:
		config.set_value("graphics", key, graphics[key])
	config.set_value("graphics", "revision", GRAPHICS_REVISION)
	var result := config.save(SETTINGS_PATH)
	if result != OK:
		push_warning("Wave could not save volume settings: %s" % error_string(result))


func _exit_tree() -> void:
	save_settings()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


func quit_game() -> void:
	if _quitting:
		return
	_quitting = true
	save_settings()
	get_tree().call_group("wave_audio", "stop_audio")
	# Allow the audio thread to finish the stop fade before the engine shuts down.
	await get_tree().create_timer(0.1, true, false, true).timeout
	get_tree().quit()


func set_quality_mode() -> void:
	set_graphics_preset("high")


func set_balanced_mode() -> void:
	set_graphics_preset("medium")
