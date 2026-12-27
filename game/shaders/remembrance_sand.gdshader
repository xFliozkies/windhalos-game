shader_type spatial;  // a false light falls to golden sand, and comes together again (remembrance/trial.gd). Each grain is one instance; where it is follows from "fallen" alone
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
instance uniform float fallen = 0.0;  // 0: the shape of the stone. 1: it lies round the foot. Over 1: gone
instance uniform float seen = 1.0;
varying float shine;
float hash(float n) {
    return fract(sin(n * 91.17 + 4.1) * 43758.5453);
}
void vertex() {
    float k = float(INSTANCE_ID), up = hash(k), turn = hash(k + 0.37) * 6.2832, out_ = sqrt(hash(k + 0.71));
    float wide = up < 0.40 ? up / 0.40 : (1.0 - up) / 0.60;  // the shape of the stone: widest a little under the middle
    vec3 a = vec3(cos(turn) * 0.13 * wide * out_, up * 0.55, sin(turn) * 0.105 * wide * out_);
    // the lowest grains go first; they turn a little as they fall
    float t = clamp(fallen * 1.75 - up * 0.75, 0.0, 1.0), way = t * t;
    float spread = 0.08 + 0.34 * hash(k + 0.53), curl = turn + way * 2.6;
    vec3 b = vec3(cos(curl) * spread, -0.28 + 0.03 * hash(k + 0.9), sin(curl) * spread);
    vec3 local = mix(a, b, vec3(smoothstep(0.0, 1.0, t), way, smoothstep(0.0, 1.0, t)));
    vec3 world = (MODEL_MATRIX * vec4(local, 1.0)).xyz;
    float size = (0.005 + 0.007 * hash(k + 0.19)) * (1.0 - smoothstep(1.0, 1.6, fallen));
    shine = 0.55 + 0.45 * hash(k + 0.61) + 0.5 * step(0.93, hash(k + floor(wind.w * 9.0) * 0.013));
    VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz + VERTEX * size;
    NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
    vec2 q = UV * 2.0 - 1.0;
    ALPHA = (1.0 - smoothstep(0.5, 1.0, length(q))) * seen;
    ALBEDO = vec3(0.95, 0.52, 0.13) * shine * 0.85;
}
