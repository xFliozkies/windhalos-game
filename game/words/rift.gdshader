// The gap that "tak mor" tears into the land (rift.gd). A box over six metres of it; the depth tells where the ground is, and the gap is drawn into that.
// It looks deep: for every point the eye's way is followed down between the two walls. No hole is made, the land has one height at each place.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D broken : filter_linear_mipmap_anisotropic, repeat_enable; // stone: normal x y, tone, how open it lies
uniform vec3 pale_stone : source_color = vec3(0.6, 0.55, 0.48);
uniform vec3 dark_stone : source_color = vec3(0.3, 0.27, 0.24);
uniform vec4 line[64]; // one point every metre, on the ground; w: it is part of the way
uniform float ends = 60.0;
uniform float so_far = -1.0; // metres: so far it is torn
uniform float told = 0.0; // the hairline that shows where it will tear
uniform float age = 0.0; // seconds since the second thrust
uniform float closes = 0.0;
uniform float fades = 1.0;
instance uniform int from = 0;
const float DEEP = 3.4;

// metres along, metres across, height of the ground
vec3 on_line(vec3 p) {
	float best = 1e9;
	vec3 out_ = vec3(-9.0, 9.0, 0.0);
	for (int i = max(from - 2, 0); i < min(from + 8, int(ends)); i++) {
		vec3 a = line[i].xyz, b = line[i + 1].xyz;
		vec2 ab = b.xz - a.xz, ap = p.xz - a.xz;
		float free = dot(ap, ab) / dot(ab, ab), u = clamp(free, 0.0, 1.0);
		vec2 off = ap - ab * u;
		float d = dot(off, off);
		if (d < best) {
			best = d;
			out_ = vec3(float(i) + u, sqrt(d) * sign(ab.x * ap.y - ab.y * ap.x), mix(a.y, b.y, u));
		}
	}
	return out_;
}

float half_wide(float u) { // of the open gap
	float w = 0.42 + 0.26 * (texture(noise, vec2(u * 0.045, 0.31)).r - 0.5) * 2.0;
	w *= smoothstep(-0.1, 3.0, u) * (1.0 - 0.85 * smoothstep(ends * 0.55, ends, u)) * (1.0 - smoothstep(ends - 1.5, ends, u));
	return max(w, 0.0) * smoothstep(0.0, 4.5, so_far - u) * (1.0 - closes);
}

