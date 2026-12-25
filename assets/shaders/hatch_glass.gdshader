shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, shadows_disabled, specular_schlick_ggx;

#include "hatch_reflections.gdshaderinc"
#include "vehicle/cabin_probe.gdshaderinc"

uniform sampler2D dashboard_reflection : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D cabin_panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tempered_mark : filter_linear_mipmap, repeat_disable;
uniform vec4 wiper_pins;
uniform vec2 glass_rise;
uniform vec4 blade_ends = vec4(0.176, 0.054, 0.602, 0.096);

instance uniform float windscreen_residue : instance_index(4) = 0.0;
instance uniform float windscreen_water : instance_index(1) = 0.0;
instance uniform float windscreen_blade : instance_index(2) = 0.0;
instance uniform bool windscreen_view : instance_index(3) = false;
varying vec3 glass_position;
varying vec3 local_incident;
varying vec3 pane_normal;
varying flat vec2 blade_direction;

void vertex() {
	glass_position = VERTEX;
	local_incident = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	pane_normal = NORMAL;
	blade_direction = vec2(cos(windscreen_blade), sin(windscreen_blade));
}

float wiped_band(vec2 delta) {
	// Undo the spindle rotation to measure distance to the resting rubber.
	vec2 p = vec2(dot(delta, blade_direction), dot(delta, vec2(-blade_direction.y, blade_direction.x)));
	vec2 segment = blade_ends.zw - blade_ends.xy;
	float t = clamp(dot(p - blade_ends.xy, segment) / dot(segment, segment), 0.0, 1.0);
	float distance_to_blade = length(p - (blade_ends.xy + t * segment));
	return 1.0 - smoothstep(0.009, 0.065, distance_to_blade);
}

float drop_seed(vec2 site) {
	vec2 p = fract(site * vec2(0.1031, 0.1357));
	p += dot(p, p.yx + 31.33);
	return fract((p.x + p.y) * p.x);
}

// The heater is printed on the curved rear pane. Integrate the subpixel width
// of each trace so it fades evenly through the rear window and in the mirror.
float rear_heater(vec3 p) {
	float row = (p.y - 0.550) / 0.041;
	float pixel = max(fwidth(row), 0.001);
	float band = abs(fract(row + 0.5) - 0.5);
	float ink = 1.0 - smoothstep(max(0.0, 0.007 - pixel * 0.5), 0.007 + pixel * 0.5, band);
	ink *= min(1.0, 0.026 / pixel);
	float side = mix(0.578, 0.491, clamp(row / 7.0, 0.0, 1.0)) - abs(p.x);
	float rail = 1.0 - smoothstep(0.001, 0.002 + fwidth(p.x), abs(side));
	return max(ink * step(0.0, side), rail) * step(-0.04, row) * step(row, 7.04);
}

