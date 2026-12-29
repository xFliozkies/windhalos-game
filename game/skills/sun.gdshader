shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// The small sun of Judgment: a ball of fire, its skin boils and rises.
#include "desert.gdshaderinc"
instance uniform float opacity = 1.0;
varying vec3 at;

void vertex() {
	at = VERTEX * 2.0;
	VERTEX *= 0.94 + 0.12 * lumps(at * 2.2 + TIME * 0.35);
}

void fragment() {
	float a = lumps(at * 3.1 + vec3(0.0, -TIME * 0.5, TIME * 0.2)), b = lumps(at.yzx * 7.0 + TIME * 0.6), n = a * 0.6 + b * 0.4;
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	vec3 c = mix(vec3(0.75, 0.16, 0.015), vec3(1.0, 0.60, 0.12), smoothstep(0.30, 0.52, n));
	ALBEDO = mix(c, vec3(1.0, 0.95, 0.70), smoothstep(0.50, 0.70, n) * facing) * mix(0.70, 1.15, facing);
}
