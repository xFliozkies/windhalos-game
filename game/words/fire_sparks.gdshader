// Sparks over the wall of "gar". Each comes again and again. color: luck
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
#include "fire_line.gdshaderinc"
varying float life;
varying vec2 at;

void vertex() {
	vec3 luck = COLOR.rgb, eye = CAMERA_POSITION_WORLD;
	float long_ = 0.8 + 0.9 * luck.y, t = age / long_ + luck.z * 7.0, turn = floor(t), f = fract(t), other = fract(sin(turn * 12.99 + luck.y * 78.2) * 437.5);
	float u = fract(luck.x + other) * ends;
	vec2 way = heads(u);
	vec3 p = on_way(u);
	p.y += 0.8 + 1.2 * luck.z + (1.0 + 2.4 * luck.x) * f;
	p += vec3(-way.y, 0.0, way.x) * ((other - 0.5) * 0.8 + 0.35 * sin(f * 9.0 + luck.z * 20.0) * f) + vec3(way.x, 0.0, way.y) * 0.25 * sin(f * 7.0 + luck.x * 30.0) + vec3(wind.x, 0.0, wind.y) * f * 0.8;
	float d = distance(p, eye), px = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), size = max(0.013 + 0.016 * luck.y, 1.1 * px);
	life = burning(u) * smoothstep(0.0, 0.1, f) * (1.0 - f) * min(1.0, 0.018 / px) * (1.0 - air(p, eye).a);
	at = VERTEX.xy;
	p += (INV_VIEW_MATRIX[0].xyz * at.x + INV_VIEW_MATRIX[1].xyz * at.y * 1.9) * size;
	VERTEX = life > 0.002 ? (VIEW_MATRIX * vec4(p, 1.0)).xyz : vec3(0.0, 0.0, 10.0);
}

void fragment() {
	float a = exp(-sq(length(at) / 0.5)) * life;
	ALBEDO = light_color(0.45) * a * 2.4;
	ALPHA = a * 0.3;
}
