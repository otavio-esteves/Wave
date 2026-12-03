extends RefCounted

# A narrow-band distance field blends the roots and load-bearing branches
# into the trunk. Surface nets emit one vertex per intersected cell.
const STEP := 0.0048
const GRAIN_CELL := 0.072
const GRAIN_BLEND := 0.015
const CORNERS: Array[Vector3i] = [
	Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0),
	Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1),
]
const EDGES: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(2, 3), Vector2i(4, 5), Vector2i(6, 7),
	Vector2i(0, 2), Vector2i(1, 3), Vector2i(4, 6), Vector2i(5, 7),
	Vector2i(0, 4), Vector2i(1, 5), Vector2i(2, 6), Vector2i(3, 7),
]

var _spans: Array[Dictionary] = []
var _scars: Array[Dictionary] = []
var _grain_spans: Dictionary[Vector3i, Array] = {}
var _seed: int
var _flute_phase: float
var _rough_bark: bool
var _bounds := AABB()
var _origin: Vector3
var _grid: Vector3i
var _stride: Vector3i
var _field := PackedFloat32Array()
var _interior := PackedInt32Array()


func setup(seed: int, rough_bark: bool) -> void:
	_seed = seed
	_flute_phase = fposmod(seed * 0.438917, TAU)
	_rough_bark = rough_bark


func add_stem(path: PackedVector3Array, radii: PackedFloat32Array, blend: float, fluting := 0.0,
		weld := true) -> void:
	var grain_origin := path[0]
	var distance := grain_origin.y
	var previous_axis := Vector3.UP
	var rotation := Quaternion.IDENTITY
	for row in path.size() - 1:
		var a := path[row]
		var b := path[row + 1]
		var radius := Vector2(radii[row], radii[row + 1])
		var reach := maxf(radius.x, radius.y) + blend + STEP * 2.1 + fluting * 1.4
		var box := AABB(a, Vector3.ZERO).expand(b).grow(reach)
		var axis := (b - a).normalized()
		rotation = (Quaternion(previous_axis, axis) * rotation).normalized()
		previous_axis = axis
		var grain := {
			"a": a, "direction": b - a, "radius": radius,
			"inverse": Basis(rotation).transposed(),
			"start": Vector3(grain_origin.x, distance, grain_origin.z),
		}
		_register_grain(grain, box.grow(GRAIN_BLEND))
		distance += a.distance_to(b)
		if weld:
			_bounds = box if _spans.is_empty() else _bounds.merge(box)
			_spans.append({"a": a, "b": b, "radius": radius, "blend": blend, "fluting": fluting, "bounds": box})


func _register_grain(span: Dictionary, box: AABB) -> void:
	var low := Vector3i((box.position / GRAIN_CELL).floor())
	var high := Vector3i((box.end / GRAIN_CELL).floor())
	for z in range(low.z, high.z + 1):
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var cell := Vector3i(x, y, z)
				if not _grain_spans.has(cell):
					_grain_spans[cell] = []
				_grain_spans[cell].append(span)


func map_grain(mesh: ArrayMesh) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv := PackedVector2Array()
		var depth := PackedVector2Array()
		uv.resize(vertices.size())
		depth.resize(vertices.size())
		for index in vertices.size():
			var coordinate := _grain_at(vertices[index])
			uv[index] = Vector2(coordinate.x, coordinate.y)
			depth[index] = Vector2(coordinate.z, coordinate.w)
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = depth
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


func _grain_at(point: Vector3) -> Vector4:
	var cell := Vector3i((point / GRAIN_CELL).floor())
	var spans: Array = _grain_spans.get(cell, [])
	if spans.is_empty():
		return Vector4(point.x, point.y, point.z, 0.0)
	var nearest := INF
	var dominant := 0
	var distances := PackedFloat32Array()
	for span: Dictionary in spans:
		var delta: Vector3 = span.direction
		var offset: Vector3 = point - span.a
		var t := clampf(offset.dot(delta) / delta.length_squared(), 0.0, 1.0)
		var radius: Vector2 = span.radius
		var score := absf((offset - delta * t).length() - lerpf(radius.x, radius.y, t))
		if score < nearest:
			nearest = score
			dominant = distances.size()
		distances.append(score)
	var main: Dictionary = spans[dominant]
	var main_axes: Basis = main.inverse
	var main_direction := main_axes.transposed().y
	var main_sample: Vector3 = main_axes * (point - main.a) + main.start
	var total := 0.0
	var distortion := 0.0
	var coordinate := Vector3.ZERO
	for index in spans.size():
		var difference := distances[index] - nearest
		if difference >= GRAIN_BLEND:
			continue
		var span: Dictionary = spans[index]
		var weight := pow(1.0 - difference / GRAIN_BLEND, 4.0)
		var axes: Basis = span.inverse
		var sample: Vector3 = axes * (point - span.a) + span.start
		var rotation := 1.0 - smoothstep(0.61, 0.96, main_direction.dot(axes.transposed().y))
		var offset := smoothstep(0.009, 0.039, main_sample.distance_to(sample))
		distortion += maxf(rotation, offset) * weight
		coordinate += sample * weight
		total += weight
	coordinate /= total
	var confidence := 1.0 - smoothstep(0.035, 0.32, distortion / total)
	return Vector4(coordinate.x, coordinate.y, coordinate.z, confidence)


