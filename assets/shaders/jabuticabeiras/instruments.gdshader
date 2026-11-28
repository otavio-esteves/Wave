shader_type spatial;
render_mode unshaded, shadows_disabled, specular_disabled;

uniform sampler2D dial_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float speed = 0.0;
uniform float rpm = 0.13;
uniform float trip_metres = 0.0;
uniform bool parking_brake = false;
uniform float daylight = 0.78;
uniform float lights = 0.0;

const vec2 ATLAS_SIZE = vec2(1024.0, 464.0);

float pointer(vec2 p, float reading) {
	float angle = radians(139.0 + 262.0 * clamp(reading, 0.0, 1.0));
	vec2 along = vec2(cos(angle), sin(angle));
	float reach = 156.0;
	float lengthwise = dot(p, along);
	float lateral = abs(dot(p, vec2(-along.y, along.x)));
	float width = mix(5.8, 1.7, clamp(lengthwise / reach, 0.0, 1.0));
	float aa = clamp(fwidth(lateral) + 2.4, 3.0, 5.5);
	return (1.0 - smoothstep(width - aa, width + aa, lateral)) * smoothstep(-23.0, -17.0, lengthwise)
		* (1.0 - smoothstep(reach - 3.0, reach + 2.0, lengthwise));
}

void fragment() {
	vec2 texel = UV * vec2(1024.0, 400.0);
	bool left = texel.x < 512.0;
	vec2 p = texel - vec2(left ? 249.0 : 775.0, 201.0);
	float reading = left ? speed : rpm;
	vec3 ink = texture(dial_print, texel / ATLAS_SIZE).rgb;

	// Six mechanical drums show trip kilometres, with the tenths drum in ivory.
	vec2 slot = (texel - vec2(179.0, 143.0)) / vec2(23.3333, 28.0);
	if (slot.x >= 0.0 && slot.x < 6.0 && slot.y >= 0.0 && slot.y < 1.0) {
		float pos = floor(slot.x);
		float units = trip_metres / (100.0 * pow(10.0, 5.0 - pos));
		// Carry the higher drum only during the last five metres of its cycle.
		float carry = max(1.0 - (1.0 - fract(units)) * (20.0 * pow(10.0, 5.0 - pos)), 0.0);
		float y = slot.y + carry;
		float digit = mod(floor(units) + floor(y), 10.0);
		vec2 glyph = vec2((digit + fract(slot.x)) * 48.0, 402.0 + fract(y) * 59.0);
		float mask = smoothstep(0.12, 0.68, texture(dial_print, glyph / ATLAS_SIZE).r);
		vec3 paper = vec3(0.73, 0.68, 0.52);
		ink = pos > 4.5 ? mix(paper, vec3(0.025), mask) : mix(vec3(0.018), paper, mask);
		float drum = 0.52 + 0.48 * sin(3.14159 * slot.y);
		float separation = smoothstep(0.01, 0.09, min(fract(slot.x), 1.0 - fract(slot.x)));
		ink *= drum * mix(0.45, 1.0, separation);
	}

	// The needle is suspended above the drum and casts this soft, offset shadow.
	ink *= 1.0 - 0.36 * pointer(p - vec2(3.0, 5.0), reading);
	vec3 illumination = mix(vec3(0.10), vec3(1.05, 1.04, 1.0), daylight);
	illumination += lights * (1.0 - daylight) * vec3(0.56, 0.65, 0.34);
	float reveal = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float hood_shade = mix(0.67, 1.0, smoothstep(0.0, 0.11, reveal));
	vec3 face = ink * illumination * hood_shade;
	// The bulb illuminates a coloured diffuser. The stamped legend carries
	// the strongest light, even with the rest of the cluster in darkness.
	bool lamp = abs(texel.x - 494.0) < 13.0 && lights > 0.5;
	bool brake = abs(texel.x - 530.0) < 13.0 && parking_brake;
	if ((lamp || brake) && abs(texel.y - 123.0) < 11.0) {
		vec2 tile = (texel - vec2(lamp ? 494.0 : 530.0, 123.0)) / vec2(13.0, 11.0);
		float bulb = max(1.0 - 0.55 * dot(tile, tile), 0.07);
		vec3 tint = lamp ? vec3(0.15, 0.75, 0.26) : vec3(0.93, 0.17, 0.07);
		face = tint * (0.22 * bulb + 0.90 * ink.r);
	}
	ALBEDO = face;
}
