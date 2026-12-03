vec2 bay_uv(float longitude, float elevation) {
	float bearing = longitude + 0.078;
	// The last low headland dissolves into the open sea to the west.
	float relief = 0.065 + 0.335 * smoothstep(0.14, 0.57, bearing)
		+ 0.235 * smoothstep(0.74, 1.23, bearing);
	// A lower, outlying headland is visible straight down the residential stretch.
	float western_point = (longitude + 0.125) / 0.155;
	relief += 0.34 * exp(-western_point * western_point);
	float above_shore = elevation + 0.045;
	float height = max(above_shore, 0.0) / relief + min(above_shore, 0.0) / 0.74;
	return clamp(vec2(bearing / 1.50, 0.612 - height), vec2(0.002), vec2(0.998));
}

vec3 bay_color(sampler2D shore, float longitude, float elevation) {
	vec2 uv = bay_uv(longitude, elevation);
	vec3 photograph = texture(shore, uv).rgb;
	float luma = dot(photograph, vec3(0.22, 0.70, 0.08));
	vec3 coast = mix(vec3(luma), photograph, 0.86) * vec3(0.98, 1.01, 1.04);
	// Warm sky reflected offshore becomes blue-green in the shelter of the bay.
	float cove = smoothstep(0.08, 0.95, longitude) * smoothstep(0.614, 0.690, uv.y);
	return coast * mix(vec3(1.0), vec3(0.56, 0.73, 0.78), cove);
}
