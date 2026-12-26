shader_type spatial;  // the shallow water of the rooms under the sand (remembrance/sanctuary.gd). What it mirrors is reckoned here: walls, columns and flames of a plain room. Nothing is drawn twice, and nothing else can ever be seen in it
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
uniform vec4 flames[12];    // the candles, w above 0. Nothing but candles: whatever else shines stays out of it
uniform vec4 columns[12];   // x, z, radius
uniform vec4 box;           // walls: x, z to x, z in the world
uniform float high = 6.0;
uniform vec4 round_ = vec4(0.0);  // x, z, radius: a round pool. 0: to the walls
uniform vec4 rings[8];      // x, z, how far its outermost ring has come, how strong
uniform vec4 stone : source_color = vec4(0.62, 0.47, 0.34, 1.0);
uniform vec4 deep : source_color = vec4(0.05, 0.25, 0.26, 1.0);
uniform vec4 candle : source_color = vec4(1.0, 0.68, 0.40, 1.0);
uniform vec4 hall_up : source_color = vec4(0.30, 0.35, 0.40, 1.0);
uniform vec4 hall_down : source_color = vec4(0.33, 0.24, 0.17, 1.0);
uniform vec4 hall_air = vec4(0.030, 0.026, 0.024, 0.006);
uniform float candle_strong = 1.5;
uniform float still = 0.0;  // 1: little motion, the water stands
varying vec3 world;
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    vec3 eye = CAMERA_POSITION_WORLD, v = normalize(world - eye);
    vec2 p = world.xz;
    float d = distance(world, eye), t = wind.w * (1.0 - still), shore = 1.0;
    if (round_.z > 0.0) {
        shore = 1.0 - smoothstep(round_.z - 0.25, round_.z, distance(p, round_.xy));
        if (shore <= 0.0)
            discard;
    }
    vec2 a = texture(noise, p / 5.3 + vec2(t * 0.011, t * 0.007)).gb - 0.5, b = texture(noise, p.yx / 2.1 - vec2(t * 0.017, -t * 0.009)).gb - 0.5;
    vec2 s = (a * 0.6 + b * 0.4) * 0.055 / (1.0 + d * 0.05);
    float gold = 0.0;
    for (int i = 0; i < 8; i++) {
        if (rings[i].w <= 0.0)
            continue;
        vec2 q = p - rings[i].xy;
        float r = length(q), in_ = rings[i].z - r;  // behind the outermost
        float near = smoothstep(-0.10, 0.02, in_) * exp(-max(in_, 0.0) * 0.55) * rings[i].w;
        float wave = 0.5 + 0.5 * cos(in_ * 9.0);
        float fine = clamp(fwidth(r) * 9.0 / 3.0, 0.0, 1.0);  // far away they run together, not into dots
        gold += near * mix(wave * wave * wave * wave * wave * wave, 0.22, fine);
        s += q / max(r, 0.1) * sin(in_ * 9.0) * near * 0.05;
    }
    vec3 n = normalize(vec3(s.x, 1.0, s.y)), r = reflect(v, n);
    r.y = abs(r.y) + 0.002;
    // the room: a box with round columns in it
    vec3 far = (mix(vec3(box.x, 0.0, box.y), vec3(box.z, high, box.w), step(0.0, r)) - world) / (r + vec3(1e-5));
    float to = min(far.x, min(far.y, far.z));
    vec3 side = to == far.y ? vec3(0.0, -1.0, 0.0) : to == far.x ? vec3(-sign(r.x), 0.0, 0.0) : vec3(0.0, 0.0, -sign(r.z));
    float flat_ = dot(r.xz, r.xz);
    for (int i = 0; i < 12; i++) {
        vec2 q = p - columns[i].xy;
        float half_ = dot(q, r.xz), k = half_ * half_ - flat_ * (dot(q, q) - columns[i].z * columns[i].z);
        if (columns[i].z <= 0.0 || k <= 0.0)
            continue;
        float hit = (-half_ - sqrt(k)) / flat_;
        if (hit > 0.0 && hit < to) {
            to = hit;
            side = vec3((q + r.xz * hit) / columns[i].z, 0.0).xzy;
        }
    }
    vec3 h = world + r * to, light_ = mix(hall_down.rgb, hall_up.rgb, smoothstep(-1.0, 0.6, side.y)), here = hall_up.rgb, spark = vec3(0.0);
    for (int i = 0; i < 12; i++) {
        if (flames[i].w <= 0.0)
            continue;
        vec3 q = flames[i].xyz - h, l = flames[i].xyz - world;
        float r2 = dot(q, q), l2 = dot(l, l), edge = max(1.0 - r2 / 144.0, 0.0), beat = 0.94 + 0.06 * sin(t * 5.0 + flames[i].w * 17.0);
        light_ += candle.rgb * edge * edge * beat * candle_strong / (r2 + 0.6) * (0.18 + 0.82 * max(dot(side, q / sqrt(max(r2, 1e-4))), 0.0));
        edge = max(1.0 - l2 / 144.0, 0.0);
        here += candle.rgb * edge * edge * beat * candle_strong / (l2 + 0.6) * 0.5;
        // the flame itself, drawn out towards the eye by the small waves
        float long_ = sqrt(l2);
        vec3 m = l / long_;
        vec2 off = vec2(dot(m.xz, vec2(r.z, -r.x)) / max(length(r.xz), 0.05), m.y - r.y);
        spark += candle.rgb * exp(-off.x * off.x * 5200.0 - off.y * off.y * 90.0) * step(long_, to + 0.8) * beat * 1.3;
    }
    vec2 course = vec2((abs(side.x) > 0.7 ? h.z : h.x) * 0.9, h.y * 1.8);
    vec3 mirror = stone.rgb * light_ * (0.80 + 0.35 * texture(noise, course / 7.0).r);
    float up = max(dot(-v, n), 0.0), fres = 0.05 + 0.95 * pow(1.0 - up, 4.0);
    // light that wanders over the ground
    float net = 1.0 - abs(texture(noise, p / 3.7 + s * 2.0 + t * 0.006).r - texture(noise, p.yx / 4.3 - t * 0.005).g) * 5.0;
    vec3 under = deep.rgb * here * 1.5 + vec3(0.16, 0.42, 0.40) * here * pow(clamp(net, 0.0, 1.0), 6.0) * 0.55;
    vec3 c = mix(under, mirror, fres) + spark * (0.25 + 0.75 * fres) + vec3(1.0, 0.66, 0.24) * gold * 0.95;
    float cover = 0.55 + 0.45 * fres;
    ALPHA = clamp(cover + gold + dot(spark, vec3(0.3)), 0.0, 1.0) * shore;
    ALBEDO = c;
    FOG = vec4(hall_air.rgb, 1.0 - exp(-d * hall_air.w));
}
