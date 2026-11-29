extends SceneTree

const STREET := "res://scenes/city/jabuticabeiras/drive_jabuticabeiras.tscn"
const Cockpit = preload("res://scripts/vehicle/hatch_cockpit_layout.gd")
const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const Leaves = preload("res://assets/shaders/jabuticabeiras/leaves.gdshader")
const FixtureInput = preload("fixture_input.gd")
const FixtureAudio = preload("fixture_audio.gd")

var _checks := 0
var _failures := 0
var _car: PlayerCar


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.set_render_loop_enabled(false)
	var startup: String = ProjectSettings.get_setting("application/run/main_scene")
	_check(startup == STREET, "the street is the opening world")
	if change_scene_to_file(startup) != OK:
		quit(1)
		return
	await scene_changed
	if current_scene.scene_file_path != STREET:
		quit(1)
		return
	FixtureInput.isolate()
	var world := current_scene
	var street := world.get_node("Street")
	_car = world.get_node("PlayerCar")
	await _frames(17)
	_check(street.get_meta("street_length") == Layout.LENGTH and street.get_meta("facade_count") == 28, "the offline street and both frontages are packaged")
	var glass := street.get_node_or_null("PadariaVitrine") as MeshInstance3D
	var shelves := street.get_node_or_null("PadariaPrateleiras") as MeshInstance3D
	_check(glass != null and shelves != null and glass.position.distance_to(shelves.position) > 1.0,
		"the bakery display packages its glass and recessed interior")
	var garage_car := street.find_child("service_car_*", false, false) as MultiMeshInstance3D
	_check(garage_car != null and garage_car.multimesh.instance_count == 1,
		"the workshop has the modeled service car on its lift")
	var architecture := street.find_children("Alvenaria_*", "MeshInstance3D", false, false)
	var masonry := (architecture[0] as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial if not architecture.is_empty() else null
	var atlas := masonry.get_shader_parameter("finishes") as Texture2D if masonry != null else null
	_check(architecture.size() >= 10 and atlas != null and atlas.get_width() > 500,
		"the rebuilt facades contain sector meshes and their packaged material atlas")
	var trim_atlas := masonry.get_shader_parameter("shop_finishes") as Texture2D if masonry != null else null
	_check(trim_atlas != null and trim_atlas.get_width() > 1200
		and masonry.get_shader_parameter("opposite_frontage") is Texture2D,
		"the scene carries the photographic shop finishes and the reflected frontage atlas")
	_check(masonry != null and masonry.get_shader_parameter("construction_surfaces") is Texture2D
		and masonry.get_shader_parameter("construction_normal") is Texture2D,
		"the arcades, retaining walls and tile roofs carry their construction surfaces and normal map")
	var gardens := street.find_children("xanadu_*", "MultiMeshInstance3D", false, false)
	var garden_finish := (gardens[0] as MultiMeshInstance3D).material_override as ShaderMaterial if not gardens.is_empty() else null
	_check(gardens.size() >= 3 and garden_finish != null and garden_finish.get_shader_parameter("leaf_spray") is Texture2D,
		"the terraced gardens and squares carry their modeled tropical understory")
	var araucarias := street.find_children("Mata_Araucaria_*", "MultiMeshInstance3D", false, false)
	_check(araucarias.size() >= 4, "the hillside packages the modeled araucaria groves")
	_check_vegetation_visibility(street)
	var stair_mural := street.get_node_or_null("MuralDaEscadaria") as MeshInstance3D
	var mural_finish := stair_mural.get_active_material(0) as StandardMaterial3D if stair_mural != null else null
	_check(mural_finish != null and mural_finish.albedo_texture != null,
		"the stair wall carries its authored ceramic mural in the packaged scene")
	var vines := street.find_children("climber_*", "MultiMeshInstance3D", false, false)
	var vine_finish := (vines[0] as MultiMeshInstance3D).material_override as ShaderMaterial if not vines.is_empty() else null
	_check(vines.size() >= 3 and vine_finish != null and vine_finish.get_shader_parameter("leaf_spray") is Texture2D,
		"the three climbing gardens load their cutout foliage in the assembled scene")
	_check(_car.is_on_floor() and _car.surface_name == "asfalto", "the Gol starts on the asphalt")
	_check(_supported(street.get_node("StreetSupport")), "both lanes and sidewalks have continuous support")
	_check(_blocked(street.get_node("StreetObjects"), 2.4, -1.6)
		and _blocked(street.get_node("StreetObjects"), 153.7, 158.0), "the street ends at visible colliders")
	_check_frontage_contacts(street)
	_check_graphics(world, street)

	var stayed_on_road := true
	var furthest := Layout.SPAWN_STATION
	for tick in 1200:
		var point := Vector2(_car.global_position.x, _car.global_position.z)
		var site := Layout.coordinates(point)
		furthest = maxf(furthest, site.y)
		if site.y > 147.0:
			break
		stayed_on_road = stayed_on_road and _car.is_on_floor() and _car.surface_name == "asfalto"
		var look_ahead := clampf(_car.get_speed_kmh() * 0.21 + 4.0, 6.0, 11.5)
		var aim := Layout.position_at(site.y + look_ahead, Layout.SPAWN_OFFSET)
		var heading := Vector2(-_car.global_basis.z.x, -_car.global_basis.z.z).normalized()
		var steering := clampf(heading.angle_to(Vector2(aim.x, aim.z) - point) * 3.1, -1.0, 1.0)
		var speed := lerpf(37.0, 14.0, smoothstep(130.0, 145.0, site.y))
		var pedal := clampf((speed - _car.get_speed_kmh()) * 0.18, -1.0, 1.0)
		Input.action_press("steer_left", maxf(-steering, 0.0))
		Input.action_press("steer_right", maxf(steering, 0.0))
		Input.action_press("accelerate", maxf(pedal, 0.0))
		Input.action_press("brake", maxf(-pedal, 0.0))
		await _frames(1)
	for action in ["steer_left", "steer_right", "accelerate", "brake"]:
		Input.action_release(action)
	_check(furthest > 147.0 and stayed_on_road, "the Gol drives the uphill curve to the turning area")

	var hud := world.get_node("HUD")
	hud.set_paused(true)
	hud.buttons.get_node("Reset").pressed.emit()
	await _frames(12)
	_check(_car.global_position.distance_to(Layout.spawn().origin) < 0.2 and not paused, "reset restores the opening lane and resumes")
	var rig := world.get_node("ChaseCamera")
	rig.view = rig.View.COCKPIT
	await _frames(3)
	_check(rig.is_cockpit_view() and _car.get_node("Visuals/Body/Instruments").visible, "the fixed-light street supports the Gol cockpit")
	var instruments := _car.get_node("Visuals/Body/Instruments")
	var face := instruments.get_child(0) as MeshInstance3D
	var dials := face.get_active_material(0) as ShaderMaterial
	_check(dials.get_shader_parameter("dial_print") is Texture2D and float(dials.get_shader_parameter("rpm")) > 0,
		"the cockpit renders its printed instrument scales and live tachometer")
	var speed_needle := instruments.get_node("SpeedNeedle") as MeshInstance3D
	var rev_needle := instruments.get_node("RevNeedle") as MeshInstance3D
	var rev_angle := -deg_to_rad(139.0 + 262.0 * float(dials.get_shader_parameter("rpm")))
	_check(speed_needle.mesh == rev_needle.mesh and instruments.has_node("InstrumentGlass")
		and absf(angle_difference(rev_needle.rotation.z, rev_angle)) < 0.002,
		"the mechanical needles align with the printed scale behind their acrylic cover")
	var body := _car.get_node("Visuals/Body") as MeshInstance3D
	for surface in body.mesh.get_surface_count():
		var base := body.mesh.surface_get_material(surface)
		if base.resource_name in ["Hatch1000_jacquard", "Hatch1000_control_ink"]:
			var installed := body.get_active_material(surface) as ShaderMaterial
			_check(installed != null and installed.shader != preload("res://assets/shaders/hatch_cabin_trim.gdshader")
				and installed.get_shader_parameter("finish") == (base as StandardMaterial3D).albedo_texture
				and bool(installed.get_shader_parameter("cutout_ink")) == (base.resource_name == "Hatch1000_control_ink"),
				"the economical cabin retains the original fabric or printed controls: " + base.resource_name)
	var camera: Camera3D = rig.camera
	var screen := camera.get_viewport().get_visible_rect().size
	var in_frame := true
	var glass_mount := Cockpit.mirror_mount().translated_local(Vector3.BACK * Cockpit.MIRROR_GLASS_DEPTH)
	for x: float in [-0.5, 0.5]:
		for y: float in [-0.5, 0.5]:
			var corner := glass_mount * Vector3(x * Cockpit.MIRROR_GLASS_SIZE.x, y * Cockpit.MIRROR_GLASS_SIZE.y, 0)
			var uv := camera.unproject_position(body.to_global(corner)) / screen
			in_frame = in_frame and Rect2(0.02, 0.02, 0.96, 0.94).has_point(uv)
	var hub: Vector3 = body.get_node("SteeringWheel").global_position
	var hub_uv := camera.unproject_position(hub) / screen
	_check(in_frame and hub_uv.y > 0.51 and hub_uv.y < 0.89, "the complete rear-view mirror and the steering wheel hub fit in the driving view")
	_check(float(dials.get_shader_parameter("trip_metres")) > 100.0, "the trip drums include distance covered from outside the cabin")
	Input.action_press("handbrake")
	await _frames(4)
	_check(dials.get_shader_parameter("parking_brake") == true, "the mechanical cluster lights its brake telltale while the handbrake is engaged")
	Input.action_release("handbrake")
	var overlay := hud.get_node("Overlay/Instruments")
	_check(overlay._from_seat, "the seat view leaves gear and road information on the compact HUD")
	Input.action_press("camera_back")
	await _frames(4)
	var shoulder := body.to_local(camera.global_position)
	_check(rig.is_cockpit_view() and (camera.cull_mask & rig.PLAYER_MESH_LAYER) != 0
		and shoulder.distance_to(Cockpit.DRIVER_EYE) < 0.32
		and -camera.global_basis.z.dot(body.global_basis.z) > 0.90,
		"looking back from the seat keeps the cabin visible and faces the rear window")
	Input.action_release("camera_back")
	await _frames(4)
	_check(camera.global_position.distance_to(body.to_global(Cockpit.DRIVER_EYE)) < 0.04
		and camera.global_basis.z.dot(body.global_basis.z) > 0.90,
		"releasing the rear view returns to the driver's eye behind the wheel")
	rig.view = rig.View.CHASE
	await _frames(5)
	_check(not overlay._from_seat and not instruments.visible, "leaving the seat restores the full external instruments")
	_check(world.get_node("DrivingAudio").has_node("Radio"), "the Gol keeps its radio and recorded audio")

	hud.set_paused(true)
	_check(root.gui_get_focus_owner() == hud.resume_button, "the pause menu focuses the resume action")
	hud.resume_button.pressed.emit()
	await _frames(2)
	_check(current_scene == world and not paused, "resume returns to the same street session")
	await FixtureAudio.drain(self)
	print("Rua das Jabuticabeiras: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _check_vegetation_visibility(street: Node) -> void:
	var foliage_meshes: Dictionary[Mesh, bool] = {}
	var has_distance_cutoff := false
	var has_foliage_lod := false
	for node in street.get_children():
		var geometry := node as GeometryInstance3D
		if geometry == null:
			continue
		var label := String(geometry.name)
		var material := geometry.material_override as ShaderMaterial
		var foliage := geometry is MultiMeshInstance3D and material != null and material.shader == Leaves
		if foliage or label.begins_with("Mata_") or label.begins_with("VegetacaoRasteira"):
			has_distance_cutoff = has_distance_cutoff or geometry.visibility_range_end > 0.0
		if not foliage:
			continue
		var mesh := (geometry as MultiMeshInstance3D).multimesh.mesh
		if foliage_meshes.has(mesh):
			continue
		foliage_meshes[mesh] = true
		var imported := ImporterMesh.from_mesh(mesh)
		for surface in imported.get_surface_count():
			has_foliage_lod = has_foliage_lod or imported.get_surface_lod_count(surface) > 0
	_check(not foliage_meshes.is_empty() and not has_distance_cutoff,
		"groves, canopies and verge plants stay visible without a fixed-distance cutoff")
	_check(not foliage_meshes.is_empty() and not has_foliage_lod,
		"foliage retains the same cards as the camera approaches")


func _check_graphics(world: Node, street: Node) -> void:
	var settings := root.get_node("WaveSettings")
	var sun := world.get_node("Sun") as DirectionalLight3D
	var environment: Environment = world.get_node("WorldEnvironment").environment
	var panorama := (environment.sky.sky_material as ShaderMaterial).get_shader_parameter("clouds") as Texture2D
	var pavement: ShaderMaterial = street.get_node("Pavement_0_32").mesh.surface_get_material(0)
	_check(panorama != null and panorama.resource_path.ends_with("ceu-diurno-da-serra.png")
		and panorama == pavement.get_shader_parameter("street_sky"),
		"the sky and wet road use the same daylight panorama")
	var asphalt := pavement.get_shader_parameter("albedo_map") as Texture2D
	_check(asphalt != null and asphalt.resource_path.ends_with("asfalto-brita-diurno.png")
		and pavement.get_shader_parameter("normal_texture") is Texture2D,
		"the asphalt packages its aggregate scan and relief")
	var road_finishes := pavement.get_shader_parameter("road_finishes") as Texture2D
	_check(road_finishes != null and road_finishes.resource_path.ends_with("materiais-da-pista.png")
		and pavement.get_shader_parameter("has_road_finishes")
		and pavement.get_shader_parameter("road_finishes_normal") is Texture2D,
		"wear, trench repairs, concrete and gutter sediment share their finished atlas")
	var body := world.get_node("PlayerCar/Visuals/Body") as MeshInstance3D
	var wheel := world.get_node("PlayerCar/Visuals/RearRight/Wheel") as MeshInstance3D
	_check(body.mesh.resource_path.ends_with("body_street.res") and wheel.mesh.resource_path.ends_with("wheel_street.res"),
		"the street drives the detailed Gol body and wheels")
	var enamel: ShaderMaterial
	var glass: ShaderMaterial
	var cabin_trim: ShaderMaterial
	for index in body.mesh.get_surface_count():
		var material := body.get_active_material(index) as ShaderMaterial
		if material != null and material.resource_name == "Hatch1000_paint":
			enamel = material
		elif material != null and material.resource_name == "Hatch1000_glass":
			glass = material
		elif material != null and material.resource_name == "Hatch1000_dashpad":
			cabin_trim = material
	_check(glass != null and glass.get_shader_parameter("cabin_panorama") == preload("res://assets/textures/hatch_1000/reflexo-interior.png")
		and glass.get_shader_parameter("tempered_mark") == preload("res://assets/textures/hatch_1000/gravura-vidro.png"),
		"the street glazing uses the baked cabin reflection and quarter-light etching")
	var lens := world.get_node("ChaseCamera")
	_check(enamel != null and enamel.get_shader_parameter("sky_panorama") == panorama
		and enamel.get_shader_parameter("street_radiance") == preload("res://assets/textures/hatch_1000/reflexos-da-rua.jpg")
		and enamel.get_shader_parameter("street_light_volume") == pavement.get_shader_parameter("street_light_volume")
		and is_equal_approx(lens.base_fov, 67.0),
		"the daylight car finish and closer driving lens are active on the street")
	var surface_bake: Texture2D = pavement.get_shader_parameter("surface_bake")
	_check(surface_bake != null and surface_bake.get_width() > 0, "the street packages its offline surface lighting")
	var light_volume: Texture2D = pavement.get_shader_parameter("street_light_volume")
	_check(surface_bake != null and surface_bake.get_height() >= 1600 and light_volume != null
		and pavement.get_shader_parameter("has_ground_sun"),
		"the shipped street carries the directional ground shadows and light volume")
	var pooled := Layout.position_at(16.55, 2.88)
	var dry := Layout.position_at(20.0, 0.0)
	_check(world._visual_road_wetness(pooled) > 0.70 and world._visual_road_wetness(dry) < 0.15,
		"tire spray samples the packaged puddles rather than covering the whole road")
	var sky := environment.sky.sky_material as ShaderMaterial
	var valley: Texture2D = sky.get_shader_parameter("valley")
	var nursery: Texture2D = sky.get_shader_parameter("nursery_hills")
	_check(valley != null and nursery != null and panorama != null, "the street packages both horizons and the daylight sky")

	settings.set_graphics_preset("economy")
	_check(not sun.shadow_enabled and pavement.get_shader_parameter("use_baked_shadow")
		and not pavement.get_shader_parameter("project_car_shadow")
		and not pavement.get_shader_parameter("material_detail") and not environment.ssao_enabled and not root.use_occlusion_culling,
		"economy uses baked shadows without the detail pass")
	settings.set_graphics_preset("high")
	var caster := street.find_children("Alvenaria_*", "MeshInstance3D", false, false).front() as MeshInstance3D
	_check(sun.shadow_enabled and not pavement.get_shader_parameter("use_baked_shadow")
		and not pavement.get_shader_parameter("project_car_shadow") and environment.ssao_enabled
		and caster.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and root.use_occlusion_culling,
		"quality uses live solar shadows and ambient occlusion")
	_check(settings.use_msaa() and not settings.graphics.adaptive_resolution and settings.graphics.resolution == "1920x1080",
		"quality uses native edge smoothing at a fixed 1080p target")
	_check(cabin_trim != null and cabin_trim.shader == preload("res://assets/shaders/hatch_cabin_trim.gdshader"),
		"quality restores the detailed trim shader")
	settings.set_graphics("dynamic_sun", false)
	_check(not sun.shadow_enabled and pavement.get_shader_parameter("use_baked_shadow")
		and pavement.get_shader_parameter("project_car_shadow")
		and caster.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"turning off live shadows selects the baked light and projected Gol shadow")
	settings.set_graphics_preset("medium")
	_check(not sun.shadow_enabled and not environment.ssao_enabled and settings.use_msaa()
		and pavement.get_shader_parameter("material_detail")
		and pavement.get_shader_parameter("project_car_shadow"),
		"balanced restores MSAA and baked sunlight with the projected Gol shadow")
	settings.set_graphics_preset("economy")


func _check_frontage_contacts(street: Node3D) -> void:
	var fronts := street.get_node("ColisoesDasFachadas") as StaticBody3D
	# The hardware shop has a closed shutter beside its display. Sweep the
	# production Gol above the threshold so contact can only come from the door.
	var station := 24.5
	var across := Layout.right(station)
	var yaw := atan2(-across.x, -across.y)
	var door := Layout.position_at(station, Layout.half_width(station) + Layout.SIDEWALK_WIDTH + 0.84, 0.13)
	var facade := Transform3D(Basis(Vector3.UP, yaw), door)
	var body := _car.get_node("Visuals/Body") as MeshInstance3D
	var bounds := body.transform * body.get_aabb()
	for angle: float in [0.0, PI, PI * 0.5]:
		var orientation := Basis(Vector3.UP, angle)
		var extent := Transform3D(orientation, Vector3.ZERO) * bounds
		var start := facade * Transform3D(orientation, Vector3(7.1 * 0.305, 0.86, 3.3))
		var impact := KinematicCollision3D.new()
		var hit := _car.test_move(start, -facade.basis.z * 4.0, impact)
		var skin_z := 3.3 - impact.get_travel().length() + extent.position.z
		_check(hit and impact.get_collider() == fronts and skin_z >= -0.15 and skin_z < 0.20,
			"the visible Gol stops at the shutter front, rear and side (angle %.2f, clearance %.3f m)" % [angle, skin_z])
	var parked := street.find_child("bakery_customer_*", false, false) as MultiMeshInstance3D
	var transform_3d: Transform3D = parked.transform * parked.multimesh.instance_transforms[0]
	var car_bounds := parked.multimesh.mesh.get_aabb()
	var space := fronts.get_world_3d().direct_space_state
	var tire_contact := true
	for side: float in [-1.0, 1.0]:
		for axle: float in [-1.179, 1.179]:
			var tire := transform_3d * Vector3(side * 0.68, -0.35, axle)
			var ray := PhysicsRayQueryParameters3D.create(tire + Vector3.UP * 0.10, tire - Vector3.UP * 0.10)
			ray.exclude = [street.get_node("StreetObjects").get_rid()]
			var ground := space.intersect_ray(ray)
			tire_contact = tire_contact and ground.get("collider") == street.get_node("StreetSupport") and absf(tire.y - ground.position.y) < 0.026
	_check(tire_contact, "all four parked tires meet the sloping asphalt")
	var service := street.find_child("service_car_*", false, false) as MultiMeshInstance3D
	var service_frame: Transform3D = service.transform * service.multimesh.instance_transforms[0]
	var envelope := BoxShape3D.new()
	envelope.size = Vector3(1.52, 0.48, 3.77)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = envelope
	query.transform = service_frame.translated_local(Vector3(0, 0.31, -0.04))
	query.exclude = [street.get_node("StreetObjects").get_rid()]
	_check(space.intersect_shape(query, 1).is_empty(), "the service car clears the workshop walls and workbench")
	var in_bay := true
	for corner in 8:
		var point := transform_3d * car_bounds.get_endpoint(corner)
		var road := Layout.coordinates(Vector2(point.x, point.z))
		in_bay = in_bay and road.x < Layout.half_width(road.y) - 0.05 and road.x > Layout.HALF_WIDTH
	_check(in_bay, "the entire parked car fits between the through lane and the curb of the widened square")
	var tires := street.find_child("bike_tire_*", false, false) as MultiMeshInstance3D
	var bike := AABB()
	for wheel: Transform3D in tires.multimesh.instance_transforms:
		var bounds_3d: AABB = (tires.transform * wheel) * tires.multimesh.mesh.get_aabb()
		bike = bounds_3d if bike.size == Vector3.ZERO else bike.merge(bounds_3d)
	bike = bike.grow(0.33)
	bike.size.y += 0.38
	var clear := true
	for pattern in ["planter_planter_*", "fern_fern_*", "hydrangea_hydrangea_*", "xanadu_xanadu_*"]:
		for node: MultiMeshInstance3D in street.find_children(pattern, "MultiMeshInstance3D", false, false):
			for placement: Transform3D in node.multimesh.instance_transforms:
				var plant: AABB = (node.transform * placement) * node.multimesh.mesh.get_aabb()
				clear = clear and not bike.intersects(plant)
	_check(clear, "the bicycle wheels, handlebars and basket clear the sidewalk plants")


func _supported(ground: StaticBody3D) -> bool:
	var space := ground.get_world_3d().direct_space_state
	for station in range(4, 154, 3):
		var edge := Layout.half_width(station)
		for offset: float in [-edge - 1.12, -1.63, 1.63, edge + 1.12]:
			var point := Layout.position_at(station, offset)
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.55, point - Vector3.UP * 0.26)
			ray.exclude = [_car.get_rid()]
			var hit := space.intersect_ray(ray)
			if hit.get("collider") != ground:
				return false
	return true


func _blocked(solids: StaticBody3D, first: float, last: float) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(Layout.position_at(first, 0.0, 0.85), Layout.position_at(last, 0.0, 0.85))
	ray.exclude = [_car.get_rid()]
	return solids.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") == solids


func _frames(count: int) -> void:
	for index in count:
		await physics_frame
		await process_frame


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: " + description)
	else:
		_failures += 1
		push_error("FAIL: " + description)
