shader_type spatial;

uniform sampler2D paper_labels : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D skin_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;


void fragment() {
	int finish = int(floor(UV2.x + 0.001));
	vec3 paint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		paint = pow(paint, vec3(2.2));
	}
	float roughness = 0.75;
	if (finish < 4) {
		vec2 tile = vec2(float(finish % 2), float(finish / 2));
		vec2 coords = vec2(fract(UV.x + UV2.y * 0.713), clamp(UV.y, 0.0, 1.0));
		vec2 peel_uv = 0.5 * tile + mix(vec2(0.008), vec2(0.492), coords);
		vec3 peel = textureGrad(skin_albedo, peel_uv, dFdx(UV) * 0.484, dFdy(UV) * 0.484).rgb;
		float luminance = dot(peel, vec3(0.30, 0.59, 0.11));
		float ripeness = max(max(paint.r, paint.g), paint.b);
		float pigment = finish == 3 ? 0.74 * smoothstep(0.36, 0.70, ripeness) : 0.74;
		paint = mix(paint, peel * (0.77 + 0.32 * ripeness), pigment);
		if (finish == 0) {
			float shoulder = smoothstep(0.72, 0.95, UV.y) * smoothstep(-0.50, 0.75, sin(UV2.y * 3.4));
			paint = mix(paint, vec3(0.53, 0.30, 0.14), 0.28 * shoulder) * vec3(0.93, 0.97, 0.99);
		}
		// Fine relief follows the peel instead of introducing unrelated black flecks.
		vec3 du = dFdx(VERTEX), dv = dFdy(VERTEX);
		vec3 r1 = cross(dv, NORMAL), r2 = cross(NORMAL, du);
		float det = dot(du, r1);
		float height = luminance * (finish == 1 ? 0.0017 : 0.00085);
		NORMAL = normalize(NORMAL - sign(det) * (r1 * dFdx(height) + r2 * dFdy(height)) / max(abs(det), 0.0000001));
		roughness = finish == 0 ? 0.43 : (finish == 1 ? 0.92 : 0.63);
	} else if (finish == 4) {
		roughness = 0.20;
	} else if (finish == 5) {
		paint *= texture(paper_labels, UV).rgb;
	} else if (finish == 6) {
		roughness = 0.37;
	}
	float contact = 1.0 - 1.2 * fract(UV2.x + 0.001);
	float sky = COLOR.a * contact;
	paint *= contact;
	ALBEDO = paint * mix(0.58, 1.04, sky);
	EMISSION = paint * (0.019 + sky * 0.24);
	if (finish == 4 || finish == 6) {
		float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
		EMISSION += vec3(0.18, 0.21, 0.20) * edge * (0.25 + 0.75 * sky);
	}
	ROUGHNESS = roughness;
	METALLIC = finish == 6 ? 0.43 : 0.0;
	SPECULAR = finish == 1 || finish == 7 ? 0.13 : 0.38;
}
