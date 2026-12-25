shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, alpha_to_coverage;

#include "street_light.gdshaderinc"

uniform sampler2D leaf_spray : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D branch_spray : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool antialias_leaves = false;
uniform bool flowers = false;
uniform bool botanical_detail = false;
uniform bool distant_grove = false;
uniform vec4 flower_tint : source_color = vec4(1.0);
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform float sway = 0.0;
uniform bool has_canopy_light = false;
uniform bool baked_sun = true;
varying vec2 canopy_light;
varying vec3 crown_lighting;
varying vec3 crown_normal;

void vertex() {
	canopy_light = has_canopy_light ? CUSTOM0.rg : vec2(1.0);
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
	vec4 leaf;
	bool whole_branch = botanical_detail && UV.x > 1.5;
	if (whole_branch) {
		vec2 branch_uv = UV - vec2(2.0, 0.0);
		leaf = texture(branch_spray, branch_uv);
		ALPHA_TEXTURE_COORDINATE = branch_uv * vec2(textureSize(branch_spray, 0));
	} else {
		leaf = texture(leaf_spray, UV);
		ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(leaf_spray, 0));
	}
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = flowers ? 0.38 : 0.33;
	ALPHA_ANTIALIASING_EDGE = antialias_leaves ? (flowers ? 0.29 : 0.24) : 0.0;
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
	float canopy_open = mix(0.59, 1.0, exposure) * mix(0.85, 1.04, skylight);
	if (botanical_detail) {
		// Fine veins and petal shading come from the atlas. Give the
		// open tips more color and let skylight reach the underside.
		canopy_open = mix(0.72, 1.03, exposure) * mix(0.90, 1.06, skylight);
		if (whole_branch) {
			canopy_open *= mix(0.62, 0.92, exposure);
		}
		tint = flowers ? mix(vec3(0.83), COLOR.rgb, 0.19) : mix(vec3(0.91, 1.03, 0.92), COLOR.rgb, 0.17);
		if (flowers) {
			// The open corollas bleach unevenly between flower clusters.
			leaf_color *= mix(vec3(1.02, 0.86, 0.80), vec3(1.0, 1.04, 1.0), UV2.y);
			leaf_color = mix(leaf_color, vec3(luma * 1.24, luma * 1.11, luma * 0.64),
				0.46 * smoothstep(0.49, 1.0, UV2.y));
		} else {
			leaf_color *= mix(vec3(0.77, 0.88, 1.06), vec3(0.98, 1.04, 0.96), UV2.y);
			// The distal leaves on a flushing shoot have copper pigment.
			// Use atlas luminance to retain the veins and glossy highlights.
			leaf_color = mix(leaf_color, luma * vec3(1.89, 0.82, 0.52), UV2.x * 0.92);
		}
	}
	// Open sky leaks into the crown from the sides even below a dense shoot.
	float sky_open = mix(0.62, 1.0, canopy_light.y);
	float direct_open = mix(baked_sun ? 0.56 : 0.86, 1.0, canopy_light.x);
	float occlusion = sky_open * mix(0.46, 1.0, exposure) * mix(0.78, 1.0, skylight);
	bool leafy_crown = botanical_detail && !flowers;
	if (leafy_crown) {
		leaf_color = mix(vec3(dot(leaf_color, vec3(0.24, 0.69, 0.07))), leaf_color, 0.82);
		// The sun and sky have separate visibility samples. A blocked sunbeam
		// should not remove indirect light from the same leaf a second time.
		canopy_open = mix(0.83, 1.03, exposure) * mix(0.88, 1.0, skylight);
		direct_open = mix(baked_sun ? 0.61 : 0.95, 1.0, canopy_light.x);
		sky_open = mix(0.78, 1.0, canopy_light.y);
		occlusion = mix(0.73, 1.0, canopy_light.y) * mix(0.88, 1.0, exposure);
		float lit_tip = canopy_light.x * mix(0.50, 1.0, crown_lighting.z) * smoothstep(-0.36, 0.74, sunward);
		float blade = smoothstep(0.06, 0.36, (leaf.g - leaf.r * 0.87) / max(leaf.g, 0.01));
		// Light penetrates the chlorophyll at an exposed tip. Keep the
		// same photographed shoot cooler in the shade of an upper branch.
		float spread = lit_tip * blade * mix(0.62, 1.0, UV2.y);
		leaf_color = mix(leaf_color, leaf_color * vec3(1.24, 1.09, 0.73)
			+ vec3(0.047, 0.037, 0.003), spread);
		tint *= mix(vec3(0.88, 0.97, 1.04), vec3(1.18, 1.08, 0.92), lit_tip);
	}
	ALBEDO = leaf_color * tint * canopy_open * direct_open * sky_open;
	AO = occlusion;
	AO_LIGHT_AFFECT = leafy_crown ? 0.14 : 0.29;
	ROUGHNESS = mix(0.85, 0.64, exposure);
	SPECULAR = flowers ? 0.19 : 0.25;
	if (leafy_crown) {
		ROUGHNESS = mix(0.80, 0.62, exposure);
		SPECULAR = 0.19;
	}
	BACKLIGHT = leaf_color * mix(vec3(0.077, 0.101, 0.042), vec3(0.23, 0.24, 0.083), transmitted);
	vec3 canopy_sky = vec3(0.090, 0.139, 0.162) * skylight * (0.35 + 0.65 * outward);
	vec3 passage = vec3(0.69, 0.76, 0.28) * transmitted * (flowers ? 0.062 : 0.15);
	EMISSION = leaf_color * (canopy_sky * 0.74 + passage + vec3(0.39, 0.25, 0.09) * crown_lighting.y * 0.24);
	if (botanical_detail) {
		EMISSION += leaf_color * vec3(0.063, 0.08, 0.064) * mix(0.48, 1.0, skylight);
		EMISSION *= sky_open;
	}
	if (leafy_crown) {
		// A thin blade transmits light through one layer of pigment. Keep the
		// woody parts of the photographed branch opaque against the sky.
		float blade = smoothstep(0.03, 0.32, (leaf.g - 0.80 * leaf.r) / max(leaf.g, 0.004));
		vec3 scatter_color = sqrt(max(leaf_color, vec3(0.0))) * vec3(0.88, 0.91, 0.72);
		float sky_scatter = mix(0.095, 0.31, canopy_light.y) * mix(0.64, 1.0, skylight);
		float sun_scatter = transmitted * mix(0.26, 1.0, canopy_light.x);
		EMISSION += scatter_color * (sky_scatter + sun_scatter * 0.15) * blade;
		BACKLIGHT = scatter_color * (0.22 + 0.40 * sun_scatter) * blade;
	}
	if (!botanical_detail && !distant_grove) {
		// Root contact and leaf tilt give the small plants volume. The sky
		// reaches the upper fronds through the gaps between the lower leaves.
		float tip = 1.0 - clamp(UV.y, 0.0, 1.0);
		float open = smoothstep(0.06, 0.94, tip * 0.55 + outward * 0.25 + skylight * 0.26);
		ALBEDO *= mix(vec3(0.70, 0.78, 0.79), vec3(1.10, 1.05, 0.89), open);
		AO *= mix(0.67, 1.0, open);
		SPECULAR = 0.12;
		ROUGHNESS = mix(0.92, 0.73, open);
	}
	if (distant_grove) {
		EMISSION += vec3(0.019, 0.028, 0.033) * (0.48 + luma * 0.38 + outward * 0.42);
	}
}
