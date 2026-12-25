shader_type spatial;  // our finished stones in the light of this place
render_mode specular_disabled, ambient_light_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D ao : filter_linear_mipmap;
uniform sampler2D grain_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_v : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color;
uniform vec4 lichen : source_color;
uniform vec4 soil : source_color;
uniform vec4 red_tint : source_color;
uniform vec4 red_lichen : source_color;
uniform vec4 red_soil : source_color;
varying vec3 world;
varying vec3 own;
varying float over;
varying float lit;
varying flat float red;
void vertex() {
    vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
    world = w.xyz;
    red = red_at(MODEL_MATRIX[3].xz);
    own = VERTEX * length(MODEL_MATRIX[0].xyz);
    over = world.y - textureLod(fine_height, on(fine_map, world.xz), 0.0).r;
}
void fragment() {
    float d = distance(world, CAMERA_POSITION_WORLD), near = 1.0 - smoothstep(3.0, 9.0, d);
    vec3 c = texture(base, UV).rgb * mix(tint.rgb, red_tint.rgb, red) * 4.63, m = texture(relief, UV).xyz * 2.0 - 1.0;
    float open = texture(ao, UV).r;
    m.z = sqrt(max(1.0 - dot(m.xy, m.xy), 0.0));
    vec3 n = normalize(TANGENT * m.x + BINORMAL * m.y + NORMAL * m.z);
    vec3 w = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
    if (near > 0.0) {
        vec3 k = pow(abs(w), vec3(4.0));
        k /= k.x + k.y + k.z;
        vec3 q = own * 2.0;
        vec2 a = texture(grain_n, q.zy).rg * 2.0 - 1.0, b = texture(grain_n, q.xz).rg * 2.0 - 1.0,
             e = texture(grain_n, q.xy).rg * 2.0 - 1.0;
        float v = texture(grain_v, q.zy).r * k.x + texture(grain_v, q.xz).r * k.y + texture(grain_v, q.xy).r * k.z;
        w = normalize(w + (vec3(0.0, a.y, a.x) * k.x + vec3(b.x, 0.0, -b.y) * k.y + vec3(e.x, e.y, 0.0) * k.z) * 0.55 * near);
        c *= 1.0 + (v - 0.5) * 0.7 * near;
    }
    vec4 big = texture(noise, world.xz / 5.0 + world.y * 0.13), fine = texture(noise, world.zy / 1.9);
    c *= 0.90 + 0.22 * big.g;
    c = mix(c, mix(lichen.rgb, red_lichen.rgb, red),
            smoothstep(0.45, 0.85, big.b * 0.6 + fine.g * 0.4) * smoothstep(0.35, 0.9, w.y) * 0.28);  // weathered a little, pale on top
    c = mix(c, c * 0.35 + mix(soil.rgb, red_soil.rgb, red) * 0.30, (1.0 - smoothstep(0.0, 0.16, over)) * 0.75);
    lit = max(dot(w, sun_dir.xyz), 0.0);
    ALBEDO = c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = c * ambient(w) * open * mix(0.55, 1.0, smoothstep(-0.05, 0.35, over)) + c * near_shard(world, w);
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
