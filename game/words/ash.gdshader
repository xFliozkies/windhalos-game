// After the storm ash falls round the eye, and a few crumbs of it still glow. A box of flakes that goes along with the eye; each one stays where it is in the world.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, skip_vertex_transform;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
uniform float age = 0.0; // seconds since the last blow
uniform float much = 0.0;
const vec3 ROOM = vec3(44.0, 22.0, 44.0);
varying vec2 at;
varying vec4 tone;
varying float hot;

void vertex() { // vertex: place in the box, 0 to 1; color: luck
	vec3 eye = CAMERA_POSITION_WORLD;
	float falls = 0.7 + 0.9 * COLOR.r;
	vec3 p = VERTEX * ROOM + vec3(wind.x * 1.3, -falls, wind.y * 1.3) * age;
	p += vec3(sin(age * (0.7 + COLOR.g) + COLOR.b * 40.0), 0.0, cos(age * (0.6 + COLOR.b) + COLOR.r * 40.0)) * 0.45;
	p = eye + (fract((p - eye) / ROOM) - 0.5) * ROOM;
	vec3 to = p - eye;
	float d = length(to), px = 2.0 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float size = mix(0.008, 0.026, COLOR.g * COLOR.g), shown = max(size, 0.8 * px);
	vec3 edge = abs(to) / ROOM;
	float there = much * smoothstep(0.5, 0.40, max(edge.x, max(edge.y, edge.z))) * smoothstep(0.35, 1.2, d) * min(1.0, sq(size / shown) * 1.6);
	// it comes down from the clouds: high up it is there first
	there *= smoothstep(0.0, 0.35, age / 3.5 - 0.6 * (0.5 - to.y / ROOM.y));
	float turn = COLOR.b * TAU + age * (COLOR.r - 0.5) * 3.0, flat_ = 0.35 + 0.65 * abs(sin(age * (1.0 + COLOR.g * 2.0) + COLOR.r * 20.0));
	at = UV * 2.0 - 1.0;
	vec2 q = vec2(at.x, at.y * flat_);
	q = vec2(q.x * cos(turn) - q.y * sin(turn), q.x * sin(turn) + q.y * cos(turn)) * shown * step(0.004, there);
	hot = step(0.86, COLOR.b) * exp(-age / 2.6) * (0.6 + 0.4 * sin(age * 7.0 + COLOR.g * 30.0));
	vec4 haze = air(p, eye);
	tone = vec4(mix(ambient(vec3(0.0, 1.0, 0.0)) * vec3(0.34, 0.31, 0.31), haze.rgb, haze.a), there * 0.85);
	VERTEX = (VIEW_MATRIX * vec4(p + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y, 1.0)).xyz;
}

void fragment() {
	float r = length(at), a = (1.0 - smoothstep(0.55, 1.0, r + 0.25 * (texture(noise, at * 0.13 + COLOR.rg).g - 0.5))) * tone.a;
	ALBEDO = tone.rgb * a + light_color(0.4) * hot * a * 2.2;
	ALPHA = a * (1.0 - 0.7 * hot);
}
