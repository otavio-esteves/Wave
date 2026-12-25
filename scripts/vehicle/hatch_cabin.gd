extends Node3D

const ROAD_MIRROR_LAYER := 2
const DASHBOARD = preload("res://assets/shaders/jabuticabeiras/instruments.gdshader")
const ChaseCamera = preload("res://scripts/chase_camera.gd")
const InteriorLight = preload("res://scripts/vehicle/hatch_cabin_light.gd")
const CabinShadow = preload("res://scripts/vehicle/hatch_cabin_shadow.gd")
const Cockpit = preload("res://scripts/vehicle/hatch_cockpit_layout.gd")
const DIAL_PRINT = preload("res://assets/textures/hatch_1000/instrumentos.png")
const SPEEDOMETER_MAX_KMH := 200.0
const MIRROR_CAPTURE_PERIOD_USEC := 33_333
const CENTRE_MIRROR_PERIOD_USEC := 45_000
const SIDE_MIRROR_PERIOD_USEC := 65_000
const PARKED_MIRROR_PERIOD_USEC := 250_000

class MirrorGlass extends MeshInstance3D:
	var sight: Vector3
	var horizontal_fov: float
	var capture: SubViewport
	var camera: Camera3D
	var last_capture := -1
	var last_body := Transform3D.IDENTITY
	var last_eye := Vector3.ZERO
	var on_screen := false

var street_radiance: Texture2D
var windshield_residue := 0.0
var ambient_daylight := 1.0
var _speed_needle: MeshInstance3D
var _needle_finish: ShaderMaterial
var _glass_finish: ShaderMaterial
var _face: ShaderMaterial
var _sweep := 0.0
var _speed := 0.0
var _trip_metres := 0.0
var _mirrors: Array[MirrorGlass] = []
var _mirror_environment: Environment
var _next_mirror_capture := 0
var _mirror_refresh_frame := -1
var road_capture_pending: Callable
var _last_daylight := -1.0
var _water := 0.0
var _was_inside := false
var _wheel: MeshInstance3D
var _local_shadows: CabinShadow
var _wheel_orientation := Quaternion.IDENTITY
@onready var _body := get_parent() as MeshInstance3D
var _day_and_night: Node
@onready var _rig: Node3D = $"../../../../ChaseCamera"
@onready var _car: PlayerCar = $"../../.."
@onready var _weather := get_node_or_null("../../../../Weather")


func _ready() -> void:
	_wheel = _body.get_node("SteeringWheel")
	InteriorLight.install(_body, street_radiance, WaveSettings.graphics.material_detail, _car)
	InteriorLight.install(_wheel, street_radiance, WaveSettings.graphics.material_detail, _car)
	_wheel.set_instance_shader_parameter("part_origin", _wheel.position)
	position = Cockpit.DIAL_CENTER
	rotation.x = -0.07
	_face = ShaderMaterial.new()
	_face.shader = DASHBOARD
	_face.set_shader_parameter("dial_print", DIAL_PRINT)
	var panel := QuadMesh.new()
	panel.size = Cockpit.DIAL_SIZE
	var lens := MeshInstance3D.new()
	lens.mesh = panel
	lens.material_override = _face
	lens.position.z = 0.005
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lens)
	_make_gauges(lens.position.z)
	_day_and_night = get_node_or_null("../../../../DayNightCycle")
	_car.car_reset.connect(_invalidate_mirrors)
	hide()


