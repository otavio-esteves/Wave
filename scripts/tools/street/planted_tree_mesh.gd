extends RefCounted

const MeshLods = preload("res://scripts/tools/bake_mesh_lods.gd")

# Work in a tree-sized local frame: +X faces the buildings and Z follows the curb.
# Expressing the limited reach on the building side separately lets the same
# crown grow out over the street while its trunk stays rooted in the tree pit.
const WOOD_RADIUS := 0.055

var _turn: Basis
var _facade_scale: float
var _road_scale: float
var depth_scale: float
var _crown_base: float
var _stem_scale: float
var _crown_scale: float
var _planted_base: float
var _original_span: Vector2
var _planted_span: Vector2


func _init(canopy: Mesh, span: Vector3, bottom: float, angle: float, facade_reach: float) -> void:
	_turn = Basis(Vector3.UP, deg_to_rad(angle))
	var vertices: PackedVector3Array = canopy.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bounds := AABB(_turn * vertices[0], Vector3.ZERO)
	for vertex in vertices:
		bounds = bounds.expand(_turn * vertex)
	_original_span = Vector2(bounds.position.x, bounds.end.x)
	_planted_span = Vector2(facade_reach - span.x, facade_reach) / span.y
	_planted_base = bottom / span.y
	_crown_base = bounds.position.y
	_stem_scale = _planted_base / _crown_base
	_crown_scale = (1.0 - _planted_base) / bounds.size.y
	depth_scale = span.z / (bounds.size.z * span.y)
	_facade_scale = (facade_reach / span.y - WOOD_RADIUS) / (bounds.end.x - WOOD_RADIUS)
	_road_scale = ((span.x - facade_reach) / span.y - WOOD_RADIUS) / (-bounds.position.x - WOOD_RADIUS)


func _scale_at(p: Vector3) -> Vector3:
	var across := 1.0
	if p.x > WOOD_RADIUS:
		across = _facade_scale
	elif p.x < -WOOD_RADIUS:
		across = _road_scale
	return Vector3(across, _stem_scale if p.y < _crown_base else _crown_scale, depth_scale)


func point(vertex: Vector3) -> Vector3:
	var p := _turn * vertex
	var core := clampf(p.x, -WOOD_RADIUS, WOOD_RADIUS)
	var scale := _scale_at(p)
	return Vector3(core + (p.x - core) * scale.x,
		minf(p.y, _crown_base) * _stem_scale + maxf(0.0, p.y - _crown_base) * _crown_scale,
		p.z * scale.z)


func shade_radius(center: Vector3, radius: float) -> float:
	var scale := _scale_at(_turn * center)
	return radius * sqrt(scale.x * scale.z)


# Sample the fine woody twigs once. Replacing densely layered terminal leaves
# with foliage attached farther inboard also changes the real baked shadow.
func _twig_anchors(wood: ArrayMesh) -> PackedVector3Array:
	var cells: Dictionary[Vector3i, Vector3] = {}
	if wood.get_surface_count() < 2:
		return PackedVector3Array()
	var points: PackedVector3Array = wood.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	for p in points:
		var key := Vector3i((p / 0.025).floor())
		if not cells.has(key):
			cells[key] = p
	return PackedVector3Array(cells.values())


