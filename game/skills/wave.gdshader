shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, ambient_light_disabled, specular_disabled, shadows_disabled;
// A blow runs outward through the ground: a real wave of sand, high at first, that follows the land.
#include "desert.gdshaderinc"
#include "ground.gdshaderinc"
instance uniform float opacity = 1.0;
varying vec3 world;
varying float across;

void vertex() {  // UV.x: round it, UV.y: across it, from inside to outside
	float age = 1.0 - opacity, big = length(MODEL_MATRIX[0].xyz);
	float a = UV.x * TAU, n = textureLod(noise, vec2(UV.x * 2.0, 0.3), 0.0).r;
	float r = mix(0.15, 1.0, 1.0 - opacity * opacity) + (UV.y - 0.5) * mix(0.30, 0.20, age);
	float up = pow(sin(PI * pow(UV.y, 1.5)), 1.3) * (0.18 * big + 0.15) * (0.55 + 0.9 * n) * opacity;
	VERTEX = vec3(cos(a) * r, 0.0, sin(a) * r);
	project_ground(VERTEX, MODEL_MATRIX);
	VERTEX.y += up - 0.06;
	NORMAL = normalize(vec3(cos(a) * (UV.y - 0.55) * 2.6, 1.0, sin(a) * (UV.y - 0.55) * 2.6));
	across = UV.y;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = lumps(world * 3.0);
	vec3 up = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + (vec3(n, 0.5, lumps(world.zxy * 3.0)) - 0.5) * 0.9);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ALBEDO = DUNE * mix(vec3(1.0), DUSK, dusk) * mix(0.65, 1.20, n);
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * ambient(up);
	FOG = air(world, CAMERA_POSITION_WORLD);
	ALPHA = smoothstep(0.0, 0.35, opacity) * smoothstep(0.0, 0.25, across) * smoothstep(1.0, 0.8, across);
}
