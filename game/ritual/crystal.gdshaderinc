// The glass of a shard of light: crystal.gdshader. With CRACKED it can break (life/heart.gdshader): the own God Shard of a player, in the hands and in the chest.
#include "look.gdshaderinc"
#include "body.gdshaderinc"
const int SIDES = 16;
uniform vec4 sides[SIDES]; // faces in its own space, 3 m tall: dot(n, p) = w
uniform sampler2D veil_map : hint_default_black, filter_linear_mipmap, repeat_enable; // wisps, cloud, threads
uniform float whole = 1.0; // 1: there from the start, as the first splinter. 0: only what the wave of light has passed
uniform float wave = -1.0; // where that wave is, 0 at the tip, 1 at the foot
uniform float heart = 1.0; // light in the middle
uniform float reach = 1.0; // how far that light reaches along the middle line, 1: to the tip
uniform float holds = 0.0; // 1: a shard of another color lives in it. Then its middle is clear and lets that light through
uniform float there = 1.0; // the first splinter dissolves in the new shard
varying vec3 pos;
varying flat vec3 eye;
varying flat vec3 flat_n;
#ifdef CRACKED
#include "../life/cracks.gdshaderinc"
#endif

void vertex() {
#ifdef CRACKED
	pos = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	opens = UV2.x;
	inside = UV2.y;
	vec3 n = NORMAL;
	mat4 projection = PROJECTION_MATRIX;
	float clip = 1.0;
	VERTEX = break_apart(VERTEX, n, UV2.y, CUSTOM0, MODELVIEW_MATRIX, TIME, projection, clip);
	PROJECTION_MATRIX = projection;
	Z_CLIP_SCALE = clip;
	flat_n = n;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(n, 0.0)).xyz);
#else
	pos = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	flat_n = NORMAL;
	Z_CLIP_SCALE = near_hands(length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz));
#endif
}

// Light that a ray meets on its way through the body: a bright line of light from the foot to the tip, thick in the middle, and the fog round it.
vec2 meets(vec3 p, vec3 r, float far) {
	const vec3 a0 = vec3(-0.10, 0.0, 0.0);
	vec3 w = p - a0;
	float b = dot(r, AXIS);
	float d = dot(r, w);
	float e = dot(AXIS, w);
	float k = max(1.0 - b * b, 1e-3);
	float t = clamp((b * e - d) / k, 0.0, far);
	vec3 at = p + r * t;
	float s = dot(at - a0, AXIS);
	vec3 off = at - a0 - AXIS * s;
	float m = 1.35 + (s - 1.35) / max(reach, 0.2);
	float body = smoothstep(-0.45, 0.35, m) * (1.0 - smoothstep(1.2, 2.9, m));
	vec2 w1 = textureLod(veil_map, vec2(off.x + off.z, s * 0.45) * 0.9, 0.0).gb;
	float thick = 0.13 + 0.17 * body + 0.10 * (w1.x - 0.5);
	float line = exp(-dot(off, off) / (thick * thick)) * body;
	float fog = 1.0 - exp(-0.75 * far * (0.4 + w1.x));
	return vec2(line, fog);
}

void fragment() {
	vec3 n = normalize(flat_n);
	vec3 v = normalize(pos - eye);
	float px = max(length(fwidth(pos)) * 0.7, 1e-4); // a pixel in the shard's space
	float down = from_tip(pos);
	if (whole < 0.5 && down > wave) {
		discard;
	}
	// The nearest edge of the face one looks at.
	float rim = 9.0;
	for (int i = 0; i < SIDES; i++) {
		float c = dot(sides[i].xyz, n);
		if (c < 0.995) {
			rim = min(rim, (sides[i].w - dot(sides[i].xyz, pos)) / sqrt(1.0 - c * c));
		}
	}
	float line = exp(-sq(max(rim, 0.0) / max(0.020, 1.1 * px)));
	float edge = line + 0.35 * exp(-max(rim, 0.0) / 0.07);
	// Fine growth lines across the faces, as on every quartz.
	float wear = texture(veil_map, vec2(dot(pos, vec3(0.31, 0.0, 0.95)) * 0.22, pos.y * 1.1)).g - 0.5;
	vec3 nd = normalize(n + vec3(0.0, 0.10, 0.0) * wear);
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * nd, 0.0)).xyz);
	vec3 r = refract(v, nd, 0.67);
	vec3 p = pos;
	float bright = 0.0;
	float edges = 0.0;
	float fogs = 0.0;
	float left = 1.0;
	for (int bounce = 0; bounce < 3; bounce++) {
		float far = 9.0;
		float next = 9.0;
		vec3 fn = n;
		for (int i = 0; i < SIDES; i++) {
			float k = dot(sides[i].xyz, r);
			if (k > 0.002) {
				float t = max((sides[i].w - dot(sides[i].xyz, p)) / k, 0.0);
				if (t < far) {
					next = far;
					far = t;
					fn = sides[i].xyz;
				} else {
					next = min(next, t);
				}
			}
		}
		vec2 m = meets(p, r, far);
		bright += left * m.x;
		fogs += left * m.y;
		edges += left * (1.0 - smoothstep(0.0, 0.05, next - far));
		p += r * far;
		r = reflect(r, fn);
		left *= 0.52;
	}
	float full = 1.0 - whole; // the finished shard is lit in all its faces
	float run = exp(-max(wave - down, 0.0) / 0.10) * full;
	float slant = 1.0 - clamp(dot(-v, n), 0.0, 1.0);
	float heart_ = heart;
#ifdef CRACKED
	heart_ = mix(heart, 0.45, 0.8 * wound) + 1.1 * beat; // hurt, it burns low and flares only with the beat
#endif
	float inner = (bright * (0.50 * heart_ + 0.12 * full) + fogs * (0.05 + 0.13 * full)) * (1.0 - 0.88 * holds) + edges * (0.05 + 0.10 * full);
	float outer = edge * (0.16 * heart_ + 0.28 * full) + slant * slant * 0.12 * full;
	float light = inner + outer + run * (0.45 + 0.5 * edge + 0.35 * bright);
	light = 1.25 * (1.0 - exp(-1.05 * light)); // deep gold in the faces, white only in the heart and on the edges
	vec3 c = light_color(clamp(0.06 + 0.86 * light, 0.0, 1.2)) * light;
	float cover = clamp(0.24 + 0.55 * slant * slant + 0.30 * edge + 0.95 * light, 0.0, 1.0);
	cover *= there;
	ALBEDO = vec3(0.35, 0.31, 0.28);
	ROUGHNESS = 0.07;
	SPECULAR = 0.55;
	EMISSION = c / max(clamp(0.24 + 0.55 * slant * slant + 0.30 * edge + 0.95 * light, 0.05, 1.0), 0.05);
	ALPHA = cover;
#ifdef CRACKED
	vec4 broken = cracks(pos, UV.y, px, c, cover);
	EMISSION = broken.rgb / max(broken.a, 0.05);
	ALPHA = broken.a * there;
	ALBEDO *= 1.0 - broken.a * step(cover + 0.01, broken.a);
#endif
}
