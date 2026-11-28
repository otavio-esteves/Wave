shader_type spatial;
render_mode unshaded;

uniform sampler2D canopy_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 fold_color : source_color;
uniform vec4 crown_color : source_color;
uniform float texture_strength = 0.4;

void fragment() {
	vec3 tone = mix(fold_color.rgb, crown_color.rgb, COLOR.r * 0.46 + COLOR.b * 0.32);
	vec3 canopy = texture(canopy_map, UV).rgb;
	vec2 line = mat2(vec2(0.91, 0.41), vec2(-0.41, 0.91)) * UV;
	vec3 groves = texture(canopy_map, line * 0.29 + vec2(0.19, 0.43)).rgb;
	float canopy_luma = dot(canopy, vec3(0.23, 0.66, 0.11));
	float grove_luma = dot(groves, vec3(0.28, 0.61, 0.11));
	vec3 meadow = tone * vec3(1.17, 1.06, 0.76);
	float clearing = smoothstep(0.44, 0.79, grove_luma * 1.13 + COLOR.b * 0.47);
	tone = mix(tone, meadow, clearing * texture_strength * 0.69);
	float density = smoothstep(0.15, 0.59, canopy_luma + grove_luma * 0.24);
	tone *= mix(1.0, 0.59 + density * 0.45, texture_strength * (1.0 - clearing * 0.38));
	ALBEDO = tone * mix(vec3(0.82, 0.90, 1.0), vec3(1.0), COLOR.g) * COLOR.g;
}
