shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, ambient_light_disabled, specular_disabled, diffuse_lambert_wrap, shadows_disabled;
// One ball of dust: a real sphere, dented by noise, lit by the sun from its side. It swells and is eaten away by the same noise until nothing is left.
#include "desert.gdshaderinc"
uniform vec3 tint = vec3(1.0);
uniform float thick = 0.85;
uniform float frays = 0.0;  // 1: no ball any more but a rag of dust, softest at its rim, so that several of them make one cloud
instance uniform float opacity = 1.0;  // 1 at its beginning, 0 at its end
instance uniform float seed = 0.0;
varying vec3 at;
varying vec3 world;

void vertex() {
	float age = 1.0 - opacity;
	at = VERTEX * 2.0 + seed * 9.0;
	VERTEX *= mix(0.55, 1.2, sqrt(age)) * (0.60 + 0.85 * lumps(at * 1.3 - vec3(0.0, age * 0.7, 0.0)));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float age = 1.0 - opacity;
	vec3 q = at * 2.4 - vec3(0.0, age * 1.4, 0.0);
	float a = lumps(q), b = lumps(q.yzx + 0.31), c = lumps(q.zxy + 0.67);
	float facing = dot(normalize(NORMAL), VIEW);
	NORMAL = normalize(normalize(NORMAL) + (vec3(a, b, c) - 0.5) * 1.5);
	ALBEDO = DUNE * mix(vec3(1.0), DUSK, dusk) * tint * mix(0.80, 1.25, a);
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * ambient((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	FOG = air(world, CAMERA_POSITION_WORLD);
	float left = smoothstep(0.0, 0.5, opacity + (a - 0.5) * 0.6 * age) * smoothstep(0.0, 0.10, age + 0.03);
	float ball = smoothstep(0.08, 0.70, facing + (b - 0.5) * 0.7);
	ball = mix(ball, pow(clamp(facing, 0.0, 1.0), 1.6) * smoothstep(0.22, 0.75, a * 0.5 + c * 0.5 + facing * 0.25), frays);
	ALPHA = thick * left * ball * soft(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.7);
}
