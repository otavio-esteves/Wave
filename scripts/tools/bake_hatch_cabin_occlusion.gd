extends RefCounted

# Offline visibility through the actual window openings. The result travels
# with the car. RGB holds contact shade, alpha the sky visibility and UV2
# the octahedral direction of the light reaching the trim through the glass.
# CUSTOM0 stores indirect sky light reflected off the surrounding materials.
const TRIM := ["dashpad", "cabin_abs", "grip", "door_card", "controls", "headlining",
	"jacquard", "velour", "vinyl", "carpet", "floor_rubber", "vent_vanes", "visor_trim",
	"control_ink", "horn_badge", "horn_lettering"]
const SAMPLE_COUNT := 40

var shell := TriangleMesh.new()
var hemisphere := PackedVector3Array()
var bounce_hemisphere := PackedVector3Array()
var face_albedo := PackedVector3Array()
var patch_exposure: Dictionary[Vector4, float] = {}

class Transfer:
	var direction: Vector2
	var contact: float
	var sky: float
	var bounce: Color


func _init() -> void:
	hemisphere = _cosine_rays(SAMPLE_COUNT)
	bounce_hemisphere = _cosine_rays(16)


func _cosine_rays(count: int) -> PackedVector3Array:
	var rays := PackedVector3Array()
	for i in count:
		var r := sqrt((i + 0.5) / count)
		var angle := i * 2.39996323
		rays.append(Vector3(r * cos(angle), sqrt(1.0 - r * r), r * sin(angle)))
	return rays


func collect_shell(mesh: ArrayMesh) -> void:
	var faces := PackedVector3Array()
	face_albedo.clear()
	patch_exposure.clear()
	for surface in mesh.get_surface_count():
		var name := mesh.surface_get_material(surface).resource_name
		if name in ["Hatch1000_glass", "Hatch1000_headlight_glass"]:
			continue
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var pigment := _surface_tint(mesh.surface_get_material(surface))
		for i in range(0, indices.size(), 3):
			var tint := Color.WHITE
			if not colors.is_empty():
				tint = (colors[indices[i]] + colors[indices[i + 1]] + colors[indices[i + 2]]) / 3.0
			var albedo := (pigment * tint).srgb_to_linear()
			face_albedo.append(Vector3(albedo.r, albedo.g, albedo.b))
			for corner in 3:
				faces.append(vertices[indices[i + corner]])
	shell.create_from_faces(faces)


# The broad bounce depends on the mean dye of the struck surface. Grain
# stays in the material texture and does not alias into the transfer field.
func _surface_tint(mat: Material) -> Color:
	var finish := mat as StandardMaterial3D
	if finish == null:
		return Color("7e7880")
	var color := finish.albedo_color
	if finish.albedo_texture != null:
		var swatch := finish.albedo_texture.get_image()
		if swatch != null and not swatch.is_empty():
			if swatch.is_compressed():
				swatch.decompress()
			swatch.resize(1, 1, Image.INTERPOLATE_LANCZOS)
			color *= swatch.get_pixel(0, 0)
	return color


func apply(mesh: ArrayMesh, offset := Vector3.ZERO) -> ArrayMesh:
	var result := ArrayMesh.new()
	var samples: Dictionary[Vector4, Transfer] = {}
	for surface in mesh.get_surface_count():
		var material := mesh.surface_get_material(surface)
		var arrays := mesh.surface_get_arrays(surface)
		if material.resource_name.trim_prefix("Hatch1000_") in TRIM:
			var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var directions := PackedVector2Array()
			directions.resize(positions.size())
			var indirect := PackedByteArray()
			indirect.resize(positions.size() * 4)
			for i in positions.size():
				var n := normals[i].octahedron_encode() * 1023.0
				var p := positions[i] + offset
				# UV splits and material borders share a lighting sample.
				var key := Vector4(p.x, p.y, p.z, roundf(n.x) + 1024.0 * roundf(n.y))
				if not samples.has(key):
					samples[key] = _visibility(p, normals[i])
				var sample := samples[key]
				directions[i] = sample.direction
				indirect[i * 4] = sample.bounce.r8
				indirect[i * 4 + 1] = sample.bounce.g8
				indirect[i * 4 + 2] = sample.bounce.b8
				indirect[i * 4 + 3] = 255
				var shade := sample.contact
				if material.resource_name == "Hatch1000_controls":
					# The photographed recesses already contain their local shadows.
					shade = lerpf(shade, 1.0, 0.55)
				colors[i] = Color(colors[i].r * shade, colors[i].g * shade, colors[i].b * shade, sample.sky)
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_TEX_UV2] = directions
			arrays[Mesh.ARRAY_CUSTOM0] = indirect
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(surface, material)
		result.surface_set_name(surface, mesh.surface_get_name(surface))
	return result


