extends DrivingWorld

const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const Cabin = preload("res://scripts/vehicle/hatch_cabin.gd")
const StreetReflection = preload("res://scripts/city/jabuticabeiras_reflection.gd")
const Atmosphere = preload("res://scripts/city/jabuticabeiras_atmosphere.gd")
const PAVEMENT = preload("res://assets/shaders/jabuticabeiras/pavement.gdshader")
const MASONRY = preload("res://assets/shaders/jabuticabeiras/masonry.gdshader")
const WOOD = preload("res://assets/shaders/jabuticabeiras/bark.gdshader")
const FOLIAGE = preload("res://assets/shaders/jabuticabeiras/leaves.gdshader")
const STREET_SKY = preload("res://assets/textures/jabuticabeiras/ceu-velado-da-serra.png")
const STREET_RADIANCE = preload("res://assets/textures/hatch_1000/reflexos-da-rua.jpg")
const CONTACT = preload("res://assets/shaders/jabuticabeiras/car_ground_contact.gdshader")

const ASPHALT := {"surface": "asfalto", "friction": 1.05}
const SIDEWALK := {"surface": "calçada", "friction": 0.89, "rolling": 1.20}
const VERGE := {"surface": "gramado", "friction": 0.73, "rolling": 1.70}

var _finishes: Array[ShaderMaterial] = []
var _bark_materials: Array[ShaderMaterial] = []
var _normal_materials: Array[StandardMaterial3D] = []
var _foliage: Array[ShaderMaterial] = []
var _pavement: Array[ShaderMaterial] = []
var _asphalt: Array[ShaderMaterial] = []
var _lamps: Array[OmniLight3D] = []
var _lamp_interval := 0.0
var _detailed_lighting := false
var _lamp_distance_squared := 576.0
var _street_reflection: StreetReflection
var _car_reflection: ReflectionProbe
var _atmosphere: Atmosphere
var _enamel: ShaderMaterial
var _road_condition: Image
var _road_condition_bounds := Rect2()
var _ground_sun: Image
var _ground_sun_bounds := Rect2()
var _baked_body_shadow := false
var _moving_shadow := 0.0
var _last_car_shadow_pose := Transform3D(Basis.IDENTITY, Vector3.INF)
var _static_casters: Dictionary[GeometryInstance3D, int] = {}
var _restore_interpolation := false
var _cabin: Cabin
@onready var _car: PlayerCar = $PlayerCar
@onready var _player_body: MeshInstance3D = $PlayerCar/Visuals/Body
@onready var _support: StaticBody3D = $Street/StreetSupport
@onready var _shadow: MeshInstance3D = $PlayerCar/ContactShadow


func _enter_tree() -> void:
	super._enter_tree()
	_restore_interpolation = not get_tree().physics_interpolation
	get_tree().physics_interpolation = true
	$PlayerCar.transform = Layout.spawn()
	$PlayerCar.road_support = $Street/StreetSupport
	$PlayerCar.terrain_surface = _terrain_surface
	$ChaseCamera.terrain_preview = _preview


