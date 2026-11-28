shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, alpha_to_coverage;

#include "street_light.gdshaderinc"

uniform sampler2D leaf_spray : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool antialias_leaves = false;
uniform bool flowers = false;
uniform bool distant_grove = false;
uniform vec4 flower_tint : source_color = vec4(1.0);
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform float sway = 0.0;
varying vec3 crown_lighting;
varying vec3 crown_normal;

void vertex() {
	vec3 site = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	crown_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (sway > 0.0 && !distant_grove) {
		float gust = 0.70 * sin(TIME * 1.22 + dot(site.xz, vec2(0.22, 0.13)));
		gust += 0.30 * sin(TIME * 2.12 + site.y * 0.73 - site.z * 0.21);
		float flutter = sin(TIME * 3.40 + site.y * 3.1 + site.x);
		float tip = COLOR.a < 0.98 ? COLOR.a : clamp(COLOR.r * 1.4 - 0.27, 0.0, 1.0);
		vec2 horizontal_scale = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
		VERTEX.xz += vec2(gust + flutter * 0.16, gust * 0.44) * (sway * tip / horizontal_scale);
	}
	crown_lighting = vec3(0.76, 0.0, 1.0);
	if (has_street_light && !distant_grove) {
		vec4 field = street_light_at_nearest_slice(site);
		crown_lighting = vec3(max(field.r, 0.31), field.g, field.a);
	}
}

void fragment() {
	vec4 leaf = texture(leaf_spray, UV);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = flowers ? 0.38 : 0.33;
	ALPHA_ANTIALIASING_EDGE = antialias_leaves ? (flowers ? 0.29 : 0.24) : 0.0;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(leaf_spray, 0));
	bool in_crown = COLOR.a < 0.98 || distant_grove;
	vec3 facing_normal = normalize(crown_normal);
	if (in_crown) {
		NORMAL = normalize(mat3(VIEW_MATRIX) * facing_normal);
	} else if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float exposure = in_crown ? COLOR.a : 0.78;
	float skylight = crown_lighting.x;
	float outward = smoothstep(-0.65, 0.6, facing_normal.y);
	float sunward = dot(facing_normal, sun_direction);
	float transmitted = smoothstep(-0.21, 0.72, -sunward) * smoothstep(0.31, 0.98, exposure);
	transmitted *= 0.22 + 0.78 * crown_lighting.z;
	float luma = dot(leaf.rgb, vec3(0.24, 0.69, 0.07));
	vec3 leaf_color = mix(vec3(luma), leaf.rgb, 0.91);
	vec3 tint = mix(vec3(0.60, 0.65, 0.59), COLOR.rgb, 0.38);
	if (flowers) {
		tint = flower_tint.rgb * mix(0.73, 0.98, COLOR.g);
		leaf_color = leaf.rgb;
	}
	float canopy_open = mix(0.54, 1.0, exposure) * mix(0.82, 1.07, skylight);
	ALBEDO = leaf_color * tint * canopy_open;
	AO = mix(0.46, 1.0, exposure) * mix(0.78, 1.0, skylight);
	AO_LIGHT_AFFECT = 0.29;
	ROUGHNESS = mix(0.85, 0.64, exposure);
	SPECULAR = flowers ? 0.19 : 0.25;
	BACKLIGHT = leaf_color * mix(vec3(0.077, 0.101, 0.042), vec3(0.23, 0.24, 0.083), transmitted);
	vec3 canopy_sky = vec3(0.090, 0.139, 0.162) * skylight * (0.35 + 0.65 * outward);
	vec3 passage = vec3(0.79, 0.61, 0.17) * transmitted * (flowers ? 0.062 : 0.12);
	EMISSION = leaf_color * (canopy_sky * 0.44 + passage + vec3(0.39, 0.25, 0.09) * crown_lighting.y * 0.24);
	if (distant_grove) {
		EMISSION += vec3(0.019, 0.028, 0.033) * (0.48 + luma * 0.38 + outward * 0.42);
	}
}
