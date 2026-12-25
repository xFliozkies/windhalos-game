// The shoal while it is still in the stone: small lights that circle deep inside and draw together before the first one leaves.
// The stone is not transparent for the card. So each light is drawn on the face toward the eye, exactly where one would see it through the glass.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "shoal.gdshaderinc"
#include "look.gdshaderinc"
#include "faces.gdshaderinc"
uniform float strength = 0.42;
uniform float awake = 1.0; // a further shard: they wake when the hands open
varying vec2 at;
varying flat float there;

vec3 swim(vec4 r, vec4 q, float t) {
	float near = smoothstep(0.2, 1.3, now) * (1.0 - 0.75 * smoothstep(2.6, 4.2, now));
	float a = 6.283 * r.x + (0.5 + 0.5 * r.y) * t * mix(0.9, 1.5, near);
	float wide = mix(0.42, 0.26, near) * (0.35 + 0.65 * q.x);
	vec3 low = vec3(0.24, 0.62, 0.10);
	vec3 c = mix(low, leave - vec3(front.x, 0.0, front.y) * 0.36, near);
	float y = (r.z - 0.5) * mix(1.5, 0.75, near) + 0.10 * sin(t * 1.3 + 6.283 * q.y);
	return c + vec3(0.36 * y + cos(a) * wide, y, sin(a) * wide * 0.8);
}

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	vec4 q = COLOR;
	vec3 p = swim(r, q, clock);
	vec3 before = swim(r, q, clock - 0.16);
	vec3 eye = (inverse(stone) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	// The face it is seen through: the first one the ray from the eye meets.
	vec3 ray = p - eye;
	vec3 ray2 = before - eye;
	float into = -1e9;
	vec4 pane = FACE[0];
	for (int i = 0; i < FACES; i++) {
		float k = dot(FACE[i].xyz, ray);
		if (k < 0.0) {
			float hit = (FACE[i].w - dot(FACE[i].xyz, eye)) / k;
			if (hit > into) {
				into = hit;
				pane = FACE[i];
			}
		}
	}
	float into2 = (pane.w - dot(pane.xyz, eye)) / dot(pane.xyz, ray2);
	float edge = -1e9; // how close it is to the rim of that face
	vec3 on = eye + ray * into;
	for (int i = 0; i < FACES; i++) {
		if (dot(FACE[i].xyz, pane.xyz) < 0.999) {
			edge = max(edge, dot(FACE[i].xyz, on) - FACE[i].w);
		}
	}
	float deep_ = (1.0 - into) * length(ray);
	vec3 a = (stone * vec4(on + pane.xyz * 0.004, 1.0)).xyz;
	vec3 b = (stone * vec4(eye + ray2 * into2 + pane.xyz * 0.004, 1.0)).xyz;
	vec3 e = CAMERA_POSITION_WORLD - a;
	float away = length(e);
	float px = away * 2.0 / abs(PROJECTION_MATRIX[1][1]) / VIEWPORT_SIZE.y;
	vec3 along = a - b;
	float long_ = length(along);
	along = long_ > 1e-5 ? along / long_ : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(along, e));
	float w = max(0.0055 * (0.6 + 1.0 * q.z * q.z) + 0.006 * deep_, 1.2 * px);
	at = VERTEX.xy;
	vec3 v = a - along * long_ * 0.5 + side * at.x * w + along * at.y * (long_ * 0.5 + w);
	there = strength * awake * smoothstep(0.15, 0.9, now) * (1.0 - smoothstep(times.x + 0.3, mix(times.x, times.y, 0.7), now + 2.0 * r.w - 1.0))
			* smoothstep(0.0, -0.07, edge) * exp(-0.9 * deep_) * step(0.0, deep_);
	there *= 0.55 + 0.45 * sin(clock * (2.0 + 3.0 * q.w) + 6.283 * r.w);
	VERTEX = (VIEW_MATRIX * vec4(v, 1.0)).xyz;
}

void fragment() {
	float d = dot(at, at);
	float k = max(1.0 - d, 0.0);
	ALBEDO = light_color(0.25 + 0.55 * k) * k * k * there;
}
