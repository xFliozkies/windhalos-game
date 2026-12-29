shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, shadows_disabled;
// The sand in the hourglass. The mesh is the whole inside of a bulb, the neck at 0. Every point above the sand is laid down on it, nearer to the middle the higher it was: so the surface closes by itself, whatever its height (runs() in arena.gd).
#include "res://shaders/air.gdshaderinc"
uniform float half_ = 1.0;
uniform float level = 0.5;  // metres from the neck to the sand
uniform float rim = 0.5;  // the radius there
uniform float lean = 0.0;  // how high the hollow or the heap is. The amount stays the same
uniform float heap = 0.0;  // 1: the lower bulb, its sand lies at the far end
uniform float runs = 0.0;  // 1: the thread between the two
varying vec3 at;

void vertex() {
	float y = VERTEX.y;
	if (runs < 0.5) {
		bool free_ = heap > 0.5 ? y < level : y > level;
		if (free_) {
			float k = heap > 0.5 ? (level - y) / max(level, 1e-4) : (y - level) / max(half_ - level, 1e-4), r = 1.0 - k;
			VERTEX.xz = normalize(VERTEX.xz) * rim * r;
			y = level + lean * (r - 0.6667);  // both: away from the neck means lower in the bulb below
			NORMAL = normalize(vec3(-normalize(VERTEX.xz + 1e-5).x * lean / max(rim, 0.05), 1.0, -normalize(VERTEX.xz + 1e-5).y * lean / max(rim, 0.05)));
			if (heap > 0.5)
				NORMAL.xz = -NORMAL.xz;
		}
		VERTEX.y = heap > 0.5 ? -y : y;
	}
	at = VERTEX;
}

void fragment() {
	float n = texture(noise, vec2(atan(at.z, at.x) * 0.9, at.y * 1.7) + at.xz * 0.8).b;
	vec3 c = vec3(0.86, 0.52, 0.20) * mix(0.72, 1.15, n);
	if (runs > 0.5)
		c *= 0.8 + 0.5 * texture(noise, vec2(UV.x * 0.4, UV.y * 0.5 + TIME * 2.3)).r;
	if (!FRONT_FACING)
		NORMAL = -NORMAL;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = c * (ambient((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) + vec3(0.42, 0.33, 0.20));
}
