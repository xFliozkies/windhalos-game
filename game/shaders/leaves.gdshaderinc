// Leaves of the lone tree. COLOR: r how far the wind moves it, g one value per leaf, b open to the sky, a 1 leaf / 0 twig. NEAR/MIDDLE: sprays as instances, INSTANCE_CUSTOM = way to the middle of their bough + data. FAR: one mesh, CUSTOM1 = that middle + data.
#include "air.gdshaderinc"
#include "place.gdshaderinc"
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 deep : source_color;
uniform vec4 leaf : source_color;
uniform vec4 tip : source_color;
uniform vec4 under : source_color;
uniform vec4 twig : source_color;
uniform vec3 middle = vec3(0.0);
uniform vec4 fade = vec4(-2.0, -1.0, 1000.0, 1001.0);
varying vec3 world;
varying vec3 crown;
varying vec4 data;
varying vec2 place_;
varying vec3 lit;
varying vec4 veil;
varying flat vec2 level;
void vertex() {
#ifdef FAR
    vec3 bough = (MODEL_MATRIX * vec4(CUSTOM1.xyz, 1.0)).xyz;
    float v = CUSTOM1.w;
#else
    vec3 bough = (MODEL_MATRIX * vec4(INSTANCE_CUSTOM.rgb, 1.0)).xyz;
    float v = INSTANCE_CUSTOM.a;
#endif
    vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
    vec3 eye = CAMERA_POSITION_WORLD;
    float d = distance(bough, eye), ph = fract(dot(bough, vec3(0.37, 0.73, 0.51))) * 6.283,
          gust = textureLod(noise, (bough.xz - wind.xy * wind.w * 5.5) / 83.0, 2.0).g;
    level = vec2(smoothstep(fade.x, fade.y, d), smoothstep(fade.z, fade.w, d));
    place_ = vec2(floor(v * 0.5) / 7.0, fract(v * 0.5) * 2.0);
    float blow = front(bough.xz);
    w.xyz += (vec3(wind.x, 0.12, wind.y) * ((gust - 0.35) * (0.7 + 0.6 * blow) + (blow - 0.5) * 0.6) * 0.16 +
              (0.6 + 0.8 * blow) * vec3(sin(wind.w * 1.05 + ph), 0.5 * sin(wind.w * 1.3 + ph * 2.0), cos(wind.w * 0.83 + ph)) * 0.028) *
                 COLOR.r * COLOR.r * wind.z +
             NORMAL * COLOR.a * COLOR.r * (0.005 + 0.006 * blow) * sin(wind.w * (3.6 + COLOR.g * 1.3) + ph * 3.0 + COLOR.g * 19.0) * wind.z;
    world = w.xyz;
    crown = normalize(normalize(world - bough + vec3(0.0, 0.25, 0.0)) + 0.8 * normalize(world - middle));
    data = clamp(COLOR, 0.0, 1.0);
    veil = air(world, eye);
    VERTEX = (inverse(MODEL_MATRIX) * w).xyz;
    if (level.x <= 0.0 || level.y >= 1.0)
        VERTEX = vec3(0.0);
}
void fragment() {
    float g = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
    if (g >= level.x || g < level.y)
        discard;
    vec4 t = texture(detail, UV), r = texture(relief, UV);
    float is_leaf = step(0.5, data.a), open = data.b * (0.35 + 0.65 * place_.y);
    vec2 m = (r.rg * 2.0 - 1.0) * is_leaf * 0.5;
    vec3 n = normalize(TANGENT * m.x + BINORMAL * m.y + NORMAL);
    n = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
    vec3 s = normalize(mix(n, crown, 0.60));
    vec3 c = mix(deep.rgb, leaf.rgb, smoothstep(0.1, 0.75, open));
    c = mix(c, tip.rgb, smoothstep(0.55, 1.0, open) * smoothstep(0.25, 0.9, data.g) * 0.8);
    c *= mix(vec3(0.92, 0.98, 1.04), vec3(1.08, 1.03, 0.90), 0.6 * data.g + 0.4 * place_.x) * (0.55 + 0.45 * t.r) * (1.0 + 0.25 * t.g);
    if (!FRONT_FACING)
        c = mix(c, under.rgb * (0.6 + 0.4 * open), 0.6);
    c = mix(twig.rgb * (0.5 + 0.5 * open), c, is_leaf);
    float f = dot(s, sun_dir.xyz), back = max(-dot(n, sun_dir.xyz), 0.0) * is_leaf * (1.0 - 0.4 * t.g);
    lit = vec3(clamp((f + 0.25) / 1.25, 0.0, 1.0)) * mix(0.45, 1.0, open) + vec3(0.62, 0.66, 0.24) * back * 0.55;
    ALBEDO = c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = c * ambient(s) * mix(0.70, 1.15, open);
    FOG = veil;
}
void light() {
    DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
