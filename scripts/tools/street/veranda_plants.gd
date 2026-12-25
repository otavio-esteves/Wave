extends RefCounted

# Both plants grow out of a planter at the origin. Local +Z is the street.
# The bent stems and individual folded blades keep their silhouettes when
# seen along the balcony as well as from the front.
var _surface: SurfaceTool
var _rng := RandomNumberGenerator.new()


func build(fern: bool) -> ArrayMesh:
	_surface = SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rng.seed = 6019 if fern else 38462
	if fern:
		_fern()
	else:
		_bougainvillea()
	_surface.index()
	var mesh := _surface.commit()
	mesh.resource_name = "Samambaia pendente" if fern else "Primavera da varanda"
	return mesh


func _fern() -> void:
	for stem in 29:
		var angle := stem * 2.39996
		var lateral := Vector3(cos(angle), 0, sin(angle))
		var spread := _rng.randf_range(0.30, 0.86)
		var end := lateral * spread + Vector3.BACK * 0.37
		var rise := _rng.randf_range(0.37, 0.72)
		var hang := _rng.randf_range(0.48, 1.25) if end.z > 0.22 else _rng.randf_range(0.08, 0.42)
		var root := lateral * 0.055
		var last := root
		var cross_axis := Vector3(-lateral.z, 0.04, lateral.x).normalized()
		var color := Color("527237").lerp(Color("9ca74c"), _rng.randf())
		for joint in range(1, 18):
			var t := joint / 17.0
			var at := root + end * t + Vector3.UP * (rise * sin(2.48 * t) - hang * t * t)
			var direction := (at - last).normalized()
			_stem(last, at, lerpf(0.007, 0.002, t), color.darkened(0.24))
			var span := 0.145 * pow(sin(PI * t * 0.94), 0.70) * (1.37 - t)
			for side: float in [-1.0, 1.0]:
				var foot := last.lerp(at, 0.50 + side * 0.16)
				var tip := foot + cross_axis * (span * side) + direction * (0.04 + span * 0.28)
				tip.y -= span * 0.35
				_blade(foot, tip, direction * span * 0.17, color, Vector3.UP * span * 0.12)
			last = at


func _bougainvillea() -> void:
	for shoot in 16:
		var angle := shoot * 2.39996
		var side := cos(angle)
		var reach := _rng.randf_range(0.60, 1.44)
		var rise := _rng.randf_range(0.34, 0.92)
		var hang := _rng.randf_range(0.46, 1.22)
		var front := _rng.randf_range(0.29, 0.83)
		var basal := Vector3(side * 0.07, 0.0, 0.0)
		var prev := basal
		for joint in range(1, 9):
			var t := float(joint) / 8.0
			var main := basal + Vector3(side * reach * t, rise * sin(t * 2.4) - hang * t * t, front * t)
			_stem(prev, main, 0.018 * (1.08 - 0.75 * t), Color("735b3e"))
			var sprout := main + Vector3(_rng.randf_range(-0.29, 0.29), _rng.randf_range(-0.16, 0.25), _rng.randf_range(0.03, 0.27))
			_stem(main, sprout, 0.005, Color("65723e"))
			for leaflet in 5:
				var bearing := _rng.randf_range(-PI, PI)
				var off := Vector3(cos(bearing), _rng.randf_range(-0.64, 0.33), sin(bearing)).normalized()
				var length := _rng.randf_range(0.092, 0.174)
				var foot := main.lerp(sprout, (leaflet + 1.0) / 5.0)
				var rib := Vector3(-off.z, _rng.randf_range(-0.18, 0.18), off.x).normalized()
				var leaf := Color("354e28").lerp(Color("859943"), _rng.randf_range(0.08, 1.0))
				_blade(foot, foot + off * length, rib * length * 0.29, leaf, Vector3.UP * length * 0.095)
			if t > 0.26 and _rng.randf() < 0.79:
				for flower in range(_rng.randi_range(2, 5)):
					var tuft := sprout + Vector3(_rng.randf_range(-0.045, 0.045), _rng.randf_range(-0.035, 0.04), _rng.randf_range(-0.035, 0.04))
					var ink := Color("9d234c").lerp(Color("ed5183"), _rng.randf())
					var spin := _rng.randf_range(0.0, TAU)
					for petal in 3:
						var az := spin + petal * TAU / 3.0
						var reach_b := Vector3(cos(az), _rng.randf_range(-0.25, 0.85), sin(az)) * _rng.randf_range(0.041, 0.068)
						var flank := Vector3(-sin(az), 0.2, cos(az)) * reach_b.length() * 0.39
						_blade(tuft, tuft + reach_b, flank, ink.lightened(petal * 0.035), Vector3.UP * 0.013)
			prev = main


# Split along the midrib so the halves catch different sky and sun angles.
func _blade(foot: Vector3, tip: Vector3, half: Vector3, tint: Color, fold: Vector3) -> void:
	var center := foot.lerp(tip, 0.53)
	var mid := center + fold
	var a := center - half
	var b := center + half
	_face(foot, a, mid, tint.darkened(0.10))
	_face(a, tip, mid, tint)
	_face(foot, mid, b, tint.darkened(0.05))
	_face(mid, tip, b, tint.lightened(0.025))


func _stem(a: Vector3, b: Vector3, radius: float, tint: Color) -> void:
	var axis := (b - a).normalized()
	var right := axis.cross(Vector3.UP if absf(axis.y) < 0.94 else Vector3.RIGHT).normalized() * radius
	var forward := axis.cross(right)
	for side in 4:
		var u := TAU * side / 4.0
		var v := TAU * (side + 1) / 4.0
		var here := right * cos(u) + forward * sin(u)
		var next := right * cos(v) + forward * sin(v)
		_face(a + here, b + next * 0.86, a + next, tint)
		_face(a + here, b + here * 0.86, b + next * 0.86, tint)


func _face(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	_surface.set_normal(normal)
	_surface.set_color(tint)
	_surface.add_vertex(a)
	_surface.set_normal(normal)
	_surface.set_color(tint)
	_surface.add_vertex(c)
	_surface.set_normal(normal)
	_surface.set_color(tint)
	_surface.add_vertex(b)
