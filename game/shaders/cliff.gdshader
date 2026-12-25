shader_type spatial;
render_mode specular_disabled, ambient_light_disabled, cull_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
uniform sampler2D rock : filter_linear_mipmap_anisotropic, repeat_enable;  // normal x y, tone, how open it lies
uniform sampler2D close_rock : filter_linear_mipmap_anisotropic,
                               repeat_enable;  // the same, for the last steps: broken planes, a few cracks
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 soil : source_color = vec4(0.42, 0.36, 0.25, 1.0);
uniform vec4 pale : source_color;
uniform vec4 dark : source_color;
uniform vec4 rust : source_color;
uniform vec4 gold : source_color;
uniform vec4 green : source_color;
uniform float size = 48.0;
uniform float relief = 1.0;
varying vec3 world;
varying vec3 flat_n;
varying float seen;
varying float kind;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    flat_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
    kind = COLOR.r;
}
void fragment() {
    vec3 n = normalize(flat_n);
    vec2 u = UV / size;
    vec4 t = texture(rock, vec2(u.x, -u.y)), b = texture(rock, vec2(u.x, -u.y) * 0.31 + 0.37), w = texture(noise, UV / vec2(210.0, 90.0));
    vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), n) + vec3(0.0001)), up = cross(n, side);
    float d = distance(world, CAMERA_POSITION_WORLD), wall = 1.0 - smoothstep(0.35, 0.6, kind), off = smoothstep(25.0, 200.0, d),
          close = 1.0 - smoothstep(45.0, 240.0, d), touch = 1.0 - smoothstep(5.0, 24.0, d);
    vec2 m = (t.rg - 0.5) * 1.2 + (b.rg - 0.5) * mix(0.35, 1.2, off);
    float tone = t.b * 0.55 + b.b * 0.55 + (w.r - 0.5) * 0.25,
          open = min(t.a, b.a + mix(0.45, 0.15, off));  // the largest shapes are blurred close by, there they step back
    if (close > 0.0) {
        vec4 s = mix(texture(close_rock, vec2(u.x, -u.y) * 5.333), texture(close_rock, vec2(u.x, -u.y) * 4.31 + vec2(0.37, 0.61)),
                     smoothstep(0.38, 0.62, texture(noise, UV / 47.0).r));
        m += (s.rg - 0.5) * 1.5 * close;
        tone += (s.b - 0.5) * 0.8 * close;
        open *= mix(1.0, s.a, close);
    }
    if (touch > 0.0) {
        vec4 s = texture(close_rock, vec2(-u.y, u.x) * 19.0 + 0.4);
        vec2 g = texture(grain, UV * 0.9).rg - 0.5;
        m += (vec2(s.g, -s.r + 1.0) - 0.5) * 0.55 * touch + g * 0.7 * touch;
        tone += (s.b - 0.5) * 0.4 * touch;
    }
    m *= relief * wall;
    vec3 r = normalize(n + side * m.x + up * m.y);
    vec3 c = mix(dark.rgb, pale.rgb, smoothstep(0.15, 0.85, tone));
    c = mix(c, rust.rgb, smoothstep(0.55, 0.95, w.g) * 0.35);
    c *= mix(0.50, 1.0, open);
    float grassy = smoothstep(0.62, 0.86, r.y * 0.75 + kind * 0.45 + (texture(noise, world.xz / 23.0).g - 0.5) * 0.3);
    vec3 top = mix(green.rgb, gold.rgb, texture(noise, world.xz / 71.0).r) * 0.95;
    c = mix(c, top, grassy);
    if (close > 0.0) {
        vec2 q = on(fine_map, world.xz);
        float over = world.y - textureLod(fine_height, q, 0.0).r + (texture(noise, UV / vec2(13.0, 21.0)).r - 0.5) * 1.6;
        c = mix(c, c * 0.50 + soil.rgb * 0.30, (1.0 - smoothstep(-0.6, 2.4, over)) * 0.8 * close * in_fine(q));
    }  // earth and dust at the foot
    NORMAL = normalize((VIEW_MATRIX * vec4(r, 0.0)).xyz);
    ALBEDO = c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    seen = 1.0;
    EMISSION = c * (ambient(r) * mix(0.55, 1.0, open) + near_shard(world, r));
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT +=
        max(dot(NORMAL, LIGHT), 0.0) * smoothstep(0.02, 0.24, dot(normalize(flat_n), sun_dir.xyz)) * ATTENUATION * LIGHT_COLOR / PI;
}  // where the sun only grazes a wall, the shadow map would draw little stairs
