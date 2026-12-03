shader_type sky;
render_mode disable_fog;

#include "street_sky.gdshaderinc"
#include "bay_color.gdshaderinc"

uniform sampler2D clouds : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D cumulus : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D valley : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D nursery_hills : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 horizon : source_color = vec4(0.87, 0.84, 0.79, 1.0);
uniform vec4 zenith : source_color = vec4(0.48, 0.59, 0.70, 1.0);
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);

// The sampled silhouette of the far shore lets the sky behind the ridges
// share the same cloud field as the rest of the street.
const float RIDGE[] = {0.490, 0.497, 0.492, 0.484, 0.484, 0.479, 0.469, 0.464, 0.443,
	0.438, 0.430, 0.427, 0.417, 0.427, 0.424, 0.430, 0.411, 0.406, 0.409, 0.391, 0.380,
	0.370, 0.352, 0.344, 0.354, 0.365, 0.346, 0.318, 0.299, 0.286, 0.284, 0.279, 0.279};

float ridge_height(float u) {
	float section = clamp(u * 32.0, 0.0, 31.9999);
	int left = int(section);
	return mix(RIDGE[left], RIDGE[left + 1], fract(section));
}

void sky() {
	float altitude = EYEDIR.y;
	float sunward = max(dot(EYEDIR, sun_direction), 0.0);
	vec3 air = mix(horizon.rgb, zenith.rgb, smoothstep(0.0, 0.64, altitude));
	vec3 ground = vec3(0.16, 0.21, 0.20);
	vec3 scatter = vec3(0.16, 0.132, 0.092) * pow(sunward, 21.0);
	vec3 photo = street_cloud_color(clouds, EYEDIR, AT_CUBEMAP_PASS ? 2.5 : 0.0);
	float horizon_haze = (1.0 - smoothstep(-0.025, 0.18, altitude)) * 0.36;
	float pole = smoothstep(0.86, 0.995, altitude);
	vec3 sky_color = mix(photo, air, 0.06 + horizon_haze + pole * 0.70);
	float disc = smoothstep(0.99990, 0.99996, sunward);
	float glare = pow(sunward, 185.0) * 0.18 + disc * 3.8;
	float longitude = atan(EYEDIR.x, -EYEDIR.z);
	float elevation = asin(clamp(altitude, -1.0, 1.0));
	vec2 cloud_uv = vec2(fract(0.27 + longitude / TAU), clamp(0.49 - elevation * 0.82, 0.01, 0.99));
	vec3 cumulus_light = textureLod(cumulus, cloud_uv, AT_CUBEMAP_PASS ? 2.5 : 0.0).rgb;
	float overhead = smoothstep(-0.018, 0.12, elevation);
	float cloud = smoothstep(0.43, 0.93, cumulus_light.r / max(0.001, cumulus_light.b));
	float warm = 1.0 - smoothstep(-0.62, 0.82, longitude);
	vec3 blue = mix(vec3(0.53, 0.66, 0.77), vec3(0.86, 0.81, 0.70), warm * 0.69);
	vec3 white = mix(vec3(0.88, 0.89, 0.86), vec3(1.0, 0.94, 0.81), warm);
	float cloud_light = dot(cumulus_light, vec3(0.23, 0.66, 0.11));
	vec3 marine_sky = mix(blue, white * (0.83 + 0.20 * sqrt(cloud_light)), cloud);
	float coastal_azimuth = smoothstep(-1.91, -1.28, longitude) * (1.0 - smoothstep(1.30, 1.90, longitude));
	sky_color = mix(sky_color, marine_sky, coastal_azimuth * (0.35 + 0.53 * overhead));
	// The water and masonry sit below sky luminance on an exposed coastal afternoon.
	sky_color *= mix(1.0, mix(1.07, 1.17, warm), coastal_azimuth);
	vec3 distant = mix(ground, sky_color + scatter + vec3(1.0, 0.91, 0.71) * glare,
		smoothstep(-0.19, -0.005, altitude));
	float bay = smoothstep(-2.09, -1.51, longitude) * (1.0 - smoothstep(1.16, 1.65, longitude));
	bay *= (1.0 - smoothstep(0.15, 0.35, elevation)) * smoothstep(-0.44, -0.29, elevation);
	if (bay > 0.001) {
		vec2 uv = bay_uv(longitude, elevation);
		float silhouette = ridge_height(uv.x);
		bay *= smoothstep(silhouette - 0.035, silhouette + 0.004, uv.y);
		vec3 coast = bay_color(valley, longitude, elevation);
		distant = mix(distant, coast + scatter * 0.10, bay);
	}
	if (EYEDIR.z > 0.0) {
		float nursery_angle = atan(-EYEDIR.x, EYEDIR.z);
		float nursery = (1.0 - smoothstep(0.57, 1.02, abs(nursery_angle)))
			* (1.0 - smoothstep(0.025, 0.145, elevation)) * smoothstep(-0.35, -0.14, elevation);
		vec2 uv = clamp(vec2(0.5 + nursery_angle / 2.31, 0.58 - elevation / 0.53), vec2(0.002), vec2(0.998));
		vec3 ridges = texture(nursery_hills, uv).rgb;
		distant = mix(distant, mix(ridges * vec3(1.02, 1.04, 1.06), air, 0.28) + scatter * 0.10, nursery);
	}
	COLOR = distant;
}
