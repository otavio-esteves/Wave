shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform float opacity : hint_range(0.0, 1.0) = 0.68;

void fragment() {
	vec2 from_center = abs(UV - vec2(0.5)) * vec2(2.3, 4.5);
	// The floor lies close to the road between the axles. The overhangs
	// admit more sky and cast a wider, softer contact shadow at each end.
	vec2 hull = max(from_center - vec2(0.44, 1.04), vec2(0.0));
	float shade = 1.0 - smoothstep(0.10, 1.0, length(hull / vec2(0.50, 1.04)));
	vec2 tire = (from_center - vec2(0.68, 1.18)) / vec2(0.155, 0.26);
	float contact = 1.0 - smoothstep(0.03, 1.0, dot(tire, tire));
	ALBEDO = vec3(0.024, 0.026, 0.024);
	ALPHA = max(shade * opacity, contact * 0.84);
}
