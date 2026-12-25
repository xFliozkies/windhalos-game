// A soft round light in the air, always turned to the eye.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "look.gdshaderinc"
uniform float strength = 0.0;
uniform float radius = 0.3; // metres
uniform float core = 0.12; // size of the bright middle, as a part of it
uniform float star = 1.0; // and how bright that is
uniform float before = 0.0; // metres nearer to the eye than its place, so that a thing does not hide its own light
varying vec2 at;

void vertex() {
	at = VERTEX.xy;
	vec3 p = (VIEW_MATRIX * vec4(NODE_POSITION_WORLD, 1.0)).xyz;
	p -= normalize(p) * before;
	VERTEX = p + vec3(at * radius, 0.0);
	Z_CLIP_SCALE = near_hands(length(p));
}

void fragment() {
	float d = length(at);
	float k = max(1.0 - d, 0.0);
	float wide = k * k * (3.0 - 2.0 * k) * exp(-3.2 * d);
	float middle = exp(-sq(d / core));
	ALBEDO = glow_color * wide * 0.55 * strength + pale * middle * k * star;
}
