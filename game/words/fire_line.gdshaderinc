// The way along which "gar" burns, the same for the ground (seam), the wall and its sparks. Players bend it while it runs (fire.gd).
#ifdef ALL_WALLS // one mesh draws every wall there is, so that the nearer one always covers the farther one
const int EACH = 20;
uniform vec3 all_points[120];
uniform vec4 walls[6]; // ends, age, dies
uniform vec4 touches[6]; // x: where somebody has touched it, y: how strongly it still flares
varying flat int which;
varying flat float ends;
varying flat float age;
varying flat float dies;
#define POINT(i) all_points[which * EACH + (i)]
#else
uniform vec3 points[20]; // on the ground, one every metre
uniform float ends = 0.0; // metres: so far it has come
uniform float age = -1.0; // seconds since it began to run; below 0 nothing burns
uniform float dies = 6.0; // and when it goes out, first here, last at the end
#define POINT(i) points[i]
#endif
const float FAST = 12.0; // metres a second. fire.gd knows these numbers
const float GOES = 0.8;

vec3 on_way(float u) {
	float x = clamp(u, 0.0, 18.999);
	int i = int(x);
	return mix(POINT(i), POINT(i + 1), x - float(i));
}

vec2 heads(float u) { // which way it runs there, x and z. Round in the corners
	int i = clamp(int(floor(u + 0.5)), 0, 19);
	vec2 a = POINT(max(i - 1, 0)).xz, b = POINT(i).xz, c = POINT(min(i + 1, 19)).xz;
	vec2 one = b - a, two = float(i) < ends ? c - b : vec2(0.0), sum = one + two;
	return dot(sum, sum) > 1e-6 ? normalize(sum) : vec2(0.0, -1.0);
}

float dies_at(float u) {
	return dies + GOES * u / max(ends, 1.0);
}

float burning(float u) { // 0 to 1
	return smoothstep(0.0, 0.10, age - u / FAST) * (1.0 - smoothstep(-0.05, 0.35, age - dies_at(u)));
}