func _make_gauges(face_z: float) -> void:
	_make_gauge_surrounds(face_z)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The amber pointer is a thin lit strip with a rounded heel at the
	# spindle. Its parallel edges stay readable near the end of the scale.
	var heel := Vector3(-0.0055, 0, 0)
	var sections := [Vector2(-0.0032, 0.0011), Vector2(0.0040, 0.00145),
		Vector2(0.052, 0.00080), Vector2(0.056, 0.00030)]
	var ridge_height := 0.00060
	_gauge_triangle(tool, heel, Vector3(sections[0].x, sections[0].y, 0),
		Vector3(sections[0].x, -sections[0].y, 0), Color("ae4a19"))
	for i in sections.size() - 1:
		var a: Vector2 = sections[i]
		var b: Vector2 = sections[i + 1]
		for side: float in [-1, 1]:
			var lacquer := Color("ff903c") if side > 0 else Color("de6722")
			var u := Vector3(a.x, side * a.y, 0)
			var v := Vector3(b.x, side * b.y, 0)
			var r := Vector3(a.x, 0, ridge_height)
			var t := Vector3(b.x, 0, ridge_height)
			_gauge_triangle(tool, u, r, v, lacquer)
			_gauge_triangle(tool, v, r, t, lacquer)
	for i in 28:
		var a := Vector3(cos(TAU * i / 28.0), sin(TAU * i / 28.0), 0)
		var b := Vector3(cos(TAU * (i + 1) / 28.0), sin(TAU * (i + 1) / 28.0), 0)
		var cap := Vector3(0, 0, 0.0026)
		_gauge_triangle(tool, a * 0.0057 + cap * 0.5, b * 0.0057 + cap * 0.5, a * 0.0047 + cap, Color("484843"))
		_gauge_triangle(tool, a * 0.0047 + cap, b * 0.0057 + cap * 0.5, b * 0.0047 + cap, Color("484843"))
		_gauge_triangle(tool, cap, a * 0.0047 + cap, b * 0.0047 + cap, Color("333532"))
	_needle_finish = ShaderMaterial.new()
	_needle_finish.shader = preload("res://assets/shaders/jabuticabeiras/instrument_needle.gdshader")
	tool.set_material(_needle_finish)
	var needle := tool.commit()
	_speed_needle = _mount_pointer(needle, "SpeedNeedle", Vector2(512, 213), face_z, 1.0, 148.0)
	# Fuel and coolant have fixed readings until the vehicle simulates those systems.
	_mount_pointer(needle, "FuelNeedle", Vector2(146, 217), face_z, 0.50, 235.0)
	_mount_pointer(needle, "TemperatureNeedle", Vector2(878, 217), face_z, 0.50, 273.0)

	tool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for col in 12:
		for row in 4:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				var uv := Vector2((col + corner.x) / 12.0, (row + corner.y) / 4.0)
				var p := (uv - Vector2(0.5, 0.5)) * Cockpit.DIAL_SIZE * Vector2(1.03, -1.06)
				var half_size := Cockpit.DIAL_SIZE * Vector2(0.515, 0.53)
				var unit := p / half_size
				var bow := 0.0035 * (1.0 - unit.x * unit.x) + 0.0015 * (1.0 - unit.y * unit.y) - 0.11 * p.y
				tool.set_normal(Vector3(0.007 * unit.x / half_size.x, 0.003 * unit.y / half_size.y + 0.11, 1).normalized())
				tool.set_uv(uv)
				tool.add_vertex(Vector3(p.x, p.y, face_z + 0.009 + bow))
	_glass_finish = ShaderMaterial.new()
	_glass_finish.shader = preload("res://assets/shaders/jabuticabeiras/instrument_glass.gdshader")
	_glass_finish.set_shader_parameter("instrument_mount", transform)
	_glass_finish.set_shader_parameter("street_radiance", street_radiance)
	_glass_finish.set_shader_parameter("uses_street_sky", street_radiance != null)
	tool.set_material(_glass_finish)
	var cover := MeshInstance3D.new()
	cover.name = "InstrumentGlass"
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cover.mesh = tool.commit()
	add_child(cover)


func _mount_pointer(mesh: Mesh, label: StringName, pixel: Vector2, face_z: float, size: float, angle: float) -> MeshInstance3D:
	var pivot := MeshInstance3D.new()
	pivot.name = label
	pivot.mesh = mesh
	pivot.layers = ChaseCamera.PLAYER_MESH_LAYER
	pivot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var offset := (pixel - Vector2(512, 200)) * (Cockpit.DIAL_SIZE.x / 1024.0)
	pivot.position = Vector3(offset.x, -offset.y, face_z + 0.0023)
	pivot.rotation.z = -deg_to_rad(angle)
	pivot.scale = Vector3.ONE * size
	add_child(pivot)
	return pivot


func _make_gauge_surrounds(face_z: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [146, 878]:
		_moulded_rim(tool, Rect2(x - 107, 88, 214, 250), 7, 4.0, 0.0014, face_z)
	var resin := StandardMaterial3D.new()
	resin.albedo_color = Color("373938")
	resin.roughness = 0.46
	resin.metallic_specular = 0.32
	tool.set_material(resin)
	tool.index()
	var mask := MeshInstance3D.new()
	mask.name = "GaugeMask"
	mask.mesh = tool.commit()
	mask.layers = ChaseCamera.PLAYER_MESH_LAYER
	mask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mask)


