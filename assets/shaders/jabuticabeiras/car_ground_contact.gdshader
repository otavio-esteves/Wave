shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform float opacity : hint_range(0.0, 1.0) = 0.68;

void fragment() {
	vec2 from_center = abs(UV - vec2(0.5)) * vec2(2.3, 4.5);
	vec2 hull = max(from_center - vec2(0.30, 1.36), vec2(0.0));
	float shade = 1.0 - smoothstep(0.55, 1.0, length(hull / vec2(0.75, 0.81)));
	vec2 tire = (from_center - vec2(0.68, 1.18)) / vec2(0.227, 0.31);
	float contact = 1.0 - smoothstep(0.22, 1.0, dot(tire, tire));
	ALBEDO = vec3(0.019, 0.027, 0.040);
	ALPHA = max(shade * opacity, contact * 0.88);
}
