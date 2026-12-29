shader_type spatial;
render_mode cull_back, ambient_light_disabled, shadows_disabled;
// Gold that remembers: the God Shard of Memory, the ritual circle, its glyphs and the rings of the sun. lit: how strongly it shines by itself.
// It does not include desert.gdshaderinc: whatever may read the depth is drawn among the transparent things, and this is solid
#include "res://shaders/air.gdshaderinc"
instance uniform float lit = 0.4;
uniform float clear = 0.0;  // 1: the crystal. Solid gold with facets: each has its own brightness, the light of a fire inside comes through them, and their edges shine
varying vec3 at;
varying vec3 world;
varying flat vec3 facet;

float lumps(vec3 p) {  // as in desert.gdshaderinc
	return textureLod(noise, p.xy * 0.13 + p.z * 0.071, 1.0).r * 0.62 + textureLod(noise, p.zy * 0.27 + p.x * 0.113 + 0.4, 1.0).g * 0.38;
}

void vertex() {
	at = VERTEX;
	facet = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = clamp(dot(n, VIEW), 0.0, 1.0), rim = pow(1.0 - facing, 2.5);
	vec3 up = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec3 gold = mix(vec3(0.95, 0.42, 0.04), vec3(1.0, 0.60, 0.14), clamp(lit, 0.0, 1.0));
	if (clear > 0.5) {
		float own = fract(sin(dot(facet, vec3(12.9, 78.2, 37.7))) * 43.7);  // no two facets alike
		float light = smoothstep(-0.35, 0.85, dot(n, normalize(vec3(-0.70, 0.45, 0.42))));  // as from a lamp beside the eyes: one side is always bright and one dark, by day and by night
		vec3 back = reflect(-VIEW, n);
		float glint = pow(clamp(dot(back, normalize(vec3(-0.55, 0.65, 0.50))), 0.0, 1.0), 14.0);
		// the way of the eye goes on inside, bent by the facet: each shows the fire in the middle at another place
		vec3 inside = normalize((vec4(mat3(INV_VIEW_MATRIX) * refract(-VIEW, n, 0.62), 0.0) * MODEL_MATRIX).xyz);
		float past = length(cross(at * vec3(1.0, 0.45, 1.0), normalize(inside * vec3(1.0, 0.45, 1.0))));
		float heart = exp(-past * past * 260.0);
		float vein = 1.0 - smoothstep(0.0, 0.05, abs(lumps(at * 2.2 + inside * 0.8 + TIME * 0.04) - 0.5));
		float tone = clamp(light * mix(0.70, 1.15, own) + (own - 0.5) * 0.16, 0.0, 1.0);
		vec3 c = mix(vec3(0.085, 0.017, 0.001), vec3(1.0, 0.47, 0.055), tone * tone);
		ALBEDO = c * 0.24;
		METALLIC = 0.0;
		ROUGHNESS = 0.55;  // smoother, a whole facet turns white in the sun
		SPECULAR = 0.25;
		EMISSION = ALBEDO * ambient(up) + c * (0.22 + 0.62 * lit) + vec3(1.0, 0.46, 0.07) * (vein * 0.10 + heart * 0.75) * lit + vec3(1.0, 0.80, 0.42) * (glint * 0.45 + rim * 0.10) * (0.5 + 0.7 * lit);
	} else {
		ALBEDO = vec3(0.42, 0.21, 0.035);
		METALLIC = 0.0;
		ROUGHNESS = 0.28;
		SPECULAR = 0.2;
		EMISSION = ALBEDO * ambient(up) + gold * lit * 0.62;
	}
	FOG = air(world, CAMERA_POSITION_WORLD);
}
