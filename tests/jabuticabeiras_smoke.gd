extends SceneTree

const STREET := "res://scenes/city/jabuticabeiras/drive_jabuticabeiras.tscn"
const Cockpit = preload("res://scripts/vehicle/hatch_cockpit_layout.gd")
const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const TreeClearance = preload("res://scripts/tools/street/tree_clearance.gd")
const Bark = preload("res://assets/shaders/jabuticabeiras/bark.gdshader")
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
	_check(startup == "res://scenes/ui/main_menu.tscn", "Wave opens at the main menu")
	if change_scene_to_file(startup) != OK:
		quit(1)
		return
	await scene_changed
	var street_choice := current_scene.get_node_or_null("%Street") as Button
	if street_choice == null:
		quit(1)
		return
	_check(root.gui_get_focus_owner() == current_scene.get_node("%Gol"), "the menu focuses the Gol first")
	street_choice.pressed.emit()
	await scene_changed
	if current_scene.scene_file_path != STREET:
		quit(1)
		return
	FixtureInput.isolate()
	var world := current_scene
	var street := world.get_node("Street")
	_car = world.get_node("PlayerCar")
	await _frames(17)
	var chase_arm := world.get_node("ChaseCamera/SpringArm3D") as SpringArm3D
	_check(chase_arm.rotation.y < -0.60 and Layout.SPAWN_STATION < 32.2,
		"the driving camera starts behind the left quarter before the crossing")
	_check(street.get_meta("street_length") == Layout.LENGTH, "the baked map uses the playable street length")
	_check_coastal_frontage(street)
	var glass := street.get_node_or_null("PadariaVitrine") as MeshInstance3D
	var shelves := street.get_node_or_null("PadariaPrateleiras") as MeshInstance3D
	_check(glass != null and shelves != null and glass.position.distance_to(shelves.position) > 1.0,
		"the bakery display packages its glass and recessed interior")
	_check_market_display(street)
	var driving_camera := world.get_node("ChaseCamera/SpringArm3D/Camera3D") as Camera3D
	_check(glass != null and driving_camera.is_position_in_frustum(glass.global_position),
		"the opening chase view frames the bakery display before the Gol starts moving")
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
	_check_tree_library(street)
	_check_tree_clearance(street)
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
		and _blocked(street.get_node("StreetObjects"), Layout.LENGTH - 1.4, Layout.LENGTH + 1.4),
		"the nursery and the coastal gate bound both ends of the street")
	_check(not _blocked(street.get_node("StreetObjects"), 152.0, 158.0),
		"the coastal bend remains drivable through the old terrace")
	var water := street.get_node_or_null("Baia") as MeshInstance3D
	var verge := Layout.half_width(139.0) + Layout.SIDEWALK_WIDTH
	var fence_ray := PhysicsRayQueryParameters3D.create(Layout.position_at(139.0, -verge + 0.6, 0.76),
		Layout.position_at(139.0, -verge - 0.85, 0.76))
	_check(water != null and water.global_position.y < Layout.grade(139.0) - 10.0
		and street.get_world_3d().direct_space_state.intersect_ray(fence_ray).get("collider") == street.get_node("StreetObjects"),
		"the timber fence follows the left sidewalk above the bay")
	_check_frontage_contacts(street)
	_check_graphics(world, street)

	# The side sign faces the approaching driver before the front of the shop
	# is visible around the bend. Check it from the production moving camera.
	var produce_sign: Label3D
	for sign_node in street.find_children("*", "Label3D", false, false):
		var sign := sign_node as Label3D
		if sign.text == "HORTIFRÚTI":
			produce_sign = sign
			break
	var saw_grocer := false
	var stayed_on_road := true
	var furthest := Layout.SPAWN_STATION
	for tick in 1650:
		var point := Vector2(_car.global_position.x, _car.global_position.z)
		var site := Layout.coordinates(point)
		furthest = maxf(furthest, site.y)
		if not saw_grocer and produce_sign != null and site.y >= 110.0 and site.y < 130.0:
			var to_eye := driving_camera.global_position - produce_sign.global_position
			saw_grocer = (driving_camera.is_position_in_frustum(produce_sign.global_position)
				and to_eye.dot(produce_sign.global_basis.z) > 0.0 and to_eye.length() < produce_sign.visibility_range_end)
		if site.y > 174.0:
			break
		stayed_on_road = stayed_on_road and _car.is_on_floor() and _car.surface_name == "asfalto"
		var look_ahead := clampf(_car.get_speed_kmh() * 0.21 + 4.0, 6.0, 11.5)
		var aim := Layout.position_at(site.y + look_ahead, Layout.SPAWN_OFFSET)
		var heading := Vector2(-_car.global_basis.z.x, -_car.global_basis.z.z).normalized()
		var steering := clampf(heading.angle_to(Vector2(aim.x, aim.z) - point) * 3.1, -1.0, 1.0)
		var speed := lerpf(37.0, 14.0, smoothstep(160.0, 173.0, site.y))
		var pedal := clampf((speed - _car.get_speed_kmh()) * 0.18, -1.0, 1.0)
		Input.action_press("steer_left", maxf(-steering, 0.0))
		Input.action_press("steer_right", maxf(steering, 0.0))
		Input.action_press("accelerate", maxf(pedal, 0.0))
		Input.action_press("brake", maxf(-pedal, 0.0))
		await _frames(1)
	for action in ["steer_left", "steer_right", "accelerate", "brake"]:
		Input.action_release(action)
	_check(furthest > 174.0 and stayed_on_road and Layout.grade(50.0) - Layout.grade(155.0) > 6.0,
		"the Gol follows the downhill coastal bend on asphalt")
	_check(saw_grocer, "the driver sees the uphill return of the corner grocery on the coastal approach")
	_check(absf(chase_arm.rotation.y) < 0.02, "the departure orbit settles behind the moving car")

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
	var speed_needle := instruments.get_node("SpeedNeedle") as MeshInstance3D
	var fuel := instruments.get_node("FuelNeedle") as MeshInstance3D
	var coolant := instruments.get_node("TemperatureNeedle") as MeshInstance3D
	_check(dials.get_shader_parameter("dial_print") is Texture2D and instruments.has_node("InstrumentGlass")
		and is_zero_approx(speed_needle.position.x) and fuel.position.x < 0 and coolant.position.x > 0
		and fuel.scale.x < speed_needle.scale.x and coolant.scale.x < speed_needle.scale.x,
		"the central speedometer sits between the smaller fuel and coolant gauges behind the acrylic cover")
	var previous_velocity := _car.velocity
	_car.velocity = _car.global_basis.x * (100.0 / 3.6)
	instruments._process(2.0)
	_check(absf(angle_difference(speed_needle.rotation.z, -deg_to_rad(270.0))) < 0.002
		and absf(angle_difference(float(dials.get_shader_parameter("pointer_angle")), -speed_needle.rotation.z)) < 0.002,
		"at 100 km/h the pointer and its shadow reach the midpoint of the 200 km/h scale")
	_car.velocity = previous_velocity
	instruments._process(2.0)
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
	hud.set_paused(true)
	hud.buttons.get_node("MainMenu").pressed.emit()
	await scene_changed
	_check(current_scene.scene_file_path == startup and not paused, "the street returns to a usable main menu")
	print("Rua das Jabuticabeiras: %d checks, %d failures" % [_checks, _failures])
	quit(int(_failures > 0))


