shader_type spatial;

uniform sampler2D bark_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_response : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 grain_scale = vec3(15.0, 12.0, 15.0);
uniform vec4 bark_tint : source_color = vec4(1.0);
uniform float relief = 0.5;
uniform float surface_specular = 0.29;
uniform float pore_contrast = 0.22;
uniform bool use_relief = true;

uniform bool has_canopy_light = false;
uniform bool baked_sun = true;
varying vec2 canopy_light;
varying vec3 grain_position;
varying vec3 rest_position;
varying float grain_weight;

void vertex() {
	canopy_light = has_canopy_light ? CUSTOM0.rg : vec2(1.0);
	grain_position = vec3(UV.x, UV.y, UV2.x) * grain_scale * 1.62;
	rest_position = VERTEX * grain_scale * 1.62;
	grain_weight = UV2.y;
}

vec3 projection_weights(vec3 dx, vec3 dy) {
	vec3 n = cross(dx, dy);
	vec3 weights = pow(abs(n) / max(length(n), 0.00001), vec3(3.6)) + vec3(0.0001);
	return weights / (weights.x + weights.y + weights.z);
}

vec3 sample_bark(sampler2D map, vec3 p, vec3 dx, vec3 dy, vec3 weights) {
	return textureGrad(map, p.zy, dx.zy, dy.zy).rgb * weights.x
		+ textureGrad(map, p.xz, dx.xz, dy.xz).rgb * weights.y
		+ textureGrad(map, p.xy, dx.xy, dy.xy).rgb * weights.z;
}

// Convert the texture-space relief to a gradient on the shaded surface.
vec3 peel_gradient(vec2 uv, vec2 dx, vec2 dy, vec3 du, vec3 dv) {
	vec3 sample_normal = textureGrad(bark_normal, uv, dx, dy).xyz * 2.0 - 1.0;
	vec3 along = du * dx.x + dv * dy.x;
	vec3 across = du * dx.y + dv * dy.y;
	along *= inversesqrt(max(dot(along, along), 0.00000001));
	across *= inversesqrt(max(dot(across, across), 0.00000001));
	return (along * sample_normal.x + across * sample_normal.y) / max(sample_normal.z, 0.58);
}

vec3 bark_gradient(vec3 p, vec3 dx, vec3 dy, vec3 weights, vec3 du, vec3 dv) {
	return peel_gradient(p.zy, dx.zy, dy.zy, du, dv) * weights.x
		+ peel_gradient(p.xz, dx.xz, dy.xz, du, dv) * weights.y
		+ peel_gradient(p.xy, dx.xy, dy.xy, du, dv) * weights.z;
}

void fragment() {
	// In bark space Y follows the wood. At a fork, blend the two texture
	// projections after sampling so the grain does not bunch up into rings.
	vec3 grain_dx = dFdx(grain_position);
	vec3 grain_dy = dFdy(grain_position);
	vec3 rest_dx = dFdx(rest_position);
	vec3 rest_dy = dFdy(rest_position);
	vec3 weights = projection_weights(grain_dx, grain_dy);
	vec3 rest_weights = projection_weights(rest_dx, rest_dy);

	vec3 base = sample_bark(bark_albedo, grain_position, grain_dx, grain_dy, weights);
	vec3 response = sample_bark(bark_response, grain_position, grain_dx, grain_dy, weights);
	if (grain_weight < 0.99) {
		base = mix(sample_bark(bark_albedo, rest_position, rest_dx, rest_dy, rest_weights), base, grain_weight);
		response = mix(sample_bark(bark_response, rest_position, rest_dx, rest_dy, rest_weights), response, grain_weight);
	}
	float pores_in_color = (response.b - 0.5) * 2.0;
	if (use_relief && pore_contrast > 0.2) {
		vec3 frequency = vec3(2.7, 2.2, 2.7);
		vec3 position = mix(rest_position, grain_position, grain_weight) * frequency + vec3(0.37, 0.19, 0.61);
		vec3 micro_dx = mix(rest_dx, grain_dx, grain_weight) * frequency;
		vec3 micro_dy = mix(rest_dy, grain_dy, grain_weight) * frequency;
		float fine_detail = sample_bark(bark_response, position, micro_dx, micro_dy,
			projection_weights(micro_dx, micro_dy)).b;
		pores_in_color += (fine_detail - 0.5) * 1.35;
	}
	// The exfoliating skin catches daylight on the pale plates; older wood
	// underneath is cooler and more muted than newly exposed cinnamon bark.
	float bark_value = dot(base, vec3(0.26, 0.64, 0.10));
	vec3 weathered = mix(vec3(bark_value) * vec3(0.99, 1.02, 1.01), base, 0.64);
	float plate = smoothstep(0.28, 0.70, bark_value + pores_in_color * 0.10);
	base = mix(weathered * 0.86, base * vec3(1.10, 1.09, 1.06), plate);
	ALBEDO = base * bark_tint.rgb * COLOR.rgb * (1.0 + pores_in_color * pore_contrast * 1.31);
	float shelter = mix(0.73, 1.0, canopy_light.y);
	ALBEDO *= shelter * mix(baked_sun ? 0.57 : 0.86, 1.0, canopy_light.x);
	AO = response.r * shelter;
	AO_LIGHT_AFFECT = 0.20;
	ROUGHNESS = response.g;
	SPECULAR = surface_specular;

	if (use_relief) {
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 n = normalize(NORMAL);
		float winding = dot(cross(dpdx, dpdy), n) < 0.0 ? -1.0 : 1.0;
		vec3 du = cross(dpdy, n);
		vec3 dv = cross(n, dpdx);
		vec3 pores = bark_gradient(grain_position, grain_dx, grain_dy, weights, du, dv);
		if (grain_weight < 0.99) {
			pores = mix(bark_gradient(rest_position, rest_dx, rest_dy, rest_weights, du, dv), pores, grain_weight);
		}
		NORMAL = normalize(n + pores * (relief * winding));
	}
}
