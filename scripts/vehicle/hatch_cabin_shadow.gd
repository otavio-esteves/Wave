extends SubViewport

# A local depth pass resolves the steering spokes, louvres, seat backs and
# window frames at dashboard scale. Only relative motion of the sun or wheel
# invalidates the map; driving in a straight line reuses its last image.
const CENTER := Vector3(0.0, 0.36, 0.31)
const EXTENT := 3.35
const DEPTH := preload("res://assets/shaders/vehicle/cabin_depth.gdshader")
const CLEAR := ["glass", "headlight_glass", "wiper", "control_ink", "optic_cover"]
var _body: MeshInstance3D
var _wheel: MeshInstance3D
var _wheel_copy: MeshInstance3D
var _camera := Camera3D.new()
var _sun: DirectionalLight3D
var _last_axis := Vector3.ZERO
var _last_wheel := Quaternion.IDENTITY
var _enabled := false
var _interval := 0.0


func configure(body: MeshInstance3D, wheel: MeshInstance3D, sun: DirectionalLight3D) -> void:
	_body = body
	_wheel = wheel
	_sun = sun
	size = Vector2i(768, 768)
	world_3d = World3D.new()
	render_target_update_mode = UPDATE_DISABLED
	positional_shadow_atlas_size = 0
	world_3d.environment = Environment.new()
	world_3d.environment.background_mode = Environment.BG_COLOR
	world_3d.environment.background_color = Color.WHITE

	var depth := ShaderMaterial.new()
	depth.shader = DEPTH
	var clear := depth.duplicate() as ShaderMaterial
	clear.set_shader_parameter("transparent_surface", true)
	for part: MeshInstance3D in [_body, _wheel]:
		var caster := MeshInstance3D.new()
		caster.mesh = part.mesh
		caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(caster)
		for i in caster.mesh.get_surface_count():
			var source := caster.mesh.surface_get_material(i)
			var opaque := source.resource_name.trim_prefix("Hatch1000_") not in CLEAR
			caster.set_surface_override_material(i, depth if opaque else clear)
			var target := part.get_surface_override_material(i) as ShaderMaterial
			if target != null and target.shader == preload("res://assets/shaders/hatch_cabin_trim.gdshader"):
				target.set_shader_parameter("cabin_depth", get_texture())
		if part == _wheel:
			_wheel_copy = caster
	add_child(_camera)
	_camera.current = true
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = EXTENT
	_camera.near = 0.03
	_camera.far = 6.0
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_wheel_copy.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func update_map(delta: float, enabled: bool) -> void:
	if not enabled:
		if _enabled:
			_set_axis(Vector3.ZERO)
		_enabled = false
		return
	_interval -= delta
	if _enabled and _interval > 0.0:
		return
	_interval = 1.0 / 16.0
	var axis := (_body.global_basis.inverse() * _sun.global_basis.z).normalized()
	var wheel := _wheel.basis.get_rotation_quaternion()
	if _enabled and axis.dot(_last_axis) > 0.99992 and absf(wheel.dot(_last_wheel)) > 0.99984:
		return
	_enabled = true
	_last_axis = axis
	_last_wheel = wheel
	_wheel_copy.transform = _wheel.transform
	var up := Vector3.UP if absf(axis.y) < 0.995 else Vector3.BACK
	_camera.look_at_from_position(CENTER + axis * 3.0, CENTER, up)
	_set_axis(axis)
	render_target_update_mode = UPDATE_ONCE


func _set_axis(axis: Vector3) -> void:
	_body.set_instance_shader_parameter("cabin_sun_axis", axis)
	_wheel.set_instance_shader_parameter("cabin_sun_axis", axis)
