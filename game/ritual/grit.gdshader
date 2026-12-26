// What the word of Kirren loosens from the God Shard (god_shard.gd). Two kinds in one mesh: grit that jumps out of the strokes at the blow and is gone half a second later,
// and a few motes that sink slowly from them while the word stands there. Nothing is remembered: the grit follows from the seconds since the blow, the motes from the shared clock.
// The instance carries: MODEL_MATRIX[3] its place in a stroke, x and y of the word's square, z: 0 grit, 1 mote; INSTANCE_CUSTOM: four random numbers.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "look.gdshaderinc"
uniform mat4 place; // from the word's square to the world
uniform float since = -1.0; // seconds since the blow
uniform float calm = 0.0; // how strongly the stone sleeps
uniform float clock = 0.0;
varying vec2 at;
varying flat vec4 form; // half width, half length, metres of a pixel, 1 for a mote
varying flat vec2 lit; // how white, how strong

vec3 flight(vec3 from, vec3 way, float t) { // the air stops it, then it falls
	return from + way * (1.0 - exp(-6.0 * t)) / 6.0 + vec3(0.0, -2.6 * t * t, 0.0);
}

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	vec3 q = MODEL_MATRIX[3].xyz;
	vec3 side = place[0].xyz, up = place[1].xyz, out_ = normalize(place[2].xyz);
	vec3 from = (place * vec4(q.xy, 0.0, 1.0)).xyz + out_ * 0.015;
	bool mote = q.z > 0.5;
	vec3 p, axis;
	float half_, long_, strong;
	if (mote) {
		float age = fract(clock / (6.0 + 4.0 * r.x) + r.y);
		p = from + out_ * (0.02 + 0.16 * age * (0.4 + r.z)) + normalize(side) * 0.035 * sin(clock * (0.5 + 0.3 * r.w) + 6.283 * r.x) * age - normalize(up) * age * (0.25 + 0.45 * r.w);
		axis = vec3(0.0, 1.0, 0.0);
		strong = calm * smoothstep(0.0, 0.15, age) * (0.45 + 0.55 * r.z);
		half_ = 0.0055 * (0.6 + 0.6 * r.z) * (1.0 - smoothstep(0.55, 1.0, age));
		long_ = half_;
		lit = vec2(0.55 - 0.35 * age, strong);
	} else {
		float t = since - 0.03 * r.x;
		float life = 0.20 + 0.25 * r.y;
		float left = 1.0 - t / life;
		vec3 way = out_ * (0.7 + 1.5 * r.z * r.z) + side * q.x * 2.4 + up * (q.y * 1.5 + 0.5 * (r.w - 0.3));
		p = flight(from, way, max(t, 0.0));
		axis = normalize(flight(from, way, max(t, 0.0) + 0.01) - p);
		strong = t > 0.0 && left > 0.0 ? 1.0 : 0.0;
		half_ = (0.0022 + 0.0046 * r.w * r.w * r.w) * sqrt(max(left, 0.0)); // it shrinks and stays bright: what only fades turns gray
		long_ = half_ * 1.6 + 0.011 * length(way) * max(left, 0.0);
		lit = vec2(0.10 + 0.85 * left * left, strong);
	}
	if (lit.y <= 0.004 || half_ <= 0.0001) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		vec3 eye = CAMERA_POSITION_WORLD - p;
		float away = length(eye);
		eye /= away;
		float px = away * 2.0 / abs(PROJECTION_MATRIX[1][1]) / VIEWPORT_SIZE.y;
		float thin = max(half_, 0.95 * px); // never narrower than a pixel to each side, weaker instead
		lit.y *= mix(half_ / thin, 1.0, 0.35);
		vec3 along = axis - eye * dot(axis, eye);
		along = length(along) > 0.02 ? normalize(along) : normalize(cross(eye, vec3(1.0, 0.0, 0.0)));
		form = vec4(thin, max(long_ * length(cross(axis, eye)), thin), px, mote ? 1.0 : 0.0);
		at = VERTEX.xy * 2.0 * (form.xy + 4.0 * thin);
		VERTEX = (VIEW_MATRIX * vec4(p + cross(along, eye) * at.x + along * at.y, 1.0)).xyz;
	}
}

void fragment() {
	float tail = clamp(0.5 + 0.5 * at.y / form.y, 0.0, 1.0); // a crumb in flight: a round head and a tail that ends in a point
	vec2 d = vec2(at.x, max(abs(at.y) - (form.y - form.x), 0.0));
	float x = length(d) / form.x / mix(0.25 + 0.75 * tail, 1.0, form.w);
	float body = 1.0 - smoothstep(0.55, 1.15, x);
	float shine = exp(-x * 0.9) * (1.0 - smoothstep(3.0, 5.0, x)) * 0.30;
	ALBEDO = max(light_color(lit.x) * body + glow_color * shine, vec3(0.0)) * lit.y;
	ALPHA = 0.0; // it only adds: a red crumb that covers would be a dark speck before the white strokes
}
