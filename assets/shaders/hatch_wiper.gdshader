shader_type spatial;

uniform vec4 wiper_pins;
uniform vec2 glass_rise;
instance uniform float windscreen_blade : instance_index(2) = 0.0;

vec3 sweep(vec3 v, vec3 axis, float c, float s) {
	return v * c + cross(axis, v) * s + axis * dot(axis, v) * (1.0 - c);
}

void vertex() {
	if (windscreen_blade > 0.0) {
		vec3 pin = vec3(mix(wiper_pins.x, wiper_pins.y, COLOR.a), wiper_pins.zw);
		vec3 axis = vec3(0.0, -glass_rise.y, glass_rise.x);
		float c = cos(windscreen_blade);
		float s = sin(windscreen_blade);
		vec3 offset = VERTEX - pin;
		// The spring presses the blade around the slight crown of the pane.
		float crown = smoothstep(0.02, 0.20, offset.x) * 0.006 * s;
		VERTEX = pin + sweep(offset, axis, c, s) - axis * crown;
		NORMAL = sweep(NORMAL, axis, c, s);
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	float steel = smoothstep(0.13, 0.30, COLOR.g);
	ROUGHNESS = mix(0.79, 0.40, steel);
	METALLIC = 0.19 * steel;
}