func _moulded_rim(tool: SurfaceTool, rect: Rect2, radius: float, width: float, depth: float, face_z: float) -> void:
	var centers := [Vector2(rect.end.x - radius, rect.position.y + radius),
		rect.end - Vector2.ONE * radius, Vector2(rect.position.x + radius, rect.end.y - radius),
		rect.position + Vector2.ONE * radius]
	var points := PackedVector2Array()
	var radial := PackedVector2Array()
	for corner in 4:
		for step in 5:
			var outward := Vector2.from_angle((corner - 1 + step / 4.0) * PI * 0.5)
			points.append(centers[corner] + outward * radius)
			radial.append(outward)
	# Rising outer bevel, satin crest and a steep inner return to the print.
	var section := [Vector2(0, 0.12), Vector2(0.26, 0.92), Vector2(0.52, 1), Vector2(1, 0.10)]
	var texel_size := Cockpit.DIAL_SIZE.x / 1024.0
	for ring in section.size() - 1:
		var slope: Vector2 = section[ring + 1] - section[ring]
		for i in points.size():
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var index: int = (i + corner.x) % points.size()
				var profile: Vector2 = section[ring + corner.y]
				var xy := (points[index] - radial[index] * width * profile.x - Vector2(512, 200)) * texel_size
				var outward := radial[index] * slope.y * depth
				tool.set_normal(Vector3(outward.x, -outward.y, slope.x * width * texel_size).normalized())
				tool.add_vertex(Vector3(xy.x, -xy.y, face_z + profile.y * depth))


func _gauge_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var points := [a, c, b] if normal.z > 0 else [a, b, c]
	if normal.z < 0:
		normal = -normal
	for p: Vector3 in points:
		surface.set_color(color)
		surface.set_normal(normal)
		surface.add_vertex(p)


func _physics_process(delta: float) -> void:
	_trip_metres = fposmod(_trip_metres + absf(_car.drive_speed) * delta, 100000000.0)


func _process(delta: float) -> void:
	var driving_inside: bool = _rig.is_cockpit_view()
	var daylight: float = _day_and_night.daylight if _day_and_night != null else ambient_daylight
	var rain: float = _weather.intensity if _weather != null else 0.0
	var q := _wheel.basis.get_rotation_quaternion()
	if not q.is_equal_approx(_wheel_orientation):
		_wheel_orientation = q
		_wheel.set_instance_shader_parameter("part_rotation", Vector4(q.x, q.y, q.z, q.w))
	visible = driving_inside
	if driving_inside != _was_inside:
		_was_inside = driving_inside
		_body.set_instance_shader_parameter("windscreen_view", driving_inside)
		_body.set_instance_shader_parameter("windscreen_residue", windshield_residue if driving_inside else 0.0)
	if driving_inside:
		_speed = lerpf(_speed, _car.get_speed_kmh(), 1.0 - exp(-10.0 * delta))
		var speed_fraction := clampf(_speed / SPEEDOMETER_MAX_KMH, 0.0, 1.0)
		var angle := deg_to_rad(148.0 + 244.0 * speed_fraction)
		_speed_needle.rotation.z = -angle
		_needle_finish.set_shader_parameter("backlight", 0.18 * daylight + (0.85 if _car.headlights_on else 0.015) * (1.0 - daylight))
		_glass_finish.set_shader_parameter("daylight", daylight)
		_face.set_shader_parameter("pointer_angle", angle)
		_face.set_shader_parameter("trip_metres", _trip_metres)
		_face.set_shader_parameter("parking_brake", Input.is_action_pressed("handbrake"))
		_face.set_shader_parameter("daylight", daylight)
		_face.set_shader_parameter("lights", 1.0 if _car.headlights_on else 0.0)
	if rain > 0.12 or _sweep > 0.0:
		_sweep += delta / 1.14
		if _sweep >= 1.0:
			_sweep = fposmod(_sweep, 1.0) if rain > 0.12 else 0.0
		var blade := 1.24 * sin(PI * smoothstep(0.0, 0.79, _sweep))
		_body.set_instance_shader_parameter("windscreen_blade", maxf(0.0, blade))
	var water := rain if driving_inside and WaveSettings.graphics.material_detail else 0.0
	if water > 0.01 or _water > 0.0:
		_body.set_instance_shader_parameter("windscreen_water", water)
		_water = water
	var fill := daylight * (1.0 - rain * 0.13)
	if absf(fill - _last_daylight) > 0.004:
		_last_daylight = fill
		_body.set_instance_shader_parameter("cabin_daylight", fill)
		_wheel.set_instance_shader_parameter("cabin_daylight", fill)
	var shadow_view: bool = driving_inside and WaveSettings.graphics.material_detail and DisplayServer.get_name() != "headless"
	if shadow_view and _local_shadows == null:
		var sun := get_node_or_null("../../../../Sun") as DirectionalLight3D
		if sun != null:
			_local_shadows = CabinShadow.new()
			_local_shadows.name = "CabinSunDepth"
			add_child(_local_shadows)
			_local_shadows.configure(_body, _wheel, sun)
	if _local_shadows != null:
		_local_shadows.update_map(delta, shadow_view)
	_update_mirrors(driving_inside)


