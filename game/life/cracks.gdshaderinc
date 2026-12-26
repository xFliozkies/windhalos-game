// How the own God Shard cracks and breaks. See heart.gdshader; the mesh with its seams is made by glass.gd.
uniform float own_fov = 50.0;
instance uniform float mine = 0.0; // 1: in the chest, before the own eyes: in the space of the hands, the same size whatever the field of view
instance uniform float through = 0.0; // metres: so far it shines through a body
instance uniform float wound = 0.0; // 0 whole, 1 just before it breaks
instance uniform float beat = 0.0; // the light of the heart, 0 to 1
instance uniform float fresh = 0.0; // a new crack still glows
instance uniform float burst = 0.0; // 0: it holds; above: how far the pieces have flown, 1: gone
varying flat float opens;
varying flat float inside;

vec3 rolled(vec3 v, vec3 round_, float a) {
	return v * cos(a) + cross(round_, v) * sin(a) + round_ * dot(round_, v) * (1.0 - cos(a));
}

// n: which way the facet looks, turned with its piece. -> where the point is before the eye
vec3 break_apart(vec3 vertex_, inout vec3 n, float within, vec4 piece, mat4 modelview, float time_, inout mat4 projection, inout float clip) {
	vec3 m = piece.xyz;
	float chance = piece.w;
	vec3 off = m - MIDDLE;
	vec3 out_ = normalize(off + vec3(0.01, 0.0, 0.02));
	vec3 v = vertex_ - m;
	// badly hurt, the pieces hang only loosely together and part a little with every beat
	float slack = smoothstep(0.45, 1.0, wound) * (0.035 + 0.030 * beat);
	bool hidden = within > 0.5 && slack <= 0.0 && burst <= 0.0; // whole, it is one body of glass: nothing is seen of the seams in it
	m += off * slack + out_ * 0.02 * slack * sin(time_ * 21.0 + chance * 40.0);
	if (burst > 0.0) {
		float far = 1.0 - pow(1.0 - burst, 2.6), turned = far * (3.0 + 9.0 * fract(chance * 5.1));
		vec3 round_ = normalize(vec3(chance - 0.5, fract(chance * 7.3) - 0.5, fract(chance * 13.7) - 0.45));
		v = rolled(v, round_, turned) * (1.0 - smoothstep(0.45, 1.0, burst + 0.25 * (chance - 0.5)));
		m += (out_ * (2.0 + 5.5 * fract(chance * 3.7)) + round_ * 1.6) * far - vec3(0.0, 2.4, 0.0) * burst * burst;
		n = rolled(n, round_, turned);
	}
	vec4 at = modelview * vec4(m + v, 1.0);
	if (mine > 0.5) {
		float f = 1.0 / tan(radians(own_fov) * 0.5), aspect = projection[1][1] / projection[0][0];
		projection[0][0] = f / abs(aspect);
		projection[1][1] = f * sign(projection[1][1]);
		clip = 0.3;
	} else {
		clip = near_hands(length(at.xyz));
		at.xyz *= max(1.0 - through / max(length(at.xyz), 0.01), 0.2); // along the ray of the eye: nothing moves in the picture
	}
	return hidden ? vec3(0.0, 0.0, 10.0) : at.xyz;
}

// c, cover: the glass as it would be whole. to_edge: how far the next edge of this facet is
// The glass itself stays as it is (director, 2026-12-27: no texture on it): a crack is nothing but a clean break
vec4 cracks(vec3 p, float to_edge, float px, vec3 c, float cover) {
	float from = length((p - vec3(0.55, 1.55, 0.45)) * vec3(1.0, 0.62, 1.0)); // a crack grows out of one place on the breast of the shard
	float ripe = 1.30 * pow(max(wound, 0.0), 0.72) - max(opens, 0.0) - 0.16 * from;
	float open_ = opens < 0.0 || wound < 0.005 ? 0.0 : smoothstep(0.0, 0.10, ripe);
	float run = dot(p, vec3(0.83, 1.31, 0.57));
	float wedge = abs(fract(run * 0.9) * 2.0 - 1.0) * 0.75 + abs(fract(run * 2.3 + 0.4) * 2.0 - 1.0) * 0.25; // it gapes and closes to a point, with straight sides, as glass breaks
	float wide = 0.003 + (0.012 + 0.060 * smoothstep(0.0, 0.7, ripe)) * wedge * wedge;
	float line = open_ * (1.0 - smoothstep(wide, wide + max(1.3 * px, 0.010), to_edge)); // the gap, dark
	float core = open_ * (1.0 - smoothstep(wide * 0.12, wide * 0.12 + max(px, 0.005), to_edge)); // light at its bottom
	float around = open_ * exp(-to_edge / 0.10);
	if (inside > 0.5) { // a broken face: deep red, hot while the heart beats
		float light = 0.10 + 0.42 * beat + 0.30 * exp(-to_edge / 0.05);
		c = light_color(light) * light * (0.6 + 0.4 * light);
		cover = 1.0;
	} else {
		float dark = clamp(line + 0.15 * around, 0.0, 0.96);
		c = mix(c, vec3(0.045, 0.004, 0.008), dark);
		c += light_color(0.42 + 0.5 * fresh + 0.2 * beat) * (core * (0.95 * beat * (0.35 + wound)) + (line + 0.5 * around) * fresh);
		cover = max(cover, max(dark, step(0.0001, burst) * 0.92));
	}
	return vec4(c * (1.0 + 2.2 * exp(-burst / 0.05) * step(0.0001, burst)), cover);
}
