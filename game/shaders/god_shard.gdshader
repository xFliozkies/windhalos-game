// God shard, opaque. Depth is faked by following the refracted view ray to the far faces of the known shape,
// so it needs no screen texture and no sorting. State is per instance: many shards can share one material. Works in the shard's own space: scale the node uniformly.
// Made for the forest (workshop: shard-crystal); here it stands in the light and the dust of this place.
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;
#include "air.gdshaderinc"
#include "shard_shape.gdshaderinc"

instance uniform vec3 aspect_color : source_color = vec3(1.0, 0.61, 0.29);
instance uniform float life : hint_range(0.0, 1.0) = 0.0;
/** The light sinks from the top toward exit_point and leaves there; 1 is out. */
instance uniform float drain : hint_range(0.0, 1.0) = 0.0;
/** Strength of the slow breathing of the light. */
instance uniform float pulse : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_speed = 0.22;
/** World space. Where the light leaves; shard.gd puts it on the face toward the player. */
instance uniform vec3 exit_point = vec3(0.30, 1.30, 0.55);
uniform float glow_energy = 1.0;
/** Middle of the light inside, in the space of the 3 m shard. */
uniform vec3 core_at = vec3(0.24, 0.34, 0.15);
/** Living stone: gray-beige where one looks into it, pale pinkish gray where a face is seen at a slant or turned up. */
uniform vec3 live_clear : source_color = vec3(0.99, 0.78, 0.66);
uniform vec3 live_milky : source_color = vec3(1.0, 0.825, 0.745);
/** Color of the light at its middle; warmer in the evening. */
uniform vec3 core_gold : source_color = vec3(1.0, 0.955, 0.72);
uniform vec3 dead_deep : source_color = vec3(0.215, 0.215, 0.225);
uniform vec3 dead_pale : source_color = vec3(0.585, 0.59, 0.62);
uniform vec3 soil_color : source_color = vec3(0.33, 0.26, 0.20);
/** Metres of dust above the ground line, 0 turns it off. */
uniform float soil_height = 0.10;

uniform sampler2D normal_object_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D mask_map : hint_default_white, filter_linear_mipmap_anisotropic; // AO, roughness, edge
uniform sampler2D veil_map : hint_default_black, filter_linear_mipmap, repeat_enable; // wisps, cloud, threads
uniform sampler2D grain_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

/** A word of Kirren in one face (god_shard.gd): place, axes and normal in the shard's own space; how deep it is cut, and how much it glows. */
uniform sampler2D word_map : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 word_at = vec3(0.0);
uniform vec3 word_side = vec3(1.0, 0.0, 0.0);
uniform vec3 word_up = vec3(0.0, 1.0, 0.0);
uniform vec3 word_out = vec3(0.0, 0.0, 1.0);
uniform float word_cut = 0.0;
uniform float word_hot = 0.0;
/** The word puts the stone to sleep (god_shard.gd, sleep()): a ring of light runs through it from the word, word_ran of its way; behind it the stone is clearer, as much as word_calm says. */
uniform float word_ran = 0.0;
uniform float word_ring = 0.0;
uniform float word_calm = 0.0;
/** Before the blow the light of the word lies on the faces it flies to: its place in the shard's own space, and how strong it is. */
uniform vec3 word_lamp = vec3(0.0);
uniform float word_shines = 0.0;
uniform float word_far = 2.2; // from the word to the tip, in the shard's own space

varying vec3 pos;
varying vec3 world;
varying float sunny;
varying flat vec3 eye;
varying flat float size;
varying flat vec3 leave; // exit_point in the shard's own space

