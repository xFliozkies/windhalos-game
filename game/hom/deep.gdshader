// The inside of the void: black without an end, lights at many depths, and smoke that drifts in it (space.gd). A ball round the eye.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D veil_map : filter_linear_mipmap, repeat_enable;
uniform float rush = 0.0; // 1: one flies into it, the lights are long streaks
uniform vec3 ahead = vec3(0.0, 0.0, -1.0); // where one flies to
uniform float moment = 0.0;
varying vec3 way;

uint mixed(ivec3 c, uint seed) {
	uint h = uint(c.x + 512) * 374761393u + uint(c.y + 512) * 668265263u + uint(c.z + 512) * 2147483647u + seed * 1274126177u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = (h ^ (h >> 16u)) * 2654435761u;
	return h ^ (h >> 15u);
}

vec3 stars(vec3 d, float px) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 4; i++) { // the finer, the more of them and the fainter
		float n = 5.0 * pow(1.9, float(i));
		ivec3 cell = ivec3(floor(d * n));
		uint h = mixed(cell, uint(i));
		if (h % 100u > 26u)
			continue;
		vec3 in_cell = 0.25 + 0.5 * vec3(float((h >> 7u) & 255u), float((h >> 15u) & 255u), float((h >> 23u) & 255u)) / 255.0;
		vec3 star = normalize(vec3(cell) + in_cell);
		float luck = float((h >> 11u) & 1023u) / 1023.0, off = length(d - star);
		float size = max(0.0011 * (0.6 + luck), px * 0.75), power = pow(luck, 5.0) * 2.6 + 0.16;
		power *= 0.8 + 0.2 * sin(moment * (0.6 + luck * 2.0) + luck * 40.0);
		float core = exp(-off * off / (size * size)), halo = power > 1.0 ? exp(-off / (size * 6.0)) * 0.06 : 0.0;
		float whole = 1.0 - smoothstep(0.10, 0.24, off * n); // the light of a star ends before its cell does
		vec3 f = abs(fract(d * n) - 0.5);
		halo *= 1.0 - smoothstep(0.32, 0.5, max(f.x, max(f.y, f.z)));
		sum += (core + halo) * whole * power * mix(vec3(0.55, 0.74, 1.0), vec3(1.0, 0.84, 0.62), float((h >> 5u) & 63u) / 63.0) * min(1.0, 0.0016 / size * 1.4);
	}
	return sum;
}

vec2 smoke(vec3 d, float scale, vec2 drift) { // the same picture from three sides
	vec3 w = pow(abs(d), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(veil_map, d.yz * scale + drift).rg * w.x + texture(veil_map, d.zx * scale + drift + 0.31).rg * w.y + texture(veil_map, d.xy * scale + drift + 0.67).rg * w.z;
}

void vertex() {
	way = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD;
}

void fragment() {
	vec3 d = normalize(way);
	float px = max(length(fwidth(d)) * 0.7, 1e-5);
	vec2 large = smoke(d, 0.23, vec2(moment * 0.0016, 0.0)), fine = smoke(d, 0.71, vec2(0.0, -moment * 0.0030));
	float cloud = smoothstep(0.22, 0.95, large.r * 0.75 + fine.g * 0.45), dark = smoothstep(0.25, 0.8, fine.r);
	vec3 c = vec3(0.0018, 0.0026, 0.0065);
	c += vec3(0.020, 0.052, 0.150) * cloud * cloud * (0.45 + 0.9 * fine.r) * (1.0 - 0.55 * dark * large.g);
	c += vec3(0.034, 0.016, 0.062) * pow(large.g * fine.g, 2.0) * 1.3;
	vec3 lights = vec3(0.0);
	if (rush > 0.01) {
		for (int i = 0; i < 18; i++) { // each light leaves its way from the middle of the flight behind
			float t = float(i) / 17.0;
			lights += stars(normalize(d + ahead * t * rush * 1.1), px * (1.0 + rush * 2.0)) * 0.13 * smoothstep(1.0, 0.985, dot(d, ahead));
		}
		c += vec3(0.25, 0.45, 0.95) * pow(max(dot(d, ahead), 0.0), 60.0) * rush * 0.5;
	} else {
		lights = stars(d, px);
	}
	ALBEDO = c + lights * (0.55 + 0.9 * cloud);
}
