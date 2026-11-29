shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

uniform int mark_capacity = 192;
uniform int oldest_slot = 0;
uniform float cull_distance = 62.0;
uniform vec3 car_position;

varying vec2 pavement;
varying float strength;

void vertex() {
	int remaining = (INSTANCE_ID + mark_capacity - oldest_slot) % mark_capacity;
	strength = INSTANCE_CUSTOM.r * smoothstep(0.0, 28.0, float(remaining));
	if (distance(MODEL_MATRIX[3].xyz, car_position) > cull_distance) {
		VERTEX = vec3(0.0);
	}
	pavement = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float shoulder = abs(UV.x * 2.0 - 1.0);
	float edge = 1.0 - smoothstep(0.53, 0.99, shoulder);
	vec2 aggregate = floor(pavement * 73.0);
	float grain = fract(sin(dot(aggregate, vec2(17.24, 67.91))) * 4176.4);
	float pores = mix(0.48, 1.0, grain);
	ALBEDO = vec3(0.106, 0.098, 0.090);
	ALPHA = strength * edge * pores;
}
