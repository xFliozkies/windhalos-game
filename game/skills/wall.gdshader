shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, ambient_light_disabled, specular_disabled, diffuse_lambert_wrap, shadows_disabled;
// The rim of the desert: a wall of sand that runs round it, several shells one in the other. It stands on the land and tears apart at the top.
#include "desert.gdshaderinc"
#include "ground.gdshaderinc"
uniform float fast = 0.05;
uniform float shift = 0.0;
uniform float high = 11.0;  // metres, round an area of 26 m; a smaller one has a lower wall
instance uniform float opacity = 1.0;
varying vec3 world;

void vertex() {
	float a = UV.x * TAU, up = UV.y, n = textureLod(noise, vec2(UV.x * 3.0 - TIME * fast, 0.2 + shift), 1.0).r;
	float r = 1.0 + (n - 0.5) * 0.07 + up * up * 0.05;
	VERTEX = vec3(cos(a) * r, 0.0, sin(a) * r);
	project_ground(VERTEX, MODEL_MATRIX);
	VERTEX.y += up * high * min(length(MODEL_MATRIX[0].xyz) / 26.0, 1.0) * (0.65 + 0.7 * n) * opacity - 0.4;
	NORMAL = normalize(vec3(cos(a), 0.25, sin(a)));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = vec2(UV.x * 7.0 - TIME * fast * 3.0 + shift, UV.y * 0.55 - TIME * 0.05 + UV.x * 2.0);
	float a = texture(noise, q).r, b = texture(noise, q * vec2(3.0, 2.3) - vec2(TIME * fast * 2.0, 0.0)).g, n = a * 0.65 + b * 0.35;
	float edge = smoothstep(0.08, 0.80, abs(dot(normalize(NORMAL), VIEW)));  // where it turns away from the eye it has no edge
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + (vec3(a, b, n) - 0.5) * 0.9);
	ALBEDO = DUNE * vec3(1.05, 0.88, 0.70) * mix(0.60, 1.25, n);
	ROUGHNESS = 1.0;
	EMISSION = ALBEDO * ambient((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	FOG = air(world, CAMERA_POSITION_WORLD);
	ALPHA = 0.78 * edge * smoothstep(2.0, 9.0, length(VERTEX)) * opacity * smoothstep(0.24, 0.72, n + 0.25 * (1.0 - UV.y)) * smoothstep(1.0, 0.45, UV.y + (b - 0.5) * 0.5) * soft(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 1.5);
}
