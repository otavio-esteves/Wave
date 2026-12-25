shader_type sky;
render_mode disable_fog;

#include "res://assets/shaders/jabuticabeiras/street_sky.gdshaderinc"

uniform sampler2D clouds : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D hills : source_color, filter_linear_mipmap, repeat_disable;

void sky() {
	float lod = AT_CUBEMAP_PASS ? 2.0 : 0.0;
	vec3 daylight = street_cloud_color(clouds, EYEDIR, lod);
	float elevation = asin(clamp(EYEDIR.y, -1.0, 1.0));
	float longitude = atan(EYEDIR.x, -EYEDIR.z);
	vec2 uv = vec2(0.5 + 0.49 * sin(longitude + 0.65), clamp(0.68 - elevation * 3.2, 0.01, 0.99));
	vec3 ridge = textureLod(hills, uv, lod).rgb;
	vec3 haze = street_cloud_color(clouds, vec3(EYEDIR.x, 0.0, EYEDIR.z), 3.0);
	COLOR = mix(mix(ridge, haze, 0.33), daylight, smoothstep(0.075, 0.18, elevation));
}
