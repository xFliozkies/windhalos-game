// What all effects of the desert share: its sand, the light on it, and where the land lies behind a pixel.
#include "res://shaders/air.gdshaderinc"
const vec3 DUNE = vec3(0.628, 0.379, 0.186);  // SAND in shaders/dune.gdshaderinc
const vec3 DUSK = vec3(0.84, 0.60, 0.40);  // the light inside a desert of the skills, against that outside
instance uniform float dusk = 0.0;  // 1: this stands in such a desert
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;

float lumps(vec3 p) {  // soft lumps in space, out of the noise that all land shares
	return textureLod(noise, p.xy * 0.13 + p.z * 0.071, 1.0).r * 0.62 + textureLod(noise, p.zy * 0.27 + p.x * 0.113 + 0.4, 1.0).g * 0.38;
}

vec3 behind(vec2 uv, mat4 unproject) {  // what the eye sees there, in the space of the eye
	vec4 p = unproject * vec4(uv * 2.0 - 1.0, max(texture(depth_map, uv).r, 1e-6), 1.0);
	return p.xyz / p.w;
}

float soft(vec2 uv, mat4 unproject, float z, float wide) {  // no hard edge where an effect meets the land, and nothing sticks to the eyes
	return smoothstep(0.0, wide, z - behind(uv, unproject).z) * smoothstep(0.4, 2.2, -z);
}
