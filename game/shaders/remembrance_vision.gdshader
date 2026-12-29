shader_type spatial;  // what the oasis remembers (remembrance/vision.gd): a city that stands only in the water, and three signs that light up on it. Lies a finger over the water and is hidden while nothing is shown
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
#include "dune.gdshaderinc"
uniform sampler2D city : source_color, filter_linear, repeat_disable;  // painted once by vision.gd
uniform vec4 shows = vec4(0.0);  // moon, star, sun, the city: how much of each, 0 to 1
uniform vec4 stand;              // middle of the water, and the way the eye looks over it: the city always stands on the far side
uniform vec4 signs_at;           // the middle sign: x, z; how far the others are from it, how large they are
uniform float fine = 1.0;        // 0 on the lowest setting: calmer water, the same picture
varying vec3 world;
const float FAR = 24.0;   // metres from the middle of the water to the city
const float WIDE = 19.0;  // half its width
const float HIGH = 15.5;
const float FOOT = 1.6;   // over the water: it looks over the bank
void vertex() {
    VERTEX.y += 0.012;
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float disc(vec2 p, float r) {
    return length(p) - r;
}
float moon(vec2 p) {
    return max(disc(p, 0.95), -disc(p - vec2(0.46, 0.12), 0.80));
}
float star(vec2 p) {  // five points
    float a = atan(p.x, p.y), part = 1.2566;
    a = abs(mod(a + part * 0.5, part) - part * 0.5);
    vec2 q = length(p) * vec2(sin(a), cos(a)), tip = vec2(0.0, 1.05), notch = vec2(sin(0.6283), cos(0.6283)) * 0.44, e = notch - tip;
    vec2 w = q - tip;
    float d = length(w - e * clamp(dot(w, e) / dot(e, e), 0.0, 1.0));
    return (e.x * w.y - e.y * w.x) > 0.0 ? d : -d;
}
float sun(vec2 p) {  // a ring with eight rays, the sign of the old kingdom
    float a = atan(p.x, p.y), part = 0.7854, r = length(p);
    a = abs(mod(a + part * 0.5, part) - part * 0.5);
    float ray = max(abs(r * sin(a)) - 0.15 * (1.12 - r) / 0.55, max(0.60 - r, r - 1.12));
    return min(abs(r - 0.36) - 0.12, ray);
}
vec3 deep_sky() {
    return vec3(0.05, 0.13, 0.15) * max(day_tint.rgb, vec3(0.30));
}
float lit(float d, float px) {  // the line, and the light round it
    return 1.0 - smoothstep(-px, px, d) + 0.42 * exp(-max(d, 0.0) * 5.5);
}
void fragment() {
    vec3 eye = CAMERA_POSITION_WORLD, v = normalize(world - eye);
    vec2 p = world.xz, w = wind.xy;
    float t = wind.w, depth = world.y - textureLod(fine_height, on(fine_map, p), 0.0).r;
    if (depth <= 0.0)
        discard;
    // the ripples of dune_water.gdshader, or the city would lie on the water and not in it
    float puff = front(p);
    vec2 a = texture(noise, (p - w * t * 0.42) / 3.1).gb - 0.5, b = fine > 0.5 ? texture(noise, (p.yx - w.yx * t * 0.30 + 3.0) / 1.7).gb - 0.5 : a * 0.5;
    vec2 s = (a * 0.6 + b * 0.4) * mix(0.025, 0.070, puff) * smoothstep(-0.10, 0.55, depth);
    vec3 n = normalize(vec3(s.x, 1.0, s.y)), r = reflect(v, n);
    r.y = abs(r.y) + 0.002;
    float edge = smoothstep(0.0, 0.10, depth);
    vec3 day = max(day_tint.rgb, vec3(0.30));  // at night it shines a little by itself
    vec2 ahead = stand.zw, right = vec2(-ahead.y, ahead.x);
    // where the thrown back ray meets the city
    float away = dot(stand.xy + ahead * FAR - p, ahead) / max(dot(r.xz, ahead), 0.05);
    vec3 h = world + r * away;
    vec2 uv = vec2(0.5 + 0.5 * dot(h.xz - stand.xy, right) / WIDE, 1.0 - (h.y - world.y - FOOT) / HIGH);
    vec4 c = uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0 ? textureLod(city, uv, 0.0) : vec4(0.0);
    float sides = smoothstep(0.0, 0.10, uv.x) * smoothstep(0.0, 0.10, 1.0 - uv.x) * smoothstep(0.0, 0.12, 1.0 - uv.y);
    // it comes out of the ripples in patches, like something one remembers
    float patch_ = textureLod(noise, p / 9.0 + 0.3, 1.0).r;
    float there = smoothstep(patch_ * 0.75, patch_ * 0.75 + 0.25, shows.w) * step(0.001, shows.w);
    float dim = 0.46 * there * sides;  // the sky behind it grows darker, so that it can be read also at noon
    vec3 sum = c.rgb * day * 1.06;
    float cover = c.a * sides * there * 0.93;
    vec3 color = mix(deep_sky(), sum, cover / max(cover + dim * (1.0 - cover), 0.001));
    float alpha = cover + dim * (1.0 - cover);
    // the signs lie on the water, longer than wide, so that they look right from the bank
    vec2 q = p - signs_at.xy;
    q = vec2(dot(q, right), dot(q, ahead)) + s * 1.9;
    q.y /= 1.75;
    float px = max(fwidth(q.x), fwidth(q.y)) / signs_at.w;
    // round them the water is dark, or gold would lie on gold
    vec2 round_ = q / vec2(signs_at.z + signs_at.w * 2.4, signs_at.w * 2.3);
    float pool = max(shows.x, max(shows.y, shows.z)) * (1.0 - smoothstep(0.35, 1.0, length(round_))) * 0.58;
    color = mix(color, deep_sky(), pool);
    alpha = max(alpha, pool);
    float gold = 0.0;
    if (abs(q.y) < signs_at.w * 2.2) {
        gold = lit(moon((q + vec2(signs_at.z, 0.0)) / signs_at.w), px) * shows.x;
        gold = max(gold, lit(star(q / signs_at.w), px) * shows.y);
        gold = max(gold, lit(sun((q - vec2(signs_at.z, 0.0)) / signs_at.w), px) * shows.z);
    }
    gold *= 0.90 + 0.35 * (a.x + b.y);
    float g = clamp(gold, 0.0, 1.0);
    ALBEDO = mix(color, vec3(1.0, 0.70, 0.24) * (0.72 + 0.28 * smoothstep(0.6, 1.0, gold)), g);
    ALPHA = (1.0 - (1.0 - alpha) * (1.0 - g)) * edge;
    FOG = air(world, eye);
}
