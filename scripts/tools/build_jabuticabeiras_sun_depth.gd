extends RefCounted

const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const GroundShadow = preload("res://scripts/tools/build_jabuticabeiras_ground_shadow.gd")
const BakedMultiMesh = preload("res://scripts/city/baked_multimesh.gd")
const DENSITY := 12.0
const EMPTY := -512.0

var sun := Layout.SUN_DIRECTION.normalized()
var across := Vector3.RIGHT.slide(sun).normalized()
var up := sun.cross(across).normalized()
var origin := Vector2.ZERO
var size := Vector2i.ZERO
var _depth := PackedFloat32Array()
var _masks: Dictionary[Texture2D, Image] = {}
var _mask_reader := GroundShadow.new()


func bake(map: Node3D) -> ImageTexture:
	var bounds := Rect2(_plane(Layout.position_at(-8.0, -22.0, -4.0)), Vector2.ZERO)
	for station in range(-8, int(Layout.LENGTH) + 13, 4):
		for offset: float in [-22.0, 22.0]:
			for lift: float in [-4.0, 18.0]:
				bounds = bounds.expand(_plane(Layout.position_at(station, offset, lift)))
	origin = bounds.position.floor() - Vector2.ONE
	size = Vector2i(((bounds.end - origin + Vector2.ONE) * DENSITY).ceil())
	_depth.resize(size.x * size.y)
	_depth.fill(EMPTY)
	for node in map.get_children():
		var label := str(node.name)
		if node is MeshInstance3D and (label.begins_with("Alvenaria_") or node.has_meta("bake_occluder")):
			_mesh(node.mesh, node.transform)
		elif node is MultiMeshInstance3D and node.multimesh is BakedMultiMesh:
			var crown := label.begins_with("crown_") or label.begins_with("ipe_crown_")
			var solid := label.begins_with("bark_") or label.begins_with("ipe_boughs_") or label.begins_with("bananeira_")
			if crown or solid:
				var foliage := node.material_override as ShaderMaterial if crown else null
				for matrix in node.multimesh.instance_transforms:
					_mesh(node.multimesh.mesh, node.transform * matrix, foliage)
	var image := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RF, _depth.to_byte_array())
	image.convert(Image.FORMAT_RH)
	_depth.clear()
	_masks.clear()
	return ImageTexture.create_from_image(image)


func apply(material: ShaderMaterial, texture: ImageTexture) -> void:
	material.set_shader_parameter("facade_sun_depth", texture)
	material.set_shader_parameter("sun_direction", sun)
	material.set_shader_parameter("sun_atlas_u", Vector4(across.x, across.y, across.z, origin.x))
	material.set_shader_parameter("sun_atlas_v", Vector4(up.x, up.y, up.z, origin.y))
	material.set_shader_parameter("sun_texels_per_meter", DENSITY)
	material.set_shader_parameter("has_facade_sun", true)


func _plane(p: Vector3) -> Vector2:
	return Vector2(p.dot(across), p.dot(up))


func _mask(texture: Texture2D) -> Image:
	if texture == null:
		return null
	if not _masks.has(texture):
		_masks[texture] = _mask_reader._alpha_image(texture)
	return _masks[texture]


func _mesh(mesh: Mesh, frame: Transform3D, foliage: ShaderMaterial = null) -> void:
	var leaf: Image
	var branch: Image
	var cutoff := 0.33
	if foliage != null:
		leaf = _mask(foliage.get_shader_parameter("leaf_spray"))
		branch = _mask(foliage.get_shader_parameter("branch_spray"))
		cutoff = 0.38 if foliage.get_shader_parameter("flowers") else 0.33
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if leaf != null else PackedVector2Array()
		var pixels := PackedVector2Array()
		var depth := PackedFloat32Array()
		pixels.resize(vertices.size())
		depth.resize(vertices.size())
		for i in vertices.size():
			var world := frame * vertices[i]
			pixels[i] = (_plane(world) - origin) * DENSITY
			depth[i] = sun.dot(world)
		var count := vertices.size() if indices.is_empty() else indices.size()
		for it in range(0, count, 3):
			var a := it if indices.is_empty() else indices[it]
			var b := it + 1 if indices.is_empty() else indices[it + 1]
			var c := it + 2 if indices.is_empty() else indices[it + 2]
			var heights := Vector3(depth[a], depth[b] - depth[a], depth[c] - depth[a])
			if leaf == null:
				_triangle(pixels[a], pixels[b], pixels[c], heights)
			else:
				var use_branch := branch != null and uv[a].x > 1.5
				var local := uv[a] - Vector2(2.0, 0.0) if use_branch else uv[a]
				_triangle(pixels[a], pixels[b], pixels[c], heights, branch if use_branch else leaf,
					local, uv[b] - uv[a], uv[c] - uv[a], cutoff)


func _triangle(a: Vector2, b: Vector2, c: Vector2, heights: Vector3, mask: Image = null,
		uv := Vector2.ZERO, uv_b := Vector2.ZERO, uv_c := Vector2.ZERO, cutoff := 0.33) -> void:
	var ab := b - a
	var ac := c - a
	var area := ab.cross(ac)
	if absf(area) < 0.002:
		return
	var first := Vector2i((a.min(b).min(c) - Vector2(0.5, 0.5)).ceil()).clamp(Vector2i.ZERO, size)
	var end := Vector2i((a.max(b).max(c) + Vector2(0.5, 0.5)).floor() + Vector2.ONE).clamp(Vector2i.ZERO, size)
	var extent := Vector2(mask.get_size() - Vector2i.ONE) if mask != null else Vector2.ZERO
	for y in range(first.y, end.y):
		var row := y * size.x
		for x in range(first.x, end.x):
			var delta := Vector2(x + 0.5, y + 0.5) - a
			var wb := delta.cross(ac) / area
			var wc := ab.cross(delta) / area
			if wb < 0.0 or wc < 0.0 or wb + wc > 1.0:
				continue
			var value := heights.x + heights.y * wb + heights.z * wc
			if value <= _depth[row + x]:
				continue
			if mask != null:
				var texel := (uv + uv_b * wb + uv_c * wc).clamp(Vector2.ZERO, Vector2.ONE)
				if mask.get_pixelv(Vector2i(texel * extent)).a < cutoff:
					continue
			_depth[row + x] = value
