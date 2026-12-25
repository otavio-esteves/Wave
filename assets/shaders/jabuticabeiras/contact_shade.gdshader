shader_type spatial;
render_mode unshaded, blend_mul, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 eye_position(vec2 uv, float z, mat4 inverse_projection) {
	// Compatibility maps the depth buffer to [-1,1] in clip space.
	vec4 eye = inverse_projection * vec4(uv * 2.0 - 1.0, z * 2.0 - 1.0, 1.0);
	return eye.xyz / eye.w;
}

void fragment() {
	float depth = texture(scene_depth, SCREEN_UV).r;
	vec3 p = eye_position(SCREEN_UV, depth, INV_PROJECTION_MATRIX);
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	vec3 n = normalize(cross(dx, dy));
	n *= dot(n, -p) < 0.0 ? -1.0 : 1.0;
	float shade = 0.0;
	if (depth > 0.00001 && -p.z < 27.0) {
		// A 4 cm joint in the stall and a 45 cm recess under a windowsill
		// have different footprints in the same frame. Sample in metres.
		vec2 px_per_meter = vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]) * 0.5 / max(-p.z, 0.15);
		const vec2 OFFSETS[12] = vec2[12](
			vec2(0.022, 0.038), vec2(-0.042, 0.012), vec2(-0.012, -0.043), vec2(0.036, -0.021),
			vec2(0.096, 0.068), vec2(-0.074, 0.095), vec2(-0.102, -0.065), vec2(0.067, -0.097),
			vec2(0.32, 0.21), vec2(-0.20, 0.32), vec2(-0.33, -0.19), vec2(0.21, -0.33));
		for (int i = 0; i < 12; i++) {
			vec2 uv = SCREEN_UV + OFFSETS[i] * px_per_meter;
			float sample_z = texture(scene_depth, uv).r;
			vec3 ray = eye_position(uv, sample_z, INV_PROJECTION_MATRIX) - p;
			float dist = max(length(ray), 0.001);
			float support = length(OFFSETS[i]);
			float horizon = max(0.0, dot(n, ray) / dist - 0.090);
			shade += horizon * (1.0 - smoothstep(support * 1.3, support * 3.1, dist));
		}
	}
	float ambient = 1.0 - clamp(shade * 0.088, 0.0, 0.36) * (1.0 - smoothstep(15.0, 27.0, -p.z));
	ALBEDO = vec3(ambient);
	ALPHA = 1.0;
}
