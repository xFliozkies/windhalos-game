// The void on the screen (space.gd). It breaks open in the middle of the picture and grows until it is everywhere; then a second, small wound in it, above on the left, looks back at the land and at oneself.
// All places in half heights of the picture, from its middle, up and to the right.
shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;
#include "wound.gdshaderinc"
uniform sampler2D void_map : filter_linear, repeat_disable;
uniform sampler2D veil_map : filter_linear_mipmap, repeat_enable;
uniform float wide = 1.7778; // how much wider than high the picture is
uniform float grown = 0.0; // 0 shut, 1 everywhere
uniform float hole = 0.0; // the wound that looks back
uniform vec4 hole_at = vec4(-1.1, 0.4, 0.5, 0.5); // its middle, half as wide, half as high
uniform float moment = 0.0;
uniform float flash = 0.0;

void fragment() {
	vec2 m = (UV * 2.0 - 1.0) * vec2(wide, -1.0);
	float in_ = 0.0;
	vec3 light_ = vec3(0.0);
	if (grown >= 1.0) {
		in_ = 1.0;
	} else if (grown > 0.0) {
		float k = 0.10 * pow(42.0, max(grown - 0.12, 0.0) / 0.88); // it comes nearer with every moment faster, as if one flew into it
		Wound w = wound(m / k, vec2(0.98, 0.56), smoothstep(0.0, 0.35, grown), 11.0, 1.0, 0.011, veil_map, moment);
		in_ = w.inside;
		light_ = vec3(0.93, 0.97, 1.0) * w.white * 2.4 + vec3(0.30, 0.55, 1.0) * w.blue * 0.9 + vec3(0.42, 0.66, 1.0) * w.halo * (0.25 + 1.3 * flash);
	}
	if (hole > 0.0) {
		Wound w = wound(m - hole_at.xy, hole_at.zw, hole, 27.0, 0.45, 0.0055, veil_map, moment);
		light_ += vec3(0.93, 0.97, 1.0) * w.white * 2.2 + vec3(0.30, 0.55, 1.0) * w.blue * mix(0.80, 0.45, w.inside) + vec3(0.30, 0.50, 0.95) * w.halo * (0.10 + 0.5 * flash);
		in_ *= 1.0 - w.inside;
	}
	COLOR = vec4(textureLod(void_map, SCREEN_UV, 0.0).rgb * in_ + light_, in_);
}