func prepare() -> void:
	_origin = _bounds.position.snapped(Vector3.ONE * STEP) - Vector3.ONE * STEP * 2.0
	_grid = Vector3i(((_bounds.end - _origin) / STEP).ceil()) + Vector3i.ONE * 3
	_stride = Vector3i(1, _grid.x, _grid.x * _grid.y)
	_field.resize(_grid.x * _grid.y * _grid.z)
	_field.fill(1.0)
	for span in _spans:
		_stamp(span)


func add_scar(center: Vector3, outward: Vector3, up: Vector3, radius: float, reach: float, slant: float) -> void:
	var across := up.cross(outward).normalized()
	up = outward.cross(across).normalized()
	var rotation := Basis(outward, slant)
	var site := center + outward * radius_on(center, outward, radius)
	var shape := Vector2(reach * 0.70, reach * 1.27)
	var axes := Basis(rotation * across, rotation * up, outward).transposed()
	var extent := shape.y * 1.45
	var domain := AABB(site - Vector3.ONE * extent, Vector3.ONE * extent * 2.0)
	_scars.append({"site": site, "axes": axes, "shape": shape, "extent": extent})
	var lower := Vector3i(((domain.position - _origin) / STEP).floor()).clamp(Vector3i.ONE, _grid - Vector3i.ONE * 2)
	var upper := Vector3i(((domain.end - _origin) / STEP).ceil()).clamp(Vector3i.ONE, _grid - Vector3i.ONE * 2)
	for z in range(lower.z, upper.z + 1):
		for y in range(lower.y, upper.y + 1):
			for x in range(lower.x, upper.x + 1):
				var index := x + y * _stride.y + z * _stride.z
				var local := axes * (_origin + Vector3(x, y, z) * STEP - site)
				var ring := _scar_ring(local, shape)
				if ring > 1.36 or absf(local.z) > reach * 0.9:
					continue
				var crest := exp(-pow((ring - 0.93) * 5.3, 2.0))
				var hollow := 1.0 - smoothstep(0.60, 0.93, ring)
				var falloff := 1.0 - smoothstep(reach * 0.43, reach * 0.9, absf(local.z))
				var previous := _field[index]
				var sculpted := previous + (hollow * 0.36 - crest * 0.27) * reach * falloff
				if sculpted < 0.0 and previous >= 0.0:
					_interior.append(index)
				_field[index] = sculpted


static func _scar_ring(local: Vector3, shape: Vector2) -> float:
	var ellipse := Vector2(local.x, local.y) / shape
	return ellipse.length() + sin(ellipse.y * 7.1 + ellipse.x * 3.4) * 0.055


func mesh() -> ArrayMesh:
	return _extract()


func _scar_color(site: Vector3, normal: Vector3, color: Color) -> Color:
	for scar in _scars:
		var position: Vector3 = scar.site
		var offset := site - position
		var extent: float = scar.extent
		if offset.length_squared() > extent * extent:
			continue
		var axes: Basis = scar.axes
		var local := axes * offset
		var shape: Vector2 = scar.shape
		if (axes * normal).z < 0.21 or absf(local.z) > shape.y * 0.76:
			continue
		var ring := _scar_ring(local, shape)
		if ring >= 1.25:
			continue
		var fold := (1.0 - smoothstep(0.68, 1.18, ring)) * 0.36
		var split := 0.22 * (1.0 - smoothstep(0.0, 0.31, absf(local.x / shape.x + local.y * 13.0)))
		var wood := Color(0.27, 0.20, 0.14)
		if _rough_bark:
			wood = Color(0.24, 0.17, 0.12)
		color = color.lerp(wood, clampf(fold + split * (1.0 - smoothstep(0.64, 0.94, ring)), 0.0, 0.64))
	return color


func radius_on(center: Vector3, outward: Vector3, guess: float) -> float:
	var lower := 0.0
	var upper := guess * 2.25 + STEP
	for iteration in 10:
		var size := (lower + upper) * 0.5
		if _distance_at(center + outward * size) < 0.0:
			lower = size
		else:
			upper = size
	return (lower + upper) * 0.5


func _distance_at(point: Vector3) -> float:
	var position := (point - _origin) / STEP
	var lower := Vector3i(position.floor())
	if lower.x < 0 or lower.y < 0 or lower.z < 0 or lower.x + 1 >= _grid.x or lower.y + 1 >= _grid.y or lower.z + 1 >= _grid.z:
		return 1.0
	var weight := position - Vector3(lower)
	var index := lower.x + lower.y * _stride.y + lower.z * _stride.z
	var row := _stride.y
	var layer := _stride.z
	var front := lerpf(lerpf(_field[index], _field[index + 1], weight.x),
		lerpf(_field[index + row], _field[index + row + 1], weight.x), weight.y)
	var back := lerpf(lerpf(_field[index + layer], _field[index + layer + 1], weight.x),
		lerpf(_field[index + layer + row], _field[index + layer + row + 1], weight.x), weight.y)
	return lerpf(front, back, weight.z)


