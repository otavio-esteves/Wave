#include "res://assets/shaders/jabuticabeiras/street_layout.gdshaderinc"

uniform sampler2D sky_panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D street_radiance : source_color, filter_linear_mipmap, repeat_enable;
uniform bool uses_street_sky = false;
uniform bool use_environment_finish = false;
uniform vec3 capture_origin;
uniform vec3 capture_center;
uniform vec3 capture_half_size = vec3(0.0);
instance uniform float reflection_daylight : instance_index(0) = 1.0;
instance uniform float reflection_overcast : instance_index(10) = 0.0;

// The parked capture includes pavement below the car and trees at the yard
// perimeter. Project those nearby surfaces, leaving distant sky at infinity.
vec3 yard_reflection(vec3 ray, vec3 site, float lod) {
	vec3 offset = clamp(site - capture_center, -capture_half_size + 0.01, capture_half_size - 0.01);
	vec3 travel = (capture_half_size - sign(ray) * offset) / max(abs(ray), vec3(0.0001));
	vec3 hit = capture_center + offset + min(travel.x, min(travel.y, travel.z)) * ray;
	vec3 local = normalize(hit - capture_origin);
	float sky = smoothstep(0.55, 1.0, (hit.y - capture_center.y) / capture_half_size.y);
	vec3 sample_dir = normalize(mix(local, ray, sky));
	vec2 uv = vec2(atan(sample_dir.x, -sample_dir.z) / TAU + 0.5,
			acos(clamp(sample_dir.y, -1.0, 1.0)) / PI);
	return textureLod(sky_panorama, uv, lod).rgb;
}

// RADIANCE is linear incident light, including in the Compatibility renderer.
vec3 yard_radiance(vec3 ray, vec3 site, float lod) {
	vec3 rgb = yard_reflection(ray, site, lod);
	vec3 light = OUTPUT_IS_SRGB ? pow(rgb, vec3(2.2)) : rgb;
	// Retain the canopy silhouette without the green cast of sunlit leaves
	// dominating the neutral highlights on lacquer and clear glass.
	return mix(vec3(dot(light, vec3(0.2126, 0.7152, 0.0722))), light, 0.34);
}

// Eight panoramas at 24 m intervals occupy two columns and four rows. Both
// radiance and diffuse irradiance share this layout at different resolutions.
vec2 probe_pair(float station) {
	float f = clamp((station - 13.0) / 24.0, 0.0, 7.0);
	float lo = min(floor(f), 6.0);
	return vec2(lo, smoothstep(0.0, 1.0, f - lo));
}

vec2 street_probe_uv(vec3 ray, float index, vec2 margin) {
	vec2 cell = vec2(mod(index, 2.0), floor(index * 0.5));
	vec2 angle = vec2(atan(ray.x, -ray.z) / TAU + 0.5, 0.5 - asin(clamp(ray.y, -1.0, 1.0)) / PI);
	return (cell + clamp(angle, margin, 1.0 - margin)) / vec2(2.0, 4.0);
}

vec2 probe_margin(sampler2D atlas, float lod) {
	return min(vec2(0.16), vec2(2.0, 4.0) / vec2(textureSize(atlas, 0)) * (0.5 * exp2(ceil(lod))));
}

// Hemispherical irradiance and rough reflections have broad enough lobes
// to interpolate the two neighbouring probes without parallax correction.
vec3 filtered_street(sampler2D atlas, vec3 ray, float station, float lod) {
	vec2 pair = probe_pair(station);
	vec2 margin = probe_margin(atlas, lod);
	return mix(textureLod(atlas, street_probe_uv(ray, pair.x, margin), lod).rgb,
		textureLod(atlas, street_probe_uv(ray, pair.x + 1.0, margin), lod).rgb, pair.y);
}

vec3 probe_origin(float station) {
	float center = -1.4 + 0.015 * station + 0.62 * street_ramp_distance(station, 86.0, 148.0);
	center += 0.95 * street_ramp_distance(station, 132.0, 184.0);
	float grade = street_elevation(station);
	return vec3(center, grade + 1.2, -station);
}

vec3 probe_sample(vec3 ray, vec3 hit, float index, float lod, vec2 margin) {
	vec3 projected = normalize(hit - probe_origin(13.0 + 24.0 * index));
	vec3 direction = normalize(mix(projected, ray, smoothstep(0.27, 0.77, ray.y)));
	return textureLod(street_radiance, street_probe_uv(direction, index, margin), lod).rgb;
}

vec3 street_reflected_light(vec3 ray, vec3 site, float lod) {
	float at = -site.z;
	vec3 origin = probe_origin(at);
	float tangent = 0.015 + 0.62 * clamp((at - 86.0) / 62.0, 0.0, 1.0) + 0.95 * clamp((at - 132.0) / 52.0, 0.0, 1.0);
	vec2 right = normalize(vec2(1.0, tangent));
	vec2 back = vec2(-right.y, right.x);
	vec3 local_ray = vec3(dot(ray.xz, right), ray.y, dot(ray.xz, back));
	float turning_area = 1.0 - smoothstep(6.0, 16.0, at) + smoothstep(174.0, 183.0, at);
	vec3 extent = vec3(7.1 + 2.75 * turning_area, ray.y < 0.0 ? 1.2 : 14.0, 24.0);
	vec3 offset = vec3(dot(site.xz - origin.xz, right), site.y - origin.y, 0.0);
	offset = clamp(offset, -extent + 0.03, extent - 0.03);
	vec3 travel = (extent - sign(local_ray) * offset) / max(abs(local_ray), vec3(0.0001));
	vec3 hit = site + min(min(travel.x, travel.y), travel.z) * ray;
	vec2 pair = probe_pair(at);
	vec2 margin = probe_margin(street_radiance, lod);
	return mix(probe_sample(ray, hit, pair.x, lod, margin), probe_sample(ray, hit, pair.x + 1.0, lod, margin), pair.y);
}

vec3 reflected_sky(vec3 world_ray, vec3 site, float blur) {
	float air = smoothstep(-0.16, 0.11, world_ray.y);
	if (uses_street_sky) {
		return street_reflected_light(world_ray, site, blur);
	}
	vec3 night = mix(vec3(0.008, 0.010, 0.014), vec3(0.038, 0.051, 0.079), air);
	if (reflection_daylight <= 0.001) {
		return night;
	}
	vec3 day = vec3(0.0);
	if (reflection_overcast < 0.999) {
		vec2 uv = vec2(fract(atan(world_ray.x, world_ray.z) / TAU + 0.63),
			clamp(acos(clamp(world_ray.y, -1.0, 1.0)) / PI + 0.038, 0.004, 0.996));
		vec3 clouds = textureLod(sky_panorama, uv, blur).rgb;
		day = mix(vec3(0.11, 0.12, 0.11), clouds, air);
	}
	if (reflection_overcast > 0.001) {
		vec3 diffuse_sky = mix(vec3(0.43, 0.48, 0.53), vec3(0.29, 0.36, 0.43), smoothstep(0.0, 0.75, world_ray.y));
		vec3 cloud_cover = mix(vec3(0.085, 0.095, 0.096), diffuse_sky, air);
		day = mix(day, cloud_cover, reflection_overcast);
	}
	return mix(night, day, reflection_daylight);
}