float ragged(float u, float side) { // the edge, broken in corners. Each side has its own
	float a = u * 1.7 + side * 31.0, k = floor(a), f = smoothstep(0.0, 1.0, a - k);
	float one = fract(sin(k * 12.99) * 437.5), two = fract(sin((k + 1.0) * 12.99) * 437.5);
	return (mix(one, two, f) - 0.5) * 0.30 + (textureLod(noise, vec2(u * 0.31, side * 0.37 + 0.2), 0.0).g - 0.5) * 0.14;
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_map, SCREEN_UV).r, 1.0);
	vec3 seen = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz, eye = CAMERA_POSITION_WORLD, dir = normalize(seen - eye);
	vec3 q = on_line(seen);
	float over = seen.y - q.z;
	if (abs(q.y) > 3.0 || abs(over) > 1.1)
		discard;
	float far = distance(seen, eye), dot_ = 2.0 * far / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	vec4 haze = air(seen, eye);
	vec3 light = vec3(0.0);
	float dark = 0.0;
	float low = 1.0 - smoothstep(0.30, 0.55, over);
	float open_ = smoothstep(0.0, 1.0, so_far - q.x);
	float ends_soft = smoothstep(-0.05, 0.5, q.x) * smoothstep(0.0, 1.0, ends - q.x);

	// before: a hairline, brighter the closer the blow. It runs outward while they pull
	if (told > 0.0) {
		float bend = q.y + (texture(noise, vec2(q.x * 0.12, 0.7)).r - 0.5) * 0.35 + ragged(q.x, 0.5) * 0.5;
		float w = max(0.028, 1.1 * dot_), runs = 1.0 - smoothstep(ends * told - 3.0, ends * told, q.x);
		float beat = 0.75 + 0.25 * sin(TIME * 23.0 + q.x * 1.3);
		light += (light_color(0.35 + 0.4 * told) * exp(-sq(bend / w)) * 1.9 + glow_color * 0.45 * exp(-abs(bend) / 0.22)) * runs * beat * ends_soft * (1.0 - smoothstep(0.5, 0.9, over)) * (0.35 + 0.65 * told) * (1.0 - open_);
	}

	float w = half_wide(q.x);
	if (w > 0.004) {
		// broken earth beside it
		float spread = w * 2.4 + 0.25 + (textureLod(noise, seen.xz / 2.1, 0.0).r - 0.5) * 1.3;
		float clods = textureLod(noise, seen.xz / 0.35, 0.0).g;
		float earth = (1.0 - smoothstep(spread * 0.55, spread, abs(q.y) + 0.25 * clods)) * low * smoothstep(0.0, 0.2, w);
		dark = 0.80 * earth;
		float heat = exp(-max(age - q.x / 26.0, 0.0) / 7.0), after = exp(-max(age - q.x / 26.0, 0.0) / 0.35);
		light += (mix(dark_stone * 0.5, vec3(0.105, 0.075, 0.055), 0.7) * (0.45 + 1.1 * clods) * day_tint.rgb) * dark;
		light += glow_color * (0.30 * heat + 0.8 * after) * exp(-max(abs(q.y) - w, 0.0) / 0.30) * low * (1.0 - closes) * smoothstep(0.0, 1.0, q.x) * smoothstep(0.0, 1.0, ends - q.x);
		// where the eye's way meets the ground beside the middle; blades that stand in the gap are gone with it
		vec3 g = seen;
		if (over > 0.0 && dir.y < -0.02)
			g += dir * min(over / -dir.y, 1.5);
		vec3 k = on_line(g);
		float wk = half_wide(k.x), side = k.y > 0.0 ? 1.0 : -1.0, edge = wk + ragged(k.x, side) * smoothstep(0.0, 0.35, wk);
		float in_ = smoothstep(-dot_, dot_, edge - abs(k.y)) * (1.0 - smoothstep(0.30, 0.45, over)) * step(abs(q.y), w + 0.35);
		if (in_ > 0.0) {
			int i = clamp(int(k.x), 0, int(ends) - 1);
			vec2 before = line[max(i - 1, 0)].xz, here = line[i].xz, next = line[i + 1].xz, after_ = line[min(i + 2, int(ends))].xz;
			vec2 ahead = normalize(mix(next - before, after_ - here, k.x - float(i))); // turns without a jump
			float go_side = dir.z * ahead.x - dir.x * ahead.y, go_on = dot(dir.xz, ahead), down = max(-dir.y, 0.03);
			// the walls lean toward each other and meet far below: the eye always strikes one of them
			float bottom = DEEP * (0.35 + wk), t = 99.0, s = 1.0;
			for (float j = -1.0; j < 2.0; j += 2.0) {
				float wall = max(wk + ragged(k.x, j) * smoothstep(0.0, 0.35, wk), 0.0), nears = j * go_side + wall * down / bottom, x = max(wall - j * k.y, 0.0) / max(nears, 1e-4);
				if (nears > 0.0 && x < t) {
					t = x;
					s = j;
				}
			}
			float depth = min(t * down, bottom), below = depth / bottom;
			float u = k.x + go_on * t;
			vec2 at = vec2(u, -depth) + s * 7.3;
			float mip = max(log2(dot_ * 1024.0 / 2.6 * (1.0 + 2.0 * abs(go_on) * t / max(far, 1.0))), 0.0);
			vec4 big = textureLod(broken, at / 2.6, mip), small = textureLod(broken, at / 0.9 + 0.4, mip + 1.5);
			vec2 lean = big.rg - 0.5 + (small.rg - 0.5) * 0.7;
			float from_top = clamp(0.62 + lean.y * 1.5 + s * lean.x * 0.6, 0.15, 1.3), from_below = clamp(0.55 - lean.y * 1.7, 0.0, 1.3);
			vec3 stone = mix(dark_stone, pale_stone, clamp(big.b * 0.6 + small.b * 0.5 - 0.05, 0.0, 1.0)) * mix(0.5, 1.0, big.a);
			vec3 sky = stone * day_tint.rgb * from_top * 0.62 * exp(-below * 4.2) * (0.5 + 0.5 * smoothstep(0.0, 0.12, depth));
			float embers = heat * (0.85 + 0.15 * sin(TIME * 2.1 + u * 0.8));
			float crack = smoothstep(0.10, 0.0, big.a - 0.25) + smoothstep(0.07, 0.0, abs(textureLod(noise, at / 3.7, mip).r - 0.5 + (small.b - 0.5) * 0.12)) * smoothstep(0.25, 0.7, below);
			float core = smoothstep(0.55, 1.0, below + (small.b - 0.5) * 0.35);
			vec3 fire = glow_color * stone * from_below * 3.2 * smoothstep(0.12, 0.85, below) * embers;
			fire += (glow_color * crack * 0.7 + light_color(0.15 + 0.75 * core) * core * 1.5) * embers + glow_color * after * 0.9 * (0.3 + below);
			light = mix(light, sky + fire, in_);
			dark = mix(dark, 1.0, in_);
		}
	}
	float k = fades * (1.0 - haze.a);
	ALBEDO = light * k;
	ALPHA = dark * k;
}
