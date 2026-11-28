shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never;

uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 view_point(vec2 uv, float depth, mat4 inverse_projection) {
	// Compatibility uses OpenGL's [-1, 1] clip-space depth.
	vec4 point = inverse_projection * vec4(uv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
	return point.xyz / point.w;
}

float occluder(vec2 uv, vec3 center, vec3 normal, mat4 projection, mat4 inverse_projection, vec2 disk) {
	vec2 scale = vec2(projection[0][0], projection[1][1]);
	vec2 sample_uv = uv + scale * disk * (0.5 / -center.z);
	float depth = texture(scene_depth, sample_uv).r;
	vec3 delta = view_point(sample_uv, max(depth, 0.00001), inverse_projection) - center;
	float distance_squared = dot(delta, delta);
	float altitude = dot(delta, normal);
	return smoothstep(0.016, 0.18, altitude) * (1.0 - smoothstep(0.018, 0.70, distance_squared));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float depth = texture(scene_depth, uv).r;
	vec3 center = view_point(uv, max(depth, 0.00001), INV_PROJECTION_MATRIX);
	vec3 dx = dFdx(center);
	vec3 dy = dFdy(center);
	vec3 normal = normalize(cross(dx, dy));
	normal *= dot(normal, -center) < 0.0 ? -1.0 : 1.0;
	float silhouette = 1.0 - smoothstep(0.044, 0.24, max(abs(dx.z), abs(dy.z)));
	float distance_fade = smoothstep(0.65, 1.65, -center.z) * (1.0 - smoothstep(21.0, 40.0, -center.z));
	float coverage = 0.0;
	if (silhouette * distance_fade > 0.006) {
		coverage += occluder(uv, center, normal, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, vec2(0.36, 0.10));
		coverage += occluder(uv, center, normal, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, vec2(-0.36, -0.10));
		coverage += occluder(uv, center, normal, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, vec2(0.11, -0.39));
		coverage += occluder(uv, center, normal, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, vec2(-0.11, 0.39));
		coverage += occluder(uv, center, normal, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, vec2(0.15, 0.16));
		coverage += occluder(uv, center, normal, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, vec2(-0.15, -0.16));
	}
	ALBEDO = vec3(0.075, 0.085, 0.095);
	ALPHA = min(0.24, coverage * 0.082) * silhouette * distance_fade;
}