func _check_market_display(street: Node) -> void:
	var stock := street.get_node_or_null("ExpositorDaMercearia") as MeshInstance3D
	if stock == null or stock.mesh == null:
		_check(false, "the corner shop packages its produce")
		return
	var mesh := stock.mesh
	var finish := mesh.surface_get_material(0) as ShaderMaterial
	_check(finish != null and finish.get_shader_parameter("skin_albedo") == preload("res://assets/textures/jabuticabeiras/cascas-da-feira.jpg"),
		"the produce uses the skin texture on the modeled fruit")
	# A printed crate has at most two surface directions. Check the range
	# of normals per crop so a single display card cannot satisfy the test.
	var arrays := mesh.surface_get_arrays(0)
	var surfaces: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var directions := [0, 0, 0, 0]
	for i in normals.size():
		var crop := floori(surfaces[i].x + 0.001)
		if crop < 0 or crop >= directions.size():
			continue
		var n := normals[i]
		var axis := n.abs().max_axis_index()
		directions[crop] |= 1 << (axis * 2 + int(n[axis] > 0.0))
	_check(directions == [63, 63, 63, 63], "tomatoes, potatoes, oranges and bananas have rounded surfaces on every axis")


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


func _check_tree_library(street: Node) -> void:
	var trees := 0
	var blossoms := 0
	var fruiting := 0
	var fused_trunks := 0
	var placed := 0
	var matching_materials := 0
	var street_lit := 0
	var shoot_colors := 0
	var shaded_trees := 0
	var mature := 0
	var stair_shade := false
	const LIBRARY := "res://assets/models/trees/"
	for file in DirAccess.get_files_at(LIBRARY):
		if not file.ends_with(".scn"):
			continue
		trees += 1
		var sample := (load(LIBRARY + file) as PackedScene).instantiate()
		var canopy := sample.get_node("Copa") as MeshInstance3D
		var wood := sample.get_node("Tronco") as MeshInstance3D
		var bark_material := wood.material_override as ShaderMaterial
		if bark_material != null and bark_material.shader == Bark and wood.mesh.get_surface_count() == 2:
			var data := wood.mesh.surface_get_arrays(0)
			var grain: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
			if (grain.size() == wood.mesh.surface_get_array_len(0)
					and bark_material.get_shader_parameter("bark_albedo") is Texture2D
					and bark_material.get_shader_parameter("bark_normal") is Texture2D
					and bark_material.get_shader_parameter("bark_response") is Texture2D):
				fused_trunks += 1
		var material := canopy.material_override as ShaderMaterial
		var id := file.trim_suffix(".scn").replace("-", "_")
		var baked := street.find_child("crown_" + id + "_*", false, false) as MultiMeshInstance3D
		var trunk := street.find_child("bark_" + id + "_*", false, false) as MultiMeshInstance3D
		if material.get_shader_parameter("flowers"):
			blossoms += 1
		elif baked != null:
			var size := _visible_tree_size(baked)
			var frame: Transform3D = baked.transform * baked.multimesh.instance_transforms[0]
			var location := Layout.coordinates(Vector2(frame.origin.x, frame.origin.z))
			if size.x >= 6.45 and size.y >= 4.5:
				mature += 1
			if absf(location.y - 32.0) < 2.0 and location.x > 0.0:
				stair_shade = size.x > 7.8 and size.y > 5.0
		if sample.has_node("Jabuticabas") and street.find_child("fruit_" + id + "_*", false, false) != null:
			fruiting += 1
		if baked != null and trunk != null:
			placed += 1
		if baked != null and trunk != null and baked.multimesh.mesh.surface_get_array_len(0) == canopy.mesh.surface_get_array_len(0):
			var shoots = canopy.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
			if shoots is PackedVector2Array and shoots == baked.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
				shoot_colors += 1
			var finish := baked.material_override as ShaderMaterial
			if finish.get_shader_parameter("has_street_light"):
				street_lit += 1
			var baked_bark := trunk.material_override as ShaderMaterial
			if (baked_bark != null and finish.get_shader_parameter("has_canopy_light") and baked_bark.get_shader_parameter("has_canopy_light")
					and _has_canopy_light(baked.multimesh.mesh) and _has_canopy_light(trunk.multimesh.mesh)):
				shaded_trees += 1
			if (finish.get_shader_parameter("leaf_spray") == material.get_shader_parameter("leaf_spray")
					and material.get_shader_parameter("branch_spray") is Texture2D
					and finish.get_shader_parameter("branch_spray") == material.get_shader_parameter("branch_spray")
					and baked_bark != null and baked_bark.shader == Bark and bark_material != null
					and baked_bark.get_shader_parameter("bark_albedo") == bark_material.get_shader_parameter("bark_albedo")
					and baked_bark.get_shader_parameter("bark_normal") == bark_material.get_shader_parameter("bark_normal")
					and baked_bark.get_shader_parameter("bark_response") == bark_material.get_shader_parameter("bark_response")):
				matching_materials += 1
		sample.free()
	_check(trees == 15 and blossoms == 3, "the library contains twelve jabuticabeiras and three flowering ipês")
	_check(placed == trees and fruiting == 4, "all library trees and four fruit sets are baked into the street")
	_check(matching_materials == trees, "planted crowns and trunks carry their original botanical material maps")
	_check(street_lit == trees, "every planted crown receives the street lighting volume")
	_check(shaded_trees == trees, "sunlight filters through each planted crown onto the leaves and wood")
	_check(shoot_colors == 15, "the street preserves the library's shoot colors in every canopy")
	_check(fused_trunks == 15, "all fifteen models package fused bark, grain coordinates and lighting response maps")
	_check(stair_shade and mature >= 8, "a mature tree shades the staircase and full crowns frame the neighborhood")
	_check_coastal_trees(street)


