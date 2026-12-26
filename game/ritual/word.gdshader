// The word of Kirren that the hands push into the stone: light in the air. Its picture tells how far each point lies inside a stroke (kirren/build.py, spoken()).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "look.gdshaderinc"
uniform sampler2D word_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D veil_map : hint_default_black, filter_linear_mipmap, repeat_enable;
instance uniform float written = 1.0; // 0 to 1: so far it has been written, from the top down
instance uniform float strength = 1.0;
instance uniform float broken = 0.0; // 0 to 1: it breaks in two, and the halves slide apart (words/cast.gd)
instance uniform float moment = 0.0; // seconds, for the flicker

void vertex() {
	Z_CLIP_SCALE = near_hands(length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz));
}

void fragment() {
	vec2 at = (UV - 0.5) * vec2(140.0, 240.0);
	float split = at.y * 0.92 + at.x * 0.40 + 3.0 * sin(at.x * 0.11), side = split > 0.0 ? 1.0 : -1.0;
	at -= side * broken * vec2(15.0, 9.0);
	float whole = broken > 0.0 ? smoothstep(8.0 * broken, 8.0 * broken + 1.5, abs(split)) : 1.0;
	float d = (texture(word_map, at / vec2(140.0, 240.0) + 0.5).r * 255.0 - 128.0) / 127.0 * 16.0; // units of the drawing, inside above 0
	vec2 smoke = texture(veil_map, UV * vec2(0.5, 0.9) + vec2(0.0, moment * 0.35)).rg;
	float pen = written * 1.25 - (UV.y + 0.10 * (smoke.r - 0.5)); // how long ago the light passed here
	float there = smoothstep(0.0, 0.05, pen);
	float fresh = exp(-max(pen, 0.0) * 9.0) * there * (1.0 - smoothstep(0.98, 1.0, written));
	float px = max(fwidth(d), 0.05);
	float body = smoothstep(-px, px, d);
	float edge = exp(-sq((d - 0.6) / (1.1 + px)));
	vec2 rim = 1.0 - abs(UV * 2.0 - 1.0);
	float halo = exp(min(d, 0.0) * 0.32) * smoothstep(0.0, 0.25, min(rim.x, rim.y));
	float light = body * (0.42 + 0.45 * smoke.g) + edge * 0.55 + fresh * 1.2 * body;
	ALBEDO = (light_color(light) * light * 1.25 + glow_color * halo * (0.30 + 0.5 * fresh)) * there * strength * whole;
}
