// What a word leaves where it strikes. A box round the place; for every point of the picture inside it the depth tells what is there, earth, blade or rock, and the word lies on that.
// So it follows every slope and stone, and needs no triangle of its own.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
uniform sampler2D word_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
instance uniform float kind = 0.0; // 0: the word in the ground, 1: the mark that shows how far it will fly, 2: lightning is about to strike here (age: 0 to 1), 3: only the cracks, where it has struck
instance uniform float age = 0.0;
instance uniform float strength = 1.0;
instance uniform float size = 1.0;
instance uniform float luck = 0.0;
instance uniform float shrunk = 1.0; // the box itself is smaller, and everything in it
varying mat4 into;

void vertex() {
	into = inverse(MODEL_MATRIX);
}

float word_at(vec2 q, float px) { // units of the drawing, inside above 0
	vec2 uv = q / vec2(140.0, 240.0) + 0.5;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0))))
		return -16.0;
	return (textureLod(word_map, uv, max(log2(px * 2.0), 0.0)).r * 255.0 - 128.0) / 127.0 * 16.0;
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_map, SCREEN_UV).r, 1.0);
	vec3 there = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz;
	vec3 p = (into * vec4(there, 1.0)).xyz;
	float inside = 1.0 - smoothstep(1.3, 1.9, abs(p.y));
	float r = length(p.xz);
	if (inside <= 0.0 || r > 4.4)
		discard;
	float far = length(v.xyz / v.w);
	inside *= 1.0 - smoothstep(0.35, 0.75, p.y); // it lies on the ground and the grass, not on the coat of whoever stands there
	inside *= smoothstep(0.7, 1.3, far); // not on the own sleeves: they are drawn nearer than they are
	float dot_ = 2.0 * far / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * shrunk); // metres of a pixel
	vec4 haze = air(there, CAMERA_POSITION_WORLD);
	vec3 light = vec3(0.0);
	float dark = 0.0;
	if (kind > 0.5 && kind < 1.5) { // a thin ring, open at three places, that turns slowly
		float w = max(0.022, 0.9 * dot_), line = exp(-sq((r - 0.62) / w));
		float a = atan(p.z, p.x) + age * 0.7;
		line *= smoothstep(-0.80, -0.55, cos(a * 3.0));
		float middle = exp(-sq(r / max(0.045, 1.2 * dot_)));
		light = (gold * (line + middle) + glow_color * 0.22 * exp(-sq((r - 0.62) / 0.16))) * 1.1;
	} else if (kind > 1.5 && kind < 2.5) { // the ground begins to glow in a ragged ring that closes: whoever sees it has half a second to get away
		float wild = textureLod(noise, p.xz / 2.3 + luck * 0.37, 1.0).r - 0.5, fine = textureLod(noise, p.xz / 0.7 + luck * 0.21, 1.0).g - 0.5;
		float wide = mix(3.4, 0.25, age * age), line = r + wild * 1.3 + fine * 0.35 - wide, w = max(0.13 + 0.10 * age, 1.6 * dot_);
		light = light_color(0.25 + 0.5 * age) * exp(-sq(line / w)) * (0.9 + 1.9 * age) + glow_color * (0.85 * exp(-abs(line) / 0.45) + 1.6 * age * age * exp(-r / 0.8)) * smoothstep(4.4, 3.2, r);
		light *= smoothstep(0.0, 0.15, age);
	} else if (kind > 3.5) { // "taki" waits in the ground (later.gd): at first it still burns, then it only breathes
		float unit = 2.3 * size / 240.0, px = max(dot_ / unit, 0.4), d = word_at(p.xz / unit, px);
		float body = smoothstep(-px, px, d), halo = exp(min(d, 0.0) * 0.30) * step(-15.9, d);
		float heat = exp(-age / 0.7), breath = 0.5 - 0.5 * cos(age * 1.7), hush = (0.42 + 0.75 * breath * breath) * smoothstep(0.0, 1.5, age);
		float wild = textureLod(noise, p.xz / 1.7 + luck * 0.37, 1.0).r - 0.5, fine = textureLod(noise, p.xz / 0.5 + luck * 0.21, 1.0).g - 0.5, line = 0.0;
		for (int i = 0; i < 6; i++) { // hairlines, no wider than a finger
			float k = float(i), h = fract(sin(k * 12.99 + luck * 4.1) * 437.5), a = (k + 0.7 * h) / 6.0 * TAU, most = mix(0.8, 1.7, h) * smoothstep(0.0, 1.2, age);
			vec2 to = vec2(cos(a), sin(a));
			float along = dot(p.xz, to), across = dot(p.xz, vec2(-to.y, to.x)) + (wild * 0.8 + fine * 0.2) * smoothstep(0.1, 0.9, along);
			float w = max(0.011, 0.6 * dot_);
			line = max(line, exp(-sq(across / w)) * step(0.0, along) * smoothstep(most, most * 0.5, along) * min(1.0, 0.011 / (0.6 * dot_) + 0.35));
		}
		light = light_color(0.20 + 0.8 * heat) * body * (heat * 1.4 + hush * 0.8) + glow_color * halo * (0.5 * heat + 0.12 * hush) + light_color(0.15 + 0.5 * heat) * line * (heat + hush);
		dark = max(max(0.86 * body, 0.70 * line), 0.38 * halo);
	} else {
		float unit = 2.3 * size / 240.0; // metres of one unit of the drawing
		// "break": a moment after the blow the word itself breaks in two along a slanting crack, and the halves slide apart
		float split = p.z * 0.92 + p.x * 0.40 + 0.05 * sin(p.x * 17.0 + luck), side = split > 0.0 ? 1.0 : -1.0;
		float apart = 0.075 * size * smoothstep(0.05, 0.16, age);
		vec2 q = p.xz - side * apart * vec2(0.55, 0.85);
		float gap = smoothstep(apart * 0.75, apart * 0.95 + dot_, abs(split));
		float px = max(dot_ / unit, 0.4), d = kind > 2.5 ? -16.0 : word_at(q / unit, px);
		float body = smoothstep(-px, px, d) * mix(1.0, gap, step(0.05, age));
		float halo = exp(min(d, 0.0) * 0.30) * step(-15.9, d);
		// cracks run out from it, each with its own way, length and width
		float crack = 0.0, glowing = 0.0, runs = smoothstep(0.0, 0.14, age);
		float wild = textureLod(noise, p.xz / 3.1 + luck * 0.37, 1.0).r - 0.5, fine = textureLod(noise, p.xz / 0.8 + luck * 0.21, 1.0).g - 0.5;
		for (int i = 0; i < 9; i++) {
			float k = float(i), h = fract(sin(k * 12.99 + luck * 4.1) * 437.5), g = fract(sin(k * 78.23 + luck * 2.7) * 237.1);
			float a = (k + 0.75 * h) / 9.0 * TAU, most = size * mix(1.5, 4.2, g * g) * runs;
			vec2 to = vec2(cos(a), sin(a));
			float along = dot(p.xz, to), across = dot(p.xz, vec2(-to.y, to.x)) + (wild * 1.1 + fine * 0.22) * smoothstep(0.1, 1.4, along);
			float w = 0.050 * size * (0.6 + 0.8 * h) * max(1.0 - along / max(most, 0.01), 0.0) * smoothstep(0.05, 0.45, along);
			float in_ = step(0.0, along) * step(along, most);
			crack = max(crack, (1.0 - smoothstep(w, w + max(dot_, 0.006), abs(across))) * in_ * min(1.0, w / (0.6 * dot_)));
			glowing = max(glowing, exp(-max(abs(across) - w, 0.0) / 0.05) * in_ * smoothstep(0.0, 0.02, w));
		}
		float heat = exp(-age / 1.1), embers = 0.16 * exp(-age / 3.0) * (0.75 + 0.5 * textureLod(noise, p.xz / 1.3 + vec2(0.0, age * 0.06), 0.0).b);
		float hot = heat + embers;
		light = light_color(0.25 + 0.75 * heat) * body * hot * 1.5 + glow_color * halo * 0.42 * heat;
		light += light_color(0.15 + 0.6 * heat) * crack * (1.3 * heat + 0.7 * embers) + glow_color * glowing * 0.30 * heat;
		light += glow_color * 0.9 * exp(-r * 1.1 / size) * exp(-age / 0.12);
		float soot = 0.45 * (1.0 - smoothstep(0.6, 1.9, r / size + wild * 0.7));
		dark = max(max(0.86 * body, 0.90 * crack), soot) * smoothstep(0.0, 0.08, age);
	}
	float k = inside * strength * (1.0 - haze.a);
	ALBEDO = light * k + vec3(0.030, 0.020, 0.018) * day_tint.rgb * dark * k;
	ALPHA = dark * k;
}
