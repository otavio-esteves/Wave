shader_type spatial;

#include "street_sky.gdshaderinc"
#include "street_light.gdshaderinc"
#include "garden_floor.gdshaderinc"

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_finishes : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D road_finishes_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mosaic_stones : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D woodland_map : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_road_finishes = false;
uniform sampler2D surface_bake : filter_linear_mipmap, repeat_disable;
uniform sampler2D road_condition : filter_linear_mipmap, repeat_disable;
uniform vec4 road_condition_bounds;
uniform bool has_road_condition = false;
uniform bool has_ground_sun = false;
uniform sampler2D street_sky : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D street_reflection : filter_linear, repeat_disable;
uniform mat4 street_reflection_matrix;
uniform vec4 street_reflection_plane;
uniform bool use_street_reflection = false;
uniform vec4 bake_bounds;
uniform vec4 tint : source_color = vec4(1.0);
uniform float texture_scale = 0.47;
uniform bool material_detail = true;
uniform bool use_baked_shadow = false;
uniform bool project_car_shadow = false;
uniform vec3 car_shadow_origin;
uniform vec4 car_shadow_axes;
uniform vec2 car_sun_slope;
uniform int surface_kind = 0; // Asphalt, sidewalk, curb, verge, frontage paving, basalt, mosaic.

varying vec2 bake_uv;
varying vec3 world_position;
varying float sun_through;
varying float surface_specular;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bake_uv = (world_position.xz - bake_bounds.xy) / bake_bounds.zw;
}

float line(float value, float half_size, float feather) {
	return smoothstep(-half_size - feather, -half_size + feather, value)
		- smoothstep(half_size - feather, half_size + feather, value);
}

float paint_seed(vec2 cell) {
	vec3 bits = fract(vec3(cell.xyx) * vec3(0.1031, 0.1039, 0.0973));
	bits += dot(bits, bits.yzx + 33.33);
	return fract((bits.x + bits.y) * bits.z);
}

float worn_paint(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(mix(paint_seed(cell), paint_seed(cell + vec2(1.0, 0.0)), blend.x),
		mix(paint_seed(cell + vec2(0.0, 1.0)), paint_seed(cell + vec2(1.0)), blend.x), blend.y);
}

vec3 road_material(sampler2D atlas, vec2 pattern, vec2 cell, vec2 dx, vec2 dy) {
	vec2 extent = vec2(488.0 / 1024.0);
	vec2 address = cell * 0.5 + 12.0 / 1024.0 + fract(pattern) * extent;
	return textureGrad(atlas, address, dx * extent, dy * extent).rgb;
}

float car_shadow_box(vec2 point, vec2 straight_edge, vec2 corner) {
	vec2 rounded = max(abs(point) - straight_edge, vec2(0.0)) / corner;
	return 1.0 - smoothstep(0.64, 1.0, dot(rounded, rounded));
}

float projected_car_shadow(vec3 point) {
	vec3 offset = point - car_shadow_origin;
	if (any(greaterThan(abs(offset.xz), vec2(4.4)))) {
		return 0.0;
	}
	// Intersect the sun ray with the hood and the raised passenger cabin.
	vec2 body = offset.xz + car_sun_slope * (0.25 - offset.y);
	vec2 roof = offset.xz + car_sun_slope * (0.78 - offset.y);
	body = vec2(dot(body, car_shadow_axes.xy), dot(body, car_shadow_axes.zw));
	roof = vec2(dot(roof, car_shadow_axes.xy), dot(roof, car_shadow_axes.zw));
	float chassis = car_shadow_box(body, vec2(0.60, 1.63), vec2(0.24, 0.34));
	float cabin = car_shadow_box(roof - vec2(0.0, 0.31), vec2(0.41, 0.81), vec2(0.28, 0.29));
	return max(chassis, cabin);
}

