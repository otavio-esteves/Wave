extends RefCounted

const MeshLods = preload("res://scripts/tools/bake_mesh_lods.gd")
const CELL := 0.46

# Optical depth through the crown, seen from the sun or the open sky. Integrate
# projected leaf area along each column once, then sample it on leaves and wood.
class DepthField:
	var frame: Basis
	var origin: Vector3
	var size: Vector3i
	var transmission := PackedFloat32Array()

	func _init(canopy: ArrayMesh, planted: Basis, light: Vector3) -> void:
		var right := light.cross(Vector3.FORWARD).normalized()
		frame = Basis(right, light.cross(right), light).transposed() * planted
		var arrays := canopy.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var bounds := AABB(Vector3.ZERO, Vector3.ZERO)
		for i in vertices.size():
			vertices[i] = frame * vertices[i] / CELL
			bounds = bounds.expand(vertices[i])
		origin = bounds.position.floor() - Vector3.ONE * 2.0
		size = Vector3i(bounds.end.ceil() - origin) + Vector3i.ONE * 3
		transmission.resize(size.x * size.y * size.z)
		for n in range(0, indices.size(), 3):
			var a := vertices[indices[n]] - origin
			var b := vertices[indices[n + 1]] - origin
			var c := vertices[indices[n + 2]] - origin
			var area := absf((b - a).cross(c - a).z) * 0.5
			var opacity := 0.34 if uv[indices[n]].x > 1.5 else 0.46
			# Three stratified samples integrate sub-texel tips without aliasing.
			var center := (a + b + c) / 3.0
			for corner: Vector3 in [a, b, c]:
				var cell := Vector3i(center.lerp(corner, 0.50).floor())
				transmission[_index(cell)] += area * opacity / 3.0
		for y in size.y:
			for x in size.x:
				var depth := 0.0
				for z in range(size.z - 1, -1, -1):
					var i := _index(Vector3i(x, y, z))
					depth += transmission[i]
					transmission[i] = exp(-depth)

	func _index(p: Vector3i) -> int:
		return (p.z * size.y + p.y) * size.x + p.x

	func sample(vertex: Vector3) -> float:
		# Sample just towards the light so a leaf does not occlude itself.
		var pos := frame * vertex / CELL - origin + Vector3(-0.5, -0.5, 0.55)
		if pos.x < 0.0 or pos.y < 0.0 or pos.x >= size.x - 1 or pos.y >= size.y - 1 or pos.z >= size.z - 1:
			return 1.0
		pos.z = maxf(pos.z, 0.0)
		var cell := Vector3i(pos.floor())
		var f := pos - Vector3(cell)
		var layers := Vector2.ZERO
		for dz in 2:
			var i := _index(cell + Vector3i(0, 0, dz))
			layers[dz] = lerpf(lerpf(transmission[i], transmission[i + 1], f.x),
				lerpf(transmission[i + size.x], transmission[i + size.x + 1], f.x), f.y)
		return lerpf(layers.x, layers.y, f.z)


var _sun: DepthField
var _sky: DepthField


func _init(canopy: ArrayMesh, planted: Basis, sunlight: Vector3) -> void:
	_sun = DepthField.new(canopy, planted, sunlight.normalized())
	_sky = DepthField.new(canopy, planted, Vector3.UP)


func apply(mesh: ArrayMesh) -> ArrayMesh:
	var result := ArrayMesh.new()
	var lods := ImporterMesh.from_mesh(mesh)
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var light := PackedByteArray()
		light.resize(vertices.size() * 4)
		for i in vertices.size():
			light[i * 4] = roundi(_sun.sample(vertices[i]) * 255.0)
			light[i * 4 + 1] = roundi(_sky.sample(vertices[i]) * 255.0)
		arrays[Mesh.ARRAY_CUSTOM0] = light
		result.add_surface_from_arrays(mesh.surface_get_primitive_type(surface), arrays, [], MeshLods.index_levels(lods, surface))
		result.surface_set_material(surface, mesh.surface_get_material(surface))
	return result
