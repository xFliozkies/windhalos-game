shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Golden fire round whoever has called the Leviathan: shells round the body, their tongues run upwards.
#include "desert.gdshaderinc"
uniform float fast = 1.0;
uniform float shift = 0.0;
instance uniform float opacity = 1.0;

void vertex() {
	float up = UV.y, n = textureLod(noise, vec2(UV.x * 2.0 + shift, up * 0.5 - TIME * 0.7 * fast), 1.0).r;
	float r = (0.62 + 0.55 * sin(up * 2.6 + 0.35)) * (0.80 + 0.45 * n);
	VERTEX = vec3(cos(UV.x * TAU) * r, up, sin(UV.x * TAU) * r);
	NORMAL = vec3(cos(UV.x * TAU), 0.0, sin(UV.x * TAU));
}

void fragment() {
	float a = texture(noise, vec2(UV.x * 3.0 + shift, UV.y * 0.8 - TIME * 1.1 * fast)).r, b = texture(noise, vec2(UV.x * 7.0 - shift, UV.y * 1.7 - TIME * 1.9 * fast)).g;
	float n = a * 0.6 + b * 0.4, rim = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	float flame = smoothstep(0.30 + 0.40 * UV.y, 0.95 + 0.15 * UV.y, n + 0.22);
	float much = flame * (0.40 + 0.6 * rim * rim) * opacity * smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.8, UV.y) * soft(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.3);
	ALBEDO = mix(vec3(1.0, 0.36, 0.03), vec3(1.0, 0.72, 0.22), flame) * much;
	ALPHA = clamp(much * 0.75, 0.0, 1.0);
}
