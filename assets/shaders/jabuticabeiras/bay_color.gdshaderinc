vec2 bay_uv(float longitude, float elevation) {
	// Azimuth and elevation in radians. The far shore occupies row 0.682 of
	// the panorama; both the water mesh and the sky use this same horizon.
	float u = (longitude + 0.94) / 2.18;
	float above_water = elevation + 0.038;
	return clamp(vec2(u, 0.682 - above_water / 0.47), vec2(0.002), vec2(0.998));
}

vec3 bay_color(sampler2D shore, float longitude, float elevation) {
	vec2 uv = bay_uv(longitude, elevation);
	vec3 coast = texture(shore, uv).rgb;
	// Skylight scattered between the camera and the far bank joins the
	// photographed houses to the scene, retaining the tile and stone detail.
	float land = 1.0 - smoothstep(0.672, 0.699, uv.y);
	float luminance = dot(coast, vec3(0.24, 0.66, 0.10));
	coast = mix(vec3(luminance), coast, 0.73 + 0.18 * land);
	return mix(coast, vec3(0.46, 0.57, 0.65), 0.13 + 0.08 * land);
}
