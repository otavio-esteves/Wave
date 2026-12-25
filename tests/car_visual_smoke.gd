extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	InputSetup.configure()
	for action in ["accelerate", "brake", "headlights"]:
		InputMap.action_erase_events(action)
		Input.action_release(action)
	var scene := Node3D.new()
	root.add_child(scene)
	current_scene = scene
	var car: PlayerCar = load("res://scenes/cars/player_car.tscn").instantiate()
	car.position.y = 10
	scene.add_child(car)
	var stationary: PlayerCar = load("res://scenes/cars/player_car.tscn").instantiate()
	stationary.position = Vector3(10, 10, 0)
	scene.add_child(stationary)
	stationary.set_physics_process(false)
	var body := car.get_node("Visuals/Body") as MeshInstance3D
	_check_cabin_depth(body.mesh, preload("res://assets/models/hatch_1000/cabin_body_depth.res"))
	_check_cabin_depth(body.get_node("SteeringWheel").mesh, preload("res://assets/models/hatch_1000/cabin_steering_depth.res"))
	var shell := body.get_node("BodyShadow") as MeshInstance3D
	_check(shell.mesh.get_surface_count() == 1 and shell.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		and body.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"the inset shell casts the body shadow without projecting trim onto the enamel")
	# Trace through the seating area in the shadow proxy. A belt-high lid
	# across its box shell would darken the upholstery and cut through the cushions.
	var blockers := shell.mesh.generate_triangle_mesh()
	var seat_shadow := blockers.intersect_ray(Vector3(0.34, 0.75, 0.18), Vector3.DOWN)
	_check(not seat_shadow.is_empty() and seat_shadow.position.y < 0.0,
		"the cabin shadow proxy admits daylight down to the passenger footwell")
	var dash_shadow := blockers.intersect_segment(Vector3(-0.36, 0.70, -0.43), Vector3(-0.36, 0.20, -0.43))
	_check(not dash_shadow.is_empty() and dash_shadow.position.y < 0.49 and dash_shadow.position.y > 0.38,
		"the moulded dashboard shades the pedals from light through the windscreen")
	var engine_floor := blockers.intersect_segment(Vector3(0.0, 0.18, -1.06), Vector3(0.0, -0.35, -1.06))
	var cargo := blockers.intersect_segment(Vector3(0.39, 0.69, 1.22), Vector3(0.39, 0.30, 1.22))
	_check(not engine_floor.is_empty() and not cargo.is_empty(),
		"the body shadow closes the underpan between the wheel wells and the cargo bay behind the seat")
	var lamps: Dictionary = {}
	var valid_normals := true
	var has_window_lighting := false
	var has_bounce := false
	for surface in body.mesh.get_surface_count():
		var material := body.get_active_material(surface)
		lamps[material.resource_name] = material
		var arrays := body.mesh.surface_get_arrays(surface)
		if material.resource_name == "Hatch1000_dashpad" and arrays[Mesh.ARRAY_TEX_UV2] != null:
			var directions: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
			var exposed := false
			var enclosed := false
			for color: Color in arrays[Mesh.ARRAY_COLOR]:
				exposed = exposed or color.a > 0.30
				enclosed = enclosed or color.a < 0.08
			has_window_lighting = directions.size() == arrays[Mesh.ARRAY_VERTEX].size() and exposed and enclosed
			var format: int = body.mesh.surface_get_format(surface)
			var custom := (format >> Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) & Mesh.ARRAY_FORMAT_CUSTOM_MASK
			if (format & Mesh.ARRAY_FORMAT_CUSTOM0) and custom == Mesh.ARRAY_CUSTOM_R_FLOAT:
				var transfer: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
				for value in transfer:
					var rgb := int(value)
					if (rgb & 255) > 8 and ((rgb >> 8) & 255) > 8 and ((rgb >> 16) & 255) > 8:
						has_bounce = transfer.size() == directions.size()
						break
		for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			valid_normals = valid_normals and normal.is_finite() and absf(normal.length() - 1.0) < 0.02
	_check(has_window_lighting, "saved dash carries window directions and both exposed and recessed trim")
	_check(has_bounce, "the shipping dash retains diffuse interreflection after mesh simplification")
	_check(valid_normals, "saved body normals remain finite and normalized for lighting")
	var hollow_cabin := true
	for surface in body.mesh.get_surface_count():
		var material := body.get_active_material(surface)
		if material.resource_name != "Hatch1000_paint":
			continue
		var arrays := body.mesh.surface_get_arrays(surface)
		for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			# Sample the cabin between the scuttle and the base of the sloping hatch.
			if absf(vertex.x) < 0.5 and vertex.z > -0.62 and vertex.z < 1.60 and vertex.y > 0.35 and vertex.y < 0.48:
				hollow_cabin = false
	_check(hollow_cabin, "painted bonnet never passes through the visible cabin interior")
	_check(_wheel_openings_clear(body.mesh), "the painted arches leave all four wheels clear at sill height")
	var paint: ShaderMaterial = lamps.get("Hatch1000_paint")
	_check(lamps.has("Hatch1000_velour") and lamps.has("Hatch1000_headlining") and paint != null
		and paint.get_shader_parameter("paint_normal") != null,
		"authored cabin upholstery and paint finish survive offline mesh serialization")
	var upholstery := lamps.get("Hatch1000_jacquard") as StandardMaterial3D
	var mat := lamps.get("Hatch1000_floor_rubber") as StandardMaterial3D
	_check(mat != null and mat.normal_enabled and mat.roughness_texture == mat.normal_texture
		and _printed_area(body.mesh, "Hatch1000_floor_rubber", Rect2(0, 0, 1, 1)) > 1.95,
		"both shaped footwell mats keep the full tread and heel-rest UVs in the exported mesh")
	var sidewall := car.get_node("Visuals/RearRight/Wheel") as MeshInstance3D
	var has_sidewall_print := false
	for surface in sidewall.mesh.get_surface_count():
		var material := sidewall.get_active_material(surface) as StandardMaterial3D
		if material != null and material.resource_name == "Hatch1000_sidewall":
			has_sidewall_print = material.albedo_texture != null
	_check(upholstery != null and upholstery.albedo_texture != null and has_sidewall_print,
		"the shared car loads woven seat inserts and the tire sidewall print")
	_check(_passenger_cushion_depth(body.mesh) > 0.018,
		"the passenger cushion rises under the thighs and dips towards the hip seam")
	_check(_tunnel_clears_center_stack(body.mesh), "the transmission tunnel leaves the lower center stack visible from the driver's seat")
	_check(_has_center_stack_cover(body.mesh), "a recessed blanking plate spans the DIN opening below the heater sliders")
	_check(_carpet_clears_console(body.mesh), "the carpet sits below the moulded console ahead of the gear lever")
	_check(_dash_clears_side_glass(body.mesh), "both ends of the dashboard fit inside the quarter-lights")
	_check(_instrument_face_clear(body.mesh), "the dashboard and switch surround leave all three printed scales visible from the driver's eye")
	_check(_closed_seat_flank(body.mesh), "the right flank of the driver's backrest faces the cabin without missing triangles")
	var trim := lamps.get("Hatch1000_door_card") as StandardMaterial3D
	var ink := lamps.get("Hatch1000_control_ink") as StandardMaterial3D
	var pad := lamps.get("Hatch1000_dashpad") as StandardMaterial3D
	_check(trim != null and pad != null and trim.normal_enabled and pad.normal_enabled
		and trim.roughness_texture == trim.normal_texture and pad.roughness_texture == pad.normal_texture
		and pad.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_ALPHA,
		"door vinyl and dash grain load their packed normals and roughness")
	_check(ink != null and ink.albedo_texture != null and ink.albedo_texture.resource_path.ends_with("/console.png")
		and ink.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,
		"the heater sliders carry their printed airflow and temperature scales")
	var wheel := body.get_node("SteeringWheel") as MeshInstance3D
	var badge_uv_area := _printed_area(wheel.mesh, "Hatch1000_horn_badge", Rect2(0, 0, 1, 1))
	_check(_has_vent_depth(body.mesh) and badge_uv_area > 0.73, "four recessed vent assemblies retain both rows of blades and the horn medallion remains complete")
	var glass: ShaderMaterial = lamps.get("Hatch1000_glass")
	_check(glass != null and glass.shader == preload("res://assets/shaders/hatch_glass.gdshader") and glass.get_shader_parameter("dashboard_reflection") != null, "the common mesh carries curved Fresnel glazing independently of the headlight lenses")
	var tail: StandardMaterial3D = lamps.get("Hatch1000_tail_lamp")
	var reverse: StandardMaterial3D = lamps.get("Hatch1000_reverse_lamp")
	var front: StandardMaterial3D = lamps.get("Hatch1000_headlight_glass")
	var left := car.get_node("Visuals/Body/HeadlightLeft") as SpotLight3D
	var right := car.get_node("Visuals/Body/HeadlightRight") as SpotLight3D
	_check(front != null and front.emission_enabled and front.emission_energy_multiplier > 0 and left.visible and right.visible, "common vehicle starts with luminous lenses and two working headlights")
	Input.action_press("headlights")
	await _frames(2)
	_check(not left.visible and not right.visible and front.emission_energy_multiplier == 0, "headlight command disables both beams and lens emission")
	await _frames(3)
	_check(not car.headlights_on, "holding the headlight command never toggles repeatedly")
	_check(stationary.headlights_on and stationary.get_node("Visuals/Body/HeadlightLeft").visible, "headlight command leaves other cars' lights unchanged")
	car.reset_car()
	_check(not car.headlights_on, "vehicle reset preserves the chosen headlight state")
	Input.action_release("headlights")
	await _frames(2)
	Input.action_press("headlights")
	await _frames(2)
	Input.action_release("headlights")
	_check(left.visible and right.visible and front.emission_energy_multiplier > 0, "next headlight command restores beams and lens emission together")
	_check(tail != null and reverse != null, "saved car carries independent brake and reverse optics")
	if tail != null and reverse != null:
		await _frames(2)
		var resting := tail.emission_energy_multiplier
		Input.action_press("brake")
		await _frames(2)
		_check(tail.emission_energy_multiplier > resting * 5, "brake pedal illuminates both rear brake lenses")
		var other_body := stationary.get_node("Visuals/Body") as MeshInstance3D
		var isolated := true
		for surface in other_body.mesh.get_surface_count():
			var material := other_body.get_active_material(surface)
			if material.resource_name == "Hatch1000_tail_lamp":
				isolated = material != tail and material.emission_energy_multiplier == resting
		_check(isolated, "braking never changes another car's shared mesh material")
		Input.action_release("brake")
		car.velocity = Vector3.BACK * 3
		await _frames(2)
		_check(reverse.emission_energy_multiplier > 0 and tail.emission_energy_multiplier == resting, "backward motion enables reverse optics without holding brake lights")
		Input.action_press("accelerate")
		await _frames(2)
		_check(tail.emission_energy_multiplier > resting * 5, "braking backward with the forward pedal also lights the brake lenses")
		Input.action_release("accelerate")
		car.reset_car()
		_check(reverse.emission_energy_multiplier == 0, "reset immediately clears the reverse lights")
	for action in ["accelerate", "brake", "headlights"]:
		Input.action_release(action)
	scene.queue_free()
	await _frames(2)
	print("Car visuals: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _has_vent_depth(mesh: ArrayMesh) -> bool:
	# Each outlet has a nearer horizontal and a deeper vertical set of vanes.
	var centers := [-0.6085, -0.0555, 0.0595, 0.6025]
	for surface in mesh.get_surface_count():
		if mesh.surface_get_material(surface).resource_name != "Hatch1000_vent_vanes":
			continue
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for x: float in centers:
			var nearest := -INF
			var farthest := INF
			for p in vertices:
				if absf(p.x - x) < 0.047:
					nearest = maxf(nearest, p.z)
					farthest = minf(farthest, p.z)
			if nearest - farthest < 0.020:
				return false
		return true
	return false


func _trim_triangles(mesh: ArrayMesh, finish: String) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for surface in mesh.get_surface_count():
		if mesh.surface_get_material(surface).resource_name != finish:
			continue
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index in arrays[Mesh.ARRAY_INDEX]:
			faces.append(vertices[index])
	return faces


func _wheel_openings_clear(mesh: ArrayMesh) -> bool:
	var arches := {}
	var faces := _trim_triangles(mesh, "Hatch1000_paint")
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var center := (a + b + c) / 3.0
		if absf(center.x) < 0.67 or absf(absf(center.z) - 1.179) > 0.24:
			continue
		if center.y > 0.18 and center.y < 0.25:
			arches[Vector2i(int(signf(center.x)), int(signf(center.z)))] = true
		# A clamped lower semicircle creates a thin painted chord across the disc.
		if maxf(absf(a.y + 0.226), maxf(absf(b.y + 0.226), absf(c.y + 0.226))) < 0.001:
			return false
	return arches.size() == 4


func _dash_clears_side_glass(mesh: ArrayMesh) -> bool:
	var glass := TriangleMesh.new()
	if not glass.create_from_faces(_trim_triangles(mesh, "Hatch1000_glass")):
		return false
	var checked_left := false
	var checked_right := false
	for point in _trim_triangles(mesh, "Hatch1000_dashpad"):
		if absf(point.x) < 0.67 or point.y < 0.437 or point.z < -0.65 or point.z > -0.275:
			continue
		var start := Vector3(signf(point.x) * 0.85, point.y, point.z)
		var hit := glass.intersect_segment(start, Vector3(0, point.y, point.z))
		if hit.is_empty() or absf(hit.normal.x) < 0.8:
			continue
		if absf(hit.position.x) - absf(point.x) < 0.002:
			return false
		checked_left = checked_left or point.x < 0
		checked_right = checked_right or point.x > 0
	return checked_left and checked_right


func _instrument_face_clear(mesh: ArrayMesh) -> bool:
	const Cockpit = preload("res://scripts/vehicle/hatch_cockpit_layout.gd")
	var surround := TriangleMesh.new()
	var faces := _trim_triangles(mesh, "Hatch1000_dashpad")
	faces.append_array(_trim_triangles(mesh, "Hatch1000_vinyl"))
	faces.append_array(_trim_triangles(mesh, "Hatch1000_cabin_abs"))
	if not surround.create_from_faces(faces):
		return false
	for x: float in [-0.42, -0.25, 0.0, 0.25, 0.42]:
		for y: float in [-0.41, 0.0, 0.41]:
			var target := Cockpit.DIAL_CENTER + Vector3(x * Cockpit.DIAL_SIZE.x, y * Cockpit.DIAL_SIZE.y, 0.005)
			if not surround.intersect_segment(Cockpit.DRIVER_EYE, target).is_empty():
				return false
	return true


func _carpet_clears_console(mesh: ArrayMesh) -> bool:
	var carpet := TriangleMesh.new()
	var shell := TriangleMesh.new()
	if not carpet.create_from_faces(_trim_triangles(mesh, "Hatch1000_carpet")):
		return false
	if not shell.create_from_faces(_trim_triangles(mesh, "Hatch1000_dashpad")):
		return false
	# Sample the continuous plastic bridge between the ash receiver and the gaiter.
	for z: float in [-0.12, -0.10, -0.085, -0.065]:
		for x: float in [-0.05, 0.0, 0.05]:
			var start := Vector3(x, 0.36, z)
			var plastic := shell.intersect_ray(start, Vector3.DOWN)
			var cloth := carpet.intersect_ray(start, Vector3.DOWN)
			if plastic.is_empty() or cloth.is_empty() or cloth.position.y >= plastic.position.y:
				return false
	return true


func _closed_seat_flank(mesh: ArrayMesh) -> bool:
	var eye := Vector3(-0.42, 0.735, -0.282)
	var faces := _trim_triangles(mesh, "Hatch1000_velour")
	var cloth := TriangleMesh.new()
	if not cloth.create_from_faces(faces):
		return false
	for flank: Vector3 in [Vector3(-0.498, 0.553, 0.417), Vector3(-0.505, 0.546, 0.403), Vector3(-0.512, 0.545, 0.390)]:
		var ray := (flank - eye).normalized()
		var hit := cloth.intersect_ray(eye, ray)
		if hit.is_empty() or eye.distance_to(hit.position) > 0.8:
			return false
		var face: int = hit.face_index * 3
		var winding := (faces[face + 1] - faces[face]).cross(faces[face + 2] - faces[face])
		if winding.dot(ray) <= 0.0:
			return false
	return true


func _has_center_stack_cover(mesh: ArrayMesh) -> bool:
	var fascia := TriangleMesh.new()
	if not fascia.create_from_faces(_trim_triangles(mesh, "Hatch1000_cabin_abs")):
		return false
	# A continuous face sits behind the lower bezel across the width of the DIN opening.
	for y: float in [0.284, 0.294, 0.304]:
		for x: float in [-0.084, -0.045, 0.005, 0.046, 0.082]:
			var hit := fascia.intersect_segment(Vector3(x, y, -0.18), Vector3(x, y, -0.25))
			if hit.is_empty() or hit.normal.z < 0.98:
				return false
			if hit.position.z < -0.222 or hit.position.z > -0.212:
				return false
	return true


func _tunnel_clears_center_stack(mesh: ArrayMesh) -> bool:
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i).resource_name != "Hatch1000_carpet":
			continue
		var points: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for p in points:
			if absf(p.x) < 0.08 and p.z > -0.29 and p.z < -0.185 and p.y > 0.247:
				return false
	return true


