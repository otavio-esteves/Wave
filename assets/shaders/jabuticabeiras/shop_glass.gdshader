shader_type spatial;
render_mode unshaded, depth_draw_never;

#include "street_sky.gdshaderinc"
#include "street_light.gdshaderinc"

uniform sampler2D sky_panorama : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D opposite_frontage : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 glass_site;

void vertex() {
	glass_site = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float grazing = 1.0 - facing;
	mat3 view_to_world = mat3(INV_VIEW_MATRIX);
	vec3 outward = view_to_world * NORMAL;
	vec3 ray = view_to_world * reflect(-VIEW, NORMAL);
	vec3 sky = street_cloud_color(sky_panorama, ray, 2.7);
	float skyline = 0.16 + 0.046 * sin(ray.x * 15.0 + 1.1) + 0.027 * cos(ray.z * 22.0);
	float open_sky = smoothstep(skyline - 0.10, skyline + 0.04, ray.y);
	vec3 across = glass_site + ray * (10.6 / max(dot(ray, outward), 0.19));
	float lot = -across.z / 8.3;
	float elevation = (across.y - (0.5 - across.z * 0.026)) / 6.2;
	float window_band = smoothstep(-0.10, 0.18, elevation) * (1.0 - smoothstep(0.76, 1.10, elevation));
	float street_face = step(0.0, outward.x);
	float variant = mod(floor(lot) + street_face * 2.0, 4.0);
	vec2 frontage_uv = vec2((variant + mix(0.07, 0.93, fract(lot))) * 0.25, clamp(1.0 - elevation, 0.02, 0.98));
	vec3 frontage = textureLod(opposite_frontage, frontage_uv, 3.2).rgb;
	vec3 neighborhood = mix(vec3(0.13, 0.18, 0.19), frontage * vec3(0.60, 0.67, 0.69), window_band * 0.72);
	vec3 reflection = mix(neighborhood, sky * vec3(0.80, 0.91, 1.0), open_sky);
	if (has_street_light) {
		vec4 field;
		vec3 bent;
		sample_street_light(glass_site, field, bent);
		reflection *= mix(0.75, 1.0, field.r);
		reflection += field.g * vec3(0.24, 0.14, 0.065);
	}
	float grime = smoothstep(0.75, 1.0, UV.y) * smoothstep(-0.08, 0.70,
		sin(UV.x * 148.0 + sin(UV.x * 58.0)) * 0.42 + sin(UV.x * 16.3) * 0.31);
	reflection = mix(reflection, vec3(0.41, 0.36, 0.29), grime * 0.18);
	ALBEDO = reflection;
	ALPHA = 0.11 + 0.65 * grazing * grazing * grazing + grime * 0.085;
}
