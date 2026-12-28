shader_type spatial;
render_mode cull_back, ambient_light_disabled, shadows_disabled;
// Gold that remembers: the God Shard of Memory, the ritual circle, its glyphs and the rings of the sun. lit: how strongly it shines by itself.
#include "desert.gdshaderinc"
instance uniform float lit = 0.4;
uniform float clear = 0.0;  // 1: a crystal, one looks a little into it
varying vec3 at;
varying vec3 world;

void vertex() {
	at = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), rim = pow(1.0 - facing, 2.5);
	vec3 inside = at * 6.0 - VIEW * 0.8;
	float vein = 1.0 - smoothstep(0.0, 0.14, abs(lumps(inside + TIME * 0.12) - 0.5));
	ALBEDO = mix(vec3(0.42, 0.21, 0.035), vec3(0.34, 0.15, 0.018), clear);
	METALLIC = 0.0;
	ROUGHNESS = 0.28;
	SPECULAR = 0.2;
	vec3 gold = mix(vec3(0.95, 0.42, 0.04), vec3(1.0, 0.60, 0.14), clamp(lit, 0.0, 1.0));
	EMISSION = ALBEDO * ambient((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) + gold * lit * (mix(0.62, 0.16, clear) + clear * (vein * 0.45 + rim * 0.55));
	FOG = air(world, CAMERA_POSITION_WORLD);
}
