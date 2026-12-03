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
	vec3 far_water = bay_color(shore, longitude, min(elevation, -0.061));
	float distance_to_eye = length(CAMERA_POSITION_WORLD - world);
	float near = 1.0 - smoothstep(40.0, 190.0, distance_to_eye);
	float offshore = smoothstep(0.03, 0.98, longitude);
	vec3 reflected = mix(vec3(0.50, 0.42, 0.31), vec3(0.118, 0.271, 0.304), offshore);
	// Long swells and shorter capillary ripples are anchored in world space.
	// Suppress frequencies below the pixel footprint before they can sparkle.
	vec2 point = world.xz;
	float waves = sin(point.y * 1.32 + sin(point.x * 0.26 + TIME * 0.24) * 1.8 - TIME * 0.51);
	float chop = sin(point.y * 4.8 + point.x * 0.39 + sin(point.x * 0.83 - TIME * 0.47) - TIME * 1.17);
	float footprint = max(fwidth(point.y), fwidth(point.x));
	float ripple = waves * (1.0 - smoothstep(0.64, 3.1, footprint)) * 0.035;
	ripple += chop * (1.0 - smoothstep(0.12, 0.73, footprint)) * 0.019;
	ALBEDO = mix(far_water, reflected, near * 0.47) * (1.0 + ripple * (0.55 + near));
}
