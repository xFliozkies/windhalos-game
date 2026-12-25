shader_type spatial;  // the pond: sky and banks mirrored, dark in the middle, its bed showing at the edge
render_mode unshaded, shadows_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
uniform vec4 bed : source_color;
uniform vec4 deep : source_color;
uniform vec4 gold : source_color;
uniform vec4 green : source_color;
uniform vec4 cliff : source_color;
uniform float ripple = 1.0;
#define STEPS 26
#define WIDER 1.27
varying vec3 world;
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float ground(vec2 p) {
    vec2 u = on(fine_map, p);
    return all(greaterThan(u, vec2(0.001))) && all(lessThan(u, vec2(0.999))) ? textureLod(fine_height, u, 0.0).r : -50.0;
}
void fragment() {
    vec3 eye = CAMERA_POSITION_WORLD, v = normalize(world - eye);
    float d = distance(world, eye), t = wind.w;
    vec2 p = world.xz, w = wind.xy;
    float puff = smoothstep(0.40, 0.75, texture(noise, (p - w * t * 1.4) / 90.0).r);
    vec2 a = texture(noise, (p - w * t * 0.42) / 3.1).gb, b = texture(noise, (p.yx - w.yx * t * 0.30 + 3.0) / 1.7).gb,
         c = texture(noise, (p + w * t * 0.20) / 9.0).gb;
    vec2 s = ((a - 0.5) * 0.5 + (b - 0.5) * 0.35 + (c - 0.5) * 0.5) * ripple * mix(0.035, 0.12, puff) *
             mix(1.0, 0.35, smoothstep(40.0, 220.0, d));
    vec3 n = normalize(vec3(s.x, 1.0, s.y));
    vec3 r = reflect(v, n);
    r.y = abs(r.y) + 0.002;
    vec3 sky = sky_color(r), land = sky;
    float q = 1.5, cover = -1.0, most = -1.0;
    for (int i = 0; i < STEPS; i++) {
        vec3 h = world + r * q;
        float g = (ground(h.xz) - h.y) / q;
        if (g > most) {
            most = g;
            if (cover < 0.0) {
                vec2 u = on(fine_map, h.xz);
                float gd = textureLod(fine_grows, u, 1.0).r;
                vec4 l = textureLod(fine_light, u, 1.0);
                vec3 k = mix(green.rgb, gold.rgb, gd) * mix(0.50, 0.92, sunlit(textureLod(fine_sun, u, 1.0).ra));
                k = mix(k, cliff.rgb, smoothstep(0.65, 0.85, length(l.rg * 2.0 - 1.0)) * step(30.0, h.y));
                k *= day_tint.rgb;
                vec4 f = air(h, world);
                land = mix(k, f.rgb, f.a);
                cover = max(g, -0.01) > 0.0 ? 1.0 : -1.0;
            }
        }
        q *= WIDER;
    }
    vec3 mirror = mix(sky, land, smoothstep(-0.006, 0.006, most));  // soft where the land ends against the sky
    float depth = max(world.y - ground(p), 0.0), fres = 0.03 + 0.97 * pow(1.0 - max(dot(-v, n), 0.0), 5.0);
    vec3 under = mix(bed.rgb * (0.7 + 0.5 * texture(noise, p / 2.3).g), deep.rgb, 1.0 - exp(-depth * 2.2)) * day_tint.rgb;
    ALBEDO = mix(under, mirror, clamp(fres * 1.15, 0.0, 1.0));
    FOG = air(world, eye);
}
