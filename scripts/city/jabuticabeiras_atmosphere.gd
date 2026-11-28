extends Node3D

const FINISH = preload("res://assets/shaders/jabuticabeiras/photographic_finish.gdshader")
const VALLEY_MIST = preload("res://assets/shaders/jabuticabeiras/valley_mist.gdshader")
const CONTACT_OCCLUSION = preload("res://assets/shaders/jabuticabeiras/contact_occlusion.gdshader")

var _finish: CanvasLayer
var _contacts: MeshInstance3D
var _mist: Array[MeshInstance3D] = []
var _built := false


func build() -> void:
	_make_mist(Vector3(-11.6, 3.4, -222.3), Vector3(55.0, 2.35, 39.0), 0.007)
	_make_mist(Vector3(16.0, 4.8, -262.0), Vector3(63.0, 1.76, 38.0), 0.004)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		_make_contact_pass()
	_make_finish()
	_built = true


func _make_mist(site: Vector3, extent: Vector3, density: float) -> void:
	var volume := SphereMesh.new()
	volume.radius = 0.5
	volume.height = 1.0
	volume.radial_segments = 16
	volume.rings = 8
	var material := ShaderMaterial.new()
	material.shader = VALLEY_MIST
	material.render_priority = 3
	material.set_shader_parameter("concentration", density)
	var mist := MeshInstance3D.new()
	mist.name = "NeblinaDoVale"
	mist.mesh = volume
	mist.material_override = material
	mist.layers = 1
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.position = site
	mist.scale = extent * 2.0
	mist.hide()
	add_child(mist, true)
	_mist.append(mist)


func _make_finish() -> void:
	_finish = CanvasLayer.new()
	_finish.name = "CameraFinish"
	_finish.layer = 0
	var screen := ColorRect.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tone := ShaderMaterial.new()
	tone.shader = FINISH
	screen.material = tone
	add_child(_finish)
	_finish.add_child(screen)
	_finish.hide()


func _make_contact_pass() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var occlusion := ShaderMaterial.new()
	occlusion.shader = CONTACT_OCCLUSION
	occlusion.render_priority = -100
	_contacts = MeshInstance3D.new()
	_contacts.name = "StreetContactOcclusion"
	_contacts.mesh = quad
	_contacts.material_override = occlusion
	_contacts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_contacts.custom_aabb = AABB(Vector3(-360, -100, -360), Vector3(720, 520, 720))
	_contacts.hide()
	add_child(_contacts)


func apply(photo: bool) -> void:
	if not _built:
		return
	for mist in _mist:
		mist.visible = photo
	if _contacts != null:
		_contacts.visible = photo
	_finish.visible = photo
