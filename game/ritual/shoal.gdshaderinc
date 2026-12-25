// Where every splinter of light is at any moment. Nothing is remembered: the place follows from the time alone,
// so the shoal can stop, turn back, and look the same for everybody.
// The instance carries: MODEL_MATRIX[0] birth place on the stone, [1] the way out of the stone there;
// INSTANCE_CUSTOM and COLOR: four random numbers each. Lengths in the shard's own space: the stone is 3 m tall there.
#include "body.gdshaderinc"
const int WAY = 48; // points of one arm of the stream
const float RING = 1.12; // the ring in which they wind round the stone
const float LEAVES = 0.90; // height at which they leave it
uniform mat4 stone; // from the shard's own space to the world
uniform vec3 leave; // where the first splinter came out and the last ones leave, in the shard's space
uniform vec3 face = vec3(0.0, 0.0, 1.0); // the way out of the stone there
uniform vec2 front = vec2(0.0, 1.0); // x, z: toward the player, in the shard's space
uniform vec4 stream[144]; // three arms: place in the world, and half the width. 0 to the left hand, 1 to the right hand, 2 straight from the place where the first one came out
uniform vec4 bank[144]; // across the stream
uniform vec3 seat; // where the small shard grows
uniform mat3 seat_turn = mat3(1.0); // its axes, already in its present size
uniform vec3 seat_shift = vec3(0.0); // how far it has moved since the start
uniform vec4 times = vec4(4.1, 7.5, 1.75, 0.9); // the light starts to leave, the last leaves, seconds in the stream, seconds in the whirl
uniform float zoom = 1.0; // the hands have their own field of view: what is near them is so much larger for the camera
uniform float filled[33]; // part of the shoal that has reached the new shard, at 33 moments
uniform vec2 filled_from = vec2(7.5, 9.0); // the first of these moments, and how many there are in a second
uniform sampler2D homes : filter_nearest, hint_default_black; // in which shard of light the splinters go up, in the order in which they come
uniform float closes = 11.20; // the shards of light are all there and draw together
uniform float apart = 0.36; // before that they float so much farther from the middle than they will lie
uniform vec3 middle_ = vec3(0.404, 1.40, 0.0); // from this place; in a shard that has opened like a blossom it is its foot
uniform float opens = 4.9; // a further shard: light runs up the seams of the own God Shard, then it opens like a blossom
uniform float pour = 0.0; // and the light pours into it from above: so high, in metres. 0: it comes from the sides
uniform float now = 0.0; // seconds since the start; stops and runs back with the player's will
uniform float clock = 0.0; // never runs back

// The edge between gray and living stone passes a place at this part of the way. Same order as held() in god_shard.gdshader.
float edge_at(vec3 p) {
	vec3 q = p - leave;
	q.y *= q.y > 0.0 ? 1.55 : 0.45;
	float order = pow(length(q) / length(vec2(1.0, 1.55 * (3.0 - leave.y))), 0.72);
	return clamp(1.0 - (order + 0.18) / 1.27, 0.0, 1.0);
}

vec3 on_way(int arm, float s) {
	float x = clamp(s, 0.0, 1.0) * float(WAY - 1);
	int i = min(int(x), WAY - 2);
	float f = x - float(i);
	int o = arm * WAY;
	vec3 a = stream[o + max(i - 1, 0)].xyz;
	vec3 b = stream[o + i].xyz;
	vec3 c = stream[o + i + 1].xyz;
	vec3 d = stream[o + min(i + 2, WAY - 1)].xyz;
	return 0.5 * (2.0 * b + f * (c - a + f * (2.0 * a - 5.0 * b + 4.0 * c - d + f * (3.0 * (b - c) + d - a))));
}

vec3 on_bank(int arm, float s, out float wide) {
	float x = clamp(s, 0.0, 1.0) * float(WAY - 1);
	int i = min(int(x), WAY - 2);
	float f = x - float(i);
	int o = arm * WAY;
	wide = mix(stream[o + i].w, stream[o + i + 1].w, f);
	return mix(bank[o + i].xyz, bank[o + i + 1].xyz, f);
}

// The leaning middle of the stone at a height.
vec3 middle(float h) {
	return vec3(0.36 * h - 0.10, h, 0.0);
}

