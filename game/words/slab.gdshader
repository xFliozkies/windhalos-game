// A slab that "tak mor" has torn out of the land (rift.gd): freshly broken stone in front, the old meadow on its back, wet earth where it stood in the ground.
// The relief lies on it from three sides, in its own space, so it moves with it. The gap beside it throws its light on it.
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
#include "../shaders/air.gdshaderinc"
#include "../shaders/place.gdshaderinc"
uniform sampler2D broken : filter_linear_mipmap_anisotropic, repeat_enable; // normal x y, tone, how open it lies
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 pale : source_color;
uniform vec3 dark : source_color;
uniform vec3 rust : source_color;
uniform vec3 soil : source_color;
uniform vec3 green : source_color;
uniform vec3 gold : source_color;
uniform vec3 glow_color : source_color = vec3(1.0, 0.72, 0.36);
uniform vec4 line[64];
uniform float ends = 60.0;
uniform float strength = 0.0;
uniform float clods = 0.6; // how far crumbs of earth are scattered over the broken stone
varying vec3 at;
varying vec3 flat_;
varying vec3 world;
varying float turf;
varying float lit;

void vertex() {
	at = VERTEX * length(MODEL_MATRIX[0].xyz);
	flat_ = NORMAL;
	turf = COLOR.r;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL), near = vec3(0.0);
	float best = 1e9;
	for (int i = 0; i <= int(ends); i++) {
		vec3 off = line[i].xyz - world;
		float d = dot(off.xz, off.xz);
		if (d < best) {
			best = d;
			near = off;
		}
	}
	near.y -= 0.3;
	float d = length(near);
	lit = max(dot(n, near / max(d, 0.01)) * 0.8 + 0.2, 0.0) * exp(-max(d - 0.5, 0.0) / 0.75);
}

// relief from three sides. -> lean of the face, tone and openness
void lay(sampler2D t, float size, vec3 k, inout vec3 lean, inout vec2 tone, float much, float paints) {
	vec4 a = texture(t, at.zy / size), b = texture(t, at.xz / size + 0.31), c = texture(t, at.xy / size + 0.67);
	lean += (vec3(0.0, a.g - 0.5, a.r - 0.5) * k.x + vec3(b.r - 0.5, 0.0, b.g - 0.5) * k.y + vec3(c.rg - 0.5, 0.0) * k.z) * much;
	tone += ((a.ba - 0.5) * k.x + (b.ba - 0.5) * k.y + (c.ba - 0.5) * k.z) * paints;
}

void fragment() {
	vec3 n = normalize(flat_), k = max(pow(abs(n), vec3(5.0)) - 0.02, 0.0), lean = vec3(0.0);
	k /= k.x + k.y + k.z;
	vec2 tone = vec2(0.0);
	float d = distance(world, CAMERA_POSITION_WORLD), touch = 1.0 - smoothstep(3.0, 14.0, d);
	lay(broken, 3.1, k, lean, tone, 1.0, 0.9);
	lay(broken, 1.27, k, lean, tone, 0.75, 0.28);
	if (touch > 0.0) {
		lay(broken, 0.37, k, lean, tone, 0.5 * touch, 0.12 * touch);
		vec2 none = vec2(0.0);
		lay(grain, 0.30, k, lean, none, 0.8 * touch, 0.0);
	}
	vec4 wide = texture(noise, at.xy / 6.0 + at.z * 0.13), fine = texture(noise, at.xy / 0.9 + at.z * 0.61);
	vec3 r = normalize(n + lean * 1.25);
	vec3 c = mix(dark, pale, clamp(0.50 + tone.x * 0.95 + (wide.r - 0.5) * 0.5, 0.0, 1.0));
	c = mix(c, rust, smoothstep(0.52, 0.78, wide.g + (fine.r - 0.5) * 0.3) * 0.5);
	c *= 0.80 + 0.35 * clamp(tone.y + 0.5, 0.0, 1.0);
	// the old meadow on it, torn off at its rim; under it a hand's breadth of dark earth
	float rag = (fine.g - 0.5) * 0.7 + (wide.b - 0.5) * 0.5, sod = smoothstep(0.42, 0.52, turf + rag * 0.6), earth = smoothstep(0.16, 0.34, turf + rag * clods);
	vec3 meadow = mix(green, gold, texture(noise, world.xz / 5.0).r) * (0.55 + 0.75 * fine.b);
	c = mix(c, soil * (0.40 + 0.5 * fine.r), max(earth, 1.0 - smoothstep(0.05, 0.85, at.y + rag * 0.9)) * 0.9);
	c = mix(c, meadow, sod);
	vec3 up = normalize(mat3(MODEL_MATRIX) * r);
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = c * ambient(up) * mix(0.62, 1.0, clamp(tone.y + 0.7, 0.0, 1.0)) + (c + 0.10) * glow_color * lit * strength * 1.7 * (0.7 + 0.6 * max(dot(r, n), 0.0));
	FOG = air(world, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;
}
