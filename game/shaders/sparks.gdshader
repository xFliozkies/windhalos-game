// Sparks out of the cracks round the shard, as thin curved lines. A line is the way of ONE spark during one exposure of a camera, so it bends by itself and shows how fast it is.
// No memory from picture to picture: its place follows from the shared time and fixed numbers. Every player sees the same.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
#include "air.gdshaderinc"
const float SHUTTER = 0.045;  // seconds. The length of a line is speed x this
const float THIN = 0.0024;  // half its width in metres. A real spark is a few millimetres
uniform vec4 vents[12];  // the places they come from; w: how strong
varying vec2 at;
varying vec4 tone;

float rnd(uint n) {  // whole numbers: the same result on every graphics card
    n = (n << 13U) ^ n;
    n = n * (n * n * 15731U + 789221U) + 1376312589U;
    return float(n & 0x7fffffffU) / 2147483647.0;
}
vec3 way(vec4 a, vec4 b, float age) {
    float round_ = a.x * TAU, lean = a.y * 0.80, fast = mix(2.4, 12.5, a.z * a.z), tire = mix(0.22, 0.55, b.x);
    vec3 v = vec3(cos(round_) * sin(lean), cos(lean), sin(round_) * sin(lean)) * fast, blow = vec3(wind.x * 1.7, mix(0.6, 1.9, b.y), wind.y * 1.7);
    vec3 p = blow * age + (v - blow) * tire * (1.0 - exp(-age / tire));  // the air brakes it, then carries it
    float eddy = 0.40 * age * age / (age + 0.45);
    return p + vec3(sin(age * 6.1 + b.z * 40.0), 0.6 * sin(age * 7.3 + b.x * 50.0), cos(age * 5.3 + b.y * 60.0)) * eddy + vec3(sin(age * 15.0 + b.x * 30.0), 0.0, cos(age * 17.0 + b.z * 30.0)) * 0.045 * min(age * 4.0, 1.0);
}
void vertex() {  // vertex: across -1..1, along 0..1 (0: the head), which place; uv.x: only strong bursts throw it
    uint vent = uint(VERTEX.z + 0.5);
    float every = mix(3.0, 5.5, rnd(vent * 17U + 3U)), turn = wind.w / every + rnd(vent * 31U + 7U);
    uint slot = uint(floor(turn));
    float since = fract(turn) * every - 0.5 * rnd(slot * 57U + vent), power = rnd(slot * 101U + vent * 13U);
    power = (0.10 + 0.90 * power * power) * vents[vent].w * storm.w;
    vec4 a = fract(CUSTOM0 + vec4(0.6180, 0.7549, 0.5698, 0.8191) * float(slot % 997U)), b = fract(CUSTOM1 + vec4(0.3247, 0.4142, 0.7321, 0.2361) * float(slot % 991U));
    float puff = floor(a.w * 3.0), life = mix(0.35, 2.6, b.w * b.w);  // a burst is two or three puffs close after each other
    float age = since - puff * mix(0.10, 0.30, rnd(slot * 7U + vent)) - 0.10 * fract(a.w * 3.0);
    at = VERTEX.xy;
    if (age <= 0.0 || age >= life || UV.x > power) {
        VERTEX = vec3(0.0, -1000.0, 0.0);
        tone = vec4(0.0);
    } else {
        float here = max(age - VERTEX.y * SHUTTER, 0.0);
        vec3 p = way(a, b, here), go = way(a, b, here + 0.004) - p;
        p += vents[vent].xyz + vec3(a.w - 0.5, 0.0, 0.4 * (b.x - 0.5)) * 0.9;  // out of a piece of the crack, not out of one point
        vec3 eye = p - CAMERA_POSITION_WORLD;
        float d = length(eye), px = 2.0 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y), w = THIN * mix(0.6, 1.8, b.y * b.y), shown = max(w, 0.95 * px);  // never under one pixel, weaker instead
        float left = age / life, heat = exp(-left * 1.5) * (1.0 - smoothstep(0.70, 1.0, left)) * mix(1.0, 0.62, VERTEX.y);  // the tail is cooler than the head
        vec3 c = mix(vec3(0.55, 0.05, 0.02), mix(vec3(1.0, 0.27, 0.06), vec3(1.0, 0.70, 0.36), smoothstep(0.50, 0.95, heat)), smoothstep(0.08, 0.50, heat));
        float glimmer = 0.7 + 0.6 * rnd(uint(age * 22.0) + uint(a.x * 65535.0));
        tone = vec4(c * (0.5 + 3.6 * heat * heat) * glimmer * min(1.0, 2.6 * w / shown) * (1.0 - smoothstep(60.0, 120.0, d)), 1.0);
        VERTEX = p + normalize(cross(go, eye)) * VERTEX.x * shown * 7.0;  // seven times wider: room for its glow
    }
}
void fragment() {
    float r = abs(at.x) * 7.0, end = 1.0 - at.y * at.y;
    ALBEDO = tone.rgb * end * (exp(-r * r) + 0.13 * exp(-r * 0.5) * (1.0 - smoothstep(4.5, 7.0, r)));  // a soft profile: a line with hard edges falls apart into beads
    ALPHA = 0.0;  // this blend: 0 adds light, 1 covers
    FOG = vec4(0.0);
}
