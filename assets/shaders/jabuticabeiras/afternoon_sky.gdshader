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
	// The cloud panorama extends only just below the photographed horizon.
	// Blend into pale marine air there and soften the seam at the zenith.
	float overhead = smoothstep(-0.028, 0.15, elevation);
	float warm = pow(sunward, 4.0);
	vec3 marine_sky = cumulus_light * mix(vec3(0.99, 1.02, 1.04), vec3(1.12, 1.04, 0.94), warm);
	sky_color = mix(sky_color, marine_sky, (0.23 + 0.74 * overhead) * (1.0 - 0.65 * pole));
	vec3 distant = mix(ground, sky_color + scatter + vec3(1.0, 0.91, 0.71) * glare,
		smoothstep(-0.19, -0.005, altitude));
	float bay = smoothstep(-0.94, -0.68, longitude) * (1.0 - smoothstep(1.04, 1.24, longitude));
	bay *= (1.0 - smoothstep(0.30, 0.43, elevation)) * smoothstep(-0.44, -0.29, elevation);
	if (bay > 0.001) {
		vec2 uv = bay_uv(longitude, elevation);
		// Retain the skyline with its own antialiased edge, fading in the
		// photographed sky above the most distant ridge.
		float ridge = mix(0.44, 0.17, smoothstep(0.03, 0.84, uv.x));
		bay *= smoothstep(ridge - 0.13, ridge, uv.y);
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
