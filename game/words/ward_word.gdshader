// A word that keeps watch round the player ("rag mulu", ward.gd): written in fire. Its strokes glow, flames lick upward out of them, and behind it the air is scorched, so that one can read it against a bright sky.
// Its picture tells how far each point lies inside a stroke (kirren/build.py, spoken()).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "../ritual/look.gdshaderinc"
uniform sampler2D word_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D veil_map : hint_default_black, filter_linear_mipmap, repeat_enable;
instance uniform float strength = 1.0;
instance uniform float written = 1.0; // 0 to 1, from the top down
instance uniform float broken = 0.0; // 0 to 1: it breaks in two, and the halves slide apart
instance uniform float moment = 0.0; // seconds
instance uniform float flare = 0.0; // the beat of the heart, a blow: it burns up
instance uniform float melts = 0.0; // 0 to 1: the strokes come apart and are nothing but fire ("gar", fire.gd)
instance uniform float ghost = 0.0; // 1: only the light it leaves behind it on its way

void vertex() {
	Z_CLIP_SCALE = near_hands(length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz));
}

float inside(vec2 at) { // units of the drawing, inside a stroke above 0
	return (texture(word_map, at / vec2(140.0, 240.0) + 0.5).r * 255.0 - 128.0) / 127.0 * 16.0;
}

void fragment() {
	vec2 at = (UV - 0.5) * vec2(140.0, 240.0);
	float split = at.y * 0.92 + at.x * 0.40 + 3.0 * sin(at.x * 0.11), side = split > 0.0 ? 1.0 : -1.0;
	at -= side * broken * vec2(15.0, 9.0);
	float whole = broken > 0.0 ? smoothstep(8.0 * broken, 8.0 * broken + 1.5, abs(split)) : 1.0;
	vec2 wild = texture(veil_map, UV * vec2(0.55, 0.95) + vec2(moment * 0.05, moment * 0.62)).rg;
	vec2 fine = texture(veil_map, UV * vec2(1.3, 2.1) + vec2(-moment * 0.07, moment * 1.15)).rg;
	float d = inside(at), px = max(fwidth(d), 0.05);
	float pen = written * 1.25 - (UV.y + 0.10 * (wild.r - 0.5));
	float there = smoothstep(0.0, 0.05, pen) * whole;
	float fresh = exp(-max(pen, 0.0) * 7.0) * there * (1.0 - smoothstep(0.98, 1.0, written));
	vec2 rim = 1.0 - abs(UV * 2.0 - 1.0);
	float border = smoothstep(0.0, 0.22, min(rim.x, rim.y));
	// the flames: what burns here has its foot in a stroke further down
	float rise = 9.0 + 16.0 * fine.g + 10.0 * flare + 30.0 * melts;
	float foot = max(inside(at + vec2((wild.r - 0.5) * 17.0, rise * 0.45)), inside(at + vec2((fine.r - 0.5) * 22.0, rise)) - 2.0);
	float flame = smoothstep(-2.5, 3.5, foot) * smoothstep(0.30, 0.75, wild.g + 0.35 * fine.r + 0.25 * flare + 0.35 * melts) * border;
	float eaten = melts * 1.4 - (0.5 * wild.g + 0.5 * fine.r) - 0.1;
	float body = smoothstep(-px, px, d) * (melts > 0.0 ? 1.0 - smoothstep(-0.03, 0.06, eaten) : 1.0);
	float edge = exp(-sq((d - 0.7) / (1.2 + px)));
	float halo = exp(min(d, 0.0) * 0.26) * border;
	float deep_ = smoothstep(0.5, 7.0, d); // the middle of a stroke is white hot, its edges are red
	float hot = body * (0.20 + 0.42 * deep_ + 0.30 * (wild.g - 0.4) + 0.30 * flare) + fresh * 0.9 * body;
	if (melts > 0.0)
		hot += 0.7 * exp(-sq(eaten / 0.08)) * smoothstep(-px, px, d);
	vec3 light = light_color(hot) * (0.30 * body + hot * 1.15) + light_color(0.10 + 0.35 * flame) * flame * (1.0 - body) * 1.25 + glow_color * halo * (0.34 + 0.55 * flare + 0.5 * fresh);
	float soot = max(exp(min(d, 0.0) * 0.15) * border * 0.74, body * 0.92);
	light = mix(light, light_color(0.12) * (0.75 * body + 0.4 * halo), ghost);
	float k = there * strength;
	ALBEDO = light * k;
	ALPHA = clamp(soot * k * (1.0 - ghost), 0.0, 0.92);
}
