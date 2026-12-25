// What the light does to the skin of the stone while it leaves: rings where the first splinter came through,
// the answer that runs up to the tip, and the bright edge from which the shoal lifts off. Drawn over the stone, which stays as it is.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
#include "look.gdshaderinc"
uniform sampler2D veil_map : hint_default_black, filter_linear_mipmap, repeat_enable; // wisps, cloud, threads
uniform vec3 leave;
uniform vec3 face = vec3(0.0, 0.0, 1.0); // the face the first splinter comes through
uniform float drain = 0.0;
uniform float out_since = -1.0; // seconds since the first splinter came through
uniform float answer = -1.0; // seconds since it reached the hands
varying vec3 pos;
varying vec3 facing;

void vertex() {
	pos = VERTEX;
	facing = NORMAL;
}

float edge_at(vec3 p) {
	vec3 q = p - leave;
	q.y *= q.y > 0.0 ? 1.55 : 0.45;
	return 1.0 - (pow(length(q) / length(vec2(1.0, 1.55 * (3.0 - leave.y))), 0.72) + 0.18) / 1.27;
}

// Rings have the shape of the shard, not of water: long and pointed.
float ring_at(vec3 q) {
	vec3 up = vec3(0.3387, 0.9409, 0.0);
	float y = dot(q, up);
	float x = length(q - up * y);
	return max(x * 1.75 + max(y, 0.0) * 0.62 + max(-y, 0.0) * 0.85, abs(y) * 0.80);
}

float ring(float d, float r, float w) {
	float k = (d - r) / w;
	return k > 0.0 ? exp(-k * k * 9.0) : exp(-k * k * 0.8);
}

void fragment() {
	vec3 n = normalize(facing);
	vec2 flat_ = abs(n.z) > abs(n.x) ? pos.xy : pos.zy;
	vec3 veil = texture(veil_map, flat_ * 0.62).rgb;
	vec3 fine = texture(veil_map, flat_ * 1.9 + 0.31).rgb;
	vec3 q = pos - leave;
	float light = 0.0;
	if (out_since > -0.6 && out_since < 2.0) {
		float same = smoothstep(0.80, 0.97, dot(n, face));
		float d = ring_at(q);
		float t = max(out_since, 0.0);
		float grown = smoothstep(-0.6, 0.0, out_since);
		light += same * 1.5 * exp(-d * d * 48.0) * grown * exp(-t * 3.0); // the place glows before it opens
		for (int i = 0; i < 2; i++) {
			float s = t - float(i) * 0.30;
			if (s > 0.0) {
				light += same * ring(d, 0.80 * pow(s, 0.75), 0.050 + 0.12 * s) * exp(-1.7 * s) * (1.15 - 0.65 * float(i)) * (0.12 + 0.9 * veil.g + 0.8 * fine.b);
			}
		}
		// Behind the ring the wisps in the stone light up for a moment.
		light += same * (1.0 - smoothstep(0.0, 0.05, d - 0.80 * pow(max(t, 0.0), 0.75))) * step(0.001, t) * exp(-2.2 * t) * (0.55 * fine.b + 0.35 * veil.b + 0.25 * veil.r);
	}
	if (answer > 0.0 && answer < 1.4) {
		float d = length(q * vec3(1.0, 0.85, 1.0));
		float r = answer * 3.1;
		light += ring(d, r, 0.26) * (0.12 + 0.95 * veil.b + 0.45 * fine.b + 0.35 * veil.g * veil.g) * (1.0 - smoothstep(0.8, 1.4, answer)); // a wave of light that calls the others
	}
	if (drain > 0.0 && drain < 1.0) {
		float cloud = texture(veil_map, (pos.xy + vec2(0.4, 0.0) * pos.z) * 0.33).g;
		float k = edge_at(pos) - 0.236 * (cloud - 0.5) - drain; // above 0: still alive
		float line = exp(-sq((k - 0.004) / 0.016));
		float before = k > 0.0 ? exp(-k / 0.05) : 0.0;
		float strong = smoothstep(0.0, 0.05, drain) * (1.0 - smoothstep(0.86, 0.98, drain));
		light += strong * (line * (0.10 + 0.55 * fine.g * fine.g + 0.5 * fine.b) + before * (0.03 + 0.40 * fine.b + 0.20 * veil.b));
	}
	ALBEDO = light_color(0.35 + 0.6 * min(light, 1.2)) * light;
}
