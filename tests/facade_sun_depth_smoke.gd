extends SceneTree

const FacadeSun = preload("res://scripts/tools/build_jabuticabeiras_sun_depth.gd")
const BakedMultiMesh = preload("res://scripts/city/baked_multimesh.gd")
const Foliage = preload("res://assets/shaders/jabuticabeiras/leaves.gdshader")
const Layout = preload("res://scripts/city/jabuticabeiras_layout.gd")


func _initialize() -> void:
	var baker := FacadeSun.new()
	var map := Node3D.new()
	var center := Layout.position_at(53.0, 2.0, 3.0)
	var axes := Basis(baker.across, baker.up, baker.sun)
	var solid := MeshInstance3D.new()
	solid.name = "Alvenaria_Jardim"
	solid.mesh = _panel()
	solid.transform = Transform3D(axes, center)
	map.add_child(solid)
	var canopy := MultiMeshInstance3D.new()
	canopy.name = "crown_teste"
	var instances := BakedMultiMesh.new()
	instances.mesh = solid.mesh
	instances.instance_transforms = [Transform3D(axes, center + baker.sun * 2.0)]
	canopy.multimesh = instances
	var mask := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	mask.fill(Color.TRANSPARENT)
	mask.fill_rect(Rect2i(8, 0, 8, 16), Color.WHITE)
	var leaves := ShaderMaterial.new()
	leaves.shader = Foliage
	leaves.set_shader_parameter("leaf_spray", ImageTexture.create_from_image(mask))
	canopy.material_override = leaves
	map.add_child(canopy)
	var atlas := baker.bake(map)
	var pixels := atlas.get_image()
	var hole := center - baker.across * 0.91
	var leaf := center + baker.across * 0.91
	var through_hole := _depth_at(baker, pixels, hole)
	var on_leaf := _depth_at(baker, pixels, leaf)
	var on_empty := _depth_at(baker, pixels, center + baker.across * 4.0)
	var d := center.dot(baker.sun)
	# A receiver between the two planes is shadowed by the opaque part of
	# the crown. The hole sees the masonry behind and remains in sunlight.
	var ok := absf(through_hole - d) < 0.04 and absf(on_leaf - d - 2.0) < 0.04
	ok = ok and on_empty < d - 8.0 and maxf(through_hole, on_leaf) < d + 3.0
	map.free()
	if not ok:
		push_error("Expected wall, leaf and sky depths, got %s for wall distance %.3f" % [
			Vector3(through_hole, on_leaf, on_empty), d])
	else:
		print("As folhas recortadas sombreiam apenas as superfícies atrás delas.")
	quit(0 if ok else 1)


func _depth_at(baker: FacadeSun, image: Image, p: Vector3) -> float:
	var uv := Vector2(p.dot(baker.across), p.dot(baker.up))
	return image.get_pixelv(Vector2i((uv - baker.origin) * FacadeSun.DENSITY)).r


func _panel() -> ArrayMesh:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for uv: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
		builder.set_uv(uv)
		builder.add_vertex(Vector3(uv.x - 0.5, uv.y - 0.5, 0.0) * 4.0)
	return builder.commit()
