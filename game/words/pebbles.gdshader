// "tak mor" (rift.gd): it has grown still, and small stones rise a hand's breadth out of the grass, turn slowly, and fall when the land tears. The mesh is that of chips.gdshader, only its stones are drawn.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
instance uniform float age = 0.0;
instance uniform float falls = 0.0;
instance uniform float red = 0.0;
varying vec3 tone;
varying vec4 veil;
global uniform sampler2D fine_height : filter_linear, repeat_disable;
global uniform sampler2D isle_height : filter_linear, repeat_disable;  // the same on the island, see LAND in shaders/place.gdshaderinc
global uniform vec4 fine_map;

mat3 turned(vec3 axis, float a) {
	float c = cos(a), s = sin(a), t = 1.0 - c;
	vec3 n = normalize(axis);
	return mat3(vec3(t * n.x * n.x + c, t * n.x * n.y + s * n.z, t * n.x * n.z - s * n.y), vec3(t * n.x * n.y - s * n.z, t * n.y * n.y + c, t * n.y * n.z + s * n.x), vec3(t * n.x * n.z + s * n.y, t * n.y * n.z - s * n.x, t * n.z * n.z + c));
}

void vertex() {
	float stone = step(0.25, COLOR.a) * step(COLOR.a, 0.75);
	float a = COLOR.r * TAU, far = 0.7 + 4.6 * sqrt(COLOR.g);
	vec3 p = MODEL_MATRIX[3].xyz + vec3(cos(a), 0.0, sin(a)) * far;
	p.y = (isle_set.w > 0.5 ? textureLod(isle_height, (p.xz - fine_map.xy) * fine_map.zw, 0.0) : textureLod(fine_height, (p.xz - fine_map.xy) * fine_map.zw, 0.0)).r;
	float late = 0.30 + 0.45 * COLOR.b + 0.08 * far, up = smoothstep(late, late + 1.1, age);
	float high = (0.10 + 0.55 * COLOR.b * COLOR.b) * up * (1.0 + 0.06 * sin(age * 5.0 + COLOR.r * 20.0));
	p.y += max(high - 6.5 * falls * falls, -0.1);
	mat3 spin = turned(vec3(COLOR.r, COLOR.g, COLOR.b) - 0.5, COLOR.b * 9.0 + up * (0.8 + 2.0 * COLOR.g) + falls * 6.0);
	float big = mix(0.012, 0.055, COLOR.g * COLOR.b) * stone * smoothstep(0.0, 0.1, up);
	vec3 face = normalize(spin * CUSTOM0.xyz);
	p += spin * CUSTOM0.xyz * big;
	vec3 ground = mix(vec3(0.34, 0.31, 0.25), vec3(0.36, 0.17, 0.13), red) * day_tint.rgb;
	tone = ground * (0.45 + 0.75 * max(dot(face, sun_dir.xyz), 0.0)) + glow_color * 0.20 * up * max(-face.y, 0.0);
	veil = air(p, CAMERA_POSITION_WORLD);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	ALBEDO = mix(tone, veil.rgb, veil.a);
}
