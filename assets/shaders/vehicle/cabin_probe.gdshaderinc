// Parallax-correct the baked lining at the opposite door, floor or roof.
vec2 cabin_probe_uv(vec3 point, vec3 ray) {
	vec3 probe = vec3(0.0, 0.63, 0.25);
	vec3 bounds_min = vec3(-0.71, -0.16, -0.55);
	vec3 bounds_max = vec3(0.71, 0.94, 1.46);
	vec3 start = clamp(point, bounds_min + 0.001, bounds_max - 0.001);
	vec3 wall = mix(bounds_min, bounds_max, step(vec3(0.0), ray));
	vec3 travel = abs(wall - start) / max(abs(ray), vec3(0.0001));
	vec3 hit = start + ray * min(travel.x, min(travel.y, travel.z));
	vec3 dir = normalize(hit - probe);
	return vec2(atan(dir.x, -dir.z) / TAU + 0.5, 0.5 - asin(clamp(dir.y, -1.0, 1.0)) / PI);
}
