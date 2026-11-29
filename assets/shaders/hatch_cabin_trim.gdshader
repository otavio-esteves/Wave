shader_type spatial;
render_mode ambient_light_disabled, diffuse_burley, specular_schlick_ggx;

#ifndef WAVE_COMPACT_TRIM
#include "res://assets/shaders/hatch_reflections.gdshaderinc"
#include "res://assets/shaders/vehicle/cabin_probe.gdshaderinc"
#endif

uniform sampler2D finish : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic;
uniform vec4 dye : source_color = vec4(1.0);
uniform float polish = 0.5;
uniform float surface_roughness = 0.78;
uniform float grain_strength = 0.0;
uniform bool packed_roughness = false;
uniform bool object_grain = false;
uniform bool cloth = false;
uniform bool steering_grip = false;
uniform bool directional_bake = true;
uniform bool bounce_bake = false;
uniform sampler2D cabin_depth : hint_default_white, filter_nearest, repeat_disable;
instance uniform vec3 cabin_sun_axis : instance_index(12) = vec3(0.0);
varying vec3 depth_uv;
uniform sampler2D cabin_panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D irradiance_map : source_color, filter_linear_mipmap, repeat_enable;
instance uniform float cabin_daylight : instance_index(7) = 1.0;
uniform bool cutout_ink = false;
uniform vec3 grain_scale = vec3(12.0);

// The steering wheel rotates inside the same set of window openings as the body.
instance uniform vec4 part_rotation : instance_index(5) = vec4(0.0, 0.0, 0.0, 1.0);
instance uniform vec3 part_origin : instance_index(6) = vec3(0.0);

varying vec3 cabin_point;
varying vec3 window_fill;
varying float window_exposure;
varying float grip_wear;
varying vec3 part_point;
varying vec3 part_normal;
#ifndef WAVE_COMPACT_TRIM
varying vec3 site;
varying flat mat3 view_to_cabin;

// Rough trim averages over a wide cone. The small parallax displacement
// of either probe falls within that cone, so share one angular lookup.
vec3 filtered_street(sampler2D atlas, vec3 ray, float station, float lod) {
	vec2 pair = probe_pair(station);
	vec2 margin = probe_margin(atlas, lod);
	return mix(textureLod(atlas, street_probe_uv(ray, pair.x, margin), lod).rgb,
		textureLod(atlas, street_probe_uv(ray, pair.x + 1.0, margin), lod).rgb, pair.y);
}
#endif

vec3 part_to_cabin(vec3 p) {
	return p + 2.0 * cross(part_rotation.xyz, cross(part_rotation.xyz, p) + part_rotation.w * p);
}