func _make_mirrors() -> void:
	var mount := Cockpit.mirror_mount().translated_local(Vector3.BACK * Cockpit.MIRROR_GLASS_DEPTH)
	_mirror_panel("MirrorFace", Cockpit.MIRROR_GLASS_SIZE, mount, Cockpit.REAR_SIGHT, 46.0, 0.006)
	for side: float in [-1.0, 1.0]:
		var point := Vector3(side * 0.847, 0.490, -0.4759)
		var sight := Vector3(side * 0.27, -0.085, 1.0)
		_mirror_panel("LeftMirror" if side < 0.0 else "RightMirror", Vector2(0.132, 0.065),
			Transform3D(Basis.IDENTITY, point), sight, 42.0, 0.005)


func _mirror_panel(label: String, size: Vector2, mount: Transform3D, sight: Vector3, fov: float, radius: float) -> void:
	var panel := MirrorGlass.new()
	panel.name = label
	panel.sight = sight.normalized()
	panel.horizontal_fov = fov
	var right := Vector3.UP.cross(panel.sight).normalized()
	var up := panel.sight.cross(right)
	var image := ShaderMaterial.new()
	image.shader = preload("res://assets/shaders/hatch_mirror.gdshader")
	if _car.finish_panorama != null and _car.finish_probe != null:
		_car.bind_environment_capture(image)
	else:
		image.set_shader_parameter("street_radiance", preload("res://assets/textures/hatch_1000/reflexos-da-rua.jpg"))
	image.set_shader_parameter("reflection_frame", mount.basis.inverse() * Basis(right, up, panel.sight))
	image.set_shader_parameter("half_width_tangent", tan(deg_to_rad(fov * 0.5)))
	image.set_shader_parameter("glass_aspect", size.x / size.y)
	image.set_shader_parameter("corner_radius", radius / size.y)
	image.set_shader_parameter("flat_mirror", label == "MirrorFace")
	var quad := QuadMesh.new()
	quad.size = size
	panel.mesh = quad
	panel.material_override = image
	# Keep all three reflective lenses outside the capture masks.
	panel.layers = 8
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.transform = mount
	_body.add_child(panel)
	_mirrors.append(panel)


func _make_mirror_camera(panel: MirrorGlass) -> void:
	if _mirror_environment == null and get_world_3d().environment != null:
		_mirror_environment = get_world_3d().environment.duplicate() as Environment
		_mirror_environment.ssao_enabled = false
	panel.capture = SubViewport.new()
	panel.capture.name = String(panel.name) + "View"
	panel.capture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	panel.capture.msaa_3d = Viewport.MSAA_DISABLED
	panel.capture.positional_shadow_atlas_size = 0
	add_child(panel.capture)
	panel.camera = Camera3D.new()
	panel.camera.current = true
	panel.camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	panel.camera.cull_mask = ROAD_MIRROR_LAYER | ChaseCamera.PLAYER_MESH_LAYER
	panel.camera.environment = _mirror_environment
	panel.camera.keep_aspect = Camera3D.KEEP_WIDTH
	panel.camera.fov = panel.horizontal_fov
	panel.camera.near = 0.026
	panel.capture.add_child(panel.camera)
	_set_mirror_quality(panel)
	panel.material_override.set_shader_parameter("rearview", panel.capture.get_texture())


func _set_mirror_quality(panel: MirrorGlass) -> void:
	var high: bool = WaveSettings.graphics.post_effects
	var width := 384 if high else 256
	if panel != _mirrors[0]:
		width = 192 if high else 112
	var size: Vector2 = panel.mesh.size
	panel.capture.size = Vector2i(width, roundi(width * size.y / size.x))
	panel.capture.mesh_lod_threshold = 2.0 if high else 5.2
	panel.camera.far = 137.0 if high else 76.0


func apply_graphics() -> void:
	InteriorLight.set_material_detail(_body, WaveSettings.graphics.material_detail)
	InteriorLight.set_material_detail(_wheel, WaveSettings.graphics.material_detail)
	for panel in _mirrors:
		if panel.capture != null:
			_set_mirror_quality(panel)
	_invalidate_mirrors()


func refreshed_mirror_this_frame() -> bool:
	return _mirror_refresh_frame == Engine.get_process_frames()


