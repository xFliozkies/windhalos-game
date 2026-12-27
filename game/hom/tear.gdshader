// Space, torn open (tear.gd): one square that looks at the eye. Inside is the void, black and deep, with lights far away in it; its edge burns; round it the land bends toward the wound.
// Everything is worked out from the place on the square and the age. at: 1 is the end of the tear, up and to the side.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "../shaders/air.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D veil_map : hint_default_black, filter_linear_mipmap, repeat_enable;
instance uniform vec4 form = vec4(1.0, 1.0, 1.7, 0.0); // metres: half as wide, half as high; how far the square reaches beyond that; its own number
instance uniform float gape = 0.0; // 0 shut, 1 open
instance uniform float moment = 0.0;
instance uniform float flash = 0.0;
instance uniform float near = 0.0; // the void one looks into: never cut off by a wall
varying vec3 into;

#include "wound.gdshaderinc"

vec3 stars(vec2 p, float px) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 3; i++) { // three depths: the farther, the finer, and the less they move when the eye does
		float deep = 1.0 + float(i) * 1.5;
		vec2 q = (p + into.xy / max(-into.z, 0.2) * deep * 0.55) * (5.0 + 4.0 * float(i));
		vec2 cell = floor(q);
		float luck = hash(cell + float(i) * 17.0);
		vec2 to = q - cell - 0.2 - 0.6 * vec2(hash(cell + 3.1), hash(cell + 7.7));
		float size = max(0.018, px * (5.0 + 4.0 * float(i)) * 0.8);
		sum += step(0.80, luck) * exp(-dot(to, to) / sq(size)) * mix(vec3(0.6, 0.76, 1.0), vec3(1.0, 0.86, 0.66), hash(cell + 1.3)) * (0.35 + 1.4 * sq(hash(cell + 9.2)));
	}
	return sum;
}

void vertex() {
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	into = VERTEX * vec3(form.xy * form.z * 2.0, 1.0) - eye; // the way of the eye through this point, in the space of the tear
	VERTEX.xy *= form.xy * form.z * 2.0;
	if (near > 0.5)
		Z_CLIP_SCALE = 0.42; // behind the own hands (0.55, and they are nearer)
}

void fragment() {
	vec2 at = (UV * 2.0 - 1.0) * form.z * vec2(1.0, -1.0), m = at * form.xy; // m: metres
	float small = min(form.x, form.y), px = max(length(fwidth(m)) * 0.7, 1e-4);
	Wound w = wound(m, form.xy, gape, form.w, near, 0.0035 + 0.010 * small, veil_map, moment);
	float in_ = w.inside, there = smoothstep(0.0, 0.04, gape);

	// the void
	vec2 deep = m / 0.9 + into.xy / max(-into.z, 0.2) * 1.6;
	vec2 smoke = texture(veil_map, deep * 0.16 + vec2(moment * 0.006, form.w)).rg, more = texture(veil_map, deep * 0.37 - vec2(0.0, moment * 0.011)).rg;
	vec3 black = vec3(0.004, 0.005, 0.010) + vec3(0.030, 0.055, 0.125) * sq(smoke.r) * more.g * 1.8 + vec3(0.09, 0.04, 0.10) * sq(sq(smoke.g)) * more.r;
	black += stars(m / 0.9, px / 0.9) * (0.35 + 0.9 * smoke.r);
	black *= smoothstep(0.0, 0.16 * small + 0.02, -w.deep) * 0.75 + 0.25;

	float day = 0.35 + 0.65 * day_tint.g;
	vec3 light_ = (vec3(0.93, 0.97, 1.0) * w.white * 2.6 + vec3(0.30, 0.55, 1.0) * w.blue * 0.85) * day * (1.0 + 2.5 * flash);
	light_ += vec3(0.42, 0.66, 1.0) * w.halo * (0.16 + 1.6 * flash) * day;

	// the land round it is drawn toward the wound
	vec2 rim = 1.0 - abs(UV * 2.0 - 1.0);
	float soft = smoothstep(0.0, 0.45, min(rim.x, rim.y)), bend = w.halo * there * soft * (0.5 + 0.5 * gape + flash);
	vec2 way = form.x > form.y * 1.2 ? vec2(0.0, sign(m.y)) : vec2(sign(m.x), 0.0);
	vec2 off = way * vec2(1.0, -1.0) * bend * small * mix(0.35, 0.14, near) / max(length(VERTEX), 0.3);
	vec3 behind;
	behind.r = textureLod(screen, SCREEN_UV + off * 1.05, 0.0).r;
	behind.g = textureLod(screen, SCREEN_UV + off, 0.0).g;
	behind.b = textureLod(screen, SCREEN_UV + off * 0.95, 0.0).b;
	float land = textureLod(depth_map, SCREEN_UV + off, 0.0).r > 0.0 ? smoothstep(0.0, 0.25, bend) : 0.0; // the sky is drawn later than this picture was taken: there is nothing to bend
	ALPHA = max(in_, land * (1.0 - in_));
	ALBEDO = (black * in_ + behind * land * (1.0 - in_)) + light_ * mix(soft, 1.0, in_);
}