func _visibility(point: Vector3, normal: Vector3) -> Transfer:
	var tangent := normal.cross(Vector3.UP if absf(normal.y) < 0.87 else Vector3.RIGHT).normalized()
	var bitangent := tangent.cross(normal)
	var start := point + normal * 0.002
	var bounce := Vector3.ZERO
	var exposure := 0.0
	var sky := 0.0
	var bent := normal * 0.35
	for sample in hemisphere:
		var ray := tangent * sample.x + normal * sample.y + bitangent * sample.z
		var hit := shell.intersect_ray(start, ray)
		if hit.is_empty():
			var weight := 0.80 + 0.20 * maxf(0.0, ray.y)
			exposure += weight
			sky += weight
			bent += ray * weight
		else:
			var distance := start.distance_to(hit.position)
			bounce += face_albedo[hit.face_index] * _patch_light(hit.position, hit.normal)
			# Nearby objects occlude strongly. Light still bounces off the
			# back of a seat or the opposite side of the cabin.
			exposure += 0.47 * smoothstep(0.0, 0.37, distance) + 0.19 * smoothstep(0.37, 1.20, distance)
	var transfer := Transfer.new()
	transfer.direction = bent.normalized().octahedron_encode()
	transfer.contact = lerpf(0.56, 1.10, exposure / SAMPLE_COUNT)
	transfer.sky = sky / SAMPLE_COUNT
	bounce /= SAMPLE_COUNT
	# Store in display transfer space to preserve precision in dark recesses.
	transfer.bounce = Color(bounce.x, bounce.y, bounce.z).linear_to_srgb()
	return transfer


# Incoming diffuse light at the first ray hit. Nearby points on the same
# surface share a sample, keeping the two-segment bake affordable.
func _patch_light(point: Vector3, normal: Vector3) -> float:
	var cell := (point * 24.0).round()
	var oct := (normal.octahedron_encode() * 15.0).round()
	var key := Vector4(cell.x, cell.y, cell.z, oct.x + 16.0 * oct.y)
	if patch_exposure.has(key):
		return patch_exposure[key]
	var tangent := normal.cross(Vector3.UP if absf(normal.y) < 0.87 else Vector3.RIGHT).normalized()
	var bitangent := tangent.cross(normal)
	var start := point + normal * 0.002
	var light := 0.0
	for sample in bounce_hemisphere:
		var ray := tangent * sample.x + normal * sample.y + bitangent * sample.z
		if shell.intersect_ray(start, ray).is_empty():
			light += 0.80 + 0.20 * maxf(0.0, ray.y)
	light /= bounce_hemisphere.size()
	patch_exposure[key] = light
	return light


# Run after simplification, when all LODs share their final vertex buffers.
# GLES on Godot 4.7 only exposes red from a four-byte normalized custom
# attribute. A float stores every 24-bit integer exactly and takes the same
# four bytes. The shader decodes RGB per vertex, before interpolation.
static func pack_bounce(source: ArrayMesh) -> ArrayMesh:
	var surfaces: Array = source.get("_surfaces")
	for surface: Dictionary in surfaces:
		var format: int = surface.format
		if not (format & Mesh.ARRAY_FORMAT_CUSTOM0):
			continue
		var material: Material = surface.material
		if material == null or material.resource_name.trim_prefix("Hatch1000_") not in TRIM:
			continue
		var custom := (format >> Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) & Mesh.ARRAY_FORMAT_CUSTOM_MASK
		if custom != Mesh.ARRAY_CUSTOM_RGBA8_UNORM:
			continue
		var count: int = surface.vertex_count
		var stride := RenderingServer.mesh_surface_get_format_attribute_stride(format, count)
		var offset := RenderingServer.mesh_surface_get_format_offset(format, count, Mesh.ARRAY_CUSTOM0)
		var buffer: PackedByteArray = surface.attribute_data
		for i in count:
			var at := i * stride + offset
			var rgb := buffer[at] | (buffer[at + 1] << 8) | (buffer[at + 2] << 16)
			buffer.encode_float(at, float(rgb))
		surface.attribute_data = buffer
		surface.format = format | (Mesh.ARRAY_CUSTOM_R_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var packed := ArrayMesh.new()
	packed.set("_surfaces", surfaces)
	packed.resource_name = source.resource_name
	return packed


# The local sun map only needs positions. Weld the opaque surfaces once at
# build time so each moving part can be drawn with a single depth material.
static func save_depth_mesh(source: ArrayMesh, path: String) -> Error:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in source.get_surface_count():
		var label := source.surface_get_material(i).resource_name.trim_prefix("Hatch1000_")
		if label in ["glass", "headlight_glass", "wiper", "control_ink", "optic_cover"]:
			continue
		var arrays := source.surface_get_arrays(i)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if source.surface_get_array_index_len(i) > 0:
			for index: int in arrays[Mesh.ARRAY_INDEX]:
				surface.add_vertex(vertices[index])
		else:
			for point in vertices:
				surface.add_vertex(point)
	surface.index()
	surface.optimize_indices_for_cache()
	return ResourceSaver.save(surface.commit(), path, ResourceSaver.FLAG_COMPRESS)
