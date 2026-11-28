shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, blend_mix;

#include "../hatch_reflections.gdshaderinc"

uniform float daylight = 1.0;
uniform mat4 instrument_mount;
varying vec3 pane;
varying vec3 incident;
varying vec3 pane_normal;
varying vec3 site;
varying vec3 world_ray;

void vertex() {
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	pane = (instrument_mount * vec4(VERTEX, 1.0)).xyz;
	incident = mat3(instrument_mount) * (VERTEX - eye);
	pane_normal = mat3(instrument_mount) * NORMAL;
	site = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_ray = mat3(MODEL_MATRIX) * reflect(normalize(VERTEX - eye), NORMAL);
}

void fragment() {
	// The bowed cover reflects the rear glass and the driver's side window.
	// Work in the cabin frame so neither reflection follows the screen.
	vec3 ray = reflect(normalize(incident), normalize(pane_normal));
	float t = (1.772 - pane.z - 2.105 * (pane.y - 0.470)) / max(0.02, ray.z + 2.105 * ray.y);
	vec3 back = pane + t * ray;
	float clearance = min(0.55 - abs(back.x), min(back.y - 0.54, 0.85 - back.y));
	float rear = smoothstep(-0.07, 0.07, clearance) * step(0.0, t);
	float side = sign(ray.x);
	t = (0.71 - side * pane.x) / max(0.02, abs(ray.x));
	vec3 window = pane + t * ray;
	clearance = min(min(window.y - 0.46, 0.85 - window.y), min(window.z + 0.28, 0.47 - window.z));
	float side_light = smoothstep(-0.09, 0.09, clearance);
	float edge = smoothstep(0.93, 1.0, max(abs(UV.x * 2.0 - 1.0), abs(UV.y * 2.0 - 1.0)));
	// Keep the reflected scenery broad enough to separate it from the printed
	// graduations. Enclosed areas reflect only the dark roof lining.
	float aperture = max(rear, side_light);
	float cos_eye = max(dot(-normalize(incident), normalize(pane_normal)), 0.0);
	float fresnel = 0.042 + 0.958 * pow(1.0 - cos_eye, 5.0);
	vec3 outside = uses_street_sky ? street_reflected_light(normalize(world_ray), site, 3.6) : vec3(0.61, 0.67, 0.70);
	ALBEDO = mix(vec3(0.08, 0.085, 0.083), outside, aperture);
	ALPHA = daylight * clamp(fresnel * (1.0 + aperture * 1.85) + edge * 0.036, 0.02, 0.38);
}
