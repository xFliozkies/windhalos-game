// The ground under the fire of "gar" (fire.gd). A box over the whole line; the depth tells where earth and grass are, and glow and soot are drawn onto them.
// First only a thin line that shows where it will run. Then the seam burns, the soot eats outward from it with a glowing edge, and at last the land comes back.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
#include "fire_line.gdshaderinc"
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform float told = 0.0; // the line that shows where it will burn
const float HEALS = 15.0; // seconds after the fire until the land is as it was

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_map, SCREEN_UV).r, 1.0);
	vec3 seen = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	float best = 1e9, u = 0.0, across = 0.0, low_ = 0.0;
	for (int i = 0; i < 19 && float(i) < ends; i++) {
		vec3 one = points[i], two = points[i + 1];
		vec2 ab = two.xz - one.xz, ap = seen.xz - one.xz;
		float free = dot(ap, ab) / max(dot(ab, ab), 1e-4), x = clamp(free, 0.0, min(ends - float(i), 1.0));
		vec2 off = ap - ab * x;
		float d = dot(off, off);
		if (d < best) {
			best = d;
			u = float(i) + (i == 0 && free < 0.0 || float(i) + 1.0 >= ends && free > x ? free : x); // beyond both ends it goes on counting
			across = (ab.x * ap.y - ab.y * ap.x) / max(length(ab), 1e-3);
			across = u == float(i) + free ? across : sqrt(d) * sign(across);
			low_ = mix(one.y, two.y, x);
		}
	}
	if (best > 9.0)
		discard;
	float far = length(v.xyz / v.w), dot_ = 2.0 * far / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float over = seen.y - low_;
	if (abs(over) > 2.5)
		discard;
	vec4 haze = air(seen, CAMERA_POSITION_WORLD);
	float wild = textureLod(noise, seen.xz / 2.9, 0.0).r - 0.5, fine = textureLod(noise, seen.xz / 0.62, 0.0).g - 0.5, tiny = textureLod(noise, seen.xz / 0.21, 0.0).b;
	float low = (1.0 - smoothstep(0.30, 0.60, over)) * smoothstep(0.7, 1.3, far); // not on whoever stands there, and not on the own sleeves
	float bend = across + (wild * 0.34 + fine * 0.10) * smoothstep(0.0, 1.2, u) * smoothstep(0.0, 1.2, ends - u);
	vec3 light = vec3(0.0);
	float dark = 0.0;
	if (told > 0.0) {
		float w = max(0.030, 1.2 * dot_), there = smoothstep(0.0, 0.8, u) * (1.0 - smoothstep(ends - 0.15, ends, u));
		float runs = 0.60 + 0.65 * exp(-sq((fract(u / 5.0 - TIME * 1.5) - 0.5) / 0.16)); // it wants to go
		float head = exp(-sq((u - ends) / max(0.05, 1.2 * dot_))) * (1.0 - smoothstep(0.35, 0.45, abs(across))); // here it will end
		light += (light_color(0.35) * exp(-sq(bend / w)) * 2.0 * runs + glow_color * 0.34 * exp(-abs(bend) / 0.20)) * there * told * low;
		light += (light_color(0.35) * head * 1.2) * told * low;
	}
	if (age > 0.0) {
		float x = clamp(u, 0.0, ends), since = age - x / FAST, burns = burning(x), gone = max(since - (dies_at(x) - x / FAST), 0.0);
		vec2 past = vec2(max(-u, u - ends), 0.0);
		float side = length(vec2(max(past.x, 0.0), bend)), open_ = smoothstep(0.0, 0.05, since);
		float wide = (0.30 + 0.45 * (1.0 - exp(-since / 0.9))) * (1.0 + 1.1 * wild + 0.7 * fine) * open_; // the soot eats outward
		float heals = smoothstep(0.0, 1.0, gone / HEALS * 1.5 - 0.5 * (0.5 + fine)), hot = max(burns, exp(-gone / 1.5) * step(0.001, gone));
		float inside = (1.0 - smoothstep(wide * 0.72, wide + 0.001, side)) * open_, rim = exp(-sq((side - wide) / max(0.035, dot_))) * open_;
		dark = 0.86 * inside * (1.0 - heals) * low;
		float w = 0.045 * (1.0 + 1.5 * fine), core = exp(-max(side - w, 0.0) / max(0.035, dot_));
		float beat = 0.80 + 0.20 * sin(TIME * 13.0 + u * 2.1) * sin(TIME * 7.3 - u);
		light += light_color(0.15 + 0.60 * core * hot) * core * hot * 1.7 * beat * low * open_;
		light += light_color(0.10) * rim * (0.55 * burns + 0.5 * exp(-gone / 2.5) * step(0.001, gone)) * smoothstep(0.35, 0.65, tiny + 0.25 * burns) * low;
		light += light_color(0.12) * inside * smoothstep(0.74, 0.86, tiny) * (0.35 * burns + 0.6 * exp(-gone / 3.0) * step(0.001, gone)) * (0.6 + 0.4 * sin(TIME * 3.0 + wild * 40.0)) * low;
		// the light of the fire on the land beside it, also on legs and stones
		float near = exp(-side / 1.0) * smoothstep(3.0, 1.8, side) * (1.0 - smoothstep(0.4, 2.0, over)) * smoothstep(0.6, 1.6, far);
		light += glow_color * near * (1.0 - 0.75 * dark) * (0.15 * (1.0 + 2.5 * (1.0 - clamp(day_tint.g, 0.0, 1.0))) * burns + 0.7 * exp(-max(since, 0.0) / 0.12) * open_) * beat;
	}
	float k = 1.0 - haze.a;
	ALBEDO = (light + vec3(0.030, 0.022, 0.018) * day_tint.rgb * dark) * k;
	ALPHA = dark * k;
}
