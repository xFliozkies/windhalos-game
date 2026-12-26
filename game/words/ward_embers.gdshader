// "rag mulu" (ward.gd): embers. kind 0: from all round they are sucked into the hands, 1: they burst out of them, 2: they rise out of the ground round the body. One mesh, moved by age alone.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, skip_vertex_transform;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
instance uniform float age = 0.0;
instance uniform float kind = 0.0;
instance uniform float much = 0.0;
varying vec2 at;
varying float left;

vec3 way(float t, vec4 luck) { // luck: four throws of the dice
	float a = luck.r * TAU, up = luck.g;
	if (kind < 0.5) { // each comes again and again, in a bent way, faster and faster
		float u = fract(t * (0.55 + 0.5 * luck.b) + luck.a), far = (1.0 - u * u) * (1.6 + 5.0 * luck.b);
		a += u * u * 1.8;
		return vec3(cos(a) * far, (up * 1.9 - 0.95) * far * 0.55, sin(a) * far);
	}
	if (kind < 1.5) {
		float far = (2.5 + 11.0 * luck.b) * (1.0 - exp(-t * 3.2));
		return vec3(cos(a) * far, (up * 1.3 - 0.25) * far * 0.7 - 2.2 * t * t, sin(a) * far);
	}
	float u = fract(t * (0.22 + 0.25 * luck.b) + luck.a), far = 0.6 + 3.2 * sqrt(luck.g);
	a += u * (0.6 + luck.b);
	return vec3(cos(a) * far, -1.1 + u * 2.7, sin(a) * far) + vec3(wind.x, 0.0, wind.y) * u * 0.6;
}

void vertex() {
	float step_ = kind > 1.5 ? 0.03 : 0.035;
	vec3 from = MODEL_MATRIX[3].xyz, eye = CAMERA_POSITION_WORLD, head = way(age, COLOR), end = way(max(age - step_, 0.0), COLOR);
	float u = kind < 0.5 ? fract(age * (0.55 + 0.5 * COLOR.b) + COLOR.a) : (kind < 1.5 ? clamp(age / (0.5 + 1.1 * COLOR.a), 0.0, 1.0) : fract(age * (0.22 + 0.25 * COLOR.b) + COLOR.a));
	left = much * (kind < 0.5 ? smoothstep(0.0, 0.25, u) * smoothstep(1.0, 0.93, u) : (kind < 1.5 ? sq(1.0 - u) : smoothstep(0.0, 0.1, u) * sq(1.0 - u)));
	if (distance(head, end) > 1.5 && kind < 0.5) // it begins again
		left = 0.0;
	at = VERTEX.xy;
	vec3 p = from + mix(end, head, at.y * 0.5 + 0.5), go = head - end + vec3(0.0, 1e-4, 0.0);
	float px = 2.0 * distance(p, eye) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), thick = 0.0016 + 0.0034 * COLOR.a * COLOR.a;
	left *= min(1.0, thick / (0.8 * px) + 0.15) * smoothstep(0.35, 0.9, distance(p, eye));
	p += normalize(cross(go, p - eye) + vec3(1e-6)) * at.x * max(thick, 0.8 * px) * 3.0;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	float u = at.y * 0.5 + 0.5, taper = u * u * smoothstep(1.0, 0.86, u); // a head, and a tail that thins out
	float r = abs(at.x) * 3.0 / mix(0.35, 1.0, u);
	ALBEDO = (light_color(0.10 + 0.55 * left * u) * exp(-r * r) * 1.3 + glow_color * exp(-r * 1.2) * 0.25 * smoothstep(3.0, 1.8, abs(at.x) * 3.0)) * left * taper;
}