func _ready() -> void:
	$Sun.look_at(-Layout.SUN_DIRECTION, Vector3.UP)
	var sky := $WorldEnvironment.environment.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter("sun_direction", Layout.SUN_DIRECTION.normalized())
	$ChaseCamera.camera.far = 350.0
	var ground_contact := ShaderMaterial.new()
	ground_contact.shader = CONTACT
	_shadow.material_override = ground_contact
	for child in $Street.get_children():
		var node := child as GeometryInstance3D
		if node == null:
			continue
		if node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			_static_casters[node] = node.cast_shadow
		var finish: Material = node.material_override
		var label := str(node.name)
		var remote_greenery := label.begins_with("Mata_") or label.begins_with("Encosta_") or label.begins_with("distant_")
		var ground_scatter := label.begins_with("Pavement_") or label.begins_with("VegetacaoRasteira")
		var reflects := not ground_scatter and not remote_greenery and label != "VidrosDoViveiro"
		if node is MultiMeshInstance3D and (label.begins_with("bark_") or label.begins_with("crown_")
				or label.begins_with("bakery_customer") or label.begins_with("box_side_") or label.begins_with("tiled_hip_")):
			node.layers |= Cabin.ROAD_MIRROR_LAYER
		if node is MeshInstance3D and node.mesh != null:
			finish = node.mesh.surface_get_material(0)
			if not remote_greenery:
				node.layers |= Cabin.ROAD_MIRROR_LAYER
		if reflects:
			node.layers |= StreetReflection.CAPTURE_LAYER
		if finish is ShaderMaterial and finish not in _finishes:
			if finish.shader == FOLIAGE and finish not in _foliage:
				_foliage.append(finish)
			elif finish.shader == WOOD and finish not in _bark_materials:
				_bark_materials.append(finish)
			elif finish.shader == PAVEMENT or finish.shader == MASONRY:
				_finishes.append(finish)
				if finish.shader == PAVEMENT:
					_pavement.append(finish)
					var sun := Layout.SUN_DIRECTION
					finish.set_shader_parameter("car_sun_slope", Vector2(sun.x, sun.z) / sun.y)
					if finish.get_shader_parameter("surface_kind") == 0:
						_asphalt.append(finish)
						_install_visual_water(finish)
						_install_ground_sun(finish)
		elif finish is StandardMaterial3D:
			if finish.normal_texture != null and finish not in _normal_materials:
				_normal_materials.append(finish)
	_cabin = Cabin.new()
	_cabin.name = "Instruments"
	_cabin.street_radiance = STREET_RADIANCE
	_cabin.windshield_residue = 0.22
	_cabin.ambient_daylight = 0.85
	_player_body.add_child(_cabin)
	_player_body.set_instance_shader_parameter("body_water", 0.14)
	_apply_car_reflections()
	_apply_cabin_shade(_player_body)
	_apply_cabin_shade(_player_body.get_node("SteeringWheel"))
	_lamps.assign($Street.find_children("*", "OmniLight3D", true, false))
	for lamp in _lamps:
		lamp.light_energy *= 0.46
	if DisplayServer.get_name() != "headless":
		_street_reflection = StreetReflection.new()
		_street_reflection.name = "WetRoadReflection"
		_street_reflection.process_priority = _cabin.process_priority + 1
		_street_reflection.mirror_refreshed = _cabin.refreshed_mirror_this_frame
		_cabin.road_capture_pending = func() -> bool: return _street_reflection.waiting_for_capture
		add_child(_street_reflection)
		$ChaseCamera.camera.cull_mask &= ~StreetReflection.VEHICLE_LAYER
		for piece: MeshInstance3D in $PlayerCar/Visuals.find_children("*", "MeshInstance3D", true, false):
			piece.layers |= StreetReflection.VEHICLE_LAYER
		_car_reflection = ReflectionProbe.new()
		_car_reflection.name = "GolClearcoatReflection"
		var south := Layout.position_at(0.0, 0.0, 2.3)
		var north := Layout.position_at(Layout.LENGTH, 0.0, 2.3)
		var extent := Vector3(north.x - south.x, 0.0, north.z - south.z)
		_car_reflection.transform = Transform3D(Basis.looking_at(extent, Vector3.UP), (south + north) * 0.5)
		_car_reflection.size = Vector3(88.0, 26.0, extent.length() + 22.0)
		_car_reflection.origin_offset = _car_reflection.transform.affine_inverse() * Layout.position_at(94.0, 0.0, 2.3)
		_car_reflection.max_distance = 150.0
		_car_reflection.cull_mask = StreetReflection.CAPTURE_LAYER
		_car_reflection.reflection_mask = _player_body.layers
		_car_reflection.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		_car_reflection.box_projection = true
		_car_reflection.intensity = 0.70
		_car_reflection.visible = false
		add_child(_car_reflection)
		_atmosphere = Atmosphere.new()
		_atmosphere.name = "StreetAtmosphere"
		add_child(_atmosphere)
	$TireEffects.set_daylight(1.0)
	# Sample the same interpolated car pose as the camera before rendering.
	process_priority = _cabin.process_priority + 1
	process_physics_priority = 2
	super._ready()


func _exit_tree() -> void:
	if _restore_interpolation:
		get_tree().physics_interpolation = false


func _apply_car_reflections() -> void:
	for surface in _player_body.mesh.get_surface_count():
		var original := _player_body.get_active_material(surface) as ShaderMaterial
		if original == null or original.resource_name not in ["Hatch1000_paint", "Hatch1000_glass"]:
			continue
		var finish := original.duplicate() as ShaderMaterial
		finish.set_shader_parameter("uses_street_sky", true)
		finish.set_shader_parameter("sky_panorama", STREET_SKY)
		finish.set_shader_parameter("street_radiance", STREET_RADIANCE)
		if original.resource_name == "Hatch1000_paint":
			_enamel = finish
			_enamel.set_shader_parameter("enamel_color", Color("ae312c"))
			_enamel.set_shader_parameter("irradiance_map", preload("res://assets/textures/hatch_1000/luz-da-cabine.png"))
			if not _asphalt.is_empty():
				for parameter in ["street_light_volume", "street_light_bounds", "street_light_grid", "has_street_light"]:
					_enamel.set_shader_parameter(parameter, _asphalt[0].get_shader_parameter(parameter))
			_enamel.set_shader_parameter("use_bent_bake", false)
		else:
			finish.set_shader_parameter("tempered_mark", preload("res://assets/textures/hatch_1000/gravura-vidro.png"))
			finish.set_shader_parameter("cabin_panorama", preload("res://assets/textures/hatch_1000/reflexo-interior.png"))
		_player_body.set_surface_override_material(surface, finish)


