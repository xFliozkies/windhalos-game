shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The light of Judgment of the Sun, seen from far away. kind 0: the pillar from the sky to the ground. 1: the great circle in the sky, its letters come from the font of Kirren (solids.gd). 2: the rays that fall out of it.
// It covers a part of what is behind it, so it stands before a bright sky as well as before a dark one.
#include "desert.gdshaderinc"
uniform int kind = 0;
uniform vec3 tint = vec3(1.0, 0.70, 0.28);
uniform float power = 1.0;
instance uniform float opacity = 1.0;
varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

float line(float r, float where, float thick) {
	float px = fwidth(r);
	return 1.0 - smoothstep(thick, thick + max(px, 0.002), abs(r - where));
}

void fragment() {
	float much = 0.0;
	vec3 c = tint;
	if (kind == 0) {
		float facing = abs(dot(normalize(NORMAL), VIEW));
		float n = 0.55 + 0.75 * texture(noise, vec2(UV.x * 2.0 + TIME * 0.05, UV.y * 2.0 + TIME * 0.45)).r * (0.6 + 0.8 * texture(noise, vec2(UV.x * 5.0, UV.y * 5.0 + TIME * 0.9)).g);
		much = pow(facing, 1.7) * n * smoothstep(1.0, 0.90, UV.y);
		much *= soft(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 1.0);
		c = mix(tint, vec3(1.0, 0.90, 0.64), pow(facing, 5.0));
	} else if (kind == 1) {
		float r = length(at), turn = atan(at.y, at.x) / TAU;
		much = max(max(line(r, 0.985, 0.012), line(r, 0.745, 0.008)), max(line(r, 0.700, 0.003), line(r, 0.36, 0.007)));
		float rays = abs(fract(turn * 16.0) - 0.5) * 2.0;  // sixteen rays, and a small sun in the middle
		much = max(much, (1.0 - smoothstep(0.0, 0.07, rays - 0.34 * (0.70 - r) / 0.34)) * step(0.36, r) * step(r, 0.70) * 0.8);
		much = max(much, (1.0 - smoothstep(0.10, 0.34, r)) * 1.1);
		much += exp(-r * 2.6) * 0.40 + 0.10 * (1.0 - smoothstep(0.85, 1.0, r));
		much *= 1.0 - smoothstep(0.99, 1.0, r);
		much *= 0.85 + 0.3 * texture(noise, at * 0.6 + TIME * 0.01).r;
	} else if (kind == 2) {
		much = pow(abs(dot(normalize(NORMAL), VIEW)), 1.2) * pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.4) * smoothstep(0.0, 0.04, UV.y + 0.02) * (0.5 + 0.8 * texture(noise, vec2(UV.x * 2.0 + TIME * 0.02, UV.y * 0.4 + TIME * 0.12)).r);
	} else {  // the letters themselves
		much = 1.0;
		c = vec3(1.0, 0.80, 0.40);
	}
	much = max(much, 0.0) * power * opacity;
	ALBEDO = c * much;
	ALPHA = clamp(much * 0.85, 0.0, 1.0);
}
