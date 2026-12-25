shader_type spatial;  // the light of a magical plant on the ground round it: a disc that lies on the land, no lamp
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
#include "magic.gdshaderinc"
uniform vec4 dirt : source_color = vec4(0.424, 0.235, 0.208, 1.0);
varying flat vec3 shine;
varying vec2 out_;
varying vec2 at;
void vertex() {
    vec3 foot = MODEL_MATRIX[3].xyz;
    float d = distance(foot, CAMERA_POSITION_WORLD), size = length(MODEL_MATRIX[1].xyz);
    out_ = VERTEX.xz;
    vec2 p = foot.xz + VERTEX.xz * (1.7 + 1.1 * dark_place(foot.xz)) * size;
    at = p;
    float y = textureLod(fine_height, on(fine_map, p), 0.0).r;
    // the coarse land may lie a hand's breadth higher than the map: the disc keeps its place, but counts as a little nearer
    vec4 real = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p.x, y + 0.05, p.y, 1.0);
    vec3 there = vec3(p.x, y + 0.05, p.y), to = CAMERA_POSITION_WORLD - there;
    vec4 nearer = PROJECTION_MATRIX * VIEW_MATRIX * vec4(there + to * min(0.13 / max(length(to), 0.7), 0.5), 1.0);
    POSITION = vec4(real.xy, nearer.z / nearer.w * real.w, real.w);
    vec4 veil = air(foot, CAMERA_POSITION_WORLD);
    shine = shard_light.rgb * strength(foot) * (1.0 - veil.a) * (1.0 - smoothstep(28.0, 40.0, d));
    if (d > 40.0) POSITION = vec4(0.0, 0.0, 0.0, 1.0);
}
void fragment() {
    float r2 = dot(out_, out_);
    float grain = texture(noise, at / 0.9).g;
    ALBEDO = shine * dirt.rgb * (0.78 + 0.44 * grain) * 0.9 * pow(max(1.0 - r2, 0.0), 2.0) / (1.0 + r2 * 9.0);
    FOG = vec4(0.0);
}
