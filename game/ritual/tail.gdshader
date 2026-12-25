// The fine line of light behind a splinter: the way it came in the last moment. UV.x: across, UV.y: 0 at the splinter, 1 at its end.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "shoal.gdshaderinc"
#include "look.gdshaderinc"
uniform float lasts = 0.17; // seconds
uniform float strength = 0.30;
varying float x;
varying float back;
varying flat float there;

void vertex() {
	vec3 birth = MODEL_MATRIX[0].xyz;
	vec3 way_out = MODEL_MATRIX[1].xyz;
	vec4 r = INSTANCE_CUSTOM;
	vec4 q = COLOR;
	Fly f = begin_fly(birth, way_out, r, q, now);
	find_home(f, r);
	float home = home_at(f);
	float seen = smoothstep(0.2, 0.7, f.out_) * (1.0 - smoothstep(home - 0.25, home + 0.05, f.out_));
	if (seen <= 0.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		float when = -UV.y * lasts * (0.6 + 0.8 * r.z);
		vec3 p = place(birth, way_out, r, q, f, when);
		vec3 way = place(birth, way_out, r, q, f, when + 0.012) - place(birth, way_out, r, q, f, when - 0.012);
		vec3 eye = CAMERA_POSITION_WORLD - p;
		float away = length(eye);
		eye /= away;
		vec3 along = way / max(length(way), 1e-6);
		vec3 side = cross(along, eye);
		float turned = length(side);
		side = turned > 0.02 ? side / turned : vec3(0.0);
		float px = away * 2.0 / abs(PROJECTION_MATRIX[1][1]) / VIEWPORT_SIZE.y;
		float want = min(0.0055, 0.0022 * away) * (0.6 + 0.8 * r.w * r.w) * (1.0 - 0.6 * UV.y);
		float half_ = max(want, 0.95 * px);
		there = seen * min(want / (0.95 * px), 1.0) * smoothstep(0.04, 0.30, turned);
		x = UV.x * 2.0 - 1.0;
		back = UV.y;
		VERTEX = (VIEW_MATRIX * vec4(p + side * half_ * x, 1.0)).xyz;
		Z_CLIP_SCALE = near_hands(away);
	}
}

void fragment() {
	float k = max(1.0 - x * x, 0.0);
	float fade = max(1.0 - back, 0.0);
	float light = k * k * fade * sqrt(fade) * strength * there;
	ALBEDO = mix(glow_color, gold, fade) * light;
	ALPHA = light * 0.7;
}
