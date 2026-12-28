shader_type spatial;
render_mode ambient_light_disabled;
// The stone that a sorcerer calls up: boulders, shards, spikes, armor, the Leviathan. The models of the pack have flat colors and no pictures, so the grain comes from the noise that all land shares.
// The light of the sky comes from ambient() like on everything else here: the engine's own is switched off, without it the shaded side would be black.
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/lamps.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.5, 0.25, 0.06, 1.0);
uniform vec3 glows = vec3(0.0);
varying vec3 at;
varying vec3 side;
varying vec3 world;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	at = VERTEX * size;
	side = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grain(vec3 p, vec3 w) {
	return texture(noise, p.zy).r * w.x + texture(noise, p.xz).r * w.y + texture(noise, p.xy).r * w.z;
}

float relief(vec3 p, vec3 w) {
	return grain(p * 0.55, w) * 0.6 + grain(p * 2.3 + 0.37, w) * 0.4;
}

void fragment() {
	vec3 w = pow(abs(normalize(side)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 gx = dFdx(at), gy = dFdy(at);
	float h = relief(at, w), layer = 0.5 + 0.5 * sin((at.y + h * 0.35) * 26.0);
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX), r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 slope = sign(det) * ((relief(at + gx, w) - h) * r1 + (relief(at + gy, w) - h) * r2) * 0.09;  // not dFdx(h): that is the same for four pixels
	NORMAL = normalize(max(abs(det), 1e-7) * NORMAL - slope * (1.0 - smoothstep(8.0, 25.0, -VERTEX.z)));
	float bright = dot(tint.rgb, vec3(0.3, 0.59, 0.11));
	vec3 c = mix(tint.rgb, vec3(0.62, 0.42, 0.24) * mix(0.35, 1.25, smoothstep(0.0, 0.55, bright)), 0.65);
	ALBEDO = c * mix(0.55, 1.35, h) * mix(0.88, 1.08, layer);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	EMISSION = ALBEDO * (ambient(n) + lamp_light(world, n)) + glows;
	FOG = air(world, CAMERA_POSITION_WORLD);
}