func bake_sprays(source: ArrayMesh, wood: ArrayMesh) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var raw: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var vertices := raw.duplicate()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var leaf_scale := sqrt(_crown_scale * depth_scale)
	var twigs := _twig_anchors(wood)
	var rng := RandomNumberGenerator.new()
	rng.seed = 14427
	# A folded spray has six vertices and four triangles, emitted by _cluster.
	for start in range(0, indices.size(), 12):
		var card := PackedInt32Array([indices[start], indices[start + 1], indices[start + 2],
			indices[start + 5], indices[start + 7], indices[start + 8]])
		var left := card[0]
		var right := card[0]
		for i in card:
			if (_turn * raw[i]).x < (_turn * raw[left]).x:
				left = i
			if (_turn * raw[i]).x > (_turn * raw[right]).x:
				right = i
		var x_min := (_turn * raw[left]).x
		var x_max := (_turn * raw[right]).x
		var planted_left := point(raw[left]).x
		var planted_right := point(raw[right]).x
		var across := (planted_right - planted_left) / maxf(0.00001, x_max - x_min)
		across = clampf(across, 0.78 * leaf_scale, 1.25 * leaf_scale)
		# Whole branches have their stem at the bottom center of the picture.
		# The four smaller sprigs start near the lower left of their atlas tile.
		var whole_branch := uv[card[0]].x > 1.5
		var anchor := raw[card[2]] if whole_branch else raw[card[3]].lerp(raw[card[2]], 0.24)
		var road_reach := x_min / _original_span.x
		var facade_reach := x_max / _original_span.y
		var tip := raw[left] if road_reach > facade_reach else raw[right]
		# Hold the original outline at the rim, and the twig attachment inside.
		var pivot := anchor.lerp(tip, smoothstep(0.65, 1.0, maxf(road_reach, facade_reach)))
		var x_shift := point(pivot).x - (_turn * pivot).x * across
		# Slide a widened spray inward if needed. Give each spray its own
		# limit so the leaves still taper near the edge of the crown.
		x_shift = clampf(x_shift, lerpf(_planted_span.x, planted_left, 0.45) - x_min * across,
			lerpf(_planted_span.y, planted_right, 0.45) - x_max * across)
		var scale := Vector3(across, _crown_scale, depth_scale)
		var attachment := point(anchor)
		attachment.x = (_turn * anchor).x * across + x_shift
		# Keep the uppermost and outermost sprays at the silhouette. Move some
		# of the overlapping tips onto actual twigs near the forks. The lower
		# shoots arch out over the branch and dip under their own weight.
		var shade_anchor := attachment
		var lower_shoot := rng.randf() < (0.48 if whole_branch else 0.31) and maxf(road_reach, facade_reach) < 0.94
		if lower_shoot and not twigs.is_empty():
			var desired := anchor.lerp(Vector3(0, anchor.y - 0.23, 0), rng.randf_range(0.25, 0.58))
			var nearest := anchor
			var distance := desired.distance_squared_to(anchor)
			for twig in twigs:
				var d := desired.distance_squared_to(twig)
				if d < distance:
					distance = d
					nearest = twig
			shade_anchor = point(nearest)
		var sprig_scale := rng.randf_range(0.80, 1.18) if whole_branch else rng.randf_range(0.74, 1.03)
		var hang := rng.randf_range(0.11, 0.49) if lower_shoot else rng.randf_range(0.03, 0.20)
		var dome := Vector3(shade_anchor.x, (shade_anchor.y - lerpf(_planted_base, 1.0, 0.44)) * 1.37, shade_anchor.z)
		dome = (dome.normalized() + Vector3.UP * 0.35).normalized()
		for i in card:
			vertices[i] = point(raw[i])
			vertices[i].x = (_turn * raw[i]).x * across + x_shift
			var twig_offset := (vertices[i] - attachment) * sprig_scale
			vertices[i] = shade_anchor + twig_offset - Vector3.UP * Vector2(twig_offset.x, twig_offset.z).length() * hang
			var face := ((_turn * normals[i]) / scale).normalized()
			normals[i] = face.lerp(dome, 0.53).normalized()
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.surface_set_material(0, source.surface_get_material(0))
	return result


func bake(source: ArrayMesh) -> ArrayMesh:
	var lods := ImporterMesh.from_mesh(source)
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		for i in vertices.size():
			var scale := _scale_at(_turn * vertices[i])
			vertices[i] = point(vertices[i])
			normals[i] = ((_turn * normals[i]) / scale).normalized()
			if not tangents.is_empty():
				var j := 4 * i
				var tangent := (_turn * Vector3(tangents[j], tangents[j + 1], tangents[j + 2]) * scale).normalized()
				tangents[j] = tangent.x
				tangents[j + 1] = tangent.y
				tangents[j + 2] = tangent.z
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		if not tangents.is_empty():
			arrays[Mesh.ARRAY_TANGENT] = tangents
		result.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, [], MeshLods.index_levels(lods, surface))
		result.surface_set_material(surface, source.surface_get_material(surface))
	return result
