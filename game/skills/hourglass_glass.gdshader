shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
// The glass round the sand: clear where one looks straight through it, bright at its rim, with the fires of the arena in it.
#include "desert.gdshaderinc"
varying vec3 way;

void vertex() {
	way = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL) * (FRONT_FACING ? 1.0 : -1.0);
	float facing = abs(dot(n, VIEW)), rim = pow(1.0 - facing, 3.0);
	vec3 back = reflect(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, normalize(way) * (FRONT_FACING ? 1.0 : -1.0));
	float turn = atan(back.z, back.x) / TAU * 10.0;
	float fire = smoothstep(0.80, 1.0, cos(turn * TAU)) * smoothstep(0.16, 0.05, abs(back.y - 0.16));
	vec3 c = mix(vec3(0.35, 0.45, 0.62), vec3(1.0, 0.80, 0.50), rim);
	ALBEDO = c * (0.45 + 0.75 * rim) + vec3(1.0, 0.62, 0.26) * fire * 1.2;
	ALPHA = clamp(0.055 + 0.75 * rim + fire * 0.7, 0.0, 1.0) * (FRONT_FACING ? 1.0 : 0.45);
}
