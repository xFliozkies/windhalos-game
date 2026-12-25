// The two maps of the place: fine (1 m, 2 x 2 km) and far (8 m, 16 x 16 km)
global uniform sampler2D fine_grows : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D far_grows : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D fine_light : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D far_light : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D fine_sun : filter_linear_mipmap_anisotropic,
                                    repeat_disable;  // red: angle at which the sun comes over the land, alpha: how long before 180 it goes
global uniform sampler2D far_sun : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D fine_more : filter_linear_mipmap_anisotropic,
                                     repeat_disable;  // how close the path is, how tall the meadow, flowers, wet ground
#ifndef NOISE_KNOWN
#define NOISE_KNOWN
global uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
global uniform sampler2D fine_height : filter_linear, repeat_disable;
global uniform vec4 fine_map;  // x, z of the first point, metres per point, number of points
global uniform vec4 far_map;

vec2 on(vec4 m, vec2 p) {
    return ((p - m.xy) / m.z + 0.5) / m.w;
}
float in_fine(vec2 u) {
    vec2 e = min(u, 1.0 - u);
    return smoothstep(0.004, 0.05, min(e.x, e.y));
}
float front(vec2 p) {
    return smoothstep(0.30, 0.70, textureLod(noise, (p - wind.xy * wind.w * 7.0) / 330.0, 2.0).r);
}  // the wide slow gust that runs over the land: 0 calm, 1 it blows. The same in sow.glsl and in main.gd, gust_at
