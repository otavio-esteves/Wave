#ifndef JABUTICABEIRAS_STREET_LAYOUT
#define JABUTICABEIRAS_STREET_LAYOUT
// Analytical street profile, matching Jabuticabeiras Layout for world-space shading.
float street_ramp_distance(float station, float start, float end) {
	float within = clamp(station - start, 0.0, end - start);
	return within * within / (2.0 * (end - start)) + max(0.0, station - end);
}

float street_elevation(float station) {
	return 12.0 + 0.008 * station - 0.082 * street_ramp_distance(station, 20.0, 45.0)
		+ 0.025 * street_ramp_distance(station, 128.0, 176.0);
}
#endif