struct Fly {
	float out_; // seconds since it came out of the stone, negative while it is inside
	float wind; // seconds it needs round the stone
	float turn; // where it starts: angle from the player's side, to the right
	float turns; // how far round it goes, always the same way
	int arm;
	vec2 lie; // its place across the shoal: they swim in strands
	vec3 home; // its place in the new shard, in the shard's space
	vec3 along; // and the direction it lies in there
};

Fly begin_fly(inout vec3 birth, inout vec3 way_out, vec4 r, vec4 q, float t) {
	Fly f;
	float strand = floor(q.x * 12.0);
	float around = strand * 2.39996;
	float far = 0.30 + 0.62 * fract(strand * 0.618 + 0.15);
	vec2 loose = vec2(r.w, q.y) * 2.0 - 1.0;
	f.lie = vec2(cos(around), sin(around)) * far + loose * abs(loose) * 0.34;
	if (r.y > 0.84) { // the last light leaves where the first splinter came out, straight ahead
		float wide = sqrt(r.w);
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), face));
		birth = leave + (side * cos(6.28318 * q.y) * 0.40 + cross(face, side) * sin(6.28318 * q.y) * 0.60) * wide;
		way_out = face;
		f.arm = 2;
		f.out_ = t - times.y + 1.1 - 1.5 * (1.0 - wide) - 0.3 * r.x;
		f.wind = 0.35;
		f.turn = 0.0;
		f.turns = 0.0;
		return f;
	}
	float edge = edge_at(birth);
	f.out_ = t - mix(times.x, times.y, edge) - (r.x - 0.5) * 0.24;
	vec2 off = birth.xz - middle(birth.y).xz;
	f.turn = atan(front.y * off.x - front.x * off.y, dot(front, off));
	f.arm = strand < 6.0 ? 0 : 1;
	f.turns = mod((f.arm == 0 ? -1.25 : -0.40) - f.turn, 6.28318);
	if (f.turns < 1.6 * smoothstep(1.5, 2.3, birth.y)) { // whoever starts at the tip goes round at least once
		f.turns += 6.28318;
	}
	f.wind = 0.75 + f.turns / (3.1 + 1.5 * edge);
	return f;
}

float stream_start(Fly f) {
	return f.arm == 2 ? 0.05 : f.wind - 0.30;
}

float in_stream(Fly f) { // seconds
	return f.arm == 2 ? times.z * 1.15 : times.z;
}

float home_at(Fly f) { // seconds after it came out until it reaches the new shard
	return stream_start(f) + in_stream(f) + times.w;
}

// The moment at which a shard of light joins the others. turn: 0 the first, 1 the last.
float joins(float turn) {
	return closes + 0.15 * turn + 0.13;
}

// How far they still are from each other. They breathe out once more, then each shoots to its place.
float opened(float t, float turn) {
	float x = clamp((t - joins(turn)) / 0.13 + 1.0, 0.0, 1.0);
	return (apart + 0.12 * smoothstep(closes - 0.40, closes, t)) * (1.0 - x * x * x);
}

// How far a part of the own God Shard has opened, 0 to 1 and a little more. late: 0 the first to open, 1 the last; turn: when it closes.
float bloom(float t, float late, float turn) {
	float x = clamp((t - opens - 0.55 - 0.40 * late) / 1.20, 0.0, 1.0) - 1.0;
	float o = 1.0 + 2.3 * x * x * x + 1.3 * x * x; // quick, a little too far, back
	o *= 1.0 - 0.36 * smoothstep(closes - 1.9, closes - 0.3, t); // it draws together while it fills
	o += 0.13 * smoothstep(closes - 0.35, closes, t); // breathes out
	float s = clamp((t - joins(turn)) / 0.42 + 1.0, 0.0, 1.0);
	return o * (1.0 - s * s * s); // and shuts
}

float built_at(float t) {
	float k = clamp((t - filled_from.x) * filled_from.y, 0.0, 32.0);
	int i = min(int(k), 31);
	return mix(filled[i], filled[i + 1], k - float(i));
}

