extends RefCounted

const Masonry = preload("res://scripts/tools/build_jabuticabeiras_masonry.gd")
const M = Masonry.Finish
const CONCRETE := Color("b3a99a")
const GALVANIZED := Color("92958a")


# Cast double-T pole: the broad flanges taper towards the cap and a pierced
# web joins them. The holes are open from either side of the pole.
static func concrete_mast(mass: Masonry, frame: Transform3D, height: float) -> void:
	mass.begin(frame)
	for side: float in [-1.0, 1.0]:
		var base := Vector3(side * 0.134, 0, 0)
		var cap := Vector3(side * 0.083, height, 0)
		var foot := Vector2(0.030, 0.148)
		var top := Vector2(0.023, 0.093)
		for edge in 4:
			var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]
			var a := corners[edge]
			var b := corners[(edge + 1) % 4]
			mass.quad(base + Vector3(a.x * foot.x, 0, a.y * foot.y), base + Vector3(b.x * foot.x, 0, b.y * foot.y),
				cap + Vector3(b.x * top.x, 0, b.y * top.y), cap + Vector3(a.x * top.x, 0, a.y * top.y),
				M.SHOP_CONCRETE, CONCRETE)
	mass.box(Vector3(0, 0.83, 0), Vector3(0.234, 1.66, 0.091), M.SHOP_CONCRETE, CONCRETE.darkened(0.09))
	var courses := 15
	for row in courses:
		var bottom := lerpf(1.66, height, float(row) / courses)
		var upper := lerpf(1.66, height, float(row + 1) / courses)
		var wide := lerpf(0.117, 0.074, (upper - 1.66) / (height - 1.66))
		var head := (upper + bottom) * 0.5
		var radius := wide * (0.37 if row % 3 == 0 else 0.24)
		var center := Vector2(0, head)
		var hole := PackedVector2Array()
		var border := PackedVector2Array()
		for k in 8:
			var ray := Vector2.from_angle(TAU * k / 8.0 + PI * 0.125)
			var to_border := minf(wide / absf(ray.x), (upper - head) / absf(ray.y))
			hole.append(center + ray * radius)
			border.append(center + ray * to_border)
		# Cardinal intersections sit on the flat sides. Add the four actual
		# corners to each octagonal border so adjacent courses meet tightly.
		for k in 8:
			var n := (k + 1) % 8
			for face: float in [-1.0, 1.0]:
				var z := face * 0.039
				var a := Vector3(hole[k].x, hole[k].y, z)
				var b := Vector3(hole[n].x, hole[n].y, z)
				var c := Vector3(border[n].x, border[n].y, z)
				var d := Vector3(border[k].x, border[k].y, z)
				if face > 0:
					mass.quad(b, a, d, c, M.SHOP_CONCRETE, CONCRETE.darkened(0.09))
				else:
					mass.quad(a, b, c, d, M.SHOP_CONCRETE, CONCRETE.darkened(0.09))
				if absf(c.x - d.x) > 0.001 and absf(c.y - d.y) > 0.001:
					var corner := Vector3(signf(c.x + d.x) * wide, upper if c.y + d.y > 2.0 * head else bottom, z)
					if face > 0:
						mass.triangle(d, corner, c, M.SHOP_CONCRETE, CONCRETE.darkened(0.09))
					else:
						mass.triangle(c, corner, d, M.SHOP_CONCRETE, CONCRETE.darkened(0.09))
			var l := Vector3(hole[k].x, hole[k].y, 0.039)
			var r := Vector3(hole[n].x, hole[n].y, 0.039)
			mass.quad(r, l, l + Vector3.FORWARD * 0.078, r + Vector3.FORWARD * 0.078, M.STONE, Color("646050"), 0.82)
	mass.eased_box(Vector3(0, height - 0.035, 0), Vector3(0.213, 0.085, 0.196), 0.006, M.SHOP_CONCRETE, CONCRETE)