func _check_coastal_trees(street: Node) -> void:
	var count := 0
	var rooted_on_bank := true
	var adult_gaps := [false, false, false]
	var stations := [98.8, 125.4, 158.3]
	for tree: MultiMeshInstance3D in street.find_children("crown_jabuticabeira_*", "MultiMeshInstance3D", false, false):
		for i in tree.multimesh.instance_count:
			var frame: Transform3D = tree.transform * tree.multimesh.instance_transforms[i]
			var location := Layout.coordinates(Vector2(frame.origin.x, frame.origin.z))
			if location.x >= 0.0 or location.y < 90.0 or location.y > 175.0:
				continue
			count += 1
			var size := _visible_tree_size(tree, i)
			var road := Layout.grade(location.y)
			rooted_on_bank = rooted_on_bank and location.x < -Layout.paving_edge(location.y) and frame.origin.y + size.x > road + 4.0
			# The bluff begins at the lookout. The first tree grows on its approach.
			if location.y >= 104.0:
				rooted_on_bank = rooted_on_bank and frame.origin.y < road - 0.65
			for gap in stations.size():
				if absf(location.y - stations[gap]) < 2.0 and size.x >= 9.5 and size.y >= 9.3:
					adult_gaps[gap] = true
	_check(count == 6 and rooted_on_bank, "%d jabuticabeiras frame the bend outside the paved walk" % count)
	_check(not adult_gaps.has(false), "broad mature crowns occupy the three openings along the coastal bend")


