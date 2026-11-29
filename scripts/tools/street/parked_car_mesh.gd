extends RefCounted

# Keep only the visible shell and wheels. Both parked cars share a single
# opaque surface with reduced detail and independent enamel colours.
const BODY = preload("res://assets/models/hatch_1000/body_street.res")
const WHEEL = preload("res://assets/models/hatch_1000/wheel_street.res")
const FINISHES := {
	"dark": 0, "steel": 0, "bumper": 0, "rub_strip": 0, "rubber": 0, "chrome": 0,
	"glass": 1, "paint": 2, "headlight_glass": 3, "tail_lamp": 4, "reflex_lens": 4,
	"turn_lamp": 5, "plate": 6, "reverse_lamp": 7, "sidewall": 8, "wiper": 0,
}


static func build() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_exterior(tool, BODY, [Transform3D(Basis.IDENTITY, Vector3.UP * 0.06)])
	var axles: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		for z: float in [-1.179, 1.179]:
			axles.append(Transform3D(Basis(Vector3.BACK, side * PI * 0.5),
				Vector3(side * (0.675 if z < 0 else 0.685), -0.066, z)))
	_append_exterior(tool, WHEEL, axles)
	tool.index()
	var mesh := tool.commit()
	var lod := ImporterMesh.new()
	lod.add_surface(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0))
	lod.generate_lods(32.0, 0.0, [])
	return lod.get_mesh()


static func _append_exterior(tool: SurfaceTool, source: ArrayMesh, placements: Array[Transform3D]) -> void:
	var exterior := ImporterMesh.new()
	for index in source.get_surface_count():
		var label := source.surface_get_material(index).resource_name.trim_prefix("Hatch1000_")
		if FINISHES.has(label):
			exterior.add_surface(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(index), [], {}, null, label)
	exterior.generate_lods(32.0, 0.0, [])
	for surface in exterior.get_surface_count():
		var label := exterior.get_surface_name(surface)
		var kind: int = FINISHES[label]
		var arrays := exterior.get_surface_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var uv := PackedVector2Array()
		if arrays[Mesh.ARRAY_TEX_UV] != null:
			uv = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var target := maxi(96, roundi(indices.size() * 0.16))
		for level in exterior.get_surface_lod_count(surface):
			var candidate := exterior.get_surface_lod_indices(surface, level)
			if candidate.size() >= target and candidate.size() < indices.size():
				indices = candidate
		for placement in placements:
			for index in indices:
				var color := colors[index]
				if label == "glass":
					color = Color("405354")
				elif label == "wiper":
					color = Color("2e302e")
				tool.set_color(color)
				tool.set_uv(uv[index] if not uv.is_empty() else Vector2.ZERO)
				tool.set_uv2(Vector2(kind, 0))
				tool.set_normal(placement.basis * normals[index])
				tool.add_vertex(placement * vertices[index])
