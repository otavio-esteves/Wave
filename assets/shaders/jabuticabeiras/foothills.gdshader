shader_type spatial;
render_mode unshaded;

uniform sampler2D meadow_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D woodland_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 grass_color : source_color = vec4(0.32, 0.37, 0.24, 1.0);
uniform vec4 forest_color : source_color = vec4(0.18, 0.25, 0.20, 1.0);
uniform vec4 exposed_soil : source_color = vec4(0.36, 0.30, 0.24, 1.0);

uniform float sea_level;
uniform float coast_start;
varying float altitude;

void vertex() {
	altitude = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

float unpaved_track(float offset, float station, float line, vec2 caps) {
	float runs = smoothstep(caps.x, caps.x + 5.1, station)
		* (1.0 - smoothstep(caps.y - 5.1, caps.y, station));
	float near_track = abs(offset - line);
	float filter = clamp(fwidth(near_track) * 0.61, 0.10, 1.2);
	float road_edge = 1.0 - smoothstep(1.27 - filter, 1.59 + filter, near_track);
	float wheel_track = 1.0 - smoothstep(0.26 - filter * 0.40, 0.40 + filter, abs(near_track - 0.76));
	return runs * road_edge * (0.61 + 0.39 * wheel_track);
}

void fragment() {
	vec3 grass = texture(meadow_map, UV * vec2(1.57, 1.25)).rgb;
	vec3 woods = texture(woodland_map, UV * 0.095).rgb;
	vec2 folds = mat2(vec2(0.87, 0.50), vec2(-0.50, 0.87)) * UV;
	vec3 alternating = texture(woodland_map, folds * 0.031 + vec2(0.73, 0.19)).rgb;
	float shoots = dot(grass, vec3(0.22, 0.66, 0.12));
	float cover = dot(woods, vec3(0.20, 0.67, 0.13));
	float spread = dot(alternating, vec3(0.23, 0.65, 0.12));
	float treeline = smoothstep(0.18, 0.78, COLOR.r + (spread - 0.35) * 0.79);
	float clearing = smoothstep(0.19, 0.51, spread + cover * 0.24);
	vec3 meadow = grass_color.rgb * (0.62 + shoots * 0.69 + clearing * 0.25);
	meadow = mix(meadow, meadow * vec3(1.12, 0.97, 0.73), clearing * 0.52);
	vec3 woodland = forest_color.rgb * (0.49 + cover * 1.44 + spread * 0.31);
	woodland = mix(woodland, woods * vec3(0.89, 0.96, 0.92), 0.34 + spread * 0.21);
	vec3 bank = exposed_soil.rgb * (0.62 + cover * 0.62 + shoots * 0.34);
	// At driving distance the grass blades are sub-pixel. Fine stands of scrub
	// still break up the grassy slopes and the verges of the unpaved road.
	float scrub = smoothstep(0.15, 0.42, cover + spread * 0.28);
	meadow = mix(meadow, woods * vec3(0.82, 0.87, 0.79), 0.19 + 0.27 * scrub);
	vec3 ground = mix(meadow, woodland, treeline);
	ground = mix(ground, bank, COLOR.b * (0.35 + clearing * 0.34));
	float headland = (UV.y - 278.0) / 24.0;
	float shore = -23.0 - 0.39 * (UV.y - coast_start) - 27.0 * exp(-headland * headland);
	float coast = smoothstep(210.0, 232.0, UV.y);
	float beach = (1.0 - smoothstep(0.62, 2.1, altitude - sea_level + (spread - 0.5) * 0.75)) * coast;
	vec3 sand = mix(vec3(0.39, 0.32, 0.22), vec3(0.62, 0.53, 0.37), shoots);
	ground = mix(ground, sand, beach);
	float coast_lane = shore + 13.4 + 1.3 * sin(UV.y * 0.13);
	float path = unpaved_track(UV.x, UV.y, coast_lane, vec2(227.0, 332.0));
	float nursery_lane = 20.5 + 4.65 * sin((UV.y + 54.0) * 0.13);
	path = max(path, unpaved_track(UV.x, UV.y, nursery_lane, vec2(-74.0, -33.0)));
	vec3 gravel = mix(vec3(0.177, 0.140, 0.094), vec3(0.318, 0.262, 0.186), shoots);
	ground = mix(ground, gravel, path * (0.53 + 0.19 * clearing));
	vec3 cold_shade = vec3(0.79, 0.87, 0.98);
	ALBEDO = ground * mix(cold_shade, vec3(1.0), COLOR.g) * COLOR.g;
}