void vertex() {
	pos = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mat4 own = inverse(MODEL_MATRIX);
	eye = (own * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	leave = (own * vec4(exit_point, 1.0)).xyz;
	size = length(MODEL_MATRIX[1].xyz);
}

// 1 where the shard still holds light. High and far places go first.
float held(vec3 p, float mottle) {
	if (drain <= 0.0) return 1.0;
	vec3 q = p - leave;
	q.y *= q.y > 0.0 ? 1.55 : 0.45;
	float order = pow(length(q) / length(vec2(1.0, 1.55 * (3.0 - leave.y))), 0.72) + (mottle - 0.5) * 0.30 * smoothstep(0.0, 0.1, drain);
	float r = 1.27 * (1.0 - drain);
	float left = (1.0 - smoothstep(r - 0.40, r + 0.04, order)) * smoothstep(0.0, 0.22, 1.0 - drain);
	return mix(1.0, left, smoothstep(0.0, 0.08, drain));
}

// How deep the word is cut at a place of its square, 0 to 1, and how far the next stroke is, in units of the drawing (below 0: outside).
vec2 word_deep(vec2 at) {
	float d = (textureLod(word_map, at, 0.0).r * 255.0 - 128.0) / 127.0 * 16.0;
	return vec2(smoothstep(-0.3, 3.2, d), d);
}

// A healed crack inside: a flat sheet with wisps on it, met by the ray at its true depth.
float sheet(vec3 o, vec3 d, vec4 pl, float far, vec2 shift) {
	float t = (pl.w - dot(pl.xyz, o)) / dot(pl.xyz, d);
	vec3 p = o + d * t;
	vec3 u = normalize(cross(pl.xyz, vec3(0.31, 0.95, 0.07)));
	float w = textureLod(veil_map, vec2(dot(p, u), dot(p, cross(u, pl.xyz))) * 0.62 + shift, 0.6).r;
	return w * smoothstep(0.0, 0.05, t) * smoothstep(0.0, 0.05, far - t) * exp(-1.1 * max(t, 0.0));
}

void fragment() {
	vec3 mask = texture(mask_map, UV).rgb;
	vec3 n = normalize(texture(normal_object_map, UV).xyz * 2.0 - 1.0);

	// Fine wear keeps its real size at every shard scale.
	vec3 a = abs(n);
	vec3 side = normalize(a.x > max(a.y, a.z) ? cross(n, vec3(0.0, 1.0, 0.0)) : cross(n, vec3(1.0, 0.0, 0.0)));
	vec3 up = cross(side, n);
	vec2 g = texture(grain_map, vec2(dot(pos, side), dot(pos, up)) * size * 1.6).xy * 2.0 - 1.0;
	vec3 nd = normalize(n + (side * g.x + up * g.y) * 0.13);
	vec2 word = vec2(0.0, -16.0);
	if (word_cut > 0.0 && abs(dot(pos - word_at, word_out)) < 0.03) {
		vec2 at = vec2(dot(pos - word_at, word_side) + 0.5, 0.5 - dot(pos - word_at, word_up));
		if (all(greaterThan(at, vec2(0.0))) && all(lessThan(at, vec2(1.0)))) {
			word = word_deep(at);
			// its walls catch the light
			const float e = 0.006;
			vec2 slope = vec2(word_deep(at + vec2(e, 0.0)).x - word_deep(at - vec2(e, 0.0)).x, word_deep(at - vec2(0.0, e * 0.58)).x - word_deep(at + vec2(0.0, e * 0.58)).x);
			nd = normalize(nd + (normalize(word_side) * slope.x + normalize(word_up) * slope.y) * 1.1 * word_cut);
		}
	}
	vec3 wn = normalize(mat3(MODEL_MATRIX) * nd);

	// Far side of the shard along the refracted ray.
	vec3 v = normalize(pos - eye);
	vec3 r = refract(v, n, 0.69);
	float far = 9.0, next = 9.0;
	vec3 fn = n;
	for (int i = 0; i < FACES; i++) {
		float k = dot(FACE[i].xyz, r);
		float gap = FACE[i].w - dot(FACE[i].xyz, pos);
		// Skip a face this pixel already sits on, or its rounding shows as speckle.
		if (k > 0.001 && !(gap < 0.008 && dot(FACE[i].xyz, n) > 0.2)) {
			float t = max(gap / k, 0.0);
			if (t < far) { next = far; far = t; fn = FACE[i].xyz; }
			else next = min(next, t);
		}
	}
	vec3 back = pos + r * far;
	float line = 1.0 - smoothstep(0.0, 0.035, next - far);   // far edges
	float face = 0.5 + 0.5 * dot(fn, vec3(-0.45, 0.80, 0.40)); // far faces differ in tone
	float seen = exp(-0.85 * far);
	float thin = exp(-4.5 * far);

	float veil = sheet(pos, r, vec4(0.42, 0.25, 0.872, 0.10), far, vec2(0.0))
			+ sheet(pos, r, vec4(-0.62, 0.31, 0.72, 0.36), far, vec2(0.37, 0.61))
			+ 0.8 * sheet(pos, r, vec4(0.80, -0.15, 0.58, 0.42), far, vec2(0.71, 0.13));
	float cloud = texture(veil_map, (pos.xy + r.xy * min(far, 0.35) + vec2(0.4, 0.0) * pos.z) * 0.33).g;

	// The word's ring: how far it has come, seen on the skin and once more deeper inside.
	float clear = 0.0, ring = 0.0;
	if (word_ran > 0.0) {
		float front = word_ran * (word_far + 0.10) - 0.10 * (cloud - 0.5) * min(word_ran * 5.0, 1.0);
		float skin = front - distance(pos, word_at);
		float inside = front - distance(pos + r * min(far, 0.5), word_at);
		clear = word_calm * max(smoothstep(0.0, 0.45, inside), smoothstep(0.85, 1.0, word_ran));
		if (word_ring > 0.0) {
			ring = exp(-pow(abs(skin) / (skin > 0.0 ? 0.085 : 0.02), 1.4)) + 0.7 * exp(-pow(abs(inside) / (inside > 0.0 ? 0.26 : 0.05), 1.4)) * (0.5 + veil + 0.6 * line);
			ring *= word_ring;
		}
	}

	// Dead body: smoky, lighter where thin. Lit by the scene like any other surface.
	float pale = 0.10 + 0.30 * (cloud - 0.5) + seen * (0.30 * face + 0.20 * line) + 0.55 * thin + 0.30 * veil;
	pale = clamp(pale, 0.0, 1.0);
	pale = max(pale, mask.b * (0.30 + 0.35 * cloud));
	vec3 body = mix(dead_deep, dead_pale, pale);

	// Light inside: low in the stone, seen where the refracted ray passes closest to its middle.
	float beat = 1.0 + pulse * 0.45 * sin(wind.w * TAU * pulse_speed);
	bool alive = life > 0.0 && drain < 1.0; // dead shards skip all of it
	float here = alive ? held(pos, cloud) * life : 0.0;
	// The living stone is alive by the scene alone. Faces seen at a slant or turned to the sky hide the light, as on real quartz.
	float milky = max(1.0 - smoothstep(0.28, 0.72, dot(-v, n)), smoothstep(0.56, 0.70, n.y));
	float milk = 0.78 + 0.70 * (cloud - 0.5) * (1.0 - 0.75 * clear) + 0.20 * veil * (1.0 - clear) + seen * (0.30 * (face - 0.5) + 0.22 * line) * (1.0 + 0.9 * clear) + 0.4 * thin;
	vec3 glass = mix(live_clear * clamp(milk, 0.45, 1.1), live_milky * clamp(milk + 0.18, 0.75, 1.0), milky);
	glass = mix(glass, live_milky, mask.b * 0.8);
	body = mix(body, glass, here * 0.92);
	if (alive) {
		vec3 c = mix(core_at, leave, smoothstep(0.1, 0.8, drain)); // sinks to the place it leaves by
		float t = clamp(dot(c - pos, r), 0.0, far);
		vec3 at = pos + r * t;
		vec3 q = at - c;
		// No outline of its own: it climbs further than it spreads, and clouds and wisps at two sizes eat into it.
		q *= vec3(1.0, q.y > 0.0 ? 0.62 : 1.0, 1.0);
		q.x += 0.10 * q.y;
		float d2 = dot(q, q);
		bool flat_on = abs(n.z) > abs(n.x); // patterns lie across the view from every side
		vec3 a3 = flat_on ? at : at.zyx, r3 = flat_on ? r : r.zyx;
		vec2 w = textureLod(veil_map, a3.xy * 0.55 + a3.z * vec2(0.31, 0.17) + 0.21, 0.0).gr;
		vec2 fine = textureLod(veil_map, (a3.xy + r3.xy * 0.2) * 1.35 + a3.z * vec2(-0.23, 0.41), 0.0).gr;
		float m = smoothstep(0.18, 0.80, 0.6 * w.x + 0.4 * fine.x);
		m = mix(m, 0.64, 0.30 * clear); // less smoke before the light
		fine.y = mix(fine.y, 0.40, 0.35 * clear);
		float spot = min(exp(-5.5 * d2) * (0.28 + 1.0 * m + 0.6 * fine.y), 1.0);
		float rim = exp(-1.7 * d2) * (1.0 - smoothstep(1.25, 1.95, pos.y));
		// Warm threads on two sheets inside, one behind the other.
		vec3 p = pos + r * min(far, 0.10), p2 = pos + r * min(far, 0.45);
		float thread = texture(veil_map, (flat_on ? p.xy : p.zy) * 0.62).b + 0.5 * texture(veil_map, (flat_on ? p2.xy : p2.zy) * 0.80 + 0.37).b;
		thread *= 1.0 - smoothstep(1.05, 1.95, pos.y);
		thread *= 1.0 - 0.35 * clear;
		float fades = life * beat * (1.0 - smoothstep(0.7, 1.0, drain)) * mix(1.0, 0.12, milky) * (1.0 - 0.6 * mask.b) * glow_energy;
		vec3 gold = mix(aspect_color, core_gold, 0.72);
		body *= 1.0 - 0.55 * spot * fades; // the light takes the place of the stone, so it stays gold
		EMISSION = (gold * 1.08 * spot + mix(aspect_color, gold, 0.15) * (0.30 * rim * (0.45 + 1.1 * m + 0.6 * w.y) + thread * (0.04 + 0.34 * rim))) * fades;
	}
	// The place it leaves by: brightest half way through, gone at both ends.
	vec3 e = pos - leave;
	if (alive && drain > 0.0) EMISSION += mix(aspect_color, vec3(1.0, 0.93, 0.80), 0.4) * exp(-dot(e, e) * mix(16.0, 6.0, cloud)) * life * beat * smoothstep(0.0, 0.2, drain) * smoothstep(0.0, 0.2, 1.0 - drain) * (0.08 + 0.45 * cloud + 0.3 * veil) * glow_energy;

	float dust = 1.0 - smoothstep(0.0, max(soil_height, 0.001), pos.y * size - (cloud - 0.35) * soil_height * 1.5);
	dust *= step(0.0005, soil_height) * 0.8;
	vec3 c = mix(body, soil_color, dust);
	vec3 way = normalize(world - CAMERA_POSITION_WORLD), up_ = reflect(way, wn);
	float slant = pow(1.0 - max(dot(-way, wn), 0.0), 4.0);
	float open = mix(1.0, mask.r, 0.8);
	sunny = clamp((dot(wn, sun_dir.xyz) + 0.10) / 1.10, 0.0, 1.0) * mix(1.0, mask.r, 0.4);
	c *= 1.0 - 0.72 * word.x * word_cut;
	open *= 1.0 - 0.6 * word.x * word_cut;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	EMISSION = EMISSION * (1.0 - dust) + c * ambient(wn) * open + mix(sky_color(vec3(up_.x, max(up_.y, 0.02), up_.z)), dust_color.rgb + shard_light.rgb * 0.12, 0.8 * storm.w) * (0.045 + 0.30 * slant) * open * (1.0 - dust);  // polished: the sky lies on it, or the dust it stands in
	if (word_shines > 0.0) {
		vec3 to = word_lamp - pos;
		float away2 = dot(to, to);
		EMISSION += mix(aspect_color, vec3(1.0, 0.86, 0.72), 0.35) * (0.35 + body) * max(dot(nd, to) / sqrt(away2), 0.0) * word_shines * 0.16 / (0.12 + away2);
	}
	EMISSION += mix(aspect_color, vec3(1.0, 0.86, 0.72), 0.12 + 0.35 * clamp(ring - 0.55, 0.0, 1.0)) * ring * 0.60 * (0.5 + 0.8 * cloud);
	EMISSION += aspect_color * line * seen * 0.32 * clear; // through the clearer stone one sees its far edges
	if (word_hot > 0.0 && word.y > -15.9) {
		vec3 white = vec3(1.0, 0.86, 0.72);
		float glow = word.x * (0.75 + 0.5 * cloud) + 0.55 * exp(-word.y * word.y * 0.9);
		float halo = exp(min(word.y, 0.0) * 0.30) * smoothstep(-16.0, -11.0, word.y);
		EMISSION += (mix(aspect_color, white, clamp(0.25 + 0.55 * word_hot * glow, 0.0, 1.0)) * glow * 1.5 + aspect_color * halo * 0.45) * word_hot;
	}
	FOG = air(world, CAMERA_POSITION_WORLD);
}

void light() {
	DIFFUSE_LIGHT += sunny * ATTENUATION * LIGHT_COLOR / PI;
}
