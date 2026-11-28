shader_type spatial;
render_mode specular_schlick_ggx;

uniform float backlight = 0.0;

void fragment() {
	// Only the translucent painted pointer conducts light from the cluster.
	// Its moulded hub shares the mesh and stays opaque under the same lamp.
	float paint = smoothstep(0.46, 0.72, COLOR.r);
	ALBEDO = COLOR.rgb * mix(vec3(1.0), vec3(1.0, 0.95, 0.86), paint);
	ROUGHNESS = mix(0.67, 0.45, paint);
	SPECULAR = 0.28;
	EMISSION = paint * COLOR.rgb * vec3(1.0, 0.87, 0.65) * backlight;
}