func _apply_cabin_shade(part: MeshInstance3D) -> void:
	for surface in part.mesh.get_surface_count():
		var material := part.get_active_material(surface) as StandardMaterial3D
		if material == null or material.resource_name != "Hatch1000_dark":
			continue
		var interior := material.duplicate() as StandardMaterial3D
		interior.emission_enabled = true
		interior.emission = Color("53585a")
		interior.emission_energy_multiplier = 0.14
		interior.normal_scale = 0.57
		part.set_surface_override_material(surface, interior)


func _install_visual_water(road: ShaderMaterial) -> void:
	var condition := road.get_shader_parameter("road_condition") as Texture2D
	if condition == null:
		return
	var bounds: Vector4 = road.get_shader_parameter("road_condition_bounds")
	_road_condition_bounds = Rect2(bounds.x, bounds.y, bounds.z, bounds.w)
	_road_condition = condition.get_image()
	if _road_condition != null and not _road_condition.is_empty():
		$TireEffects.visual_road_wetness = _visual_road_wetness


func _install_ground_sun(road: ShaderMaterial) -> void:
	if road.get_shader_parameter("has_ground_sun") != true:
		return
	var sun := road.get_shader_parameter("surface_bake") as Texture2D
	if sun == null:
		return
	var bounds: Vector4 = road.get_shader_parameter("bake_bounds")
	_ground_sun_bounds = Rect2(bounds.x, bounds.y, bounds.z, bounds.w)
	_ground_sun = sun.get_image()


func _visual_road_wetness(point: Vector3) -> float:
	var coordinates := Layout.coordinates(Vector2(point.x, point.z))
	return smoothstep(0.44, 0.88, _sample_field(_road_condition, _road_condition_bounds, coordinates))


func _sample_field(field: Image, bounds: Rect2, coordinates: Vector2) -> float:
	if not bounds.has_point(coordinates):
		return 0.0
	var uv := (coordinates - bounds.position) / bounds.size
	var size := field.get_size()
	var sample := uv * Vector2(size) - Vector2.ONE * 0.5
	var first := Vector2i(sample.floor())
	var last := (first + Vector2i.ONE).clamp(Vector2i.ZERO, size - Vector2i.ONE)
	first = first.clamp(Vector2i.ZERO, size - Vector2i.ONE)
	var weight := sample - sample.floor()
	return lerpf(
		lerpf(field.get_pixel(first.x, first.y).r, field.get_pixel(last.x, first.y).r, weight.x),
		lerpf(field.get_pixel(first.x, last.y).r, field.get_pixel(last.x, last.y).r, weight.x), weight.y)


func _physics_process(delta: float) -> void:
	if _detailed_lighting:
		_lamp_interval -= delta
		if _lamp_interval <= 0.0:
			_update_light_range()
			_lamp_interval = 0.20
	if _baked_body_shadow:
		var point := Vector2(_car.global_position.x, _car.global_position.z)
		var target_shadow := _sample_field(_ground_sun, _ground_sun_bounds, point)
		_moving_shadow = lerpf(_moving_shadow, target_shadow, 1.0 - exp(-11.0 * delta))
		_player_body.set_instance_shader_parameter("body_shadow", _moving_shadow)
	if not _car.is_on_floor():
		return
	var normal := _car.get_floor_normal()
	var rear := (_car.global_basis.z - normal * _car.global_basis.z.dot(normal)).normalized()
	_shadow.global_transform = Transform3D(Basis(normal.cross(rear), -rear, normal), _car.global_position - Vector3.UP * 0.324)


func _process(_delta: float) -> void:
	_update_car_shadow()


func _update_car_shadow() -> void:
	var pose := _player_body.get_global_transform_interpolated()
	if pose.is_equal_approx(_last_car_shadow_pose):
		return
	_last_car_shadow_pose = pose
	var across := Vector2(pose.basis.x.x, pose.basis.x.z).normalized()
	var axes := Vector4(across.x, across.y, -across.y, across.x)
	for material in _pavement:
		material.set_shader_parameter("car_shadow_origin", pose.origin)
		material.set_shader_parameter("car_shadow_axes", axes)