func _has_canopy_light(mesh: Mesh) -> bool:
	var data = mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	if not data is PackedByteArray or data.size() != 4 * mesh.surface_get_array_len(0):
		return false
	var low := 255
	var high := 0
	for i in range(0, data.size(), 4):
		low = mini(low, data[i])
		high = maxi(high, data[i])
	return high - low > 40


func _visible_tree_size(tree: MultiMeshInstance3D, instance_index := 0) -> Vector2:
	var frame: Transform3D = tree.transform * tree.multimesh.instance_transforms[instance_index]
	var station := Layout.coordinates(Vector2(frame.origin.x, frame.origin.z)).y
	var across := Layout.right(station)
	var arrays := tree.multimesh.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var height := 0.0
	var left := INF
	var right := -INF
	for index in indices:
		var point := frame.basis * points[index]
		var x := across.dot(Vector2(point.x, point.z))
		left = minf(left, x)
		right = maxf(right, x)
		height = maxf(height, point.y)
	return Vector2(height, right - left)


func _check_tree_clearance(street: Node) -> void:
	var obstacles: Array[Dictionary] = []
	obstacles.assign(street.get_meta("tree_clearance_volumes", []))
	var structures := TreeClearance.new()
	structures.capture_architecture(street)
	var tested := 0
	var background_trees := 0
	var bay_is_open := true
	var intrusions := PackedStringArray()
	for node in street.get_children():
		if not node is MultiMeshInstance3D:
			continue
		var label := String(node.name)
		var detailed := label.begins_with("crown_") or label.begins_with("bark_") or label.begins_with("fruit_")
		if not detailed and not label.begins_with("distant_") and not label.begins_with("Mata_"):
			continue
		var mesh: Mesh = node.multimesh.mesh
		var bounds := mesh.get_aabb()
		var parts: Array[AABB] = []
		if label.begins_with("crown_"):
			parts = TreeClearance.mesh_bounds(mesh, TreeClearance.SPRAY_INDICES)
		elif label.begins_with("distant_crown_"):
			parts = TreeClearance.mesh_bounds(mesh, 6)
			background_trees += node.multimesh.instance_count
		elif detailed or label.begins_with("distant_bark_"):
			parts = TreeClearance.mesh_bounds(mesh)
		for placement: Transform3D in node.multimesh.instance_transforms:
			tested += 1
			var frame: Transform3D = node.transform * placement
			if label.begins_with("distant_crown_"):
				var site := Layout.coordinates(Vector2(frame.origin.x, frame.origin.z))
				if site.x < 0.0 and site.y >= 90.0:
					bay_is_open = false
			if (not TreeClearance.avoids(obstacles, frame, bounds, parts)
					or not structures.clears_architecture(frame, bounds, parts)):
				intrusions.append(label)
	var description := "%d tree mesh placements clear the building volumes and rendered masonry" % tested
	if not intrusions.is_empty():
		description += " (intersections in %s)" % ", ".join(intrusions)
	_check(obstacles.size() >= 60 and tested >= 30 and intrusions.is_empty(), description)
	_check(background_trees == 33 and bay_is_open, "the inland groves leave the coastal view open")


