shader_type spatial;
render_mode blend_mix, cull_front, depth_test_disabled, depth_draw_never, ambient_light_disabled, specular_disabled;
// The land turns to sand, only inside this box and only to be seen. The mesh is a box round the place; for each pixel the shader asks the depth where the land lies behind it.
// Ground and grass get the color, the grain and the light of sand, whatever they were: a blade shows the same sand as the earth behind it, so the meadow is gone. The real sun and its shadows fall on it (LIGHT_VERTEX).
// Drawn before everything transparent (render_priority), because it shows the picture as it was before that. Nothing outside the circle changes.
#include "desert.gdshaderinc"
#include "ground.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D picture : source_color, repeat_disable, filter_linear_mipmap;
uniform int kind = 0;  // 0 the desert with its storm, 1 whirling quicksand, 2 a crater, 3 hot sand, 4 a footstep, 5 cracks
uniform int looks = 5;  // so many times along the way of the eye the storm is asked
instance uniform float opacity = 1.0;
instance uniform float blows = 0.0;  // how thick the storm is
instance uniform float seed = 0.0;

float plant(vec3 was) {  // whatever is green, purple or yellow like a plant. Skin, cloth, wood and stone are neither
	float most = max(was.r, max(was.g, was.b)), least = min(was.r, min(was.g, was.b)), strong = (most - least) / max(most, 1e-3);
	float green = smoothstep(0.02, 0.14, (was.g - max(was.r * 0.86, was.b)) / max(most, 1e-3));
	float purple = smoothstep(0.0, 0.07, (min(was.r, was.b) - was.g) / max(most, 1e-3));
	return max(green, purple) * smoothstep(0.08, 0.2, strong);
}

float land(vec2 xz, float flat_) {
	return map_bounds.z == 0.0 ? flat_ : textureLod(heights, (xz - map_bounds.xy) * map_bounds.zw, 0.0).r;
}

vec3 slope(vec2 xz, float flat_) {
	float e = 0.9, h = land(xz, flat_);
	return normalize(vec3(h - land(xz + vec2(e, 0.0), flat_), e, h - land(xz + vec2(0.0, e), flat_)));
}

vec3 ripples(vec2 xz, float far) {  // how the small waves of the sand lean: x z, and how high one is there
	float bent = textureLod(noise, xz * 0.031, 1.0).r, wide = textureLod(noise, xz * 0.011 + 0.3, 1.0).g;
	vec2 way = normalize(vec2(0.86, 0.50));
	float a = dot(xz, way) * 17.0 + bent * 16.0, b = dot(xz, way) * 2.1 + wide * 9.0;
	float fine = (1.0 - smoothstep(9.0, 34.0, far)) * (0.45 + 0.55 * wide);
	return vec3(way * (cos(a) * 0.34 * fine + cos(b) * 0.16), 0.5 + 0.5 * sin(a) * fine);
}

