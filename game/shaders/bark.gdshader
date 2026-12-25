shader_type
    spatial;  // the wood of the lone tree. UV its own baked map, UV2 and CUSTOM0.xy the bark tile laid out twice, CUSTOM0.w metres over the soil it was modelled on
render_mode specular_disabled, ambient_light_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
uniform sampler2D bake : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bark_ch : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_ar : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 bark : source_color;
uniform vec4 moss : source_color;
uniform bool plain = false;
varying vec3 world;
varying vec4 second;
varying vec3 strand;
varying float lit;
void vertex() {
    vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
    float s = length(MODEL_MATRIX[1].xyz), over = CUSTOM0.w * s;
    second = CUSTOM0;
    strand = (MODEL_MATRIX * vec4(CUSTOM1.xyz, 0.0)).xyz;
    if (!plain && over < 1.6) {
        float off = textureLod(fine_height, on(fine_map, w.xz), 0.0).r - (w.y - over);
        w.y += off * (1.0 - smoothstep(0.0, 1.6, over));
        VERTEX = (inverse(MODEL_MATRIX) * w).xyz;
    }  // roots follow the real ground, branches stay
    world = w.xyz;
}
void fragment() {
    vec3 own = plain ? vec3(0.5, 0.5, 0.8) : texture(bake, UV).xyz;
    vec2 b = own.xy * 2.0 - 1.0;
    vec3 n0 = plain ? normalize(NORMAL) : normalize(TANGENT * b.x + BINORMAL * b.y + NORMAL * sqrt(max(1.0 - dot(b, b), 0.05)));
    n0 = normalize((INV_VIEW_MATRIX * vec4(n0, 0.0)).xyz);
    vec2 u1 = plain ? UV : UV2, u2 = second.xy + vec2(0.37, 0.53);
    vec4 c1 = texture(bark_ch, u1), c2 = texture(bark_ch, u2);
    float k = plain ? 0.0 : smoothstep(0.36, 0.64, second.z + (c2.a - c1.a) * 3.2 * second.z * (1.0 - second.z));
    vec4 c = mix(c1, c2, k);
    vec2 m = mix(texture(bark_n, u1).xy, texture(bark_n, u2).xy, k) * 2.0 - 1.0;
    float deep = mix(texture(bark_ar, u1).r, texture(bark_ar, u2).r, k);
    vec3 up = normalize(strand - n0 * dot(strand, n0) + vec3(1e-4)), side = cross(up, n0);
    vec3 n = normalize(n0 + (side * m.x + up * m.y) * (plain ? 0.0 : 1.0));
    float over = second.w;
    vec3 a = c.rgb * bark.rgb * 4.63 * mix(0.72, 1.12, smoothstep(0.45, 1.0, own.z));
    float pad = smoothstep(0.35, 0.9, n0.y + (texture(noise, world.xz / 2.3 + world.y * 0.2).g - 0.5) * 1.1) * (plain ? 0.0 : 0.55);
    a = mix(a, moss.rgb * (0.6 + 0.7 * c.a), pad);
    lit = clamp((dot(n, sun_dir.xyz) + 0.08) / 1.08, 0.0, 1.0);
    ALBEDO = a;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = a * ambient(n) * own.z * mix(0.55, 1.0, deep);
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
