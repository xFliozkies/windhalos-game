// The wind for everything that grows on Wrath. COLOR: r how far it bends (0 at the ground), g one value for each leaf or spray, b flutter, a shade.
// Everything on one place moves the same way, so a leaf never leaves its twig: the large sway follows only from the place and from r.
#ifndef NOISE_KNOWN
#define NOISE_KNOWN
global uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform float sway = 0.55;     // metres that r = 1 moves in a strong gust
uniform float flutter = 0.012; // metres a leaf trembles
uniform vec4 fade = vec4(-2.0, -1.0, 1e6, 2e6);  // this level comes between x and y metres and goes between z and w
vec3 blown(vec3 w, vec3 n, vec4 c, vec3 foot) {
    float ph = fract(dot(foot.xz, vec2(0.37, 0.73))) * 6.283, t = wind.w;
    float gust = textureLod(noise, (foot.xz - wind.xy * t * 5.5) / 83.0, 2.0).g, wave = textureLod(noise, (w.xz - wind.xy * t * 6.0) / 23.0, 1.0).r;
    float push = (gust - 0.35) * 1.1 + (wave - 0.5) * 0.7;
    vec3 way = vec3(wind.x, -0.18, wind.y) * push + vec3(0.0, 0.10, 0.0) * sin(t * 1.3 + ph + w.x * 0.35) + vec3(-wind.y, 0.0, wind.x) * 0.10 * sin(t * 0.9 + ph + w.z * 0.3);
    vec3 shake = n * c.b * flutter * (0.5 + gust) * sin(t * (6.0 + 3.0 * c.g) + c.g * 40.0);
    return w + (way * c.r * sway + shake) * wind.z;
}
vec2 levels(vec3 foot, vec3 eye, float g, float s) {   // each spray changes at its own distance
    float d = distance(foot, eye) / max(s, 0.01) + (g - 0.5) * 0.12 * distance(foot, eye) / max(s, 0.01);
    return vec2(smoothstep(fade.x, fade.y, d), smoothstep(fade.z, fade.w, d));
}
bool hidden(vec2 pixel, vec2 level) {
    float q = fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
    return q >= level.x || q < level.y;
}
