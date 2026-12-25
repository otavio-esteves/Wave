extends Control

const GOL := "res://scenes/garage/drive_gol.tscn"
const STREET := "res://scenes/city/jabuticabeiras/drive_jabuticabeiras.tscn"

@onready var gol: Button = %Gol
@onready var street: Button = %Street
@onready var exit_game: Button = %Exit
@onready var status: Label = %Status


func _ready() -> void:
	InputSetup.configure()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	gol.pressed.connect(_load_map.bind(GOL))
	street.pressed.connect(_load_map.bind(STREET))
	exit_game.pressed.connect(WaveSettings.quit_game)
	gol.grab_focus()


func _load_map(path: String) -> void:
	if gol.disabled:
		return
	for button: Button in [gol, street, exit_game]:
		button.disabled = true
	status.text = "Carregando…"
	# Let the loading state reach the screen before instantiating the map.
	await get_tree().process_frame
	await get_tree().process_frame
	if get_tree().change_scene_to_file(path) != OK:
		for button: Button in [gol, street, exit_game]:
			button.disabled = false
		var selection := street if path == STREET else gol
		selection.grab_focus()
		status.text = "Não foi possível carregar o mapa. Tente novamente."
