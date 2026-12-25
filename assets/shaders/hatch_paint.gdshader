shader_type spatial;
render_mode specular_schlick_ggx;

#include "hatch_reflections.gdshaderinc"
#include "res://assets/shaders/jabuticabeiras/street_light.gdshaderinc"

uniform sampler2D paint_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D paint_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D irradiance_map : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 enamel_color : source_color = vec4(1.0);
uniform bool use_street_body_bake = false;
instance uniform bool road_finish : instance_index(8) = false;
instance uniform float body_water : instance_index(9) = 0.0;
instance uniform float body_shadow : instance_index(11) = 0.0;
varying vec3 body_point;
varying float exterior_sun;
varying vec3 panel_fill;
varying vec3 peel_axis;

void vertex() {
	body_point = VERTEX;
	// Keep the lacquer relief fixed to the panel as the camera moves around it.
	vec3 axis = abs(NORMAL.y) < 0.85 ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
	peel_axis = MODELVIEW_NORMAL_MATRIX * normalize(cross(NORMAL, axis));
	exterior_sun = 1.0;
	panel_fill = vec3(0.0);
	if (uses_street_sky && road_finish) {
		vec3 site = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 outward = normalize(MODEL_NORMAL_MATRIX * NORMAL);
		panel_fill = filtered_street(irradiance_map, outward, -site.z, 0.0);
	} else if (use_environment_finish && capture_half_size.x > 0.0) {
		vec3 site = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 outward = normalize(MODEL_NORMAL_MATRIX * NORMAL);
		vec3 opening = normalize(outward + vec3(0.0, 0.50, 0.0));
		panel_fill = yard_radiance(opening, site, 7.5);
	}
	if (use_street_body_bake && has_street_light) {
		vec4 field;
		vec3 bent;
		sample_street_light((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, field, bent);
		exterior_sun = field.a;
	}
}

void fragment() {
	vec2 grain_uv = vec2(body_point.x + 0.71 * body_point.y, body_point.z + 0.42 * body_point.y) * 7.0;
	float grain = texture(paint_albedo, grain_uv).r;
	vec2 orange_peel = texture(paint_normal, grain_uv).xy - 0.5;
	vec3 normal = normalize(NORMAL);
	float facing = clamp(dot(normal, VIEW), 0.0, 1.0);
	float glaze = pow(1.0 - facing, 3.0);
	vec3 tangent = normalize(peel_axis);
	vec3 coat_normal = normalize(normal + 0.045 * (tangent * orange_peel.x + cross(normal, tangent) * orange_peel.y));
	vec3 ray = normalize(mat3(INV_VIEW_MATRIX) * reflect(-VIEW, coat_normal));
	vec3 site = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sill = 1.0 - smoothstep(-0.31, 0.27, body_point.y);
	// A clean upper panel resolves building edges, while road film spreads them at the sill.
	float reflection_lod = mix(1.35, 2.8, sill * (1.0 - 0.45 * body_water));
	vec3 sky = use_environment_finish ? vec3(0.0) : reflected_sky(ray, site, uses_street_sky ? reflection_lod : 3.0);
	if (use_environment_finish) {
		// The smooth upper enamel resolves foliage. Road film breaks up the
		// same reflection below the rub strip and along the sill.
		ALBEDO = enamel_color.rgb * COLOR.rgb * (0.97 + 0.03 * grain) * (1.0 - 0.12 * sill);
		NORMAL = coat_normal;
		ROUGHNESS = mix(0.20, 0.37, sill);
		METALLIC = 0.0;
		SPECULAR = 0.52;
		CLEARCOAT = 0.32;
		CLEARCOAT_ROUGHNESS = 0.14;
		if (capture_half_size.x > 0.0) {
			// Diffuse sky and pavement still reach the wing under the trees.
			IRRADIANCE = vec4(vec3(0.77) + panel_fill * 0.72, 1.0);
			RADIANCE = vec4(yard_radiance(ray, site, mix(2.0, 4.2, sill)), 1.0);
		}
	} else if (road_finish) {
		float wheel_mist = smoothstep(0.18, 0.93, abs(body_point.z) / 1.7);
		float dirt = sill * (0.09 + 0.15 * wheel_mist) * (0.87 + grain * 0.22);
		vec3 road_dirt = mix(vec3(0.37, 0.30, 0.24), vec3(0.22, 0.19, 0.16), body_water);
		METALLIC = 0.0;
		if (uses_street_sky) {
			// Single-stage solid red. The coloured base scatters light; the
			// polished surface reflects the street in its own neutral colours.
			vec3 outward = normalize(mat3(INV_VIEW_MATRIX) * normal);
			float exposure = 1.0 - max(1.0 - exterior_sun, body_shadow * 0.82);
			float skirt = smoothstep(-0.26, 0.25, body_point.y);
			vec3 enamel = enamel_color.rgb * COLOR.rgb * (0.97 + 0.03 * grain);
			ALBEDO = mix(enamel, road_dirt, dirt * 0.32);
			ALBEDO *= mix(vec3(0.60, 0.66, 0.74), vec3(1.0), exposure) * mix(0.77, 1.0, skirt);
			ROUGHNESS = mix(0.235, 0.18, body_water) + dirt * 0.33;
			SPECULAR = 0.46;
			float coat = (0.046 + 0.94 * pow(1.0 - facing, 5.0)) * (1.0 - 0.78 * dirt);
			float fill = 0.41 + 0.16 * max(outward.y, 0.0) + 0.12 * exposure;
			vec3 base = ALBEDO * fill;
			if (OUTPUT_IS_SRGB) {
				// Compatibility blends light in display space. Compute the
				// additional coat light in linear space before that blend.
				vec3 pigment = pow(base, vec3(2.2));
				vec3 reflection = pow(sky, vec3(2.2));
				EMISSION = max(pow(pigment + reflection * coat, vec3(1.0 / 2.2)) - base, vec3(0.0));
			} else {
				EMISSION = sky * coat;
			}
			ALBEDO *= 1.0 - coat;
			// The captured sky, walls and pavement light different faces of the
			// same red pigment, including inside a cast tree shadow.
			EMISSION += enamel * panel_fill * (0.26 + 0.16 * max(outward.y, 0.0)) * mix(0.58, 1.0, skirt);
			CLEARCOAT = 0.48;
			CLEARCOAT_ROUGHNESS = 0.15 + dirt * 0.16;
		} else {
			vec3 enamel = COLOR.rgb * grain * (0.89 - 0.12 * glaze);
			float fresnel = 0.044 + 0.956 * pow(1.0 - facing, 5.0);
			ALBEDO = mix(enamel, road_dirt, dirt);
			ALBEDO *= mix(vec3(1.0), vec3(0.66, 0.76, 0.91), body_shadow * 0.74);
			ROUGHNESS = mix(0.245 + 0.32 * dirt, 0.175 + 0.22 * dirt, body_water);
			SPECULAR = 0.54;
			EMISSION = sky * fresnel * (0.62 + body_water * 0.17) * (1.0 - dirt * 0.86);
		}
	} else {
		ALBEDO = COLOR.rgb * grain * (0.83 - 0.17 * glaze);
		ROUGHNESS = 0.24;
		METALLIC = 0.06;
		SPECULAR = 0.62;
		EMISSION = sky * (0.055 + 0.27 * glaze);
	}
}