void vertex() {
	part_point = VERTEX;
	part_normal = NORMAL;
	// The smooth skin follows the rim, with heavier wear at the two handholds.
	float rim = smoothstep(0.159, 0.169, length(VERTEX));
	grip_wear = steering_grip ? rim * mix(0.77, 1.0, smoothstep(0.095, 0.15, abs(VERTEX.x))) : 0.0;
	window_exposure = directional_bake ? COLOR.a : 0.35;
	vec3 sky = vec3(0.54, 0.62, 0.70);
#ifndef WAVE_COMPACT_TRIM
	cabin_point = part_origin + part_to_cabin(VERTEX);
	mat3 basis = mat3(part_to_cabin(vec3(1,0,0)), part_to_cabin(vec3(0,1,0)), part_to_cabin(vec3(0,0,1)));
	view_to_cabin = basis * transpose(mat3(MODELVIEW_MATRIX));
	site = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Decode here so interpolation never crosses the octahedral seam.
	vec2 xy = UV2 * 2.0 - 1.0;
	vec3 bent = vec3(xy, 1.0 - abs(xy.x) - abs(xy.y));
	vec2 fold = mix(vec2(-1.0), vec2(1.0), step(vec2(0.0), xy));
	bent.xy -= fold * max(-bent.z, 0.0);
	// The openings that supplied the baked light stay fixed to the cabin
	// when the driver's hands turn the wheel.
	vec3 incoming = normalize(mat3(MODEL_MATRIX) * (directional_bake ? transpose(basis) * bent : NORMAL));
	if (uses_street_sky) {
		// Broad filtered lighting from the same street as the lacquer.
		sky = filtered_street(irradiance_map, incoming, -site.z, 0.0);
	}
#endif
	// A surface open to the windows receives the diffuse sky over that solid
	// angle. Enclosed panels still pick up a second bounce from nearby trim.
	vec3 local_n = part_to_cabin(NORMAL);
	float return_view = 0.48 * max(local_n.y, 0.0) + 0.52 * max(local_n.z, 0.0);
	float exposure = max(window_exposure, 0.0);
	// CUSTOM0 stores the coloured, two-segment diffuse transfer through
	// adjacent trim to glass. Its display encoding preserves dark values.
	vec3 reflected = vec3(0.56, 0.55, 0.54) + vec3(0.20, 0.19, 0.17) * return_view;
	if (bounce_bake) {
		uint rgb = uint(CUSTOM0.r);
		vec3 transfer = vec3(float(rgb & 255u), float((rgb >> 8u) & 255u), float((rgb >> 16u) & 255u)) / 255.0;
		reflected = vec3(0.48, 0.48, 0.49) + transfer * 1.70;
		if (!OUTPUT_IS_SRGB) {
			reflected = pow(reflected, vec3(2.2));
		}
	}
	vec3 daylight = reflected + (vec3(0.30, 0.35, 0.42) + sky * 1.65) * sqrt(exposure);
	window_fill = daylight * cabin_daylight + vec3(0.017, 0.021, 0.026);

#ifndef WAVE_COMPACT_TRIM
	depth_uv = vec3(0.0);
	if (dot(cabin_sun_axis, cabin_sun_axis) > 0.5) {
		vec3 up = abs(cabin_sun_axis.y) < 0.995 ? vec3(0,1,0) : vec3(0,0,1);
		vec3 axis_x = normalize(cross(up, cabin_sun_axis));
		vec3 axis_y = cross(cabin_sun_axis, axis_x);
		vec3 p = cabin_point - vec3(0.0, 0.36, 0.31);
		depth_uv = vec3(vec2(dot(p, axis_x), -dot(p, axis_y)) / 3.35 + 0.5,
			(3.0 - dot(p, cabin_sun_axis)) / 6.0);
	}
#endif
}

#ifndef WAVE_COMPACT_TRIM
float edge_light(float clearance, float travel) {
	float penumbra = 0.013 + 0.035 * travel;
	return smoothstep(-penumbra, penumbra, clearance);
}

// Intersect the ray with the inclined glass planes in car coordinates. The
// sills, roof and centre pillars continue to shade the cabin on low settings.
float window_light(vec3 p, vec3 ray) {
	float side = ray.x < 0.0 ? -1.0 : 1.0;
	float incidence = side * ray.x + 0.27 * ray.y;
	float t = (0.727 - 0.27 * (p.y - 0.429) - side * p.x) / max(0.01, incidence);
	vec3 side_hit = p + t * ray;
	float h = (side_hit.y - 0.429) / 0.467;
	float side_edge = min(min(side_hit.y - 0.461, 0.872 - side_hit.y),
		min(side_hit.z - mix(-0.591, -0.108, h), mix(1.639, 0.808, h) - side_hit.z));
	side_edge = min(side_edge, abs(side_hit.z - mix(0.557, 0.397, h)) - 0.040);
	float open = edge_light(side_edge, max(t, 0.0)) * step(0.01, incidence) * step(0.0, t);

	incidence = 1.187 * ray.y - ray.z;
	t = (p.z + 0.686 - 1.187 * (p.y - 0.429)) / max(0.01, incidence);
	vec3 wind = p + t * ray;
	float width = mix(0.666, 0.547, (wind.y - 0.450) / 0.410);
	float wind_edge = min(width - abs(wind.x), min(wind.y - 0.454, 0.857 - wind.y));
	open = max(open, edge_light(wind_edge, max(t, 0.0)) * step(0.01, incidence) * step(0.0, t));

	incidence = ray.z + 2.105 * ray.y;
	t = (1.772 - p.z - 2.105 * (p.y - 0.470)) / max(0.01, incidence);
	vec3 back = p + t * ray;
	float back_edge = min(0.590 - abs(back.x), min(back.y - 0.509, 0.860 - back.y));
	return max(open, edge_light(back_edge, max(t, 0.0)) * step(0.01, incidence) * step(0.0, t));
}
#endif

