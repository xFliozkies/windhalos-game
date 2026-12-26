// The wound in space, the same for the tears in the land (tear.gdshader) and for the edge of the void on the screen (window.gdshader)
float sq(float x) {
	return x * x;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float luck_of(int i, float seed) { // whole numbers: with a sine the end of one piece and the beginning of the next were not the same, and the edge had steps
	uint h = uint(i + 4096) * 374761393u + uint(int(seed) + 64) * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return float((h ^ (h >> 16u)) & 65535u) / 65535.0;
}

float rough(float y, float seed) { // the edge of a tear: long points, in between straight pieces
	float k = floor(y);
	int i = int(k);
	return mix(luck_of(i, seed), luck_of(i + 1, seed), y - k);
}

float bay(float y, float side, float own) { // how far the edge stands out there, 0 to 1
	return rough(y * 7.0 + own, side + 1.0) * 0.6 + rough(y * 19.0 + own, side + 4.0) * 0.4;
}

struct Wound {
	float inside; // 0 to 1
	float deep; // the way to the middle line without the teeth, negative inside
	float white; // the burning line
	float blue; // behind it
	float halo; // light on what lies round it
};

// m: the place, from the middle of the wound. half_: half as wide, half as high. round_: 0 a pointed cut, 1 a wide opening
Wound wound(vec2 m, vec2 half_all, float gap, float own, float round_, float line, sampler2D veil, float when) {
	float px = max(length(fwidth(m)) * 0.7, 1e-4), small = min(half_all.x, half_all.y);
	float long_ = smoothstep(0.0, 0.42, gap), gapes = smoothstep(0.12, 1.0, gap); // first a line, then it gapes
	bool lies = half_all.x > half_all.y * 1.2; // the large one lies on its side
	float far = max(half_all.x, half_all.y) * long_, bend_ = mix(0.72, 0.42, round_);
	float y = (lies ? m.x / half_all.x : m.y / half_all.y) / max(long_, 0.01), x = lies ? m.y : m.x, half_ = lies ? half_all.y : half_all.x;
	float side = x > 0.0 ? 1.0 : 0.0, body = pow(max(1.0 - y * y, 0.0), bend_);
	x += (rough(y * 3.0 + own, 9.0) - 0.5) * 0.30 * half_ * (1.0 - round_ * 0.7) * body; // the whole line is crooked
	float edge = half_ * gapes * body * (0.80 + 0.40 * bay(y, side, own)) + 0.004 * long_ * step(abs(y), 1.0);
	float calm = abs(x) - half_ * gapes * body; // the same without its teeth, for the glow
	float d = abs(x) - edge; // how far outside
	float steep = abs(y) < 0.97 && abs(x) > px * 2.0 ? clamp(length(vec2(dFdx(d), dFdy(d))) / px, 1.0, 5.0) : 1.0; // where the edge runs steep its line stays as thin as elsewhere
	float by = abs(y) > 1.0 ? 1e3 : abs(d); // to the edge in any direction
	for (int i = 0; i < 8; i++) {
		float to = (float(i % 4) + 0.7) * (i < 4 ? 0.016 : -0.016), y2 = y + to;
		if (abs(y2) > 1.0)
			continue;
		float e2 = half_ * gapes * pow(max(1.0 - y2 * y2, 0.0), bend_) * (0.80 + 0.40 * bay(y2, side, own));
		by = min(by, length(vec2(abs(x) - e2, to * far)));
	}
	if (abs(y) > 1.0) {
		d = length(vec2(max(d, 0.0), (abs(y) - 1.0) * far));
		by = min(by, d);
		calm = by;
	}
	float there = smoothstep(0.0, 0.04, gap), flick = 0.75 + 0.5 * texture(veil, vec2(y * 0.35 + own, when * 0.55)).r;
	Wound w;
	w.inside = smoothstep(px, -px, d) * there;
	w.deep = calm;
	w.white = exp(-sq(d / steep / (line + px))) * flick * there;
	w.blue = exp(-by / (line * 5.0)) * flick * there;
	w.halo = exp(-max(calm, 0.0) / (0.055 + 0.16 * small)) * (1.0 - w.inside) * there;
	return w;
}