void fragment() {
	vec3 v = behind(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 world = (INV_VIEW_MATRIX * vec4(v, 1.0)).xyz, eye = CAMERA_POSITION_WORLD, way = world - eye, mid = MODEL_MATRIX[3].xyz;
	float far = length(way), wide = length(MODEL_MATRIX[0].xyz);
	way /= far;
	vec3 was = textureLod(screen, SCREEN_UV, 0.0).rgb;
	float h = world.y - land(world.xz, mid.y);
	vec2 at = world.xz;
	if (h > 0.0 && way.y < 0.0)
		at += way.xz * min(h / -way.y, 5.0);  // where the eye would meet the earth below the grass
	vec2 p = (at - mid.xz) / wide;
	float r = length(p), rough = textureLod(noise, at * 0.09 + seed, 1.0).r - 0.5;
	float low = (1.0 - smoothstep(0.42, 0.72, h + rough * 0.15));
	if (kind == 0 && h > 0.3 && h < 1.5)  // heather, flowers and high grass become sand too
		low = max(low, plant(was) * (1.0 - smoothstep(1.05, 1.5, h)));
	if (h > 0.03 && h < 1.5) {  // legs and coats keep their colors: round a body only plants turn to sand
		float body = body_at(world, 0.85);
		if (body > 0.0) {
			float dry = smoothstep(0.66, 0.76, was.g / max(was.r, 1e-3)) * smoothstep(0.12, 0.30, (was.g - was.b) / max(was.r, 1e-3)) * smoothstep(0.05, 0.10, was.r);  // dry blades. Skin is redder, cloth darker
			low *= mix(1.0, max(plant(was) * smoothstep(0.012, 0.045, max(was.r, was.g)), dry), body * smoothstep(0.03, 0.07, h));
		}
	}
	low *= smoothstep(-1.2, -0.8, h) * smoothstep(0.7, 1.3, far);
	vec3 n = slope(at, mid.y), c = DUNE, light = vec3(0.0);
	float much = low, dark = 1.0;
	vec4 storm_ = vec4(0.0);
	vec3 shown = was;
	if (kind == 0) {
		much *= 1.0 - smoothstep(0.90, 1.0, r / max(opacity, 0.001) + rough * 0.16);
		vec3 s = ripples(at, far);
		n = normalize(n + vec3(-s.x, 0.0, -s.y));
		c *= mix(vec3(0.80, 0.70, 0.60), vec3(1.10, 1.0, 0.88), s.z) * mix(0.85, 1.12, textureLod(noise, at * 0.4, 0.0).b);
		// the storm: the way of the eye through a round tower of dust
		vec2 e = (eye.xz - mid.xz) / wide, d = way.xz / wide;
		float dd = max(dot(d, d), 1e-9), ed = dot(e, d), root = ed * ed - dd * (dot(e, e) - opacity * opacity), high = wide * 0.62 + 2.0;
		if (root > 0.0 && blows > 0.0) {
			float t0 = max((-ed - sqrt(root)) / dd, 0.0), t1 = min((-ed + sqrt(root)) / dd, far);
			if (abs(way.y) > 1e-4) {  // and through its lid
				float lid = (mid.y + high - eye.y) / way.y;
				if (way.y > 0.0)
					t1 = min(t1, lid);
				else
					t0 = max(t0, lid);
			}
			if (t1 > t0) {
				float sum = 0.0, bright = 0.0, part = (t1 - t0) / float(looks);
				for (int i = 0; i < looks; i++) {
					vec3 q = eye + way * (t0 + part * (float(i) + 0.5)) - mid;
					float a = TIME * 0.85 + 1.9 / (0.6 + 2.2 * length(q.xz) / wide), sa = sin(a), ca = cos(a);  // it turns as one, wound up in the middle. If the middle were quicker, it would be wound to threads after some minutes
					q.xz = mat2(vec2(ca, sa), vec2(-sa, ca)) * q.xz;
					float thick = textureLod(noise, q.xz * 0.034 + q.y * vec2(0.021, 0.052), 1.5).r * 0.6 + textureLod(noise, q.xz * 0.083 - q.y * vec2(0.06, 0.13), 1.0).g * 0.4;
					thick = (smoothstep(0.30, 0.80, thick) + 0.16) * smoothstep(1.0, 0.25, q.y / high);  // nothing is left of it at its lid, or one sees the lid
					sum += thick * part;
					bright += thick * part * mix(0.68, 1.08, clamp(q.y / high + thick * 0.4, 0.0, 1.0));
				}
				float shade = bright / max(sum, 1e-4);
				float outside = smoothstep(0.95, 1.1, length(e) / max(opacity, 0.001));
				sum *= mix(1.0, smoothstep(0.0, 1.5, (t1 - t0) / wide), outside);  // seen from outside it thins out to its sides, without an edge
				float a = 1.0 - exp(-sum * blows), clouds = clamp(shade, 0.0, 1.2);
				float in_it = 1.0 - smoothstep(0.80, 1.0, length(e) / max(opacity, 0.001));
				a = 1.0 - (1.0 - a) * (1.0 - in_it * smoothstep(0.0, 5.0, far - t1) * min(blows * 20.0, 0.88) * (0.78 + 0.30 * clouds));  // whoever stands in it hardly sees the world outside, nor its sky
				vec3 haze = vec3(0.92, 0.43, 0.17) * (0.08 + 0.52 * clamp(day_tint.rgb, 0.0, 1.0));
				storm_ = vec4(haze * clouds, a);
			}
		}
		c *= DUSK;
		shown = mix(was, was * DUSK * vec3(1.0, 0.95, 0.88), min(blows * 25.0, 1.0) * (1.0 - smoothstep(0.92, 1.0, length(world.xz - mid.xz) / wide / max(opacity, 0.001))));  // dusk, on whatever stands in it
	} else if (kind == 1 || kind == 2) {  // a bowl, really looked into: the ray of the eye goes on to its wall
		float deep = kind == 1 ? wide * 0.34 : wide * 0.20;
		float edge = kind == 1 ? 0.92 : 0.80 + rough * 0.25;
		vec2 q = p / edge, dx = way.xz / (wide * edge);
		if (dot(q, q) < 1.0) {
			float a = deep * dot(dx, dx), b = 2.0 * deep * dot(q, dx) - way.y, k = deep * (dot(q, q) - 1.0);
			float t = a > 1e-6 ? (-b + sqrt(max(b * b - 4.0 * a * k, 0.0))) / (2.0 * a) : -k / max(b, 1e-4);
			q += dx * t;
		}
		float in_ = min(length(q), 1.0), turn = atan(q.y, q.x);
		vec2 out_ = q / max(length(q), 0.02);
		float lean = r < edge ? 2.0 * deep * in_ / wide : -0.8 * smoothstep(1.0, edge, r);
		n = normalize(n + vec3(-out_.x, 0.0, -out_.y) * lean);
		if (kind == 1) {
			float w = turn * 3.0 + log(in_ + 0.06) * 6.0 + TIME * 4.2, x = cos(w);
			n = normalize(n + vec3(-out_.y, 0.0, out_.x) * x * 0.42 * smoothstep(0.03, 0.25, in_) + vec3(out_.x, 0.0, out_.y) * x * 0.25);
			c *= mix(0.72, 1.12, 0.5 + 0.5 * sin(w)) * mix(0.9, 1.1, textureLod(noise, vec2(turn / TAU * 3.0 + TIME * 0.1, in_ * 2.0 + TIME * 0.35), 0.0).r);
			dark = mix(0.22, 1.0, smoothstep(0.0, 0.75, in_));
		} else {
			float rays = textureLod(noise, vec2(turn / TAU * 2.0 + seed, in_ * 0.15), 0.0).r;
			n = normalize(n + (vec3(rays, 0.5, textureLod(noise, q * 0.9 + seed, 0.0).g) - 0.5) * 0.9);
			c *= mix(vec3(0.42, 0.34, 0.28), vec3(1.0), smoothstep(0.25, 1.05, in_ + rays * 0.3));
			dark = mix(0.45, 1.0, in_);
		}
		much *= (1.0 - smoothstep(0.88, 1.0, r + rough * 0.18)) * smoothstep(0.0, 0.3, opacity);
	} else if (kind == 3) {  // sand that glows in its cracks
		float blur = clamp(log2(far * 0.09), 0.0, 3.5), a = textureLod(noise, at * 0.12 + seed, blur).r, b = textureLod(noise, at * 0.11 + 0.5 + seed, blur).g;
		float crack = 1.0 - smoothstep(0.0, 0.10, abs(a - b)), beat = 0.75 + 0.25 * sin(TIME * 2.6 + a * 9.0);
		c *= mix(vec3(0.30, 0.20, 0.16), vec3(0.75, 0.52, 0.40), a);
		n = normalize(n + (vec3(a, 0.5, b) - 0.5) * 0.7);
		light = (vec3(1.0, 0.30, 0.05) * crack * 1.7 + vec3(0.40, 0.07, 0.01) * (1.0 - r)) * beat;
		much *= (1.0 - smoothstep(0.80, 1.0, r + rough * 0.30)) * smoothstep(0.0, 0.4, opacity);
	} else if (kind == 4) {  // it runs out from below the foot, and later the land comes back from the rim
		float reach = smoothstep(0.0, 0.35, opacity) * smoothstep(1.0, 0.93, opacity);
		vec3 s = ripples(at, far);
		n = normalize(n + vec3(-s.x, 0.0, -s.y) * 0.8 + vec3(p.x, 0.0, p.y) * 0.25);
		c *= mix(0.80, 1.10, s.z);
		much *= 1.0 - smoothstep(0.72, 1.0, r / max(reach, 0.01) + rough * 0.5);
	} else {  // cracks: their picture, one step deeper than the land
		vec4 inks = textureLod(picture, (p - way.xz / max(-way.y, 0.25) * 0.10 / wide) * 0.5 + 0.5, 0.0);
		vec4 over = textureLod(picture, p * 0.5 + 0.5, 0.0);
		float split = inks.a * (1.0 - smoothstep(0.26, 0.88, min(inks.r, min(inks.g, inks.b)))) * (1.0 - smoothstep(0.72, 1.0, r));
		float rim = over.a * (1.0 - smoothstep(0.72, 1.0, r));
		c = mix(DUNE * 0.80, vec3(0.05, 0.022, 0.010), smoothstep(0.15, 0.6, split));
		much *= max(split, rim * 0.8) * smoothstep(0.0, 0.3, opacity);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	LIGHT_VERTEX = v;
	ROUGHNESS = 1.0;
	vec4 veil = air(world, eye);
	if (kind > 0) {
		c *= mix(vec3(1.0), DUSK, dusk);
		if (much <= 0.002)
			discard;
		ALBEDO = c * dark;
		EMISSION = c * dark * ambient(n) + light;
		FOG = veil;
		ALPHA = min(much, 1.0);
	} else {
		if (much <= 0.002 && storm_.a <= 0.002 && shown == was)
			discard;
		vec2 e = 1.0 / VIEWPORT_SIZE;
		float sky = min(min(texture(depth_map, SCREEN_UV + vec2(e.x, 0.0)).r, texture(depth_map, SCREEN_UV - vec2(e.x, 0.0)).r), min(texture(depth_map, SCREEN_UV + vec2(0.0, e.y)).r, texture(depth_map, SCREEN_UV - vec2(0.0, e.y)).r));
		if (min(sky, texture(depth_map, SCREEN_UV).r) <= 0.0) {  // the sky and the edges against it: it is no part of the picture yet (main.gd draws it among the transparent things), so the storm only lies over it
			ALBEDO = vec3(0.0);
			FOG = vec4(storm_.rgb, 1.0);
			ALPHA = storm_.a;
		} else {
			ALBEDO = c * much;
			EMISSION = c * ambient(n) * much + shown * (1.0 - much);
			float a = veil.a * much, all = 1.0 - (1.0 - a) * (1.0 - storm_.a);  // what was there has its air already
			FOG = vec4((veil.rgb * a * (1.0 - storm_.a) + storm_.rgb * storm_.a) / max(all, 1e-4), all);
			ALPHA = 1.0;
		}
	}
}