func _invalidate_mirrors() -> void:
	_next_mirror_capture = 0
	_mirror_refresh_frame = -1
	for panel in _mirrors:
		panel.last_capture = -1
		if panel.capture != null:
			panel.capture.render_target_update_mode = SubViewport.UPDATE_DISABLED
		panel.material_override.set_shader_parameter("live_view", false)


func _update_mirrors(driving_inside: bool) -> void:
	if _mirrors.is_empty():
		if not driving_inside or DisplayServer.get_name() == "headless":
			return
		_make_mirrors()
	if _mirrors[0].visible != driving_inside:
		for panel in _mirrors:
			panel.visible = driving_inside
			panel.on_screen = false
		_invalidate_mirrors()
	if not driving_inside or not WaveSettings.graphics.material_detail:
		return
	if road_capture_pending.is_valid() and road_capture_pending.call():
		return
	var now := Time.get_ticks_usec()
	var body_pose := _body.get_global_transform_interpolated()
	var driver_camera: Camera3D = _rig.camera
	var eye := driver_camera.get_camera_transform().origin
	var frustum := driver_camera.get_frustum()
	var driving := _car.velocity.length_squared() > 0.04
	var selected: MirrorGlass
	var most_overdue := -1
	for panel in _mirrors:
		var glass := body_pose * panel.transform
		var size: Vector2 = panel.mesh.size
		if not _mirror_in_view(glass, size, eye, frustum):
			panel.on_screen = false
			continue
		if not panel.on_screen:
			panel.last_capture = -1
			panel.on_screen = true
		var centre := panel == _mirrors[0]
		var pose_changed := (body_pose.origin.distance_squared_to(panel.last_body.origin) > 0.0004
			or body_pose.basis.z.dot(panel.last_body.basis.z) < 0.99995
			or (centre and eye.distance_squared_to(panel.last_eye) > 0.000025))
		var period := PARKED_MIRROR_PERIOD_USEC
		if driving or pose_changed:
			period = CENTRE_MIRROR_PERIOD_USEC if centre else SIDE_MIRROR_PERIOD_USEC
		var overdue := now if panel.last_capture < 0 else now - panel.last_capture - period
		if overdue > most_overdue:
			selected = panel
			most_overdue = overdue
	if selected == null or now < _next_mirror_capture:
		return
	if selected.capture == null:
		_make_mirror_camera(selected)
	if selected == _mirrors[0]:
		_aim_centre_mirror(selected, body_pose * selected.transform, eye)
	else:
		var direction := (body_pose.basis * selected.sight).normalized()
		selected.camera.global_transform = Transform3D(Basis.looking_at(direction, body_pose.basis.y), body_pose * selected.position)
	selected.last_capture = now
	selected.last_body = body_pose
	selected.last_eye = eye
	selected.capture.render_target_update_mode = SubViewport.UPDATE_ONCE
	selected.material_override.set_shader_parameter("live_view", true)
	_mirror_refresh_frame = Engine.get_process_frames()
	# Limit the aggregate work to one capture per frame and about 30 per second.
	_next_mirror_capture = maxi(_next_mirror_capture + MIRROR_CAPTURE_PERIOD_USEC, now + MIRROR_CAPTURE_PERIOD_USEC / 2)


func _mirror_in_view(glass: Transform3D, size: Vector2, eye: Vector3, frustum: Array[Plane]) -> bool:
	if (eye - glass.origin).dot(glass.basis.z) <= 0.0:
		return false
	var half_width := glass.basis.x * size.x * 0.5
	var half_height := glass.basis.y * size.y * 0.5
	for plane in frustum:
		var radius := absf(plane.normal.dot(half_width)) + absf(plane.normal.dot(half_height))
		if plane.distance_to(glass.origin) > radius:
			return false
	return true


# Reflect the driver's eye across the glass and use the four glass edges as
# the viewing frustum. The near plane clips the mount and the back of the case.
func _aim_centre_mirror(panel: MirrorGlass, glass: Transform3D, eye: Vector3) -> void:
	var normal := glass.basis.z.normalized()
	var distance := maxf((eye - glass.origin).dot(normal), 0.03)
	var virtual_eye := eye - 2.0 * distance * normal
	var axes := Basis(-glass.basis.x, glass.basis.y, -normal).orthonormalized()
	var center := axes.transposed() * (glass.origin - virtual_eye)
	var clip := distance + 0.012
	var scale_at_clip := clip / distance
	panel.camera.global_transform = Transform3D(axes, virtual_eye)
	panel.camera.set_frustum(panel.mesh.size.x * scale_at_clip, Vector2(center.x, center.y) * scale_at_clip,
		clip, panel.camera.far)
