shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;
uniform bool transparent_surface = false;
varying float depth;

void vertex() {
	// The shared mesh still contains the glass. Collapse its triangles
	// before rasterization so large windows consume no fill rate.
	if (transparent_surface) {
		VERTEX = vec3(0.0);
	}
	depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z / 6.0;
}

void fragment() {
	float d = clamp(depth, 0.0, 1.0) * 255.0;
	ALBEDO = vec3(floor(d) / 255.0, fract(d), 0.0);
}
