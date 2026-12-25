// Small splinters that spring from the skin of the stone when the first one breaks through, as drops when a fish jumps.
// The same ones once more between the hands, when the shards of light have joined: sparks that spring off to all sides and float away.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "look.gdshaderinc"
uniform vec3 from_; // place in the world
uniform vec3 out_way = vec3(0.0, 0.0, 1.0);
uniform float out_since = -1.0;
uniform vec3 seat; // the middle of the new shard
uniform vec3 seat_way = vec3(0.0, 1.0, 0.0); // its middle line
uniform float joined = -1.0; // seconds since its last piece has joined
uniform float zoom = 1.0;
varying vec2 at;
varying flat vec4 form;
varying flat vec4 lit;

vec3 flight(vec3 from, vec3 way, float t, bool here) {
	return from + way * (1.0 - exp((here ? -5.5 : -2.6) * t)) / (here ? 5.5 : 2.6) + vec3(0.0, here ? 0.030 * zoom * t : -0.55 * t * t, 0.0);
}

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	vec4 q = COLOR;
	bool here = joined > 0.0;
	float t = here ? joined - 0.05 * r.x : out_since - 0.10 * r.x;
	float life = here ? 0.45 + 1.0 * r.y : 0.55 + 0.75 * r.y;
	if (t <= 0.0 || t >= life) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		vec3 side = normalize(cross(out_way, vec3(0.0, 1.0, 0.0)));
		float a = 6.283 * r.z;
		vec3 way = normalize(out_way * (0.45 + 0.5 * q.x) + side * cos(a) + cross(side, out_way) * -sin(a) * 1.1) * (0.9 + 1.5 * r.w);
		vec3 from = from_;
		if (here) {
			way = normalize(vec3(cos(a), 1.3 * (q.x - 0.4), sin(a)));
			from = seat + (seat_way * (q.w - 0.5) * 0.17 + way * 0.045) * zoom;
			way *= zoom * (0.45 + 0.95 * r.w);
		}
		vec3 p = flight(from, way, t, here);
		vec3 axis = normalize(flight(from, way, t + 0.01, here) - p);
		vec3 eye = CAMERA_POSITION_WORLD - p;
		float away = length(eye);
		eye /= away;
		float px = away * 2.0 / abs(PROJECTION_MATRIX[1][1]) / VIEWPORT_SIZE.y;
		float size = (here ? zoom * (0.009 + 0.013 * q.y * q.y) : 0.038 + 0.050 * q.y * q.y) * smoothstep(0.0, here ? 0.03 : 0.08, t) * (1.0 - 0.5 * t / life);
		size = min(size, away * 0.020 * zoom) * (1.0 - smoothstep(0.60, 1.0, t / life)); // it gets smaller until it is gone; a splinter that only fades turns gray
		float hw = max(0.125 * size, 0.85 * px);
		float hl = max(0.5 * size * mix(0.35, 1.0, length(cross(axis, eye))), 1.2 * px);
		float glow = max(size * 0.9, 3.0 * px);
		vec3 along = axis - eye * dot(axis, eye);
		along = length(along) > 0.02 ? normalize(along) : normalize(cross(eye, vec3(1.0, 0.0, 0.0)));
		float turn = fract(q.z + t * (1.5 + 2.0 * q.w));
		at = VERTEX.xy * (vec2(hw, hl) + glow);
		form = vec4(hw, hl, 2.0 * turn - 1.0, px);
		lit = vec4(face_light((turn - 1.0) * 1.5708) + 0.35, face_light(turn * 1.5708) + 0.35, 1.0 - smoothstep(0.92, 1.0, t / life), 0.0);
		VERTEX = (VIEW_MATRIX * vec4(p + cross(along, eye) * at.x + along * at.y, 1.0)).xyz;
		Z_CLIP_SCALE = near_hands(away);
	}
}

void fragment() {
	vec4 l = splinter_light(at, UV, form, lit, 0.30, 0.0);
	ALBEDO = l.rgb;
	ALPHA = l.a;
}