void fragment() {
	vec3 normal = normalize(NORMAL);
	float facing = clamp(abs(dot(normal, VIEW)), 0.0, 1.0);
	float reflection = pow(1.0 - facing, 2.0);
	ROUGHNESS = 0.12;
	SPECULAR = 0.60;
	METALLIC = 0.0;
	bool front_pane = glass_position.z < -0.14 && abs(pane_normal.z) > 0.37;
	bool rear_pane = glass_position.z > 0.84 && pane_normal.z > 0.30 && abs(pane_normal.x) < 0.24;
	bool from_inside = windscreen_view && dot(local_incident, pane_normal) > 0.0;
	if (from_inside && front_pane) {
		vec3 bounce = reflect(normalize(local_incident), normalize(pane_normal));
		float t = (0.476 - glass_position.y) / min(bounce.y, -0.002);
		vec3 hit = glass_position + max(t, 0.0) * bounce;
		vec2 uv = (hit.xz + vec2(0.76, 0.68)) / vec2(1.52, 0.76);
		vec2 bounds = min(uv, 1.0 - uv);
		float inside = smoothstep(0.0, 0.04, min(bounds.x, bounds.y)) * step(0.0, t) * step(bounce.y, -0.05);
		vec4 dash = textureLod(dashboard_reflection, clamp(uv, 0.0, 1.0), 1.6);
		float weight = inside * dash.a;
		ALBEDO = vec3(0.035, 0.043, 0.042);
		EMISSION = mix(vec3(0.028, 0.036, 0.042), dash.rgb * (0.06 + 1.16 * reflection_daylight), weight);
		// The two laminated surfaces pick up the sunlit dash at shallow angles.
		float fresnel = 0.041 + 0.959 * pow(1.0 - facing, 5.0);
		ALPHA = mix(0.019, min(1.0, 0.032 + 1.85 * fresnel), weight);
		// Dry wipe traces sit near the perimeter; only actual rain travels.
		float margin = smoothstep(0.45, 0.69, abs(glass_position.x));
		float grain = drop_seed(floor(glass_position.xy * 125.0));
		ALPHA += windscreen_residue * margin * smoothstep(0.76, 0.96, grain) * 0.085;
	} else if (from_inside && (uses_street_sky || use_environment_finish)) {
		vec3 bounce = reflect(normalize(local_incident), normalize(pane_normal));
		vec4 trim = textureLod(cabin_panorama, cabin_probe_uv(glass_position, bounce), 1.2);
		float fresnel = 0.041 + 0.959 * pow(1.0 - facing, 5.0);
		float reflected = 2.0 * fresnel / (1.0 + fresnel);
		float coverage = 0.022 + reflected * trim.a;
		ALBEDO = vec3(0.006, 0.018, 0.015);
		EMISSION = trim.rgb * reflection_daylight * reflected * trim.a / coverage;
		ALPHA = coverage;
	} else if (use_environment_finish) {
		// The two glass interfaces reflect the yard. Alpha blends the
		// transmitted cabin, so divide out coverage from the reflected lobe.
		float fresnel = 0.042 + 0.958 * pow(1.0 - facing, 5.0);
		float coat = 2.0 * fresnel / (1.0 + fresnel);
		if (OUTPUT_IS_SRGB) {
			coat = pow(coat, 0.60);
		}
		float absorption = 1.0 - exp(-(front_pane ? 0.085 : 0.18) / max(facing, 0.25));
		float coverage = coat + (1.0 - coat) * absorption;
		ALBEDO = vec3(0.94, 0.98, 0.96) * coat / coverage;
		METALLIC = 1.0;
		ROUGHNESS = 0.065;
		ALPHA = FRONT_FACING ? coverage : 0.035;
		if (capture_half_size.x > 0.0) {
			vec3 ray = normalize(mat3(INV_VIEW_MATRIX) * reflect(-VIEW, normal));
			vec3 site = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
			RADIANCE = vec4(yard_radiance(ray, site, rear_pane ? 1.65 : 1.25), 1.0);
		}
	} else {
		vec3 ray = normalize(mat3(INV_VIEW_MATRIX) * reflect(-VIEW, normal));
		float blur = rear_pane ? 1.85 : 1.15;
		vec3 sky = reflected_sky(ray, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, uses_street_sky ? blur : 1.6);
		// Glancing views read the sky. Looking straight in still shows the cabin.
		ALBEDO = vec3(0.16, 0.22, 0.22);
		METALLIC = 0.29;
		EMISSION = sky * (0.28 + 0.69 * reflection);
		ALPHA = FRONT_FACING ? mix(0.26, 0.87, reflection) : mix(0.06, 0.31, reflection);
		if (uses_street_sky) {
			// Laminated glass transmits the seat colours head-on. The reflected
			// street gains weight as either surface is viewed at a glancing angle.
			float fresnel = 0.044 + 0.956 * pow(1.0 - facing, 5.0);
			ALBEDO = vec3(0.021, 0.030, 0.025);
			METALLIC = 0.0;
			// Two air/glass interfaces reflect. Tint and absorption grow
			// towards the edge of the pane as the optical path lengthens.
			float surfaces = 2.0 * fresnel / (1.0 + fresnel);
			float tint = front_pane ? 0.11 : 0.18;
			float absorption = 1.0 - exp(-tint / max(0.32, facing));
			// The blend target is display-encoded in Compatibility. A dark seat
			// behind a bright sky reflection needs the encoded reflection weight.
			float coat = OUTPUT_IS_SRGB ? pow(surfaces, 0.72) : surfaces;
			float coverage = coat + (1.0 - coat) * absorption;
			EMISSION = sky * coat / max(coverage, 0.01);
			ALPHA = FRONT_FACING ? coverage : 0.040 + 0.17 * surfaces;
		}
	}
	if (rear_pane) {
		float trace = rear_heater(glass_position);
		ALBEDO = mix(ALBEDO, vec3(0.19, 0.092, 0.044), trace);
		EMISSION *= 1.0 - trace;
		ALPHA = mix(ALPHA, 0.87, trace);
	}
	// One acid-etched maker's mark on the fixed quarter-light of each door.
	if ((uses_street_sky || use_environment_finish) && abs(pane_normal.x) > 0.8) {
		vec2 uv = vec2((glass_position.z + 0.326) * -sign(glass_position.x) / 0.061,
			(0.491 - glass_position.y) / 0.0305) + 0.5;
		float frost = texture(tempered_mark, uv).a;
		ALBEDO = mix(ALBEDO, vec3(0.38), frost * 0.70);
		EMISSION = mix(EMISSION, vec3(0.12), frost * 0.70);
		ALPHA = mix(ALPHA, 0.65, frost);
	}
	if (windscreen_water > 0.01 && front_pane && glass_position.y > 0.44) {
		vec2 grid = glass_position.xy * vec2(46.0, 66.0);
		grid.y += TIME * 0.84;
		float seed = drop_seed(floor(grid));
		vec2 p = fract(grid) - vec2(0.38 + seed * 0.25, 0.54);
		float head = 1.0 - smoothstep(0.11, 0.20, length(p * vec2(1.0, 0.62)));
		float trail = (1.0 - smoothstep(0.03, 0.065, abs(p.x))) * smoothstep(-0.54, 0.02, p.y);
		float up = dot(glass_position.yz - wiper_pins.zw, glass_rise);
		float wipe = max(wiped_band(vec2(glass_position.x - wiper_pins.x, up)),
			wiped_band(vec2(glass_position.x - wiper_pins.y, up)));
		float drops = (head * 0.72 + trail * 0.17) * step(0.77, seed) * (1.0 - wipe * 0.87) * windscreen_water;
		ALPHA = min(0.86, ALPHA + drops * 0.34);
		EMISSION += vec3(0.29, 0.43, 0.48) * drops;
	}
}
