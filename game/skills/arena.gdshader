shader_type spatial;
render_mode ambient_light_disabled;
// The ground of the arena of Dominion: a round floor of stone slabs with rings of gold let into it, and round it nothing but sand.
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/lamps.gdshaderinc"
uniform float wide = 15.0;
varying vec3 world;
varying vec2 at;  // no desert.gdshaderinc: whatever may read the depth is drawn among the transparent things, and then no curtain of sand is seen before it

const float RINGS[6] = { 2.9, 4.35, 6.75, 8.5, 11.6, 13.65 };

void vertex() {
	at = VERTEX.xz;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float line(float r, float where, float thick, float soft_) {
	return 1.0 - smoothstep(thick, thick + soft_, abs(r - where));
}

void fragment() {
	float r = length(at), turn = atan(at.y, at.x) / TAU + 0.5, far = length(world - CAMERA_POSITION_WORLD);
	float px = max(fwidth(r), 0.004);
	float rows = 1.9, row = floor(r / rows), many = max(6.0, floor(row * 4.0) + 6.0);
	float part = turn * many + row * 0.37, slab = floor(part);
	float seam = min(fract(r / rows), 1.0 - fract(r / rows)) * rows;
	float side = min(fract(part), 1.0 - fract(part)) * r * TAU / many;
	float joint = 1.0 - smoothstep(0.012, 0.030 + px, min(seam, side));
	float own = fract(sin(slab * 12.9 + row * 78.2) * 437.5);
	float a = texture(noise, at * 0.11 + own).r, b = texture(noise, at * 0.55).g;
	vec3 stone = vec3(0.42, 0.265, 0.145) * mix(0.68, 1.12, own * 0.5 + a * 0.5) * mix(0.80, 1.15, b);
	float gold = 0.0, halo = 0.0;
	for (int i = 0; i < 6; i++) {
		gold = max(gold, line(r, RINGS[i], 0.045, px));
		halo += exp(-abs(r - RINGS[i]) * 5.5);  // the stone beside it is lit by it
	}
	float star = abs(fract(turn * 12.0) - 0.5) * 2.0;  // twelve rays between two of the rings, as on a dial
	gold = max(gold, (1.0 - smoothstep(0.0, 0.05, star * r * 0.26 - 0.10 * (11.6 - r) / 3.1)) * step(8.5, r) * step(r, 11.6));
	float drift = smoothstep(0.48, 0.72, texture(noise, at * 0.045 + vec2(TIME * 0.004, 0.0)).r + smoothstep(wide - 4.0, wide + 0.4, r) * 0.45);  // sand that has blown over it
	float outside = smoothstep(wide + 0.1, wide + 0.5, r + (b - 0.5) * 0.4);
	drift = max(drift * 0.85, outside);
	vec3 sand = vec3(0.70, 0.40, 0.17) * mix(0.72, 1.12, texture(noise, at * 0.4).b) * (0.92 + 0.14 * sin(dot(at, vec2(8.6, 5.0)) + a * 16.0) * (1.0 - smoothstep(8.0, 30.0, far)));
	vec3 lean = vec3(texture(noise, at * 0.7).r - 0.5, 0.0, texture(noise, at * 0.7 + 0.4).g - 0.5) * 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(0.0, 1.0, 0.0) + lean), 0.0)).xyz);
	gold *= 1.0 - drift * 0.75;
	vec3 c = mix(stone * (1.0 - 0.65 * joint), sand, drift);
	c = mix(c, vec3(0.52, 0.29, 0.06), gold);
	ALBEDO = c;
	ROUGHNESS = mix(0.92, 0.35, gold);
	SPECULAR = 0.25;
	EMISSION = c * (ambient(vec3(0.0, 1.0, 0.0)) + lamp_light(world, vec3(0.0, 1.0, 0.0))) + vec3(1.0, 0.52, 0.11) * (gold * 1.05 + halo * 0.16) + sand * outside * 0.10;
	FOG = air(world, CAMERA_POSITION_WORLD);
}
