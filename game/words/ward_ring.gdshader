// The ways of the nine words of "rag mulu" (ward.gd): behind each of them a torn line of light, on the way it has really come. way() and spread() are the same in ward.gd.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, skip_vertex_transform;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
uniform vec4 ways[9]; // where it begins, how fast it goes round, metres from the body, metres above the feet
uniform vec4 whims[9]; // how far it runs ahead and falls back, how much its distance and its height change, how often
instance uniform float round_ = 0.0; // seconds
instance uniform float opens = 0.0; // and since when they are out
instance uniform float much = 0.0;
instance uniform float alive = 511.0; // one bit for each word that is still there
global uniform sampler2D fine_height : filter_linear, repeat_disable;
global uniform sampler2D isle_height : filter_linear, repeat_disable;  // the same on the island, see LAND in shaders/place.gdshaderinc
global uniform vec4 fine_map;
varying float side;
varying float left;
varying float along;

vec3 way(int i, float s) {
	vec4 w = ways[i], q = whims[i];
	float a = w.x + w.y * s + q.x * sin(q.w * s + w.x * 3.0) + 0.35 * sin(q.w * 0.43 * s + w.x * 7.0);
	float r = w.z * (1.0 + q.y * sin(q.w * 0.7 * s + w.x * 5.0) + 0.10 * sin(q.w * 1.9 * s + w.x));
	float h = w.w + q.z * sin(a + w.x * 2.0) + 0.14 * sin(q.w * 1.3 * s + w.x * 4.0);
	return vec3(cos(a) * r, h, sin(a) * r);
}

float spread(float x) {
	return x <= 0.0 ? 0.0 : smoothstep(0.0, 0.20, x) * (1.0 + 0.9 * exp(-x / 0.30));
}

vec3 lies(int i, float back, vec3 foot) {
	vec3 p = way(i, round_ - back);
	p.xz *= spread(opens - back);
	p += foot;
	p.y = max(p.y, (isle_set.w > 0.5 ? textureLod(isle_height, (p.xz - fine_map.xy) * fine_map.zw, 0.0) : textureLod(fine_height, (p.xz - fine_map.xy) * fine_map.zw, 0.0)).r + 0.35);
	return p;
}

void vertex() {
	int i = int(VERTEX.z + 0.5);
	float back = VERTEX.y * 0.95;
	vec3 foot = MODEL_MATRIX[3].xyz, p = lies(i, back, foot), go = lies(i, back - 0.02, foot) - lies(i, back + 0.02, foot), eye = CAMERA_POSITION_WORLD;
	float px = 2.0 * distance(p, eye) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	side = VERTEX.x;
	along = VERTEX.y;
	left = step(0.5, mod(floor(alive / exp2(float(i))), 2.0)) * sq(1.0 - along) * smoothstep(0.02, 0.14, along) * much;
	left *= smoothstep(0.6, 1.5, distance(p, eye)) * step(back, opens);
	float thick = 0.085 * (1.0 - 0.75 * along);
	p += normalize(cross(go, p - eye) + vec3(1e-5)) * side * max(thick, 0.9 * px) * 2.4;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	float torn = textureLod(noise, vec2(along * 1.7 + round_ * 0.9, side * 0.22), 0.0).r;
	float r = abs(side + (torn - 0.5) * 0.9) * 2.4, wisps = smoothstep(0.25, 0.75, torn + 0.45 * (1.0 - along));
	ALBEDO = (light_color(0.15 + 0.5 * left) * exp(-r * r * 7.0) * 1.1 + glow_color * exp(-r * r * 1.6) * 0.38 * smoothstep(1.0, 0.7, abs(side))) * left * wisps;
}