// Whoever arrives at a moment goes up in the shard of light that arrives at that moment.
void find_home(inout Fly f, vec4 r) {
	int last = textureSize(homes, 0).x - 1;
	float when = now - f.out_ + home_at(f);
	float x = built_at(when);
	f.home = middle_ + (texelFetch(homes, ivec2(clamp(int(x * float(last) + (r.z - 0.5) * 16.0), 0, last), 0), 0).xyz - middle_) * (1.0 + opened(when, x));
	f.along = AXIS;
}

vec3 place(vec3 birth, vec3 way_out, vec4 r, vec4 q, Fly f, float later) {
	float t = f.out_ + later;
	// Out of the stone, straight away from its face.
	vec3 p = birth + way_out * (0.006 + (0.08 + 0.07 * r.z) * smoothstep(0.0, 0.7, t));
	// Then all the same way round the stone, lower and lower, until the arm that leads to their hand.
	float x = clamp((t - 0.12) / f.wind, 0.0, 1.25);
	float e = x < 0.3 ? x * x / 0.51 : (x - 0.15) / 0.85;
	vec2 off = p.xz - middle(p.y).xz;
	float a = f.turn + (f.arm == 2 ? 0.0 : f.turns * e);
	float low = min(x, 1.0);
	float h = mix(p.y, LEAVES + 0.17 * f.lie.y, low * low * (3.0 - 2.0 * low));
	float ring = mix(length(off), RING + 0.17 * f.lie.x, smoothstep(0.0, 0.42, x)) + 0.05 * sin(3.0 * a + birth.y * 2.0) * low;
	vec2 dir = front * cos(a) + vec2(front.y, -front.x) * sin(a);
	vec3 m = middle(h);
	vec3 w = (stone * vec4(f.arm == 2 ? p : vec3(m.x + dir.x * ring, h, m.z + dir.y * ring), 1.0)).xyz;
	// Then with the stream to the hand.
	float start = stream_start(f);
	float s = (t - start) / in_stream(f);
	float wide;
	vec3 side = on_bank(f.arm, s, wide);
	vec3 mid = on_way(f.arm, s);
	vec3 ahead = normalize(on_way(f.arm, min(s, 0.99) + 0.01) - on_way(f.arm, min(s, 0.99) - 0.01) + vec3(1e-5));
	vec3 upward = cross(side, ahead);
	// The strands twist round each other.
	float twist = s * 6.5 + 0.4 * sin(clock * 0.7 + float(f.arm) * 2.0);
	vec2 c = vec2(cos(twist), sin(twist));
	vec2 lie = vec2(f.lie.x * c.x - f.lie.y * c.y, f.lie.x * c.y + f.lie.y * c.x);
	vec3 flow = mid + (side * lie.x + upward * lie.y * 0.62) * wide + seat_shift * smoothstep(0.45, 1.0, s);
	// It meanders, and neighbors move alike.
	vec3 sway = vec3(sin(mid.z * 2.1 + clock * 1.3), 0.7 * sin(mid.x * 2.6 - clock * 1.1 + 1.0), sin(mid.y * 3.0 + clock * 0.9));
	flow += wide * 0.45 * sway * (1.0 - smoothstep(0.75, 1.0, s));
	w = mix(w, flow, smoothstep(start, start + 0.55, t));
	// In the end round the first splinter, and to its place in the new shard.
	float end = start + in_stream(f);
	float z = clamp((t - (end - 0.30)) / (times.w + 0.30), 0.0, 1.0);
	// All arms turn the same way round: a whirl, not a crash.
	float spin = (1.0 - z) * (1.0 - z) * 6.4;
	vec3 goal = f.home - MIDDLE;
	float wide_ring = 0.105 * zoom * (0.75 + 0.5 * q.z) * (1.0 - smoothstep(0.0, 1.0, z));
	vec3 k = seat_turn * vec3(goal.x, goal.y * mix(0.35, 1.0, z), goal.z);
	vec3 rim = seat_turn * vec3(goal.x, 0.0, goal.z);
	k += rim / max(length(rim), 1e-5) * wide_ring + vec3(0.0, (q.y - 0.5) * 0.05 * zoom * (1.0 - z) + pour * (1.0 - z * z), 0.0);
	k.xz = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin))) * k.xz;
	w = mix(w, seat + k, smoothstep(end - 0.40, end + 0.12, t));
	return w;
}
