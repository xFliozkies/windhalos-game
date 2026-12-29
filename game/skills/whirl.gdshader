shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, ambient_light_disabled, specular_disabled, diffuse_lambert_wrap, shadows_disabled;
// A whirlwind: several funnels one in the other, each a real surface with sand running round it. The mesh is a tube, 1 high; its shape is made here.
#include "desert.gdshaderinc"
uniform float foot = 0.20;
uniform float top = 1.0;
uniform float fast = 1.0;
uniform float dense = 1.0;
uniform float shift = 0.0;
instance uniform float opacity = 1.0;
instance uniform float seed = 0.0;
varying vec3 world;

void vertex() {
	float a = UV.x * TAU, up = UV.y, r = foot + (top - foot) * pow(up, 1.7) + 0.35 * foot * exp(-up * 14.0);
	r *= 0.90 + 0.22 * textureLod(noise, vec2(UV.x * 2.0 - TIME * fast * 0.6, up * 0.7 + shift), 1.0).r;
	vec2 bow = vec2(sin(TIME * 1.9 + up * 4.2 + seed * 9.0), cos(TIME * 1.5 + up * 3.6 + seed * 7.0)) * 0.20 * up * top;  // it bends like a rope
	VERTEX = vec3(cos(a) * r + bow.x, up, sin(a) * r + bow.y);
	NORMAL = normalize(vec3(cos(a), -0.35, sin(a)));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = vec2(UV.x * 2.0 + UV.y * 1.5 - TIME * fast * 0.9 + shift, UV.y * 0.8 - TIME * 0.22);
	float a = texture(noise, q).r, b = texture(noise, vec2(UV.x * 4.0 + UV.y * 2.6 - TIME * fast * 1.7, UV.y * 1.3 + shift)).g, n = a * 0.55 + b * 0.45;
	vec3 out_ = normalize(NORMAL) * (FRONT_FACING ? 1.0 : -1.0);
	float facing = clamp(dot(out_, VIEW), 0.0, 1.0);
	NORMAL = normalize(out_ + (vec3(a, b, n) - 0.5) * 1.3);
	ALBEDO = DUNE * mix(vec3(1.0), DUSK, dusk) * mix(0.50, 1.30, n) * (FRONT_FACING ? 1.0 : 0.65);
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * ambient((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	FOG = air(world, CAMERA_POSITION_WORLD);
	ALPHA = clamp(dense * opacity * (0.22 + 0.78 * smoothstep(0.20, 0.78, n)) * (1.0 + 0.6 * exp(-UV.y * 5.0)) * smoothstep(0.0, 0.35, facing), 0.0, 1.0) * smoothstep(1.0, 0.72, UV.y + (a - 0.5) * 0.3) * soft(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.35);
}
