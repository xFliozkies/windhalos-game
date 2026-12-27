shader_type spatial;  // a gust that somebody has called (remembrance/desert.gd): sand that runs low over the ground along the trail and uncovers it
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
#include "dune.gdshaderinc"
uniform vec4 lane;       // from x, z to x, z
uniform float run = 0.0;  // metres its front has made
uniform float strong = 0.0;
const float HALF = 4.2;
varying vec3 world;
varying vec3 q;  // metres along and across, and the layer 0 to 1
void vertex() {
    vec2 go = lane.zw - lane.xy;
    float long_ = length(go);
    go /= long_;
    q = vec3(VERTEX.x * (long_ + 6.0) - 3.0, VERTEX.z * HALF, float(INSTANCE_ID) * 0.5);
    vec2 p = lane.xy + go * q.x + vec2(-go.y, go.x) * q.y;
    float roll = textureLod(noise, vec2((q.x - run) / 23.0, q.y / 17.0), 1.0).r;
    float h = textureLod(fine_height, on(fine_map, p), 0.0).r;
    world = vec3(p.x, h + 0.04 + q.z * (0.25 + 1.1 * roll), p.y);
    VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}
void fragment() {
    float back = run - q.x;  // how far behind the front
    float body = smoothstep(-0.5, 2.5, back) * (1.0 - smoothstep(3.0, 11.0, back));
    float side = 1.0 - smoothstep(0.35, 1.0, abs(q.y) / HALF);
    vec2 u = vec2((q.x - run * 1.6) / 19.0 + q.z * 0.7, (q.y + 0.5 * sin(q.x * 0.6 + q.z * 5.0)) / 3.4);
    float streak = texture(noise, u).r * 0.55 + texture(noise, u * vec2(2.7, 2.3) + 0.3).g * 0.45;
    float d = distance(world, CAMERA_POSITION_WORLD);
    float a = body * side * smoothstep(0.34, 0.72, streak) * (0.62 - 0.30 * q.z) * strong * smoothstep(0.6, 3.0, d);
    if (a < 0.004)
        discard;
    float here = sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra);
    ALBEDO = SAND * sand_tone(world.xz) * 1.25 * day_tint.rgb * (0.42 + 0.80 * here);
    ALPHA = min(a, 0.85);
    FOG = air(world, CAMERA_POSITION_WORLD);
}