void fragment() {
	vec4 base;
#ifndef WAVE_COMPACT_TRIM
	vec4 micro;
#endif
	if (object_grain) {
		vec3 n = normalize(part_normal);
		vec3 w = pow(abs(n), vec3(4.0));
		w /= max(dot(w, vec3(1.0)), 0.001);
		vec3 p = part_point * grain_scale;
		base = texture(finish, p.zy) * w.x + texture(finish, p.xz) * w.y + texture(finish, p.xy) * w.z;
#ifndef WAVE_COMPACT_TRIM
		vec2 x = texture(grain, p.zy).rg * 2.0 - 1.0;
		vec2 y = texture(grain, p.xz).rg * 2.0 - 1.0;
		vec2 z = texture(grain, p.xy).rg * 2.0 - 1.0;
		vec3 slope = w.x * vec3(0.0, x.y, x.x) + w.y * vec3(y.x, 0.0, y.y) + w.z * vec3(z.x, z.y, 0.0);
		slope -= n * dot(n, slope);
		NORMAL = normalize(NORMAL + transpose(view_to_cabin) * part_to_cabin(slope) * grain_strength);
		micro = vec4(0.5, 0.5, 1.0, surface_roughness);
#endif
	} else {
		base = texture(finish, UV);
#ifndef WAVE_COMPACT_TRIM
		micro = texture(grain, UV);
#endif
	}
	vec3 vertex_tint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		vertex_tint = pow(vertex_tint, vec3(2.2));
	}
#if defined(WAVE_PRINTED_CONTROLS) || defined(WAVE_COMPACT_TRIM)
	// Compact trim shares one program. Detailed opaque trim can use early depth tests.
	if (cutout_ink && base.a < 0.24) {
		discard;
	}
#endif
	ALBEDO = base.rgb * dye.rgb * vertex_tint;
#ifdef WAVE_COMPACT_TRIM
	ROUGHNESS = surface_roughness;
#else
	ROUGHNESS = packed_roughness ? clamp(micro.a, 0.28, 0.97) : surface_roughness;
#endif
	if (steering_grip) {
		// Handling flattens the high points on the rim. The horn pad still
		// has the softly textured finish of the original mould.
		ALBEDO *= mix(vec3(0.94, 0.97, 1.0), vec3(0.65, 0.68, 0.71), grip_wear);
		ROUGHNESS = mix(0.22 + ROUGHNESS * 0.70, 0.15 + ROUGHNESS * 0.38, grip_wear);
	}
	SPECULAR = polish + grip_wear * 0.11;
	EMISSION = ALBEDO * window_fill;
#ifndef WAVE_COMPACT_TRIM
	// Use the same relief for the soft window highlight and the direct sun.
	if (!object_grain) {
		vec2 slope = (micro.rg * 2.0 - 1.0) * grain_strength * (1.0 - 0.64 * grip_wear);
		NORMAL = normalize(NORMAL + TANGENT * slope.x + BINORMAL * slope.y);
	}
	if (uses_street_sky) {
		vec3 bounce = reflect(-VIEW, normalize(NORMAL));
		vec3 cabin_ray = normalize(view_to_cabin * bounce);
		float aperture = window_light(cabin_point, cabin_ray);
		vec3 world_ray = normalize(mat3(INV_VIEW_MATRIX) * bounce);
		float angle = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		// A matte surface samples a cone through the opening. Blending its
		// baked hemisphere visibility keeps broad highlights across a window edge.
		aperture = mix(aperture, sqrt(window_exposure), 0.72 * ROUGHNESS);
		float lobe = cloth ? 0.24 * pow(angle, 2.0) : 0.058 + 0.36 * pow(angle, 3.0);
		float blur = mix(3.0, 5.0, ROUGHNESS);
		vec3 reflection = filtered_street(street_radiance, world_ray, -site.z, blur);
		float reflected_fraction = polish * lobe;
		if (steering_grip) {
			// Unpainted polyurethane has about 4% normal-incidence reflectance.
			// The LDR Compatibility panorama is sampled in display space.
			float rim_fresnel = 0.044 + 0.72 * pow(angle, 5.0);
			if (OUTPUT_IS_SRGB) {
				rim_fresnel = pow(rim_fresnel, 1.0 / 2.2);
			}
			// On the far side of the reflection the rubber sees the seats
			// and headlining. Their filtered image rounds off the dark arc.
			vec4 lining = textureLod(cabin_panorama, cabin_probe_uv(cabin_point, cabin_ray), blur);
			EMISSION += lining.rgb * lining.a * (1.0 - aperture) * rim_fresnel * grip_wear * cabin_daylight;
			reflected_fraction = mix(reflected_fraction, rim_fresnel, grip_wear);
		}
		EMISSION += reflection * aperture * reflected_fraction * cabin_daylight;
	}