static func signs(street, mass: Masonry) -> void:
	for station: float in [45.4, 101.4]:
		var limit := station < 60.0
		var offset: float = street.Layout.half_width(station) + (0.58 if limit else 0.48)
		var yaw: float = street.rotation_for_cross(station) - 0.065
		var frame := Transform3D(Basis(Vector3.UP, yaw), street._surface_position(station, offset))
		mass.begin(frame)
		var pole := Vector3(0.0, 1.33, -0.084)
		street.add_instance("beam", "zinc", frame * pole, Vector3(0.032, 2.74, 0.032))
		var center := Vector3(0, 2.53, 0)
		for height: float in [-0.135, 0.135]:
			mass.box(center + Vector3(0, height, -0.030), Vector3(0.23, 0.038, 0.063), M.METAL, GALVANIZED)
		if limit:
			# The white enamel and red ring share the pressed disc. The reverse
			# shows galvanized metal and the two retaining bands.
			for i in 48:
				var a := Vector2.from_angle(TAU * i / 48.0)
				var b := Vector2.from_angle(TAU * (i + 1) / 48.0)
				var va := Vector3(a.x, a.y, 0)
				var vb := Vector3(b.x, b.y, 0)
				var outer_a := center + va * 0.314
				var outer_b := center + vb * 0.314
				var inner_a := center + va * 0.254
				var inner_b := center + vb * 0.254
				mass.triangle(center, inner_a, inner_b, M.FASCIA, Color("eee8cb"))
				mass.quad(inner_a, outer_a, outer_b, inner_b, M.FASCIA, Color("bd302b"))
				mass.quad(outer_b, outer_a, outer_a + Vector3.FORWARD * 0.017, outer_b + Vector3.FORWARD * 0.017, M.METAL, GALVANIZED)
				mass.triangle(center + Vector3.FORWARD * 0.017, outer_b + Vector3.FORWARD * 0.017, outer_a + Vector3.FORWARD * 0.017, M.METAL, GALVANIZED)
			street.lettering("40", frame * (center + Vector3(0, 0.051, 0.008)), yaw, 0.0089, Color("252622"))
			street.lettering("km/h", frame * (center + Vector3(0, -0.129, 0.008)), yaw, 0.0024, Color("252622"))
		else:
			_curve_marker(mass, center)
		street.add_collision(frame * Vector3(0, 0.81, -0.084), Vector3(0.079, 1.62, 0.079), yaw)


static func _curve_marker(mass: Masonry, center: Vector3) -> void:
	var yellow := Color("ddb443")
	var ink := Color("302e27")
	var up := Vector3.UP * 0.44
	var right := Vector3.RIGHT * 0.44
	mass.quad(center - right, center - up, center + right, center + up, M.FASCIA, yellow)
	var back := center + Vector3.FORWARD * 0.014
	mass.quad(back - right, back + up, back + right, back - up, M.METAL, GALVANIZED)
	var rim := center + Vector3.BACK * 0.002
	var a := Vector3.UP * 0.405
	var b := Vector3.RIGHT * 0.405
	var outline := [a, -b, -a, b]
	for k in 4:
		var outer: Vector3 = outline[k]
		var next: Vector3 = outline[(k + 1) % 4]
		mass.quad(rim + outer, rim + next, rim + next * 0.960, rim + outer * 0.960, M.FASCIA, ink)
	var arrow := center + Vector3.BACK * 0.004
	var corners := PackedVector2Array([Vector2(-0.084,-0.18),Vector2(-0.024,-0.18),Vector2(-0.024,-0.019),Vector2(0.015,0.048),Vector2(0.089,0.087),Vector2(0.089,0.020),Vector2(0.198,0.122),Vector2(0.074,0.206),Vector2(0.081,0.146),Vector2(-0.022,0.102),Vector2(-0.084,0.018)])
	var indices := Geometry2D.triangulate_polygon(corners)
	for i in range(0, indices.size(), 3):
		var p := corners[indices[i]]
		var q := corners[indices[i + 1]]
		var r := corners[indices[i + 2]]
		mass.triangle(arrow + Vector3(p.x, p.y, 0), arrow + Vector3(q.x, q.y, 0), arrow + Vector3(r.x, r.y, 0), M.FASCIA, ink)
