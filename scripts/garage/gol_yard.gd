extends DrivingWorld

const Cabin = preload("res://scripts/vehicle/hatch_cabin.gd")

var _previous_interpolation: bool
var _cabin: Cabin
var _contact := ShaderMaterial.new()


func _enter_tree() -> void:
	super._enter_tree()
	_previous_interpolation = get_tree().physics_interpolation
	get_tree().physics_interpolation = true
	$PlayerCar.road_support = $Ground


func _ready() -> void:
	for tree_mesh: GeometryInstance3D in $Trees.find_children("*", "GeometryInstance3D", true, false):
		tree_mesh.layers |= Cabin.ROAD_MIRROR_LAYER
	_contact.shader = preload("res://assets/shaders/jabuticabeiras/car_ground_contact.gdshader")
	$PlayerCar/ContactShadow.material_override = _contact
	_cabin = Cabin.new()
	_cabin.name = "Instruments"
	_cabin.ambient_daylight = 0.84
	$PlayerCar/Visuals/Body.add_child(_cabin)
	$TireEffects.set_daylight(1.0)
	super._ready()


func apply_graphics() -> void:
	super.apply_graphics()
	$YardReflection.visible = WaveSettings.graphics.material_detail
	_contact.set_shader_parameter("opacity", 0.49 if WaveSettings.graphics.shadows else 0.68)
	_cabin.apply_graphics()
	$TireEffects.set_material_detail(WaveSettings.graphics.material_detail)


func graphics_lights() -> Array[DirectionalLight3D]:
	# The broad fill represents skylight on the shaded side of the Gol.
	# Only the sun casts directional shadows.
	return [$Sun]


func _exit_tree() -> void:
	get_tree().physics_interpolation = _previous_interpolation