func _check_graphics(world: Node, street: Node) -> void:
	var settings := root.get_node("WaveSettings")
	var sun := world.get_node("Sun") as DirectionalLight3D
	var environment: Environment = world.get_node("WorldEnvironment").environment
	var panorama := (environment.sky.sky_material as ShaderMaterial).get_shader_parameter("clouds") as Texture2D
	var pavement: ShaderMaterial = street.get_node("Pavement_0_32").mesh.surface_get_material(0)
	_check(panorama != null and panorama.resource_path.ends_with("ceu-velado-da-serra.png")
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
	var sidewalk: ShaderMaterial = street.get_node("Pavement_6_32").mesh.surface_get_material(0)
	var stones := sidewalk.get_shader_parameter("mosaic_stones") as Texture2D
	_check(stones != null and stones.get_image().has_mipmaps(),
		"the Portuguese pavement packages its stone pattern and bevels with distance filtering")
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
		and enamel.get_shader_parameter("street_light_volume") == pavement.get_shader_parameter("street_light_volume"),
		"the car finish uses the street daylight, reflections and indirect lighting")
	_check(is_equal_approx(lens.base_fov, 66.0) and is_equal_approx(lens.height, 1.76),
		"the street uses the lower chase camera and wider view of the facades")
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

	var bark_node := street.find_child("bark_jabuticabeira_aberta_*", false, false) as MultiMeshInstance3D
	var bark := bark_node.material_override as ShaderMaterial
	settings.set_graphics_preset("economy")
	var economy_bark: bool = not bark.get_shader_parameter("use_relief")
	_check(not sun.shadow_enabled and pavement.get_shader_parameter("use_baked_shadow")
		and not pavement.get_shader_parameter("project_car_shadow")
		and not pavement.get_shader_parameter("material_detail") and not environment.ssao_enabled and not root.use_occlusion_culling,
		"economy uses baked shadows without the detail pass")
	settings.set_graphics_preset("high")
	_check(economy_bark and bark.get_shader_parameter("use_relief"), "graphics presets control bark relief")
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


func _check_coastal_frontage(street: Node3D) -> void:
	var left_vista := true
	var right_verandas := 0
	var final_villa := false
	var row_houses := [false, false]
	for contact: CollisionShape3D in street.get_node("ColisoesDasFachadas").get_children():
		var shape := contact.shape as ConcavePolygonShape3D
		var site := Layout.coordinates(Vector2(contact.position.x, contact.position.z))
		if absf(site.x) > 14.0 or shape == null:
			continue
		if site.x < 0.0 and site.y > 97.0 and site.y < Layout.LENGTH - 1.0:
			left_vista = false
		elif site.y > 32.0 and site.y < 48.0:
			row_houses[int(site.x > 0.0)] = true
		elif site.x > 0.0 and site.y > 95.0 and site.y <= Layout.LENGTH:
			var projection := shape.get_debug_mesh().get_aabb().end.z
			if projection > 3.0:
				right_verandas += 1
				final_villa = final_villa or (site.y > 158.0 and site.y < 178.0)
	_check(row_houses.all(func(present: bool) -> bool: return present), "both rows of townhouses line the street past the stairs")
	_check(left_vista and right_verandas >= 2 and final_villa, "the coastal bend opens to the left and has recessed veranda houses with walled gardens on the right")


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
	for station in range(4, int(Layout.LENGTH), 3):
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
