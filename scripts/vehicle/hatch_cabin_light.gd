extends RefCounted

const FINISH := preload("res://assets/shaders/hatch_cabin_trim.gdshader")
const SURFACES := ["dashpad", "grip", "cabin_abs", "headlining", "velour", "jacquard", "carpet", "floor_rubber",
	"door_card", "vinyl", "horn_badge", "controls", "vent_vanes", "visor_trim", "control_ink", "horn_lettering"]
static var _variants: Dictionary[String, Shader] = {}


# Keep the mesh's authored albedo, tangent relief, roughness and baked contact
# shadow while allowing the sun and moon to enter through the modelled glass.
static func install(part: MeshInstance3D, street_radiance: Texture2D, detailed: bool, car: PlayerCar) -> void:
	for i in part.mesh.get_surface_count():
		var src := part.get_active_material(i) as StandardMaterial3D
		if src == null:
			continue
		var trim := src.resource_name.trim_prefix("Hatch1000_")
		if not trim in SURFACES:
			continue
		var finish := ShaderMaterial.new()
		var cutout := trim == "control_ink"
		finish.shader = _finish_shader(detailed, cutout)
		finish.resource_name = src.resource_name
		var channels: int = part.mesh.surface_get_format(i)
		finish.set_shader_parameter("directional_bake", bool(channels & Mesh.ARRAY_FORMAT_TEX_UV2))
		var custom := (channels >> Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) & Mesh.ARRAY_FORMAT_CUSTOM_MASK
		finish.set_shader_parameter("bounce_bake", bool(channels & Mesh.ARRAY_FORMAT_CUSTOM0) and custom == Mesh.ARRAY_CUSTOM_R_FLOAT)
		finish.set_shader_parameter("uses_street_sky", street_radiance != null)
		if street_radiance != null:
			finish.set_shader_parameter("street_radiance", street_radiance)
			finish.set_shader_parameter("irradiance_map", preload("res://assets/textures/hatch_1000/luz-da-cabine.png"))
		else:
			car.bind_environment_capture(finish)
		finish.set_shader_parameter("finish", src.albedo_texture)
		finish.set_shader_parameter("dye", src.albedo_color)
		finish.set_shader_parameter("polish", src.metallic_specular)
		finish.set_shader_parameter("surface_roughness", src.roughness)
		if trim == "grip" and part.name == &"SteeringWheel":
			finish.set_shader_parameter("steering_grip", true)
			finish.set_shader_parameter("cabin_panorama", load("res://assets/textures/hatch_1000/reflexo-interior.png"))
		finish.set_shader_parameter("cloth", trim in ["velour", "jacquard", "carpet", "headlining"])
		finish.set_shader_parameter("cutout_ink", cutout)
		finish.set_shader_parameter("object_grain", src.uv1_triplanar)
		finish.set_shader_parameter("grain_scale", src.uv1_scale)
		if src.normal_texture != null:
			finish.set_shader_parameter("grain", src.normal_texture)
			finish.set_shader_parameter("grain_strength", src.normal_scale)
			finish.set_shader_parameter("packed_roughness", src.roughness_texture != null
				and src.roughness_texture == src.normal_texture and src.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_ALPHA)
		part.set_surface_override_material(i, finish)


static func set_material_detail(part: MeshInstance3D, enabled: bool) -> void:
	for surface in part.mesh.get_surface_count():
		var finish := part.get_surface_override_material(surface) as ShaderMaterial
		if finish != null and is_trim_shader(finish.shader):
			var shader := _finish_shader(enabled, finish.get_shader_parameter("cutout_ink"))
			if shader != finish.shader:
				finish.shader = shader


static func is_trim_shader(shader: Shader) -> bool:
	return shader == FINISH or _variants.find_key(shader) != null


static func _finish_shader(detailed: bool, cutout: bool) -> Shader:
	var defines := "" if detailed else "#define WAVE_COMPACT_TRIM\n"
	if cutout and detailed:
		defines += "#define WAVE_PRINTED_CONTROLS\n"
	if defines.is_empty():
		return FINISH
	if not _variants.has(defines):
		var shader := Shader.new()
		shader.code = defines + FINISH.code
		_variants[defines] = shader
	return _variants[defines]
