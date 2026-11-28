vec2 street_cloud_uv(vec3 ray) {
	float longitude = atan(ray.x, -ray.z);
	float elevation = asin(clamp(ray.y, -1.0, 1.0));
	return vec2(fract(longitude / TAU + 0.18), clamp(0.552 - elevation * 0.349, 0.005, 0.995));
}

vec3 street_cloud_color(sampler2D panorama, vec3 ray, float lod) {
	vec2 uv = street_cloud_uv(ray);
	float edge = min(uv.x, 1.0 - uv.x);
	vec3 cloud = textureLod(panorama, uv, lod).rgb;
	if (edge < 0.047) {
		vec3 overlap = textureLod(panorama, vec2(1.0 - uv.x, uv.y), lod).rgb;
		cloud = mix(overlap, cloud, 0.5 + 0.5 * smoothstep(0.0, 0.047, edge));
	}
	return cloud;
}
