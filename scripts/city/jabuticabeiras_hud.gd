extends CanvasLayer

const Instruments = preload("res://scripts/ui/driving_instruments.gd")

var _show_help := false
var _diagnostic_timer: float = 0.0

@onready var world: DrivingWorld = get_parent()
@onready var car: PlayerCar = $"../PlayerCar"
@onready var pause_menu: Control = $Overlay/PauseMenu
@onready var resume_button: Button = $Overlay/PauseMenu/Center/Buttons/Resume
@onready var diagnostics: Label = $Overlay/Diagnostics
@onready var buttons: VBoxContainer = $Overlay/PauseMenu/Center/Buttons
@onready var audio_options: PanelContainer = $Overlay/PauseMenu/Center/AudioOptions
@onready var graphics_options: PanelContainer = $Overlay/PauseMenu/Center/GraphicsOptions


func _ready() -> void:
	resume_button.pressed.connect(func() -> void: set_paused(false))
	$Overlay/PauseMenu/Center/Buttons/Reset.pressed.connect(_reset_car)
	$Overlay/PauseMenu/Center/Buttons/MainMenu.pressed.connect(_return_to_menu)
	$Overlay/PauseMenu/Center/Buttons/Exit.pressed.connect(WaveSettings.quit_game)
	$Overlay/PauseMenu/Center/Buttons/Audio.pressed.connect(_open_audio)
	audio_options.closed.connect(_close_audio)
	$Overlay/PauseMenu/Center/Buttons/Graphics.pressed.connect(func() -> void:
		buttons.hide()
		graphics_options.open()
	)
	graphics_options.closed.connect(func() -> void:
		buttons.show()
		$Overlay/PauseMenu/Center/Buttons/Graphics.grab_focus()
	)
	var instruments := Instruments.new()
	instruments.name = "Instruments"
	instruments.car = car
	instruments.camera_rig = world.get_node("ChaseCamera")
	$Overlay.add_child(instruments)
	instruments.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	instruments.position += Vector2(-238, -117)
	instruments.size = Vector2(218, 97)
	Input.joy_connection_changed.connect(_update_control_help)
	_update_control_help()


func _process(delta: float) -> void:
	if diagnostics.visible:
		_diagnostic_timer += delta
		if _diagnostic_timer >= 0.5:
			_diagnostic_timer = 0.0
			_refresh_diagnostics()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("driving_help") and not event.is_echo() and not get_tree().paused:
		_show_help = not _show_help
		_update_control_help()
		get_viewport().set_input_as_handled()
		return
	if (event.is_action_pressed("pause") or (get_tree().paused and event.is_action_pressed("ui_cancel"))) and not event.is_echo():
		if get_tree().paused and event.is_action_pressed("ui_cancel"):
			# Circle is reset while driving, but cancel must not reset on resume.
			car.suppress_reset_until_release()
		if audio_options.visible:
			audio_options.close()
		elif graphics_options.visible:
			graphics_options.close()
		else:
			set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("toggle_diagnostics") and not event.is_echo():
		diagnostics.visible = not diagnostics.visible
		_refresh_diagnostics()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("capture_performance") and not event.is_echo():
		get_tree().call_group("performance_capture", "toggle")
		diagnostics.show()
		_refresh_diagnostics()
		get_viewport().set_input_as_handled()


func set_paused(value: bool) -> void:
	if audio_options.visible:
		audio_options.close()
	if graphics_options.visible:
		graphics_options.close()
	buttons.show()
	get_tree().paused = value
	pause_menu.visible = value
	if value:
		resume_button.grab_focus()
	else:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()


func _open_audio() -> void:
	buttons.hide()
	audio_options.open()


func _close_audio() -> void:
	buttons.show()
	$Overlay/PauseMenu/Center/Buttons/Audio.grab_focus()


func _reset_car() -> void:
	car.reset_car()
	set_paused(false)


func _return_to_menu() -> void:
	var tree := get_tree()
	if tree.change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) == OK:
		tree.paused = false


func _refresh_diagnostics() -> void:
	var fps := Engine.get_frames_per_second()
	if fps == 0:
		diagnostics.text = "FPS: aguardando medição"
		return
	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	diagnostics.text = "FPS: %d  ·  %.1f ms/quadro  ·  Draw calls: %d" % [fps, 1000.0 / fps, draw_calls]
	var capture := world.get_node_or_null("PerformanceCapture")
	if capture != null:
		diagnostics.text += "\n" + capture.status


func _update_control_help(_device: int = -1, _connected: bool = false) -> void:
	if not _show_help:
		var pad := not Input.get_connected_joypads().is_empty()
		var keys := "Quadrado  Câmera   ·   ←  Controles" if pad else "V  Câmera   ·   H  Controles"
		$Overlay/Controls.text = "%s\n%s" % [world.world_title, keys]
		return
	var help := "WASD / setas: dirigir   Mouse: câmera   Espaço: freio de mão   C: olhar atrás   V: câmera   R: reset   Esc: pausa   L: faróis"
	if not Input.get_connected_joypads().is_empty():
		help = "Analógico E: direção   R2 / L2: acelerar / frear   Analógico D ou mouse: câmera   R3: centralizar\nX: freio de mão   Quadrado: câmera   Triângulo: olhar atrás   Círculo: reset   Options: pausa   L1: faróis"
	$Overlay/Controls.text = "WAVE · %s\n%s" % [world.world_title, help]
