shader_type spatial;
render_mode diffuse_burley;

#include "street_sky.gdshaderinc"
#include "street_light.gdshaderinc"

uniform sampler2D finishes : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D weathering : filter_linear_mipmap, repeat_enable;
uniform sampler2D street_sky : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D shop_finishes : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D opposite_frontage : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D construction_surfaces : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D construction_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rooms : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 atlas_tile;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
uniform bool material_detail = true;
uniform bool use_baked_shadow = false;
uniform bool has_weathering = false;
uniform bool vertex_light_bake = false;
uniform sampler2D facade_sun_depth : filter_nearest, repeat_disable;
uniform bool has_facade_sun = false;
uniform vec4 sun_atlas_u;
uniform vec4 sun_atlas_v;
uniform float sun_texels_per_meter = 12.0;

varying vec3 site;
varying vec4 vertex_field;

void vertex() {
	site = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vertex_field = vec4(0.91, 0.0, 0.21, 1.0);
	if (has_street_light && vertex_light_bake) {
		vec3 normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
		vertex_field = street_light_at_nearest_slice(site + normal * 0.42);
	}
}

// Compare depths before bilinear filtering. Each tap tests the plane of the
// actual receiver at that tap, so a diagonal wall cannot shadow itself.
float facade_sunlight(vec3 point, vec3 normal, float fallback) {
	vec2 pixel = (vec2(dot(point, sun_atlas_u.xyz), dot(point, sun_atlas_v.xyz))
		- vec2(sun_atlas_u.w, sun_atlas_v.w)) * sun_texels_per_meter - vec2(0.5);
	ivec2 first = ivec2(floor(pixel));
	if (any(lessThan(first, ivec2(0))) || any(greaterThanEqual(first + ivec2(1), textureSize(facade_sun_depth, 0)))) {
		return fallback;
	}
	float depth = dot(point, sun_direction) + 0.065;
	vec2 slope = -vec2(dot(normal, sun_atlas_u.xyz), dot(normal, sun_atlas_v.xyz))
		/ (max(dot(normal, sun_direction), 0.12) * sun_texels_per_meter);
	vec2 f = fract(pixel);
	float visibility = 0.0;
	for (int y = 0; y < 2; y++) {
		for (int x = 0; x < 2; x++) {
			ivec2 corner = ivec2(x, y);
			vec2 delta = vec2(corner) - f;
			float receiver = depth + dot(slope, delta);
			float closest = texelFetch(facade_sun_depth, first + corner, 0).r;
			visibility += step(closest, receiver) * (1.0 - abs(delta.x)) * (1.0 - abs(delta.y));
		}
	}
	return visibility;
}

vec3 trim_sample(vec2 uv, vec2 quadrant) {
	vec2 tile_size = vec2(0.485, 0.481);
	return textureGrad(shop_finishes, quadrant * 0.5 + vec2(0.007, 0.009) + fract(uv) * tile_size,
		dFdx(uv) * tile_size, dFdy(uv) * tile_size).rgb;
}

vec3 window_reflection(vec3 ray, vec3 outward, vec3 sky) {
	// Project the reflected ray across the street onto a row of distant facades.
	// Details move across the pane as the car passes, with the sky above the roofs.
	float incidence = max(dot(ray, outward), 0.20);
	vec3 opposite = site + ray * (10.5 / incidence);
	float run = -opposite.z / 7.8;
	float floor_height = street_elevation(-opposite.z) + 0.15;
	float level = (opposite.y - floor_height) / 6.3;
	float roof = 0.89 + 0.07 * sin(floor(run) * 2.14);
	float fader = smoothstep(roof - 0.04, roof + 0.10, level);
	vec3 neighbor = vec3(0.24, 0.28, 0.29);
	if (material_detail && fader < 0.999 && abs(outward.x) > 0.32) {
		float bay = mod(floor(run) * 3.0 + step(0.0, outward.x), 4.0);
		vec2 frame = vec2((bay + 0.045 + fract(run) * 0.91) * 0.25, clamp(1.0 - level, 0.016, 0.984));
		vec3 wall = textureLod(opposite_frontage, frame, 3.0).rgb;
		neighbor = mix(neighbor, wall * vec3(0.67, 0.72, 0.78), 0.68) * smoothstep(-0.76, -0.10, level);
	}
	return mix(neighbor, sky, fader);
}