void fragment() {
	float across = UV.x;
	float station = UV.y;
	float from_curb = abs(across) - UV2.x;
	vec2 road_dx = dFdx(UV);
	vec2 road_dy = dFdy(UV);
	// Use the continuous coordinates for the filter width, before wrapping
	// them into marks and joints. Derivatives across the wrap span a whole period.
	float across_aa = clamp(fwidth(across) * 0.5, 0.003, 0.23);
	float station_aa = clamp(fwidth(station) * 0.5, 0.003, 0.33);
	float curb_aa = clamp(fwidth(from_curb) * 0.5, 0.003, 0.20);
	vec2 sample_uv = (surface_kind == 3 ? world_position.xz : UV) * texture_scale;
	// The dark aggregate scan covers roughly two metres per repeat. Let the
	// anisotropic mip chain filter the stones into binder at shallow angles.
	if (surface_kind == 0) {
		sample_uv *= 0.51;
	}
	vec3 texel = texture(albedo_map, sample_uv).rgb;
	// RGB are sun coverage, contact occlusion and broad-scale surface wear.
	vec4 baked = texture(surface_bake, bake_uv);
	if (surface_kind == 3 && (any(lessThan(bake_uv, vec2(0.0))) || any(greaterThan(bake_uv, vec2(1.0))))) {
		baked = vec4(0.0, 0.0, 0.5, 0.0);
	}
	float wear = baked.b;
	vec3 base = texel * tint.rgb;
	float street_shadow = baked.r;
	float ao = 1.0 - baked.g * 0.53;
	float normal_depth = 0.53;
	vec3 normal_sample = vec3(0.5, 0.5, 1.0);
	if (material_detail && surface_kind != 6 && !((surface_kind == 1 || surface_kind == 2) && has_road_finishes)) {
		normal_sample = texture(normal_texture, sample_uv).rgb;
	}
	ROUGHNESS = 0.92;
	SPECULAR = 0.23;

	if (surface_kind == 0) {
		float gutter = smoothstep(-0.55, -0.07, from_curb + 0.13 * wear);
		vec4 road = vec4(0.21 + wear * 0.19, 0.0, 0.0, gutter * 0.31);
		if (has_road_condition) {
			vec2 condition_uv = (UV - road_condition_bounds.xy) / road_condition_bounds.zw;
			road = texture(road_condition, condition_uv);
		}
		float drainage = smoothstep(-1.15, -0.19, from_curb);
		float standing_water = smoothstep(0.60, 0.94, road.r) * drainage;
		float damp = smoothstep(0.32, 0.78, road.r) * mix(0.25, 1.0, drainage);
		// Photographed dry aggregate supplies the grain. road.a holds the much
		// wider pattern left by the wheels, weather and drainage along this lane.
		float patina = road.a;
		float track_x = abs(abs(across - sign(across) * 1.67 - 0.17 * sin(station * 0.09)) - 0.81);
		float polished = (1.0 - smoothstep(0.09, 0.44, track_x)) * (1.0 - gutter);
		float aggregate = dot(texel, vec3(0.27, 0.62, 0.11));
		float aggregate_median = OUTPUT_IS_SRGB ? 0.444 : 0.166;
		vec3 aggregate_detail = max(vec3(0.0), texel + (aggregate - aggregate_median) * 0.44);
		float aged = smoothstep(0.46, 0.87, patina);
		float sealed = smoothstep(0.07, 0.88, road.g);
		float tar_vein = smoothstep(0.12, 0.83, road.b);
		base = mix(vec3(dot(aggregate_detail, vec3(0.27, 0.62, 0.11))), aggregate_detail, 0.69)
			* mix(vec3(0.65, 0.65, 0.66), vec3(0.96, 0.90, 0.83), patina);
		if (has_road_finishes && aged > 0.05) {
			vec2 old_scale = vec2(1.0 / 1.85);
			vec2 old_surface = UV * old_scale + vec2(wear * 0.29, wear * 0.15);
			vec3 old_stone = road_material(road_finishes, old_surface, vec2(1.0, 0.0), road_dx * old_scale, road_dy * old_scale);
			base = mix(base, old_stone * vec3(0.84, 0.80, 0.75), aged * 0.46);
		}
		if (sealed > 0.0 && has_road_finishes) {
			vec2 repair_scale = vec2(0.65, 0.49);
			vec3 patch = road_material(road_finishes, UV * repair_scale, vec2(0.0), road_dx * repair_scale, road_dy * repair_scale);
			float binder = dot(patch, vec3(0.27, 0.62, 0.11));
			base = mix(base, vec3(binder) * vec3(0.84, 0.83, 0.84) + vec3(0.024), sealed * 0.86);
		}
		// Most of the photographed surface is dark binder. Bright mineral
		// chips retain their contrast under the direct midday sun.
		float exposed_chip = smoothstep(aggregate_median, aggregate_median * 1.52, aggregate);
		base = mix(vec3(dot(base, vec3(0.27, 0.62, 0.11))), base, 0.43);
		base *= (OUTPUT_IS_SRGB ? 0.69 : 0.45) + exposed_chip * 0.15;
		base *= 1.0 - 0.38 * tar_vein - 0.14 * damp - 0.19 * standing_water;
		if (has_road_finishes && gutter > 0.03) {
			vec2 grit_scale = vec2(0.86, 0.70);
			vec3 edge_dirt = road_material(road_finishes, UV * grit_scale, vec2(1.0), road_dx * grit_scale, road_dy * grit_scale);
			vec3 silt = edge_dirt * vec3(0.89, 0.83, 0.73) + vec3(0.045, 0.036, 0.023);
			base = mix(base, silt, gutter * (0.20 + 0.53 * patina));
			float curb_joint = smoothstep(-0.065, -0.008, from_curb);
			base *= 1.0 - 0.27 * curb_joint;
		}
		ao -= gutter * 0.16 + road.b * 0.10;
		ROUGHNESS = clamp(0.91 - damp * 0.42 - standing_water * 0.48 - polished * 0.10
			- sealed * 0.10 - tar_vein * 0.18 + road.a * 0.11, 0.13, 0.98);
		SPECULAR = 0.18 + polished * 0.065 + tar_vein * 0.12 + damp * 0.26;
		normal_depth = (0.52 - 0.24 * damp - polished * 0.13 - sealed * 0.12) * (1.0 - 0.85 * standing_water);
		float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float grazing = 1.0 - facing;
		float fresnel = 0.024 + 0.976 * grazing * grazing * grazing * grazing * grazing;
		float reflected_amount = fresnel * (0.025 + damp * 0.16 + standing_water * 0.57)
			+ grazing * grazing * damp * (0.038 + standing_water * 0.12);
		float sky_visibility = (1.0 - street_shadow * 0.31) * (1.0 - baked.g * 0.53);
		vec3 reflected = vec3(0.41, 0.52, 0.69);
		if (material_detail && reflected_amount > 0.010) {
			vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
			reflected = mix(reflected, street_cloud_color(street_sky, ray, mix(5.1, 1.7, standing_water)), 0.70);
		}
		if (use_street_reflection && reflected_amount > 0.008) {
			vec4 projected = street_reflection_matrix * vec4(world_position, 1.0);
			if (projected.w > 0.001) {
				vec2 point = projected.xy / projected.w * vec2(0.5, -0.5) + 0.5;
				vec2 margin = min(point, 1.0 - point);
				float height_error = abs(dot(world_position, street_reflection_plane.xyz) - street_reflection_plane.w);
				float plane_fit = 1.0 - smoothstep(0.08, 0.34, height_error);
				float blend = smoothstep(0.0, 0.035, min(margin.x, margin.y)) * plane_fit;
				if (blend > 0.0) {
					vec2 wobble = vec2(wear - 0.5, road.r - 0.42) * (0.0011 + ROUGHNESS * 0.007);
					vec2 ripple = sin(vec2(across * 14.4 + station * 5.4, station * 8.9 - across * 3.4)
						+ vec2(TIME * 1.60, -TIME * 1.37));
					wobble += ripple * standing_water * 0.00065;
					vec3 reflection = texture(street_reflection, point + wobble).rgb;
					reflected = mix(reflected, reflection, blend * (0.65 + 0.35 * standing_water));
				}
			}
		}
		EMISSION = reflected * (reflected_amount * sky_visibility);

		float dash = line(across, 0.067, across_aa) * line(mod(station - 1.3, 7.4) - 3.7, 1.28, station_aa);
		dash *= smoothstep(9.0, 12.0, station) * (1.0 - smoothstep(180.0, 183.0, station));
		dash *= smoothstep(1.95, 2.07, abs(station - 32.2));
		float bar = mod(across + 0.3, 0.91) - 0.455;
		float crossing = line(station - 32.2, 1.62, station_aa) * line(bar, 0.24, across_aa);
		crossing *= smoothstep(0.19, 0.26, -from_curb);
		float wheel_erosion = polished * (0.33 + aged * 0.54);
		float edge_wear = smoothstep(0.17, 0.245, abs(bar)) * crossing + smoothstep(0.041, 0.068, abs(across)) * dash;
		// Aggregate shows through the worn paint. The same photographed
		// grain drives both materials and stays filtered at driving speed.
		float aggregate_width = OUTPUT_IS_SRGB ? 0.083 : 0.065;
		float pits = smoothstep(-0.80, 0.45, (aggregate - aggregate_median) / aggregate_width
			- wheel_erosion * 0.73 - edge_wear * 0.61);
		float abrasion = mix(0.42 + 0.55 * pits, 0.85 - 0.24 * wheel_erosion, smoothstep(0.035, 0.14, station_aa));
		float paint = abrasion * (0.88 + 0.10 * wear) * (1.0 - road.b * 0.63) * (1.0 - 0.28 * standing_water);
		if (max(dash, crossing) > 0.01) {
			float rubbed = worn_paint(UV * vec2(19.0, 10.0));
			float missing = 1.0 - smoothstep(0.19, 0.36, rubbed - edge_wear * 0.20 - wheel_erosion * 0.19);
			float resolved = 1.0 - smoothstep(0.014, 0.073, max(station_aa, across_aa));
			float worn_fraction = mix(0.60, 0.33, crossing) * (0.73 + 0.27 * (1.0 - pits));
			paint *= 1.0 - mix(0.07 + wheel_erosion * 0.11, missing * worn_fraction, resolved);
		}
		vec3 ochre = mix(vec3(0.83, 0.57, 0.18), vec3(0.79, 0.60, 0.26), aged);
		base = mix(base, ochre, paint * dash);
		// Four worn corner marks in the parking bay at the lower square.
		vec2 bay = abs(vec2(across - 4.86, station - 5.4));
		float side = line(bay.x - 1.08, 0.036, across_aa) * smoothstep(1.86, 1.92, bay.y)
			* (1.0 - smoothstep(2.47, 2.53, bay.y));
		float end = line(bay.y - 2.48, 0.036, station_aa) * smoothstep(0.57, 0.64, bay.x)
			* (1.0 - smoothstep(1.08, 1.13, bay.x));
		float white_paint = max(crossing, max(side, end) * 0.76);
		base = mix(base, vec3(0.84, 0.83, 0.78), paint * white_paint);
		ROUGHNESS = mix(ROUGHNESS, 0.69, max(dash, white_paint) * paint);
	} else if (surface_kind == 1) {
		float stagger = station + sign(across) * 0.69;
		float cut = line(mod(stagger + wear * 0.041, 1.72) - 0.86, 0.012, station_aa);
		float seam = line(mod(from_curb - 0.28 + 0.47, 0.94) - 0.47, 0.008, curb_aa);
		float slab = fract(sin(floor(stagger / 1.72 + 0.5) * 13.49 + floor((from_curb - 0.28) / 0.94) * 31.1) * 31.37);
		float repair = smoothstep(0.54, 0.76, slab) * (0.25 + 0.75 * wear);
		float dust = smoothstep(0.87, 1.91, from_curb) * wear;
		float curb_splash = (1.0 - smoothstep(0.23, 0.53, from_curb)) * wear;
		if (has_road_finishes) {
			vec2 slab_scale = vec2(1.0 / 1.10, 1.0 / 0.55);
			vec2 p = UV * slab_scale + vec2(slab * 0.42, -slab * 0.38);
			vec3 cast_concrete = road_material(road_finishes, p, vec2(0.0, 1.0), road_dx * slab_scale, road_dy * slab_scale);
			base = cast_concrete * tint.rgb;
			if (material_detail) {
				normal_sample = road_material(road_finishes_normal, p, vec2(0.0, 1.0), road_dx * slab_scale, road_dy * slab_scale);
			}
		}
		base *= (0.79 + 0.10 * slab + 0.32 * wear - dust * 0.25 - curb_splash * 0.14)
			* (1.0 - max(cut, seam) * 0.50);
		base = mix(base, base * vec3(1.08, 0.94, 0.79), repair * 0.40);
		ao -= dust * 0.17;
		float tactile = line(station - 32.2, 1.10, station_aa) * line(from_curb - 0.43, 0.17, curb_aa);
		vec2 tile = abs(fract(vec2(station, from_curb) * 15.0) - 0.5);
		float stud = 1.0 - smoothstep(0.16, 0.33, max(tile.x, tile.y));
		base = mix(base, vec3(0.63, 0.47, 0.24) * (0.83 + 0.24 * stud + 0.12 * wear), tactile);
	} else if (surface_kind == 2) {
		// The narrower uncoloured support surface shows through the spaces
		// between precast stones. Treat these exposed joints as recessed mortar.
		float mortar = smoothstep(0.92, 0.985, COLOR.r)
			* (1.0 - smoothstep(41.0, 54.0, length(VERTEX)));
		vec2 curb_uv = vec2(from_curb + world_position.y, station) * vec2(2.9, 1.08);
		if (has_road_finishes) {
			vec2 curb_dx = dFdx(curb_uv);
			vec2 curb_dy = dFdy(curb_uv);
			vec3 concrete = road_material(road_finishes, curb_uv, vec2(0.0, 1.0), curb_dx, curb_dy);
			vec3 mineral = road_material(road_finishes, curb_uv * 1.6, vec2(1.0, 0.0), curb_dx * 1.6, curb_dy * 1.6);
			base = mix(concrete, mineral, 0.46);
			if (material_detail) {
				normal_sample = road_material(road_finishes_normal, curb_uv * 1.6, vec2(1.0, 0.0), curb_dx * 1.6, curb_dy * 1.6);
			}
		}
		float curb_value = dot(base, vec3(0.27, 0.62, 0.11));
		base = mix(vec3(curb_value * 0.98, curb_value, curb_value), base, 0.23);
		base *= (0.88 + 0.23 * wear) * mix(vec3(1.0), COLOR.rgb, 0.43) * (1.0 - 0.40 * mortar);
		float soaked = (1.0 - smoothstep(0.03, 0.16, from_curb)) * (0.35 + 0.65 * wear);
		base *= 1.0 - soaked * 0.26;
		ROUGHNESS = 0.94 - soaked * 0.06;
		SPECULAR = 0.12;
		normal_depth = 0.71;
		ao -= soaked * 0.14 + mortar * 0.24;
	} else if (surface_kind == 3) {
		if (has_garden_floor) {
			garden_floor(albedo_map, normal_texture, woodland_map, world_position.xz, from_curb - 1.92, station,
				across, UV2.y, wear, material_detail, base, normal_sample);
			normal_depth = 0.68;
			ROUGHNESS = 0.96;
			SPECULAR = 0.12;
		} else {
			vec2 field = world_position.xz;
			vec3 woods = texture(woodland_map, field * 0.090).rgb;
			vec3 broad = texture(woodland_map, field * 0.030 + vec2(0.16, 0.23)).rgb;
			float pattern = dot(broad, vec3(0.26, 0.65, 0.09));
			float landcover = smoothstep(0.17, 0.47, pattern) * smoothstep(1.8, 9.0, from_curb);
			landcover = mix(landcover, max(0.46, landcover), smoothstep(8.0, 21.0, abs(across)));
			float dry_blades = smoothstep(-0.014, 0.038, texel.r - texel.g * 0.85);
			float verge = 1.0 - smoothstep(1.86, 2.95, from_curb + wear * 0.52);
			float earth = dry_blades * (0.16 + 0.43 * verge + 0.14 * wear);
			float grass_value = dot(texel, vec3(0.27, 0.63, 0.10));
			vec3 meadow = mix(base * vec3(0.91, 0.90, 0.79), grass_value * vec3(1.05, 0.76, 0.48), earth);
			base = mix(meadow, woods * vec3(0.49, 0.60, 0.51), landcover);
			normal_depth *= mix(0.59, 0.19, landcover);
		}
	} else if (surface_kind == 4) {
		float driveway = smoothstep(0.28, 0.58, wear);
		base *= 0.81 + 0.34 * wear + 0.10 * driveway;
		ao -= 0.12 + wear * 0.09;
	} else if (surface_kind == 5) {
		base *= 0.94 + 0.20 * wear;
		ao -= 0.07;
	} else {
		vec2 courses = vec2(from_curb / 1.92, (station + sign(across) * 0.42) / 3.76);
		vec3 stones = texture(mosaic_stones, courses).rgb;
		vec3 limestone = vec3(0.75, 0.70, 0.60);
		vec3 basalt = vec3(0.093, 0.100, 0.097);
		float patina = (0.85 + wear * 0.22) * mix(0.89, 1.06, texel.r);
		base = mix(basalt, limestone, stones.r) * patina;
		float border = 1.0 - smoothstep(0.19, 0.24, from_curb);
		base *= mix(1.0, 0.78, border);
		normal_sample = vec3(0.5 + (stones.g - 0.5) * sign(across), stones.b, 1.0);
		normal_depth = 0.75;
		ROUGHNESS = 0.79 + stones.r * 0.09 - wear * 0.11;

	}

	sun_through = 1.0;
	if (use_baked_shadow) {
		sun_through -= street_shadow * (has_ground_sun ? 0.92 : 0.85);
	}
	if (project_car_shadow) {
		sun_through = min(sun_through, 1.0 - 0.88 * projected_car_shadow(world_position));
	}
	vec3 pool = baked.a * vec3(0.41, 0.245, 0.088);
	if (has_street_light) {
		vec4 field = street_light_at_ground(world_position);
		base *= mix(0.90, 1.02, field.r);
		ao *= mix(0.82, 1.0, field.r);
		if (use_baked_shadow && !has_ground_sun) {
			sun_through *= mix(0.40, 1.0, field.a);
		}
		pool = mix(pool, field.g * vec3(0.86, 0.46, 0.18), 0.81);
		EMISSION += base * (vec3(0.12, 0.21, 0.34) * field.r * 0.19
			+ vec3(0.15, 0.11, 0.08) * field.b);
	}
	EMISSION += pool * mix(0.16, 0.31, ROUGHNESS) * (1.0 - baked.g * 0.30);
	float contact = surface_kind == 0 ? 0.13 : 0.23;
	ALBEDO = base * (1.0 - baked.g * contact);
	AO = clamp(ao, 0.22, 1.0);
	surface_specular = SPECULAR;
	if (material_detail) {
		NORMAL_MAP = normal_sample;
		NORMAL_MAP_DEPTH = normal_depth;
	}
}

void light() {
	float incidence = max(dot(NORMAL, LIGHT), 0.0);
	float shadow = ATTENUATION * (LIGHT_IS_DIRECTIONAL ? sun_through : 1.0);
	vec3 flux = LIGHT_COLOR * (incidence * shadow / PI);
	DIFFUSE_LIGHT += flux * 0.95;
	if (incidence > 0.001) {
		// A normalized lobe keeps fine aggregate matte while sealed joints catch
		// a highlight as the observer moves across the sun or a headlight.
		vec3 halfway = normalize(LIGHT + VIEW);
		float alpha = max(ROUGHNESS * ROUGHNESS, 0.030);
		float m = alpha * alpha;
		float nh = max(dot(NORMAL, halfway), 0.0);
		float denominator = 1.0 + (m - 1.0) * nh * nh;
		float lobe = min(m / (denominator * denominator), 27.0);
		float grazing = 1.0 - clamp(dot(VIEW, halfway), 0.0, 1.0);
		float fresnel = 0.045 + 0.955 * pow(grazing, 5.0);
		SPECULAR_LIGHT += flux * (lobe * fresnel * surface_specular * 0.41) * SPECULAR_AMOUNT;
	}
}
