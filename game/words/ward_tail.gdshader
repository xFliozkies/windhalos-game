// The way of a splinter that brings a blow back (ward.gd, answers()): a line of light along its curve.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, skip_vertex_transform;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
uniform vec3 from;
uniform vec3 top;
uniform vec3 to;
uniform float head = 0.0;
uniform float left = 1.0;
varying float side;
varying float here;

vec3 way(float u) {
	float w = 1.0 - u;
	return from * w * w * w + top * 3.0 * w * u + to * u * u * u; // both middle points are the same
}

void vertex() {
	float u = max(head - VERTEX.y * 0.55, 0.0);
	vec3 p = way(u), go = way(u + 0.01) - way(max(u - 0.01, 0.0)), eye = CAMERA_POSITION_WORLD;
	float px = 2.0 * distance(p, eye) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	side = VERTEX.x;
	here = sq(1.0 - VERTEX.y) * left;
	p += normalize(cross(go, p - eye) + vec3(1e-5)) * side * max(0.035 * (1.0 - 0.6 * VERTEX.y), 1.0 * px) * 5.0;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	float r = abs(side) * 5.0;
	ALBEDO = (light_color(0.25 + 0.75 * here) * exp(-r * r) * 1.7 + glow_color * exp(-r * 0.9) * 0.30 * (1.0 - smoothstep(3.5, 5.0, r))) * here;
}