void fragment() {
	float kind = UV2.x;
	vec3 base = COLOR.rgb;
	float occlusion = clamp(UV2.y, 0.25, 1.0);
	ROUGHNESS = 0.89;
	SPECULAR = 0.24;
	if (kind < 5.5) {
		vec2 cell = vec2(mod(round(kind), 3.0), floor(round(kind) / 3.0));
		vec2 size = vec2(textureSize(finishes, 0));
		vec2 scale = vec2(atlas_tile.x) / size;
		vec2 texture_uv = (cell * (atlas_tile.x + 2.0 * atlas_tile.y) + atlas_tile.y) / size + fract(UV) * scale;
		vec2 horizontal = dFdx(UV) * scale;
		vec2 vertical = dFdy(UV) * scale;
		vec3 material_color = textureGrad(finishes, texture_uv, horizontal, vertical).rgb;
		float luma = dot(material_color, vec3(0.24, 0.66, 0.10));
		vec3 mineral = mix(vec3(luma), material_color, 0.54);
		base *= mix(mineral, vec3(1.0), 0.29);
		float height_from_base = COLOR.a * 8.0 - 0.4;
		float capillary = 1.0 - smoothstep(0.12, 1.05, height_from_base);
		float upright = 1.0 - abs((mat3(INV_VIEW_MATRIX) * NORMAL).y);
		if (has_weathering && kind < 2.6) {
			vec2 direction = vec2(site.x + site.z * 0.73, site.y) * vec2(0.171, 0.242);
			vec4 deposit = texture(weathering, direction);
			float drip = deposit.r * upright * (0.27 + 0.61 * capillary);
			float lime = max(0.0, deposit.g - 0.22) * (0.38 + 0.55 * capillary);
			float spores = deposit.b * capillary * upright * (0.65 + (1.0 - occlusion) * 0.67);
			base *= mix(vec3(1.0), vec3(0.72, 0.66, 0.59), drip * 0.63 + capillary * 0.13);
			base = mix(base, base * 0.57 + vec3(0.082, 0.082, 0.039), spores * 0.57);
			base = mix(base, base * 0.79 + vec3(0.14, 0.125, 0.103), lime * 0.58);
			if (kind < 0.5) {
				base = mix(base, vec3(0.36, 0.26, 0.20) * (0.69 + luma * 0.61),
					deposit.a * (0.13 + 0.27 * capillary) * upright);
			}
			ROUGHNESS -= drip * 0.14;
		}
		EMISSION = base * vec3(0.020, 0.027, 0.039) * occlusion;
		if (kind > 3.5 && kind < 4.5) {
			base = material_color * (vec3(0.46) + COLOR.rgb * 0.85);
			ROUGHNESS = 0.83;
		} else if (kind > 4.5) {
			base = mix(material_color, base, 0.43);
			ROUGHNESS = 0.46;
		}
		if (material_detail) {
			NORMAL_MAP = textureGrad(relief, texture_uv, horizontal, vertical).rgb;
			NORMAL_MAP_DEPTH = 0.53;
		}
	} else if (kind < 6.5) {
		// Painted steel stays dielectric where its enamel is intact. Rain
		// carries fine rust and road dust toward the bottom of the gate.
		float foot = 1.0 - smoothstep(0.05, 0.89, COLOR.a * 8.0 - 0.40);
		vec4 patina = has_weathering ? texture(weathering, vec2(site.x + site.z * 0.81, site.y) * vec2(0.54, 0.36)) : vec4(0.0);
		float oxide = smoothstep(0.43, 0.88, patina.a + patina.r * 0.33) * (0.06 + 0.65 * foot);
		base = mix(base * (0.91 + 0.12 * patina.g), vec3(0.25, 0.135, 0.077), oxide * 0.67);
		ROUGHNESS = 0.38 + patina.g * 0.15 + oxide * 0.33;
		METALLIC = 0.07;
		SPECULAR = 0.42;
	} else if (kind < 7.5 || (kind > 8.5 && kind < 9.5)) {
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float fresnel = pow(1.0 - facing, 2.6);
		mat3 camera_to_world = mat3(INV_VIEW_MATRIX);
		vec3 ray = camera_to_world * reflect(-VIEW, NORMAL);
		vec3 sky = vec3(0.33, 0.41, 0.54);
		if (material_detail) {
			sky = street_cloud_color(street_sky, ray, 2.45) * vec3(0.81, 0.90, 1.01);
		}
		vec3 reflection = window_reflection(ray, camera_to_world * NORMAL, sky);
		float value = dot(base, vec3(0.27, 0.60, 0.13));
		vec3 interior = mix(vec3(value), base, 0.54) * 0.25;
		if (kind > 8.5) {
			vec2 through_glass = vec2(dot(VIEW, TANGENT), dot(VIEW, BINORMAL)) * (0.044 / max(facing, 0.28));
			vec3 curtain = trim_sample(UV * vec2(0.73, 0.63) + through_glass, vec2(1.0, 0.0));
			interior = curtain * mix(vec3(0.32, 0.34, 0.33), base * 0.68, 0.61);
		}
		EMISSION = interior * occlusion * (1.0 - 0.68 * fresnel) + reflection * (0.21 + fresnel * 0.51);
		ROUGHNESS = 0.19;
		SPECULAR = 0.48;
		base = mix(vec3(value), base, 0.35) * 0.25;
	} else if (kind < 8.5) {
		EMISSION = base * 1.62;
		ROUGHNESS = 0.49;
	} else if (kind < 10.5) {
		vec3 enamel = trim_sample(UV * vec2(0.58, 1.05), vec2(0.0));
		float stain = dot(enamel, vec3(0.28, 0.62, 0.10));
		base = mix(base * (0.47 + 0.99 * stain), enamel * (0.59 + base * 0.42), 0.37);
		ROUGHNESS = 0.51 + 0.19 * (1.0 - stain);
		METALLIC = 0.16;
		SPECULAR = 0.42;
	} else if (kind < 11.5) {
		vec3 timber = trim_sample(UV * vec2(0.72, 1.12), vec2(1.0));
		base *= 0.66 + dot(timber, vec3(0.35, 0.56, 0.09)) * 0.72;
		ROUGHNESS = 0.67;
		SPECULAR = 0.28;
	} else if (kind < 15.5) {
		float surface = round(kind) - 12.0;
		vec2 quadrant = vec2(mod(surface, 2.0), floor(surface * 0.5));
		vec2 size = vec2(0.485, 0.481);
		vec2 address = quadrant * 0.5 + vec2(0.007, 0.009) + fract(UV) * size;
		vec2 dx = dFdx(UV) * size;
		vec2 dy = dFdy(UV) * size;
		vec3 color = textureGrad(construction_surfaces, address, dx, dy).rgb;
		float luminance = dot(color, vec3(0.28, 0.60, 0.12));
		float mineral = surface < 0.5 || surface > 2.5 ? 0.74 : 0.30;
		if (surface > 0.5 && surface < 1.5) {
			// Pores in the floated plaster show the grey substrate, while the
			// raised islands retain their coats of lime and earth pigment.
			float skin = smoothstep(0.18, 0.81, luminance);
			base = mix(base * vec3(0.55, 0.54, 0.49), base * 1.08, skin);
		} else if (surface < 0.5) {
			// The plinth has grey basalt in pale lime mortar. Keep its mineral
			// midtones visible when the bottom of the wall is in shade.
			vec3 stone = mix(vec3(luminance), color, mineral);
			base = base * (0.27 + 0.70 * stone) + stone * 0.15;
		} else {
			base = mix(vec3(luminance), color, mineral) * mix(base, vec3(1.0), 0.25);
		}
		float damp = (1.0 - smoothstep(0.04, 0.91, COLOR.a * 8.0 - 0.40)) * (1.0 - luminance);
		base *= 1.0 - 0.18 * damp;
		if (has_weathering && surface < 1.5) {
			float vertical = 1.0 - abs((mat3(INV_VIEW_MATRIX) * NORMAL).y);
			vec2 drift_uv = vec2(site.x * 0.57 + site.z * 0.82, site.y) * vec2(0.163, 0.223);
			vec4 deposit = texture(weathering, drift_uv);
			float washed = deposit.r * vertical * (0.26 + 0.61 * damp);
			float chalk = max(deposit.g - 0.37, 0.0) * vertical * (0.52 + damp * 0.49);
			float bloom = smoothstep(0.31, 0.87, deposit.b) * damp;
			base *= mix(vec3(1.0), vec3(0.69, 0.65, 0.57), washed);
			base = mix(base, base * 0.75 + vec3(0.16, 0.147, 0.119), chalk * 0.63);
			base = mix(base, base * vec3(0.62, 0.71, 0.61), bloom * (surface < 0.5 ? 0.63 : 0.37));
			if (surface > 0.5) {
				// The previous coat shows through in broad irregular islands.
				float worn = smoothstep(0.36, 0.80, deposit.g + 0.21 * deposit.b)
					* smoothstep(0.18, 0.73, 1.0 - luminance) * vertical;
				vec3 undercoat = vec3(dot(base, vec3(0.29, 0.58, 0.13))) * vec3(0.99, 0.92, 0.80);
				base = mix(base, undercoat * 0.83, worn * 0.61);
				float sill = clamp((kind - 13.0) / 0.375, 0.0, 1.0);
				float runoff = sill * (0.32 + deposit.r * 0.68) * vertical;
				base *= mix(vec3(1.0), vec3(0.65, 0.62, 0.54), runoff);
			}
		}
		ROUGHNESS = (surface > 1.5 && surface < 2.5 ? 0.61 : 0.92) - 0.14 * damp;
		SPECULAR = 0.30;
		if (material_detail) {
			NORMAL_MAP = textureGrad(construction_normal, address, dx, dy).rgb;
			NORMAL_MAP_DEPTH = surface < 0.5 ? 0.86 : 0.54;
		}
	} else if (kind < 16.5) {
		vec2 cell = floor(UV);
		vec2 local = fract(UV);
		vec2 edge = min(local, 1.0 - local);
		float width = min(max(fwidth(UV.x), fwidth(UV.y)), 0.11);
		float mortar = 1.0 - smoothstep(0.022, 0.048 + width * 0.65, min(edge.x, edge.y));
		float contrast = 1.0 - smoothstep(0.22, 0.76, length(fwidth(UV)));
		float glaze = 0.90 + 0.20 * fract(sin(dot(cell, vec2(27.41, 54.09))) * 1329.27);
		float wear = has_weathering ? texture(weathering, UV * 0.091 + vec2(0.13, 0.37)).a : 0.0;
		vec3 ceramic = base * (mix(1.0, glaze, contrast) - wear * 0.14);
		base = mix(ceramic, vec3(0.29, 0.257, 0.21), mortar * contrast * 0.78);
		ROUGHNESS = 0.46 + 0.43 * mortar * contrast + 0.08 * wear;
		SPECULAR = 0.37;
	} else if (kind < 17.5) {
		vec4 weather = has_weathering ? texture(weathering, site.xz * vec2(0.19, 0.24)) : vec4(0.0);
		float seam = min(abs(fract(site.x * 0.39 + 0.5) - 0.5), abs(fract(site.z * 0.47) - 0.5));
		float joint = 1.0 - smoothstep(0.003, 0.018 + fwidth(seam), seam);
		float oil = smoothstep(0.31, 0.76, weather.b) * (0.54 + 0.40 * weather.a);
		base *= (0.91 + 0.22 * weather.r) * (1.0 - 0.28 * joint);
		base = mix(base, base * vec3(0.45, 0.42, 0.35), oil * 0.60);
		ROUGHNESS = 0.77 - oil * 0.34 + joint * 0.14;
		SPECULAR = 0.28 + oil * 0.13;
	} else if (kind < 18.5) {
		float rind = has_weathering ? texture(weathering, (UV + site.xz) * 0.43).r : 0.3;
		base *= 0.91 + 0.13 * rind;
		EMISSION = base * vec3(0.064, 0.039, 0.016);
		ROUGHNESS = 0.54 + rind * 0.19;
		SPECULAR = 0.36;
	} else if (kind < 19.5) {
		float cell = round(COLOR.a * 3.0);
		vec2 quadrant = vec2(mod(cell, 2.0), floor(cell * 0.5));
		float incidence = max(dot(VIEW, NORMAL), 0.05);
		// Perspective from the pane to a larger back wall. At oblique angles
		// the nearest reveal clips the view and the street takes over in glass.
		vec2 ray = vec2(-dot(VIEW, TANGENT), -dot(VIEW, BINORMAL)) / incidence;
		vec2 rear = (UV - 0.5) * vec2(0.65, 0.68) + 0.5;
		if (material_detail) {
			rear += ray * vec2(0.20, 0.26);
		}
		vec2 overhang = max(max(-rear, rear - 1.0), vec2(0.0));
		float reveal = smoothstep(0.0, 0.18, max(overhang.x, overhang.y));
		vec3 room = texture(rooms, (quadrant + clamp(rear, 0.008, 0.992)) * 0.5).rgb;
		room = mix(room, vec3(0.115, 0.09, 0.071), reveal);
		float fresnel = 0.065 + 0.59 * pow(1.0 - incidence, 2.6);
		vec3 outward = mat3(INV_VIEW_MATRIX) * NORMAL;
		vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		vec3 sky = material_detail ? street_cloud_color(street_sky, reflected, 2.6) : vec3(0.38, 0.46, 0.56);
		EMISSION = mix(room * 0.52, window_reflection(reflected, outward, sky), fresnel);
		base = vec3(0.035, 0.042, 0.044);
		ROUGHNESS = 0.18;
		SPECULAR = 0.43;
	} else if (kind < 20.5) {
		float row = round(COLOR.a * 3.0);
		vec2 uv = clamp(UV, vec2(0.004), vec2(0.996));
		base = texture(signs, vec2(uv.x, (row + uv.y) * 0.25)).rgb;
		EMISSION = base * 0.09;
		ROUGHNESS = 0.59;
		SPECULAR = 0.32;
	} else if (kind > 22.5) {
		// Small glazed tiles form the washable dado at the delivery door.
		// Their light mineral joints and rounded glaze are only a few mm wide.
		vec2 cell = floor(UV);
		vec2 local = fract(UV);
		vec2 edge = min(local, 1.0 - local);
		float border = min(edge.x, edge.y);
		float pixel = clamp(max(fwidth(UV.x), fwidth(UV.y)) * 0.5, 0.002, 0.30);
		float glaze = smoothstep(0.014 - pixel, 0.018 + pixel, border);
		float firing = fract(52.9829189 * fract(dot(cell, vec2(0.06711056, 0.00583715))));
		float foot = 1.0 - smoothstep(0.04, 0.54, COLOR.a * 8.0 - 0.4);
		vec3 joint = vec3(0.43, 0.43, 0.39) * (1.0 - foot * 0.20);
		base = mix(joint, base * (0.87 + 0.15 * firing), glaze);
		if (material_detail) {
			vec2 bevel = sign(0.5 - local) * (1.0 - smoothstep(vec2(0.012), vec2(0.041), edge));
			NORMAL_MAP = vec3(0.5 + bevel * vec2(-0.17, 0.17), 1.0);
			NORMAL_MAP_DEPTH = glaze * (1.0 - smoothstep(0.025, 0.21, pixel));
		}
		ROUGHNESS = mix(0.94, 0.44 + foot * 0.11, glaze);
		SPECULAR = 0.30;
	} else if (kind > 21.5) {
		// Coated cotton fades where each sewn panel is tensioned. Filter the
		// warp and weft by their screen footprint to keep the cloth stable.
		vec2 weave = sin(UV * vec2(910.0, 1150.0)) * (1.0 - smoothstep(vec2(0.001), vec2(0.006), fwidth(UV)));
		float dust = has_weathering ? texture(weathering, site.xz * 0.29 + site.y * 0.11).g : 0.5;
		base *= 0.95 + dust * 0.09 + (weave.x + weave.y) * 0.019;
		ROUGHNESS = 0.91;
		SPECULAR = 0.15;
	} else {
		// This inset is inside a single basalt face in the upper-left atlas
		// quadrant. Its mineral grain can cross a block without a phantom joint.
		vec2 size = vec2(0.089, 0.060);
		vec2 address = vec2(0.227, 0.108) + fract(UV) * size;
		vec2 dx = dFdx(UV) * size;
		vec2 dy = dFdy(UV) * size;
		vec3 grain = textureGrad(construction_surfaces, address, dx, dy).rgb;
		float mineral = dot(grain, vec3(0.28, 0.59, 0.13));
		float dressing = dot(base, vec3(0.28, 0.59, 0.13));
		vec3 up = mat3(INV_VIEW_MATRIX) * NORMAL;
		float tread = smoothstep(0.16, 0.87, up.y);
		vec3 basalt = mix(vec3(mineral), grain, 0.72);
		base = basalt * (0.53 + dressing * 0.49) * mix(0.69, 1.01, tread);
		// The lighter coping and drip edge are dressed stone, with a pale
		// honed surface only on top. Riser faces retain the dark basalt.
		float coping = smoothstep(0.72, 0.84, dressing);
		base = mix(base, basalt * 0.81 + vec3(0.24, 0.23, 0.20), coping * (0.54 + tread * 0.39));
		if (material_detail) {
			NORMAL_MAP = textureGrad(construction_normal, address, dx, dy).rgb;
			NORMAL_MAP_DEPTH = 0.86;
		}
		ROUGHNESS = 0.80 + 0.13 * (1.0 - mineral);
		SPECULAR = 0.30;
	}
	if (has_street_light && (kind < 7.5 || kind > 8.5)) {
		vec3 outward = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
		vec4 field = vertex_field;
		vec3 bent = vec3(0.0, 0.56, 0.0);
		if (!vertex_light_bake) {
			if (use_bent_bake) {
				sample_street_light(site + outward * 0.42, field, bent);
			} else {
				field = street_light_at_nearest_slice(site + outward * 0.42);
			}
		}
		float orientation = clamp(0.71 + dot(outward, bent) * 0.66, 0.38, 1.0);
		float sky = clamp(field.r * orientation + field.b * 0.19, 0.0, 1.0);
		occlusion *= mix(0.73, 1.0, sky);
		base *= mix(vec3(0.83, 0.86, 0.91), vec3(1.0), sky);
		if (use_baked_shadow) {
			float face = smoothstep(0.03, 0.60, dot(outward, sun_direction));
			float solar = field.a;
			if (has_facade_sun && face > 0.0) {
				solar = facade_sunlight(site, outward, solar);
			}
			vec3 shaded = has_facade_sun ? vec3(0.52, 0.56, 0.62) : vec3(0.50, 0.61, 0.80);
			base *= mix(vec3(1.0), shaded, (1.0 - solar) * face);
		}
		EMISSION += base * (vec3(0.18, 0.25, 0.33) * sky * 0.62
			+ vec3(0.36, 0.25, 0.15) * field.b
			+ vec3(0.93, 0.48, 0.22) * field.g * 0.19);
	}
	ALBEDO = base * mix(0.72, 1.0, occlusion);
	AO = occlusion;
}
