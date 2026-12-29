shader_type spatial;  // light of the memory: a beam between two points (mode 0), the bright place where it meets the ground (mode 1), or a wall that looks along "faces" (mode 2). remembrance/court.gd moves them; nothing of the real sun changes
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, skip_vertex_transform;
#include "dune.gdshaderinc"
uniform vec4 begin;                 // x, y, z; w: half its width there
uniform vec4 end;
uniform vec4 color : source_color = vec4(1.0, 0.74, 0.36, 1.0);
uniform float strong = 0.0;
uniform float mode = 0.0;
uniform float ends = 0.0;  // 1: nothing is there to end it, so it thins out into the air
uniform vec3 faces = vec3(0.0, 1.0, 0.0);
varying vec3 world;
varying vec2 q;
void vertex() {
    vec3 eye = CAMERA_POSITION_WORLD;
    q = VERTEX.xy;  // -1 to 1 across, 0 to 1 along; for the spot -1 to 1 both
    if (mode < 0.5) {
        vec3 on = mix(begin.xyz, end.xyz, VERTEX.y), way = normalize(end.xyz - begin.xyz);
        vec3 side = normalize(cross(way, eye - on) + 1e-5);
        world = on + side * VERTEX.x * mix(begin.w, end.w, VERTEX.y);
    } else if (mode > 1.5) {
        vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), faces));
        world = end.xyz + (side * VERTEX.x + cross(faces, side) * VERTEX.y) * end.w * 1.6 + faces * 0.02;
    } else {
        vec2 p = end.xz + VERTEX.xy * end.w * 1.6;
        world = vec3(p.x, max(textureLod(fine_height, on(fine_map, p), 0.0).r, 0.0) + 0.05, p.y);
        world += normalize(eye - world) * min(0.45, distance(eye, world) * 0.2);  // in front of the slabs that lie there
    }
    VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}
void fragment() {
    float d = distance(world, CAMERA_POSITION_WORLD), a;
    if (mode < 0.5) {
        float x = 1.0 - q.x * q.x, long_ = distance(begin.xyz, end.xyz), at = q.y * long_;
        float dust = texture(noise, vec2(at / 16.0 - wind.w * 0.03, q.x * 0.16 + wind.w * 0.013)).r * 0.6 + texture(noise, vec2(at / 6.0 - wind.w * 0.05, q.x * 0.3)).g * 0.4;
        a = x * x * (0.55 + 0.60 * dust) * smoothstep(0.0, 0.04, q.y) * smoothstep(1.5, 7.0, d);
        a *= mix(1.0, 0.72, smoothstep(0.85, 1.0, q.y)) * mix(1.0, 1.0 - smoothstep(0.12, 0.98, q.y), ends);
    } else {
        float r = length(q) * 1.6;
        a = (1.0 - smoothstep(0.55, 1.05, r)) * 0.42 + 0.20 * exp(-r * r * 2.2) * (1.0 - smoothstep(1.2, 1.6, r));
        a *= 0.85 + 0.3 * texture(noise, world.xz / 1.3 + wind.w * 0.02).r;
    }
    ALBEDO = color.rgb * a * strong;
    ALPHA = 1.0;
}
