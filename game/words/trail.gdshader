// The way a word has taken into the sky: a thin line of light that breaks up into sparks and drifts off with the wind.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, skip_vertex_transform;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
uniform vec3 from;
uniform vec3 to;
uniform float age = 0.0; // seconds since the throw
uniform float long = 0.95; // seconds of the flight, the same curve as _climb() in cast.gd
varying float side;
varying float left;
varying float along;

vec3 way(float v) {
	vec3 p = mix(from, to, pow(v, 2.3));
	float since = max(age - v * long, 0.0);
	return p + (vec3(wind.x, 0.0, wind.y) * 1.8 + vec3(sin(v * 41.0), sin(v * 57.0 + 1.0), cos(v * 47.0)) * 0.5) * since * smoothstep(0.0, 0.3, v);
}

void vertex() { // x: side, y: 0 at the hand, 1 in the clouds
	float head = min(age / long, 1.0), v = VERTEX.y * head;
	vec3 p = way(v), go = way(min(v + 0.01, 1.0)) - way(max(v - 0.01, 0.0)), eye = CAMERA_POSITION_WORLD;
	float px = 2.0 * distance(p, eye) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	side = VERTEX.x;
	along = v;
	left = exp(-max(age - v * long, 0.0) / 0.42) * smoothstep(0.02, 0.12, v);
	p += normalize(cross(go, p - eye) + vec3(1e-5)) * side * max(0.05, 1.3 * px) * 5.0;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	float r = abs(side) * 5.0, broken = textureLod(noise, vec2(along * 9.0, age * 0.15), 0.0).g;
	float there = left * smoothstep(0.75 - left, 1.0 - left, broken + 0.25);
	ALBEDO = (light_color(left) * exp(-r * r) * 1.6 + glow_color * exp(-r * 0.9) * 0.28 * (1.0 - smoothstep(3.5, 5.0, r))) * there;
}
