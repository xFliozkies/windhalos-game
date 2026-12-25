shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, cull_back;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
uniform vec4 gold : source_color;
uniform vec4 green : source_color;
uniform vec4 under_gold : source_color;
uniform vec4 under_green : source_color;
uniform vec4 dirt : source_color;
uniform vec4 dirt_dark : source_color;
uniform vec4 heath : source_color;
uniform vec4 heath_bud : source_color;
uniform vec4 stone : source_color;
uniform vec4 far_green : source_color;
uniform float grass_from = 40.0;
uniform float grass_to = 170.0;
uniform float bush_from = 40.0;
uniform float bush_to = 110.0;  // here the blades of grass thin out and the ground takes over their color
uniform sampler2D straw : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pebbles : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying float seen;
varying float wrap;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    vec2 p = world.xz, uf = on(fine_map, p), ur = on(far_map, p);
    float k = in_fine(uf), d = distance(world, CAMERA_POSITION_WORLD);
    vec4 g, l, m = vec4(0.0, 0.55, 0.0, 0.0);
    float open_ = 0.0;
    if (k < 1.0) {
        g = texture(far_grows, ur);
        l = texture(far_light, ur);
        open_ = sunlit(texture(far_sun, ur).ra);
    }
    if (k >= 1.0) {
        g = texture(fine_grows, uf);
        l = texture(fine_light, uf);
        m = texture(fine_more, uf);
        open_ = sunlit(texture(fine_sun, uf).ra);
    } else if (k > 0.0) {
        g = mix(g, texture(fine_grows, uf), k);
        l = mix(l, texture(fine_light, uf), k);
        m = mix(m, texture(fine_more, uf), k);
        open_ = mix(open_, sunlit(texture(fine_sun, uf).ra), k);
    }
    vec3 n;
    n.xz = l.rg * 2.0 - 1.0;
    n.y = sqrt(max(1.0 - dot(n.xz, n.xz), 0.02));
    vec4 lock = texture(noise, p / 27.0), n2 = texture(noise, p / 71.0);
    vec4 n4 = texture(noise, p / 640.0);
    float close = 1.0 - smoothstep(grass_from, grass_to, d), old = clamp(g.r + (lock.r - 0.5) * 0.35 * (1.0 - smoothstep(120.0, 600.0, d)) +
                                                                             (lock.g - 0.5) * 0.30 * (1.0 - smoothstep(50.0, 220.0, d)),
                                                                         0.0, 1.0);
    // seen from afar: the crowns of the grass in their locks, lit from one side; from close by: old straw in the dark between the blades
    vec2 st = sun_dir.xz * 0.9;
    float fade = 1.0 - smoothstep(60.0, 260.0, d);
    float to = texture(noise, (p + st) / 27.0).g - lock.g, wide = texture(noise, (p + st * 2.6) / 71.0).g - n2.g;
    vec3 tips = mix(mix(green.rgb, far_green.rgb, smoothstep(350.0, 1500.0, d) * 0.6), gold.rgb, old);
    tips *= 1.0 + (lock.g - 0.5) * 0.24 * fade + (n2.r - 0.5) * mix(0.10, 0.22, fade) + (n4.g - 0.5) * 0.16;
    tips *= 1.0 - clamp(to, -0.3, 0.5) * 0.28 * fade - clamp(wide, -0.4, 0.4) * mix(0.08, 0.22, fade);
    vec3 c = tips;
    float worn = 0.0;
    vec3 bump_ = vec3(0.0);
    if (close > 0.0) {
        vec4 s1 = texture(straw, p / 2.6), s2 = texture(straw, p.yx / 3.7 + 0.37);
        float s = clamp((max(s1.r, s2.r * 0.85) - 0.45) * 1.7 + 0.45, 0.0, 1.2);
        vec3 under = mix(mix(under_green.rgb, under_gold.rgb, old), under_green.rgb * 1.1, s1.b * 0.6) * (0.35 + 1.15 * s);
        under = mix(under, mix(tips, green.rgb, 0.5) * (0.40 + 0.60 * s), smoothstep(0.35, 0.9, m.r) * 0.75 + 0.10);
        c = mix(tips, under, close);
    }
    float bush = smoothstep(0.05, 0.75, g.b) * smoothstep(0.22, 0.66, lock.r * 0.4 + n2.b * 0.3 + g.b * 0.45) * 0.8;
    c = mix(c, mix(heath.rgb, heath_bud.rgb, smoothstep(0.55, 0.9, lock.b)) * (0.75 + 0.5 * lock.g),
            bush * smoothstep(bush_from, bush_to, d));
    float bare = g.a * smoothstep(0.35, 0.65, g.a * 0.8 + n2.g * 0.35);
    c = mix(c, stone.rgb * (0.72 + 0.5 * lock.r), bare);
    vec4 q1 = vec4(0.5);
    if (g.g > 0.01) {
        q1 = texture(noise, p / 2.1);
        worn = smoothstep(0.36, 0.64, g.g + (q1.g - 0.5) * 0.45 + (q1.b - 0.5) * 0.25);
    }
    if (worn > 0.0) {
        float a = texture(noise, p / 6.0).r, hollow = smoothstep(0.55, 1.0, g.g);
        vec3 way = mix(dirt_dark.rgb, dirt.rgb, smoothstep(0.1, 0.8, a * 0.5 + q1.r * 0.35 + hollow * 0.25));
        float near = 1.0 - smoothstep(14.0, 45.0, d);
        vec4 pb = texture(pebbles, p / 2.2);
        vec2 so = texture(soil, p / 1.9).rg - 0.5;
        way *= 1.0 + (q1.b - 0.5) * 0.16;
        pb.a = smoothstep(0.12, 0.30, pb.b) * smoothstep(-0.03, 0.03, pb.a - 0.60 + 0.30 * hollow - (q1.r - 0.5) * 0.6);
        way = mix(way, stone.rgb * (0.70 + 0.40 * pb.b), pb.a * near);
        n.xz -= mix(so * 1.3, (pb.rg - 0.5) * 1.7, pb.a) * near * worn;
        c = mix(c, way, worn);
    }
    c = mix(c, mix(green.rgb * 0.62, dirt_dark.rgb * 0.60, worn), m.a * 0.65);  // wet at the water
    NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n), 0.0)).xyz);
    ALBEDO = c;
    seen = open_;
    wrap = 0.42 * (1.0 - max(worn, bare));  // grass catches the light on slopes that turn away from the sun as well
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = c * ambient(n) * mix(0.45, 1.0, l.a) * mix(1.0, 0.72, close * (1.0 - worn));
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += clamp((dot(NORMAL, LIGHT) + wrap) / (1.0 + wrap), 0.0, 1.0) * ATTENUATION * seen * LIGHT_COLOR / PI;
}
