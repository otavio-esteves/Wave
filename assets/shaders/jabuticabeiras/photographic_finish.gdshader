shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D picture : hint_screen_texture, filter_linear_mipmap, repeat_disable;

vec3 highlights(vec3 value) {
	float luma = dot(value, vec3(0.26, 0.62, 0.12));
	float peak = max(max(value.r, value.g), value.b);
	return value * smoothstep(0.64, 1.03, luma + 0.11 * peak);
}

void fragment() {
	vec2 site = SCREEN_UV;
	vec3 photo = textureLod(picture, site, 0.0).rgb;
	vec3 tight = highlights(textureLod(picture, site, 3.5).rgb);
	vec3 soft = highlights(textureLod(picture, site, 5.5).rgb);
	float light = dot(photo, vec3(0.23, 0.67, 0.10));
	// Let tile, stucco and concrete keep their own highlights. Only a small
	// amount of neighboring bright light scatters into the lens.
	vec3 headroom = max(vec3(0.0), vec3(1.0) - photo);
	vec3 adjusted = photo + headroom * (tight * 0.050 + soft * 0.033) * vec3(1.08, 0.99, 0.89);
	float shade = (1.0 - smoothstep(0.12, 0.46, light)) * smoothstep(0.01, 0.12, light);
	adjusted *= vec3(1.0) + shade * vec3(-0.045, -0.012, 0.018);
	vec2 frame = (site - 0.5) * vec2(1.67, 1.78);
	float edge = smoothstep(0.60, 1.22, length(frame));
	COLOR = vec4(adjusted * (1.0 - edge * 0.045), 1.0);
}
