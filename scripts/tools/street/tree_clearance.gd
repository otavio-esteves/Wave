extends RefCounted

# Clearance includes the foliage shader's wind displacement.
const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")
const MARGIN := 0.48
const CELL := 0.64
const MESH_MARGIN := 0.20
# Each folded foliage card has four triangles. A bound spanning several
# branchlets also encloses the open space between their tips.
const SPRAY_INDICES := 12

var volumes: Array[Dictionary] = []
var _architecture: Dictionary[Vector3i, bool] = {}


func clear() -> void:
	volumes.clear()
	_architecture.clear()


func capture_architecture(map: Node) -> void:
	_architecture.clear()
	for node in map.get_children():
		if not node is MeshInstance3D:
			continue
		if not String(node.name).begins_with("Alvenaria_") and node.name != &"VidrosDoViveiro":
			continue
		var points: PackedVector3Array = node.mesh.get_faces()
		var frame: Transform3D = node.transform
		for index in range(0, points.size(), 3):
			var a := frame * points[index]
			var b := frame * points[index + 1]
			var c := frame * points[index + 2]
			var center := (a + b + c) / 3.0
			# The lower slabs around the nursery and lookout support the trees.
			# Vertical surfaces in the same area still act as obstacles above the slab.
			var highest := maxf(a.y, maxf(b.y, c.y))
			if highest < Layout.grade(-center.z) + 0.73:
				continue
			_rasterize(a, b, c)


func _rasterize(a: Vector3, b: Vector3, c: Vector3) -> void:
	var ab := a.distance_squared_to(b)
	var bc := b.distance_squared_to(c)
	var ca := c.distance_squared_to(a)
	if maxf(ab, maxf(bc, ca)) <= CELL * CELL * 1.15:
		var box := AABB(a, Vector3.ZERO).expand(b).expand(c).grow(MESH_MARGIN)
		var lower := _cell_at(box.position)
		var upper := _cell_at(box.end)
		for z in range(lower.z, upper.z + 1):
			for y in range(lower.y, upper.y + 1):
				for x in range(lower.x, upper.x + 1):
					_architecture[Vector3i(x, y, z)] = true
		return
	if ab >= bc and ab >= ca:
		var midpoint := (a + b) * 0.5
		_rasterize(a, midpoint, c)
		_rasterize(midpoint, b, c)
	elif bc >= ca:
		var midpoint := (b + c) * 0.5
		_rasterize(a, b, midpoint)
		_rasterize(a, midpoint, c)
	else:
		var midpoint := (c + a) * 0.5
		_rasterize(a, b, midpoint)
		_rasterize(midpoint, b, c)


static func _cell_at(point: Vector3) -> Vector3i:
	return Vector3i((point / CELL).floor())


func _hits_architecture(bounds: AABB) -> bool:
	var lower := _cell_at(bounds.position)
	var upper := _cell_at(bounds.end)
	for z in range(lower.z, upper.z + 1):
		for y in range(lower.y, upper.y + 1):
			for x in range(lower.x, upper.x + 1):
				if _architecture.has(Vector3i(x, y, z)):
					return true
	return false


func add(frame: Transform3D, local_bounds: AABB) -> void:
	volumes.append({
		"local_bounds": local_bounds.grow(MARGIN),
		"inverse": frame.affine_inverse(),
		"world_bounds": frame * local_bounds.grow(MARGIN),
	})


# Adjacent triangles in the library mesh belong to the same trunk ring or
# leaf spray. Test small groups so a clear gap in the crown stays clear.
static func mesh_bounds(mesh: Mesh, indices_per_part := 72) -> Array[AABB]:
	var bounds: Array[AABB] = []
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for group in range(0, indices.size(), indices_per_part):
			var box := AABB(vertices[indices[group]], Vector3.ZERO)
			for index in range(group + 1, mini(group + indices_per_part, indices.size())):
				box = box.expand(vertices[indices[index]])
			bounds.append(box)
	return bounds


func fits(frame: Transform3D, tree: AABB, parts: Array[AABB] = []) -> bool:
	if not avoids(volumes, frame, tree, parts):
		return false
	return clears_architecture(frame, tree, parts)


func clears_architecture(frame: Transform3D, tree: AABB, parts: Array[AABB] = []) -> bool:
	if not _hits_architecture(frame * tree):
		return true
	if parts.is_empty():
		return false
	for part in parts:
		if _hits_architecture(frame * part):
			return false
	return true


static func avoids(obstacles: Array[Dictionary], frame: Transform3D, tree: AABB,
		parts: Array[AABB] = []) -> bool:
	var world := frame * tree
	for volume in obstacles:
		var bounds: AABB = volume.world_bounds
		if not bounds.intersects(world):
			continue
		var inverse: Transform3D = volume.inverse
		var local: AABB = volume.local_bounds
		var relative := inverse * frame
		if not local.intersects(relative * tree):
			continue
		if parts.is_empty():
			return false
		for part in parts:
			if local.intersects(relative * part):
				return false
	return true


# Prune whole sprays at the facade. The trunk, forks and fruit retain their
# complete geometry. The UVs and the color variation of each remaining spray
# stay paired with the same library vertices.
func trim_sprays(mesh: ArrayMesh, frame: Transform3D) -> ArrayMesh:
	var sprays := mesh_bounds(mesh, SPRAY_INDICES)
	var arrays := mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in sprays.size():
		if fits(frame, sprays[i]):
			kept.append_array(indices.slice(i * SPRAY_INDICES, (i + 1) * SPRAY_INDICES))
	if kept.size() == indices.size():
		return mesh
	if kept.is_empty():
		push_error("No crown foliage fits at %s" % frame.origin)
		return mesh
	arrays[Mesh.ARRAY_INDEX] = kept
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.surface_set_material(0, mesh.surface_get_material(0))
	return result
