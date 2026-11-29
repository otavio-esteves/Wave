shader_type spatial;
#include "street_sky.gdshaderinc"

uniform vec4 enamel : source_color = vec4(1.0);
uniform sampler2D sky : source_color, filter_linear_mipmap;
uniform sampler2D frontage : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D headlamp : source_color, filter_linear_mipmap;
uniform sampler2D taillamp : source_color, filter_linear_mipmap;
uniform sampler2D indicator : source_color, filter_linear_mipmap;
uniform sampler2D plate : source_color, filter_linear_mipmap;
uniform sampler2D reverse_light : source_color, filter_linear_mipmap;
uniform sampler2D tire : source_color, filter_linear_mipmap;

void fragment() {
	int finish = int(round(UV2.x));
	vec3 base = COLOR.rgb;
	ROUGHNESS = 0.66;
	SPECULAR = 0.26;
	if (finish == 1 || finish == 2) {
		bool glass = finish == 1;
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
		vec2 uv = vec2(fract(atan(ray.x, ray.z) / PI), clamp(0.79 - ray.y * 1.4, 0.01, 0.98));
		vec3 reflection = mix(textureLod(frontage, uv, 2.4).rgb * 0.67,
			street_cloud_color(sky, ray, 1.8), smoothstep(0.23, 0.53, ray.y));
		float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		base *= glass ? vec3(0.15, 0.17, 0.17) : enamel.rgb;
		ROUGHNESS = glass ? 0.16 : 0.31;
		SPECULAR = glass ? 0.54 : 0.42;
		EMISSION = reflection * (glass ? 0.22 + 0.57 * fresnel : 0.035 + 0.27 * fresnel);
	} else if (finish >= 3 && finish <= 7) {
		if (finish == 3) { base = texture(headlamp, UV).rgb; }
		else if (finish == 4) { base = texture(taillamp, UV).rgb; }
		else if (finish == 5) { base = texture(indicator, UV).rgb; }
		else if (finish == 6) { base = texture(plate, UV).rgb; }
		else { base = texture(reverse_light, UV).rgb; }
		ROUGHNESS = 0.27;
		SPECULAR = 0.48;
	} else if (finish == 8) {
		base *= texture(tire, UV).rgb;
	}
	ALBEDO = base;
}