#endif
}

#ifdef WAVE_COMPACT_TRIM
void light() {
	float grazing = max(dot(NORMAL, LIGHT), 0.0);
	// The baked window exposure gives the directional light a soft mask.
	float aperture = LIGHT_IS_DIRECTIONAL ? mix(0.16, 0.84, window_exposure) : 1.0;
	vec3 flux = LIGHT_COLOR * (ATTENUATION * aperture * grazing);
	DIFFUSE_LIGHT += flux / PI;
	float highlight = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
	float lobe = highlight * highlight;
	SPECULAR_LIGHT += flux * (lobe * lobe * (1.0 - ROUGHNESS) * 0.32) * SPECULAR_AMOUNT;
}
#else
float depth_compare(vec2 uv, float reference) {
	vec2 rg = texture(cabin_depth, uv).rg;
	return step(reference, rg.r + rg.g / 255.0);
}

float cabin_sunlight(float cosine) {
	// Four neighbouring depth comparisons yield continuous coverage at the
	// edge of the roof. The packed depth itself stays unfiltered.
	float reference = depth_uv.z - (0.0007 + 0.0010 * (1.0 - cosine));
	vec2 pixel = 1.0 / vec2(textureSize(cabin_depth, 0));
	vec2 grid = depth_uv.xy / pixel - 0.5;
	vec2 uv = (floor(grid) + 0.5) * pixel;
	vec2 w = fract(grid);
	float a = mix(depth_compare(uv, reference), depth_compare(uv + vec2(pixel.x, 0.0), reference), w.x);
	float b = mix(depth_compare(uv + vec2(0.0, pixel.y), reference), depth_compare(uv + pixel, reference), w.x);
	return mix(a, b, w.y);
}

float trim_specular(vec3 normal, vec3 light_dir, vec3 view, float roughness, float nl) {
	vec3 h = normalize(light_dir + view);
	float nv = max(dot(normal, view), 0.001);
	float nh = max(dot(normal, h), 0.0);
	float vh = max(dot(view, h), 0.0);
	float alpha = max(0.12, roughness * roughness);
	float a2 = alpha * alpha;
	float d = 1.0 + (a2 - 1.0) * nh * nh;
	float distribution = a2 / (PI * d * d);
	float masking = 0.5 / max(0.001,
		nl * sqrt(a2 + (1.0 - a2) * nv * nv) + nv * sqrt(a2 + (1.0 - a2) * nl * nl));
	float fresnel = mix(mix(0.10 * polish, 0.044, grip_wear), 1.0, pow(1.0 - vh, 5.0));
	float spec = distribution * masking * fresnel;
	if (cloth) {
		// Cloth scatters at grazing angles between the fibres. Charlie's
		// distribution gives the curved shoulder of a seat a broad soft edge.
		float inverse_width = 1.0 / alpha;
		float fibre = (2.0 + inverse_width) * pow(max(0.001, 1.0 - nh * nh), 0.5 * inverse_width) / (2.0 * PI);
		spec = 0.15 * spec + 0.15 * fibre / max(0.12, 4.0 * (nl + nv - nl * nv));
	}
	return spec;
}

void light() {
	float incidence = max(dot(NORMAL, LIGHT), 0.0);
	if (incidence > 0.0 && ATTENUATION > 0.0) {
		float aperture = 1.0;
		if (LIGHT_IS_DIRECTIONAL) {
			aperture = depth_uv.z > 0.0 ? cabin_sunlight(incidence)
				: window_light(cabin_point, normalize(view_to_cabin * LIGHT));
			aperture *= 0.84;
		}
		// A fully blocked light contributes neither diffuse nor specular light.
		if (aperture > 0.0) {
			vec3 flux = LIGHT_COLOR * (ATTENUATION * aperture * incidence);
			DIFFUSE_LIGHT += flux / PI;
			SPECULAR_LIGHT += flux * SPECULAR_AMOUNT * trim_specular(NORMAL, LIGHT, VIEW, ROUGHNESS, incidence);
		}
	}
}
#endif
