shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

#include "bay_color.gdshaderinc"

uniform sampler2D shore : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ray = normalize(world - CAMERA_POSITION_WORLD);
	float longitude = atan(ray.x, -ray.z);
	float elevation = asin(clamp(ray.y, -1.0, 1.0));
	// Beyond either edge of the photographed shore, keep open sea. Clamping
	// its last column would stretch the photographed ripples across the bay.
	float photo_arc = smoothstep(-0.94, -0.68, longitude) * (1.0 - smoothstep(1.04, 1.24, longitude));
	photo_arc *= smoothstep(-0.25, -0.15, elevation);
	vec3 open_water = mix(vec3(0.13, 0.31, 0.37), vec3(0.39, 0.53, 0.59), smoothstep(-0.27, 0.01, elevation));
	float water_angle = min(elevation, -0.040);
	vec3 far_water = mix(open_water, bay_color(shore, longitude, water_angle), photo_arc);
	float distance_to_eye = length(CAMERA_POSITION_WORLD - world);
	float near = 1.0 - smoothstep(40.0, 190.0, distance_to_eye);
	float offshore = smoothstep(-1.30, 0.58, longitude);
	vec3 reflected = mix(vec3(0.38, 0.47, 0.49), vec3(0.19, 0.38, 0.41), offshore);
	// Long swells and shorter capillary ripples are anchored in world space.
	// Suppress frequencies below the pixel footprint before they can sparkle.
	vec2 point = world.xz;
	float waves = sin(point.y * 1.32 + sin(point.x * 0.26 + TIME * 0.24) * 1.8 - TIME * 0.51);
	float chop = sin(point.y * 4.8 + point.x * 0.39 + sin(point.x * 0.83 - TIME * 0.47) - TIME * 1.17);
	float footprint = max(fwidth(point.y), fwidth(point.x));
	float ripple = waves * (1.0 - smoothstep(0.64, 3.1, footprint)) * 0.035;
	ripple += chop * (1.0 - smoothstep(0.12, 0.73, footprint)) * 0.019;
	// Long bands of wind roughen different parts of the bay, so the
	// reflection still changes across its surface at driving distance.
	float fetch = sin(point.x * 0.054 + point.y * 0.019 + 1.3 * sin(point.y * 0.095));
	float breeze = smoothstep(-0.55, 0.60, fetch);
	vec3 water = mix(far_water, reflected, near * (0.48 + breeze * 0.12));
	float glint = pow(max(0.0, waves * 0.69 + chop * 0.31), 7.0);
	glint *= (1.0 - smoothstep(0.12, 0.73, footprint)) * breeze * near;
	ALBEDO = water * (1.0 + ripple * (0.65 + near)) + vec3(0.068, 0.064, 0.047) * glint;
}
