shader_type spatial;

// Metres in the yard keep the paint and the aggregate at vehicle scale.
uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 paint : source_color = vec4(0.77, 0.59, 0.26, 1.0);
uniform float lane_center = 0.0;
varying vec2 metres;

void vertex() {
	metres = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 tile = metres / 3.5;
	vec3 stone = texture(aggregate, tile).rgb;
	float grain = dot(stone, vec3(0.299, 0.587, 0.114));
	float side = abs(metres.x - lane_center) - 0.055;
	float end = max(abs(mod(metres.y + 2.5, 5.0) - 2.5) - 0.92, abs(metres.y) - 24.0);
	float edge = max(side, end);
	float aa = max(fwidth(edge), 0.001);
	float mark = 1.0 - smoothstep(-aa, aa, edge);
	ALBEDO = mix(stone * 0.63, paint.rgb, mark * clamp(0.63 + grain, 0.65, 0.92));
	ROUGHNESS = 0.93;
	NORMAL_MAP = texture(relief, tile).rgb;
	NORMAL_MAP_DEPTH = 0.36;
}
