// The round of the splinters of "rag mulu" (ward.gd): a thin line of light behind each of them, and a whole circle, barely there, that says how far it reaches round the body.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, skip_vertex_transform;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
instance uniform float round_ = 0.0; // seconds
instance uniform float wide = 2.3;
instance uniform float much = 0.0;
instance uniform float alive = 511.0; // one bit for each splinter that is still there
varying float side;
varying float left;

vec3 lies(float a) { // the same as wheels() and high() in ward.gd
	return vec3(cos(a) * wide * much, 0.92 + 0.13 * sin(a * 2.0 + round_ * 0.6), sin(a) * wide * much);
}

void vertex() {
	bool whole = VERTEX.z < -0.5;
	float a = whole ? VERTEX.y * TAU : TAU * VERTEX.z / 9.0 + round_ * 1.15 - 0.06 - VERTEX.y * 0.60;
	vec3 p = MODEL_MATRIX[3].xyz + lies(a), go = lies(a + 0.02) - lies(a - 0.02), eye = CAMERA_POSITION_WORLD;
	float px = 2.0 * distance(p, eye) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	side = VERTEX.x;
	float there = whole ? 1.0 : step(0.5, mod(floor(alive / exp2(floor(VERTEX.z + 0.5))), 2.0));
	left = whole ? 0.10 : there * sq(1.0 - VERTEX.y) * smoothstep(0.0, 0.16, VERTEX.y) * 0.95;
	left *= much * smoothstep(0.5, 1.3, distance(p, eye));
	float thick = whole ? 0.006 : 0.017 * (1.0 - 0.7 * VERTEX.y);
	left *= min(1.0, thick / (0.8 * px) + 0.25);
	p += normalize(cross(go, p - eye) + vec3(1e-5)) * side * max(thick, 0.8 * px) * 5.0;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	float r = abs(side) * 5.0;
	ALBEDO = (light_color(0.35 + 0.5 * left) * exp(-r * r) * 1.3 + glow_color * exp(-r * 0.9) * 0.22 * (1.0 - smoothstep(3.5, 5.0, r))) * left;
}
