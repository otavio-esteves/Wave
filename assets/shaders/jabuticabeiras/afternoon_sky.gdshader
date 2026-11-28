shader_type sky;
render_mode disable_fog;

#include "street_sky.gdshaderinc"

uniform sampler2D clouds : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D valley : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D nursery_hills : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 horizon : source_color = vec4(0.63, 0.78, 0.90, 1.0);
uniform vec4 zenith : source_color = vec4(0.16, 0.39, 0.69, 1.0);
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);

void sky() {
	float altitude = EYEDIR.y;
	float sunward = max(dot(EYEDIR, sun_direction), 0.0);
	vec3 air = mix(horizon.rgb, zenith.rgb, smoothstep(0.0, 0.64, altitude));
	vec3 ground = vec3(0.16, 0.21, 0.20);
	vec3 scatter = vec3(0.29, 0.214, 0.15) * pow(sunward, 29.0);
	vec3 photo = street_cloud_color(clouds, EYEDIR, AT_CUBEMAP_PASS ? 2.5 : 0.0);
	float horizon_haze = (1.0 - smoothstep(-0.025, 0.18, altitude)) * 0.36;
	float pole = smoothstep(0.86, 0.995, altitude);
	vec3 sky_color = mix(photo, air, 0.06 + horizon_haze + pole * 0.70);
	float disc = smoothstep(0.99990, 0.99996, sunward);
	float glare = pow(sunward, 185.0) * 0.18 + disc * 3.8;
	vec3 distant = mix(ground, sky_color + scatter + vec3(1.0, 0.91, 0.71) * glare,
		smoothstep(-0.19, -0.005, altitude));
	if (AT_CUBEMAP_PASS) {
		COLOR = distant;
	} else {
		// Align the far landscape to the two openings at the ends of the road.
		// The nearby slopes and trees in front retain real motion parallax.
		bool nursery = EYEDIR.z > 0.0;
		float longitude = nursery ? atan(-EYEDIR.x, EYEDIR.z) : atan(EYEDIR.x, -EYEDIR.z);
		float elevation = asin(clamp(altitude, -1.0, 1.0));
		float opening = (1.0 - smoothstep(0.57, 1.02, abs(longitude)))
			* (1.0 - smoothstep(0.025, 0.145, elevation)) * smoothstep(-0.31, -0.12, elevation);
		if (opening > 0.001) {
			float horizon_v = nursery ? 0.58 : 0.62;
			vec2 valley_uv = clamp(vec2(0.5 + longitude / 2.31, horizon_v - elevation / 0.53), vec2(0.002), vec2(0.998));
			vec3 ridges = nursery ? texture(nursery_hills, valley_uv).rgb : texture(valley, valley_uv).rgb;
			vec3 airy_ridges = mix(ridges * vec3(1.02, 1.05, 1.09), air, 0.27) + scatter * 0.12;
			distant = mix(distant, airy_ridges, opening);
		}
		COLOR = distant;
	}
}
