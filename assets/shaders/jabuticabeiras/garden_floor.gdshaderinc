// Four wrapped photo scans: worn grass, mineral earth, pale gravel and dark
// leaf litter. Their periods correspond to the measured size of each scan.
uniform bool has_garden_floor = false;

vec3 garden_scan(sampler2D atlas, vec2 p, vec2 quadrant, vec2 dx, vec2 dy, float period) {
	vec2 extent = vec2(496.0 / 1024.0);
	vec2 address = quadrant * 0.5 + 8.0 / 1024.0 + fract(p / period) * extent;
	return textureGrad(atlas, address, dx * extent / period, dy * extent / period).rgb;
}

void garden_floor(sampler2D albedo, sampler2D normals, sampler2D woodland, vec2 point, float from_walk, float station,
		float lateral, float bed, float weather, bool detail, out vec3 ground, out vec3 grain) {
	// Rotate the scan relative to the road so the surface continues naturally
	// around the curve. Never stretch it along either of the road mesh's axes.
	mat2 turn = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86));
	vec2 p = turn * point;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	vec3 site_cover = texture(woodland, p * 0.087 + vec2(0.16, 0.29)).rgb;
	float cover = smoothstep(0.10, 0.53, dot(site_cover, vec3(0.24, 0.63, 0.13)));
	float sweep = (cover - 0.48) * 0.54;
	grain = vec3(0.5, 0.5, 1.0);
	// Beds and drains have disjoint triangles. A shelf needs two scans,
	// and the gravel run only one, even when the street occupies the frame.
	if (bed > 1.5) {
		ground = garden_scan(albedo, p, vec2(0.0, 1.0), dx, dy, 2.58);
		if (detail) {
			grain = garden_scan(normals, p, vec2(0.0, 1.0), dx, dy, 2.58);
		}
	} else {
		vec3 soil = garden_scan(albedo, p, vec2(1.0, 0.0), dx, dy, 2.0);
		if (bed > 0.5) {
			vec3 litter = garden_scan(albedo, p, vec2(1.0), dx, dy, 1.80);
			ground = mix(soil * 1.13, litter, 0.66 + sweep);
			if (detail) {
				grain = garden_scan(normals, p, vec2(1.0), dx, dy, 1.8);
			}
		} else {
			float coast = (1.0 - smoothstep(-0.1, 0.0, lateral)) * smoothstep(94.0, 108.0, station);
			float margin = 1.0 - smoothstep(0.40, 1.80, abs(from_walk - 1.60) + sweep);
			float exposed = clamp(0.15 + margin * 0.47 + coast * 0.19 + sweep + weather * 0.21, 0.0, 0.90);
			vec3 grass = garden_scan(albedo, p, vec2(0.0), dx, dy, 2.0);
			ground = mix(grass * vec3(0.70, 0.88, 0.59), soil * vec3(1.13, 0.99, 0.89), exposed);
			float gravel = margin * (0.37 + sweep) + coast * smoothstep(0.51, 0.83, weather) * 0.43;
			vec3 loose = garden_scan(albedo, p, vec2(0.0, 1.0), dx, dy, 2.58);
			ground = mix(ground, loose * vec3(1.01, 0.91, 0.78), gravel);
			float bank = smoothstep(3.2, 11.0, from_walk);
			ground *= mix(vec3(1.0), mix(vec3(0.56, 0.65, 0.53), vec3(0.96, 0.95, 0.85), cover), bank);
			if (detail) {
				grain = garden_scan(normals, p, vec2(float(exposed > 0.45), 0.0), dx, dy, 2.0);
			}
		}
	}
}
