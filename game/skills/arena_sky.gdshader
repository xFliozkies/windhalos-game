shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
// The dusk over the arena of Dominion: a deep blue sky with the last light at its rim, some stars, and three rows of high dunes, one side of each still lit.
#include "res://shaders/air.gdshaderinc"
varying vec3 way;

void vertex() {
	way = VERTEX;
}

vec2 ridge(float turn, float often, float seed_) {  // how high the dunes of one row stand there (0 to 1), and how far to the side of its top this is
	float w = turn * TAU, bent = 0.17 * sin(w * 2.0 + seed_ * 9.0) + 0.09 * sin(w * 3.0 + seed_ * 23.0);  // some broad, some narrow
	float x = fract(turn * often + bent + seed_) - 0.5;
	float size = 0.72 + 0.28 * sin(w * 2.0 + seed_ * 31.0) * cos(w + seed_ * 5.0);
	return vec2((1.0 - smoothstep(0.0, 1.0, abs(x) * 2.0 * 0.92 + 0.04)) * size + 0.16 * (1.0 - abs(x) * 2.0) * size, x);
}

void fragment() {
	vec3 d = normalize(way);
	float up = d.y, turn = atan(d.z, d.x) / TAU;
	float west = 0.5 + 0.5 * dot(normalize(d.xz), normalize(vec2(0.35, -0.94)));
	vec3 c = mix(vec3(0.052, 0.080, 0.205), vec3(0.008, 0.013, 0.045), smoothstep(0.02, 0.75, up));
	c += vec3(0.42, 0.17, 0.055) * exp(-max(up, 0.0) * 9.0) * mix(0.16, 1.0, west * west);
	c += vec3(0.05, 0.035, 0.07) * exp(-max(up, 0.0) * 4.0) * west;
	vec2 grid = vec2(turn * 220.0, asin(clamp(up, -1.0, 1.0)) * 70.0), cell = floor(grid);
	float luck = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5);
	vec2 off = fract(grid) - 0.5 - (vec2(fract(luck * 37.0), fract(luck * 91.0)) - 0.5) * 0.6;
	c += vec3(0.75, 0.82, 1.0) * step(0.955, luck) * (1.0 - smoothstep(0.02, 0.14, length(off))) * smoothstep(0.08, 0.35, up) * (0.6 + 0.4 * sin(TIME * 2.0 + luck * 60.0));
	float veil = textureLod(noise, vec2(turn * 3.0 + TIME * 0.0006, up * 2.6 + turn), 0.0).r * 0.65 + textureLod(noise, vec2(turn * 8.0 + TIME * 0.001, up * 6.0), 0.0).g * 0.35;  // long clouds, their lower ones still violet
	veil = smoothstep(0.50, 0.78, veil) * smoothstep(0.95, 0.25, up);
	c = mix(c, mix(vec3(0.045, 0.050, 0.120), vec3(0.34, 0.12, 0.17), exp(-max(up - 0.18, 0.0) * 6.0) * west), veil * 0.65);
	for (int i = 0; i < 3; i++) {  // the farthest first
		float near = float(i) * 0.5, high = mix(0.34, 0.16, near);
		vec2 row = ridge(turn, 4.0 + float(i), 0.17 + float(i) * 0.23);
		float top = 0.03 + high * (0.30 + 0.70 * row.x), below = max(top - up, 0.0) / high;
		float on = smoothstep(0.0025, -0.0025, up - top);
		float bend = row.y - 0.10 * sin(below * 7.0) * below - below * 0.10;  // the edge between the lit side and the dark one winds down from the top
		float lit = smoothstep(-0.004, 0.012, bend) * smoothstep(0.62, 0.05, below) * smoothstep(0.40, 0.12, row.y);
		float grain = 0.85 + 0.3 * textureLod(noise, vec2(turn * 30.0, up * 9.0), 1.0).r;
		vec3 sand = mix(vec3(0.030, 0.034, 0.085), vec3(0.040, 0.027, 0.040), near) * mix(0.8, 1.3, west);
		sand += vec3(0.34, 0.165, 0.095) * lit * grain * mix(0.35, 1.0, west);
		c = mix(c, sand, on);
	}
	ALBEDO = c;
}
