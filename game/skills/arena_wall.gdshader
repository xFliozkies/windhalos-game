shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
// The wall of the arena of Dominion. falls 1: curtains of golden sand under a glowing crest that swings up and down round the arena, wisps blow from it; over its low parts one sees the dunes. 0: the storm that runs round behind it, lower.
#include "desert.gdshaderinc"
uniform float falls = 1.0;

float crest(float u) {  // how high it stands there, 0 to 1
	return 0.50 + 0.19 * sin(u * TAU * 2.0 + 0.6 + 0.22 * sin(TIME * 0.21)) + 0.11 * sin(u * TAU * 3.0 + 2.1 + TIME * 0.05);
}

void fragment() {
	float u = UV.x, up = UV.y, top = crest(u);
	if (falls > 0.5) {
		float over = up - top;
		float a = texture(noise, vec2(u * 20.0, up * 0.045 + TIME * 0.05)).r, b = texture(noise, vec2(u * 47.0 + 0.3, up * 0.10 + TIME * 0.13)).g;
		float w = u * TAU, sway = up * 1.6 + 0.25 * sin(TIME * 0.4 + w * 4.0);  // broad folds, so that it has depth from afar
		float fold = 0.5 + 0.28 * sin(w * 23.0 + 2.2 * sin(w * 5.0) + sway) + 0.22 * sin(w * 41.0 + 1.7 * sin(w * 7.0) - sway * 0.7);
		float n = a * 0.55 + b * 0.45;
		float glow = exp(over * 5.0) * 0.75 + exp(-up * 9.0) * 0.55;  // lit by the crest from above, by the fires from below
		vec3 c = vec3(1.0, 0.47, 0.11) * mix(0.45, 1.0, smoothstep(0.3, 0.7, n)) * mix(0.30, 1.10, fold) * (0.42 + glow);
		float body = mix(0.72, 1.0, smoothstep(0.25, 0.65, n)) * smoothstep(0.015, -0.03, over);
		// what the wind takes off the crest: long strands that lean and thin out
		vec2 q = vec2(u * 9.0 - over * 1.6 - TIME * 0.05, over * 2.2 - u * 3.0 + TIME * 0.02);
		float strand = texture(noise, q * vec2(1.0, 1.6)).r * 0.6 + texture(noise, q * vec2(3.0, 3.4) + 0.3).g * 0.4;
		float wisp = smoothstep(0.42, 0.75, strand) * smoothstep(-0.02, 0.01, over) * exp(-max(over, 0.0) * 7.0) * smoothstep(1.0, 0.8, up);
		float line = exp(-abs(over + (b - 0.5) * 0.010) * 130.0);
		ALBEDO = mix(c, vec3(1.0, 0.55, 0.16) * 0.8, step(0.0, over)) + vec3(1.0, 0.72, 0.30) * line * 1.3;
		ALPHA = clamp(max(body, wisp * 0.75) + line, 0.0, 1.0);
	} else {
		float a = texture(noise, vec2(u * 7.0 - TIME * 0.11, up * 0.9 + u * 2.0)).r, b = texture(noise, vec2(u * 19.0 - TIME * 0.30, up * 2.2 - TIME * 0.05)).g;
		float n = a * 0.6 + b * 0.4;
		ALBEDO = vec3(0.46, 0.21, 0.075) * mix(0.35, 1.05, n) * (0.6 + 0.4 * exp(-up * 3.0));
		ALPHA = smoothstep(0.25, 0.65, n) * smoothstep(top * 0.72, top * 0.25, up + (n - 0.5) * 0.2) * 0.85;
	}
}
