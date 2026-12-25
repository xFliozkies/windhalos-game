// Colors and form of the light, the same for everything in this effect.
uniform vec3 pale : source_color = vec3(1.0, 0.975, 0.87);
uniform vec3 gold : source_color = vec3(1.0, 0.80, 0.42);
uniform vec3 deep : source_color = vec3(0.92, 0.42, 0.16);
uniform vec3 glow_color : source_color = vec3(1.0, 0.72, 0.36);
uniform float hands_part = 0.55; // the hands are drawn at this part of their distance (hands.gd, FAR)

float sq(float x) { // never pow() of something that may be below 0: the card answers with garbage
	return x * x;
}

// 0 amber, 0.5 gold, 1 almost white
vec3 light_color(float x) {
	return mix(mix(deep, gold, smoothstep(0.05, 0.50, x)), pale, smoothstep(0.50, 1.0, x)) * (1.0 + 0.25 * max(x - 1.0, 0.0));
}

// How bright a face is that is turned away from the eye by an angle; it flashes once on the way.
float face_light(float angle) {
	return 0.16 + 0.46 * sq(max(cos(angle - 0.45), 0.0)) + 0.75 * exp(-sq((angle - 0.22) / 0.15));
}

// Near the hands everything lies in the space of the hands, or it would vanish behind them.
float near_hands(float away) {
	return mix(hands_part, 1.0, smoothstep(0.75, 1.5, away));
}

// Outline of a small shard: slanted point above, broken foot below. x: metres outside, y: width there, 0 to 1.
vec2 splinter_shape(vec2 at, vec2 half_) {
	float y = at.y / half_.y;
	float w = y > 0.42 ? (1.0 - y) / 0.58 : (y < -0.66 ? 0.92 - 0.62 * (-0.66 - y) / 0.34 : 0.96 + 0.04 * y);
	float shift = 0.22 * smoothstep(0.42, 1.0, y) * half_.x;
	float slope = y > 0.42 ? 1.0 / sqrt(1.0 + sq(half_.x / (0.58 * half_.y))) : 1.0;
	float side = (abs(at.x - shift) - half_.x * w) * slope;
	float end = abs(at.y) - half_.y;
	return vec2(max(side, end), clamp(w, 0.0, 1.0));
}

// A whole splinter as the eye sees it. at: metres from its middle; form: half width, half length, place of the ridge (-1 to 1), metres of a pixel;
// lit: light of its left face, of its right face, how much of it is there, 1 for a wide soft glow. Color is already multiplied by the coverage.
vec4 splinter_light(vec2 at, vec2 uv, vec4 form, vec4 lit, float halo, float wide_halo) {
	vec2 d = splinter_shape(at, form.xy);
	float body = clamp(0.5 - d.x / form.w, 0.0, 1.0);
	float ridge = form.z * form.x * d.y;
	float light = mix(lit.x, lit.y, clamp(0.5 + (at.x - ridge) / form.w, 0.0, 1.0));
	light += 0.35 * smoothstep(0.40, 0.46, at.y / form.y); // the faces of the point
	light += 0.55 * exp(-sq((at.x - ridge) / max(form.x * 0.16, form.w * 0.7))); // the ridge shines
	vec2 rim = 1.0 - abs(uv * 2.0 - 1.0); // no glow at the border of the picture
	float shine = exp(-max(d.x, 0.0) / mix(form.y * 0.55 + 1.5 * form.w, 0.115, lit.w)) * smoothstep(0.0, 0.5, min(rim.x, rim.y)) * mix(halo, wide_halo, lit.w);
	// Glows cover each other a little instead of adding up without end: where the shoal is dense it turns gold, never white.
	return vec4(light_color(light) * body * 0.95 + glow_color * shine * (1.0 - 0.7 * body), body * 0.92 + shine * 0.85 * (1.0 - body)) * lit.z;
}
