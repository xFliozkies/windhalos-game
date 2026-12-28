shader_type spatial;  // low sand round the one who goes ahead (remembrance/guide.gd): it comes out of it, and a little of it runs along with its hem
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
#include "dune.gdshaderinc"
uniform vec4 spot;  // x, z in the world, how wide, how strong
varying vec3 world;
varying vec3 q;  // -1 to 1 on both sides, and the layer 0 to 1
void vertex() {
    q = vec3(VERTEX.xz, float(INSTANCE_ID) * 0.5);
    vec2 p = spot.xy + VERTEX.xz * spot.z;
    float roll = textureLod(noise, p / 7.0 - wind.xy * wind.w * 0.10, 1.0).r;
    float h = textureLod(fine_height, on(fine_map, p), 0.0).r;
    world = vec3(p.x, h + 0.03 + q.z * (0.10 + 0.9 * roll) * min(spot.z * 0.4, 1.0), p.y);
    VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}
void fragment() {
    vec2 c = crosswise(world.xz);
    vec2 u = vec2(c.x / 1.7 + 0.25 * sin(c.y * 1.3 + q.z * 5.0), (c.y - wind.w * (2.2 + q.z)) / 6.5 + q.z * 0.7);
    float streak = texture(noise, u).r * 0.55 + texture(noise, u * vec2(2.7, 2.3) + 0.3).g * 0.45;
    float side = 1.0 - smoothstep(0.25, 1.0, length(q.xy));
    float d = distance(world, CAMERA_POSITION_WORLD);
    float a = side * smoothstep(0.34, 0.72, streak) * (0.62 - 0.30 * q.z) * spot.w * smoothstep(0.6, 3.0, d);
    if (a < 0.004)
        discard;
    float here = sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra);
    ALBEDO = SAND * sand_tone(world.xz) * 1.25 * day_tint.rgb * (0.42 + 1.60 * here);
    ALPHA = min(a, 0.85);
    FOG = air(world, CAMERA_POSITION_WORLD);
}
