shader_type spatial;
render_mode cull_back, ambient_light_disabled, specular_disabled, shadows_disabled;
// A handful of small stones in one mesh (solids.gd): they fly apart, turn, and grow small at the end. The same as embers, when they glow.
#include "desert.gdshaderinc"
uniform float glows = 0.0;
instance uniform float opacity = 1.0;
instance uniform float seed = 0.0;
varying float mine;
varying vec3 world;

void vertex() {
	float age = 1.0 - opacity, size = max(length(MODEL_MATRIX[0].xyz), 0.01), r = fract(COLOR.a * 7.3 + seed);
	mine = r;
	vec3 off = (COLOR.rgb * 2.0 - 1.0) * mix(0.30, 0.62, age);
	off.xz = mat2(vec2(cos(seed * TAU), sin(seed * TAU)), vec2(-sin(seed * TAU), cos(seed * TAU))) * off.xz;
	float a = (TIME * (3.0 + 6.0 * r) + r * 40.0), s = sin(a), c = cos(a);
	mat3 spin = mat3(vec3(c, s, 0.0), vec3(-s * 0.8, c * 0.8, 0.6), vec3(s * 0.6, -c * 0.6, 0.8));
	VERTEX = off + spin * VERTEX * mix(0.014, 0.050, r * r) * (1.0 - 0.6 * glows) / size * smoothstep(0.0, 0.45, opacity) * smoothstep(0.5, 3.0, distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD));  // none grows large before the eyes
	NORMAL = spin * NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = DUNE * mix(vec3(1.0), DUSK, dusk) * mix(0.50, 1.15, mine) * (1.0 - 0.8 * glows);
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * ambient((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) + glows * mix(vec3(1.0, 0.16, 0.02), vec3(1.0, 0.72, 0.25), opacity * mine + 0.2) * (0.5 + opacity);
	FOG = air(world, CAMERA_POSITION_WORLD);
}
