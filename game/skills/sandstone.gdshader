shader_type spatial;
render_mode ambient_light_disabled;
// The stone that a sorcerer calls up: boulders, shards, spikes, armor, the Leviathan. The models of the pack have flat colors and no pictures, so the grain comes from the noise that all land shares.
// The light of the sky comes from ambient() like on everything else here: the engine's own is switched off, without it the shaded side would be black.
#include "stone.gdshaderinc"

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	at = VERTEX * size;
	side = NORMAL;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
