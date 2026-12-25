shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_back;

#include "res://assets/shaders/hatch_reflections.gdshaderinc"

uniform sampler2D rearview : source_color, filter_linear, repeat_disable;
uniform bool flat_mirror = false;
uniform bool live_view = false;
uniform float glass_aspect = 4.15;
uniform float corner_radius = 0.10;
uniform float half_width_tangent = 0.5;
uniform mat3 reflection_frame = mat3(1.0);
varying vec3 reflected_direction;
varying vec3 glass_position;

void vertex() {
	vec2 tangent = (UV * 2.0 - 1.0) * half_width_tangent * vec2(1.0, -1.0 / glass_aspect);
	reflected_direction = mat3(MODEL_MATRIX) * reflection_frame * vec3(tangent, 1.0);
	glass_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (flat_mirror) {
		reflected_direction = reflect(glass_position - CAMERA_POSITION_WORLD, normalize(MODEL_NORMAL_MATRIX * NORMAL));
	}
}

void fragment() {
	vec2 half_size = 0.5 * vec2(glass_aspect, 1.0);
	vec2 corner = abs(UV - 0.5) * vec2(glass_aspect, 1.0) - (half_size - corner_radius);
	float edge = length(max(corner, vec2(0.0))) + min(max(corner.x, corner.y), 0.0) - corner_radius;
	if (edge > 0.0) {
		discard;
	}
	vec3 reflection;
	if (live_view) {
		// The rear-facing camera's right axis points to the driver's left.
		vec3 view = texture(rearview, vec2(1.0 - UV.x, UV.y)).rgb;
		// Lift the shaded cabin and road together while retaining the sky highlights.
		reflection = view / (0.70 + 0.30 * view);
	} else if (capture_half_size.x > 0.0) {
		reflection = yard_reflection(normalize(reflected_direction), glass_position, 0.7);
	} else {
		reflection = street_reflected_light(normalize(reflected_direction), glass_position, 0.5);
	}
	float seal = smoothstep(-0.029, -0.006, edge);
	ALBEDO = reflection * vec3(0.91, 0.94, 0.93) * (1.0 - 0.22 * seal);
}
