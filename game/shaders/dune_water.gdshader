shader_type spatial;  // the water of the oasis: sky and dunes mirrored, green and clear at its edge
render_mode unshaded, shadows_disabled;
#include "dune.gdshaderinc"
uniform vec4 bed : source_color = vec4(0.45, 0.36, 0.2, 1.0);
uniform vec4 deep : source_color = vec4(0.05, 0.16, 0.15, 1.0);
uniform vec4 leaf : source_color = vec4(0.2, 0.26, 0.1, 1.0);
varying vec3 world;
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float ground(vec2 p) {
    return textureLod(fine_height, on(fine_map, p), 0.0).r;
}
void fragment() {
    vec3 eye = CAMERA_POSITION_WORLD, v = normalize(world - eye);
    float d = distance(world, eye), t = wind.w;
    vec2 p = world.xz, w = wind.xy;
    float puff = front(p);
    vec2 a = texture(noise, (p - w * t * 0.42) / 3.1).gb, b = texture(noise, (p.yx - w.yx * t * 0.30 + 3.0) / 1.7).gb;
    vec2 s = ((a - 0.5) * 0.6 + (b - 0.5) * 0.4) * mix(0.025, 0.10, puff) * mix(1.0, 0.35, smoothstep(40.0, 160.0, d));
    vec3 n = normalize(vec3(s.x, 1.0, s.y)), r = reflect(v, n);
    r.y = abs(r.y) + 0.002;
    vec3 sky = sky_color(r) + glow(r), land = sky;
    float q = 1.2, most = -1.0;
    bool hit = false;
    for (int i = 0; i < 20; i++) {
        vec3 h = world + r * q;
        vec2 u = on(fine_map, h.xz);
        vec4 g = textureLod(fine_grows, u, 2.0);
        float over = (ground(h.xz) + g.r * 1.1 - h.y) / q;  // what grows on the bank stands before the sky too
        if (over > most) {
            most = over;
            if (!hit) {
                vec3 k = mix(sand_color(h.xz), leaf.rgb, clamp(g.r * 1.2, 0.0, 1.0)) * mix(0.42, 0.90, sunlit(textureLod(fine_sun, u, 1.0).ra)) * day_tint.rgb;
                vec4 f = air(h, world);
                land = mix(k, f.rgb, f.a);
                hit = over > 0.0;
            }
        }
        q *= 1.34;
    }
    vec3 mirror = mix(sky, land, smoothstep(-0.008, 0.008, most));
    float depth = max(world.y - ground(p), 0.0), fres = 0.03 + 0.97 * pow(1.0 - max(dot(-v, n), 0.0), 5.0);
    vec3 under = mix(bed.rgb * (0.7 + 0.5 * texture(noise, p / 2.3).g), deep.rgb, 1.0 - exp(-depth * 2.4)) * day_tint.rgb;
    ALBEDO = mix(under, mirror, clamp(fres * 1.15, 0.0, 1.0)) + lamp_light(world, vec3(0.0, 1.0, 0.0)) * 0.05;
    FOG = air(world, eye);
}