func _stamp(span: Dictionary) -> void:
	var bounds: AABB = span.bounds
	var lower := Vector3i(((bounds.position - _origin) / STEP).floor())
	var upper := Vector3i(((bounds.end - _origin) / STEP).ceil())
	var a: Vector3 = span.a
	var delta: Vector3 = span.b - a
	var radius: Vector2 = span.radius
	var rate := delta / maxf(delta.length_squared(), 0.00000001)
	var blend: float = span.blend
	var fluting: float = span.fluting
	for z in range(lower.z, upper.z + 1):
		for y in range(lower.y, upper.y + 1):
			var index := lower.x + y * _stride.y + z * _stride.z
			for x in range(lower.x, upper.x + 1):
				var point := _origin + Vector3(x, y, z) * STEP - a
				var along := clampf(point.dot(rate), 0.0, 1.0)
				var radial := point - delta * along
				var edge := lerpf(radius.x, radius.y, along)
				if fluting > 0.0:
					var lift := a.y + delta.y * along
					var bearing := atan2(radial.z, radial.x)
					var phase := _flute_phase + lift * 4.7
					var ribs := 0.47 * sin(bearing * 3.0 + phase)
					ribs += 0.21 * sin(bearing * 5.0 - phase * 1.26)
					ribs -= 0.26 * pow(0.5 + 0.5 * cos(bearing * 7.0 + phase * 1.5), 4.0)
					var flare := 1.23 - smoothstep(0.025, 0.27, lift) * 0.63
					edge += ribs * flare * minf(fluting, edge * 0.40)
				var distance := radial.length() - edge
				var prior := _field[index]
				var overlap := maxf(blend - absf(prior - distance), 0.0) / blend
				var combined := minf(distance, prior) - overlap * overlap * blend * 0.25
				if combined < 0.0 and prior >= 0.0:
					_interior.append(index)
				_field[index] = combined
				index += 1


func _extract() -> ArrayMesh:
	var starts := PackedInt32Array([0, 1, _stride.y, _stride.y + 1, _stride.z,
		_stride.z + 1, _stride.z + _stride.y, _stride.z + _stride.y + 1])
	var net: Dictionary[int, int] = {}
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var noise := FastNoiseLite.new()
	noise.seed = _seed
	noise.frequency = 1.0
	for inside in _interior:
		if _field[inside] >= 0.0:
			continue
		# Include diagonal cubes because thin stems can cross just one corner.
		for corner in starts:
			var cube := inside - corner
			if net.has(cube):
				continue
			var values := PackedFloat32Array()
			var outside := false
			for shift in starts:
				var value := _field[cube + shift]
				values.append(value)
				outside = outside or value >= 0.0
			if not outside:
				net[cube] = -1
				continue
			var point := Vector3.ZERO
			var crossings := 0
			for edge in EDGES:
				var a := values[edge.x]
				var b := values[edge.y]
				if (a < 0.0) == (b < 0.0):
					continue
				point += Vector3(CORNERS[edge.x]).lerp(Vector3(CORNERS[edge.y]), a / (a - b))
				crossings += 1
			var grid_point := Vector3(cube % _grid.x, cube / _grid.x % _grid.y, cube / _stride.z)
			var site := _origin + (grid_point + point / crossings) * STEP
			var normal := Vector3(
				values[1] + values[3] + values[5] + values[7] - values[0] - values[2] - values[4] - values[6],
				values[2] + values[3] + values[6] + values[7] - values[0] - values[1] - values[4] - values[5],
				values[4] + values[5] + values[6] + values[7] - values[0] - values[1] - values[2] - values[3]).normalized()
			var grain := noise.get_noise_3dv(site * Vector3(123, 26, 123))
			site += normal * grain * (0.0017 if _rough_bark else 0.0010)
			var patches := noise.get_noise_3dv(site * Vector3(24, 11, 24))
			var base_age := (1.0 - smoothstep(-0.01, 0.18, site.y)) * (0.23 + patches * 0.13)
			var colour := Color(0.97 + patches * 0.15, 0.98 + patches * 0.10, 0.97 + patches * 0.10)
			var tint := _scar_color(site, normal, colour.lerp(Color(0.42, 0.43, 0.34), base_age))
			tint.a = 1.0
			net[cube] = vertices.size()
			vertices.append(site)
			normals.append(normal)
			colors.append(tint)
	var indices := PackedInt32Array()
	for cube in net:
		var first := net[cube]
		if first < 0:
			continue
		for axis in 3:
			var flooded := _field[cube] < 0.0
			if flooded == (_field[cube + _stride[axis]] < 0.0):
				continue
			var u := _stride[(axis + 1) % 3]
			var v := _stride[(axis + 2) % 3]
			var second := net[cube - u]
			var opposite := net[cube - u - v]
			var last := net[cube - v]
			if flooded:
				indices.append_array(PackedInt32Array([first, last, opposite, first, opposite, second]))
			else:
				indices.append_array(PackedInt32Array([first, second, opposite, first, opposite, last]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
