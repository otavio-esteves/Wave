shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D shop_finishes : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool colored_canvas = false;
uniform vec4 fabric_dye : source_color = vec4(0.55, 0.23, 0.19, 1.0);
varying vec3 canvas_point;

void vertex() {
	canvas_point = VERTEX;
}

void fragment() {
	float run = clamp(canvas_point.x + 0.5, 0.0, 0.9999) * 14.0;
	float stripe = mod(floor(run), 2.0);
	float fold = fract(run);
	vec2 weave = vec2(mix(0.006, 0.052, stripe) + fold * 0.032,
		mix(0.507, 0.983, clamp(canvas_point.z + 0.5, 0.0, 1.0)));
	vec3 cloth = textureGrad(shop_finishes, weave,
		vec2(dFdx(run) * 0.032, dFdx(canvas_point.z) * 0.476),
		vec2(dFdy(run) * 0.032, dFdy(canvas_point.z) * 0.476)).rgb;
	if (colored_canvas) {
		float weave_luma = dot(cloth, vec3(0.26, 0.64, 0.10));
		vec3 canvas_tone = mix(vec3(0.77, 0.69, 0.55), fabric_dye.rgb, stripe);
		cloth = canvas_tone * (0.73 + weave_luma * 0.37);
	}
	float stitching = 1.0 - smoothstep(0.008, 0.026 + fwidth(run), min(fold, 1.0 - fold));
	float rain_edge = smoothstep(0.17, 0.5, canvas_point.z);
	vec3 normal = mat3(INV_VIEW_MATRIX) * NORMAL;
	ALBEDO = cloth * (1.0 - 0.16 * rain_edge - 0.11 * stitching);
	EMISSION = cloth * mix(vec3(0.13, 0.091, 0.050), vec3(0.018), smoothstep(-0.4, 0.25, normal.y));
	ROUGHNESS = 0.96;
	SPECULAR = 0.14;
}
