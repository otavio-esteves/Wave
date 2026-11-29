extends MeshInstance3D

const Cockpit = preload("res://scripts/vehicle/hatch_cockpit_layout.gd")
const STIFFNESS := 240.0
const DAMPING := 12.0
const MAX_EQUILIBRIUM_TILT := 0.38

var _tilt := Vector2.ZERO
var _swing_velocity := Vector2.ZERO
@onready var _car: PlayerCar = $"../../.."
@onready var _body := get_parent() as Node3D


func _ready() -> void:
	position = Cockpit.ignition_bow() * Cockpit.KEY_RING_EYE
	process_physics_priority = _car.process_physics_priority + 1
	_car.car_reset.connect(_reset_swing)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	# In the car's frame the ring hangs toward gravity minus the car's acceleration.
	var acceleration := _car.global_basis * Vector3(_car.get_lateral_acceleration(), 0.0,
		-_car.get_longitudinal_acceleration())
	var down := _body.global_basis.transposed() * (Vector3.DOWN * PlayerCar.ROAD_GRAVITY - acceleration)
	var equilibrium := Vector2(atan2(-down.z, -down.y), atan2(down.x, -down.y)).limit_length(MAX_EQUILIBRIUM_TILT)
	var step := minf(delta, 1.0 / 30.0)
	_swing_velocity += ((equilibrium - _tilt) * STIFFNESS - _swing_velocity * DAMPING) * step
	_tilt += _swing_velocity * step
	rotation = Vector3(_tilt.x, 0.0, _tilt.y)


func _reset_swing() -> void:
	_tilt = Vector2.ZERO
	_swing_velocity = Vector2.ZERO
	rotation = Vector3.ZERO
	reset_physics_interpolation()
