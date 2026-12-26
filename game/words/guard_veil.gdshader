// The shield of "taku" (guard.gd): a part of a sphere round whoever holds the word. One does not see it until a blow strikes it: there it lights up, a ring runs out over it, and glowing cracks follow and fade.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "../ritual/look.gdshaderinc"
uniform sampler2D word_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D veil_map : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float radius = 1.3; // metres, as in guard.gd
instance uniform vec4 hit_a = vec4(0.0, 0.0, 1.0, 99.0); // where it was struck, seen from the middle; seconds since then
instance uniform vec4 hit_b = vec4(0.0, 0.0, 1.0, 99.0);
instance uniform vec4 hit_c = vec4(0.0, 0.0, 1.0, 99.0);
instance uniform float strength = 1.0;
varying vec3 way;

void vertex() {
	way = mat3(MODEL_MATRIX) * VERTEX;
}

// -> x: ring, y: glow round the place, z: how far the cracks have come
vec3 struck(vec3 n, vec4 hit, float wild) {
	float t = hit.w;
	if (t < 0.0 || t > 1.2) {
		return vec3(0.0);
	}
	float d = acos(clamp(dot(n, hit.xyz), -1.0, 1.0)) * radius + (wild - 0.5) * 0.10;
	float front = 0.10 + 1.25 * (1.0 - exp(-t / 0.17));
	float ring = exp(-sq((d - front) / (0.035 + 0.10 * t))) * exp(-t / 0.30);
	float spot = exp(-sq(d / (0.20 + 0.6 * t))) * exp(-t / 0.20);
	float inside = smoothstep(front + 0.03, front - 0.25, d) * exp(-sq(d / 0.85)) * exp(-t / 0.50) * smoothstep(1.2, 0.8, t);
	return vec3(ring, spot, inside);
}

void fragment() {
	vec3 n = normalize(way);
	vec2 at = vec2(atan(n.x, n.z), n.y) * radius;
	vec4 wide = texture(veil_map, at * 0.42), fine = texture(veil_map, at * 1.1 + 0.37);
	vec3 s = struck(n, hit_a, wide.r) + struck(n, hit_b, wide.r) + struck(n, hit_c, wide.r);
	// two sets of thin lines that cross: the web of a pane that has been struck
	float px = fwidth(wide.g) + 0.004;
	float web = smoothstep(0.034 + px, 0.0, abs(wide.g - 0.45)) + 0.7 * smoothstep(0.040 + fwidth(fine.r), 0.0, abs(fine.r - 0.5));
	float border = smoothstep(0.0, 0.18, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y)));
	float skin = s.z * (0.55 + 0.7 * fine.g);
	vec3 light = light_color(0.25 + 0.6 * s.y) * (s.x * 1.25 + s.z * web * 1.5) + light_color(0.9) * s.y * 0.75 + glow_color * skin * 0.75;
	float k = border * strength;
	ALBEDO = light * k;
	ALPHA = clamp((0.70 * s.x + 0.62 * skin + 0.8 * s.z * web + 0.45 * s.y) * k, 0.0, 0.85); // it darkens what lies behind, so that one sees it by day
}