func _passenger_cushion_depth(mesh: ArrayMesh) -> float:
	var thigh := -INF
	var hip := INF
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i).resource_name != "Hatch1000_jacquard":
			continue
		var arrays := mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for j in points.size():
			var p := points[j]
			if absf(p.x - 0.35) > 0.027 or p.y > 0.37 or normals[j].y < 0.55:
				continue
			if p.z > 0.15 and p.z < 0.24:
				thigh = maxf(thigh, p.y)
			elif p.z > 0.39 and p.z < 0.46:
				hip = minf(hip, p.y)
	return thigh - hip


func _printed_area(mesh: ArrayMesh, label: String, tile: Rect2) -> float:
	var area := 0.0
	for surface in mesh.get_surface_count():
		if mesh.surface_get_material(surface).resource_name != label:
			continue
		var arrays := mesh.surface_get_arrays(surface)
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var a := uv[indices[i]]
			var b := uv[indices[i + 1]]
			var c := uv[indices[i + 2]]
			if tile.has_point((a + b + c) / 3.0):
				area += absf((b - a).cross(c - a)) * 0.5
	return area


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame
		await process_frame

func _check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		push_error("FAIL: " + message)

# Keep the shipped depth resources in sync when the Gol is regenerated.
func _check_cabin_depth(source: ArrayMesh, depth: ArrayMesh) -> void:
	var expected := 0
	for surface in source.get_surface_count():
		var label := source.surface_get_material(surface).resource_name.trim_prefix("Hatch1000_")
		if label not in ["glass", "headlight_glass", "wiper", "control_ink", "optic_cover"]:
			expected += source.surface_get_array_index_len(surface)
	_check(depth.get_surface_count() == 1 and depth.surface_get_array_index_len(0) == expected,
		"the local sun map renders every opaque triangle in one surface: " + source.resource_path)