func apply_graphics() -> void:
	var graphics := WaveSettings.graphics
	var has_bake := _ground_sun != null and not _ground_sun.is_empty()
	var realtime_sun: bool = graphics.shadows and (graphics.dynamic_sun or not has_bake)
	$Sun.shadow_enabled = realtime_sun
	var baked := has_bake and not realtime_sun
	_baked_body_shadow = baked
	var project_shadow: bool = baked and graphics.shadows
	set_process(project_shadow)
	for pavement in _pavement:
		pavement.set_shader_parameter("project_car_shadow", project_shadow)
	if project_shadow:
		_update_car_shadow()
	if _enamel != null:
		_enamel.set_shader_parameter("use_street_body_bake", baked)
	if not baked:
		_player_body.set_instance_shader_parameter("body_shadow", 0.0)
	for caster: GeometryInstance3D in _static_casters:
		caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if baked else _static_casters[caster]
	for material in _finishes:
		material.set_shader_parameter("material_detail", graphics.material_detail)
		material.set_shader_parameter("use_baked_shadow", baked or not graphics.shadows)
		if material.shader == MASONRY:
			material.set_shader_parameter("use_bent_bake", graphics.post_effects)
			material.set_shader_parameter("vertex_light_bake", not graphics.material_detail)
	for material in _normal_materials:
		material.normal_enabled = graphics.material_detail
	for bark in _bark_materials:
		bark.set_shader_parameter("use_relief", graphics.material_detail)
		bark.set_shader_parameter("baked_sun", baked)
	for foliage in _foliage:
		foliage.set_shader_parameter("baked_sun", baked)
		foliage.set_shader_parameter("antialias_leaves", WaveSettings.use_msaa())
		foliage.set_shader_parameter("sway", 0.047 if graphics.material_detail else 0.0)
	$WorldEnvironment.environment.ssao_enabled = graphics.post_effects
	$ContactShade.visible = graphics.post_effects and RenderingServer.get_current_rendering_method() == "gl_compatibility"
	_detailed_lighting = graphics.material_detail
	_lamp_distance_squared = 576.0 if graphics.post_effects else 268.96
	_update_light_range()
	if _street_reflection != null:
		_street_reflection.configure(_asphalt, graphics.material_detail, graphics.post_effects)
		_car_reflection.visible = graphics.post_effects
		_atmosphere.apply(graphics.post_effects)
	_shadow.material_override.set_shader_parameter("opacity", 0.49 if graphics.shadows else 0.68)
	$TireEffects.set_material_detail(graphics.material_detail)
	_cabin.apply_graphics()


func _update_light_range() -> void:
	var car_position := _car.global_position
	var camera := get_viewport().get_camera_3d()
	var viewpoint := camera.global_position if camera != null else car_position
	for lamp in _lamps:
		var location := lamp.global_position
		lamp.visible = _detailed_lighting and minf(location.distance_squared_to(car_position),
			location.distance_squared_to(viewpoint)) < _lamp_distance_squared


func _terrain_surface(point: Vector3, body: Object) -> Dictionary:
	if body != _support:
		return {}
	var site := Layout.coordinates(Vector2(point.x, point.z))
	var edge := absf(site.x) - Layout.half_width(site.y)
	var outside_left_walk := site.y >= 95.0 and site.x < -Layout.half_width(site.y) - Layout.SIDEWALK_WIDTH
	if site.y < 0.0 or site.y > Layout.LENGTH or outside_left_walk or absf(site.x) > Layout.paving_edge(site.y):
		return VERGE
	return SIDEWALK if edge > 0.045 else ASPHALT


func _preview(point: Vector2, direction: Vector2, distance: float) -> Vector3:
	var site := Layout.coordinates(point)
	var across := Layout.right(site.y)
	var alignment := direction.dot(Vector2(across.y, -across.x))
	var next := clampf(site.y + distance * alignment * across.x, 0.0, Layout.LENGTH)
	var ahead := Layout.center(next) + Layout.right(next) * site.x
	var travel := point.distance_to(ahead)
	if travel < 0.5 or absf(site.x) > Layout.half_width(site.y):
		return Vector3.ZERO
	var confidence := smoothstep(0.76, 0.95, absf(alignment)) * smoothstep(1.0, 9.0, travel)
	return Vector3((Layout.grade(next) - Layout.grade(site.y)) / travel, confidence, -direction.angle_to(ahead - point))
