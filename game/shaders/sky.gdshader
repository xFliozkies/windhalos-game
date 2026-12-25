shader_type spatial;  // a sheet over the whole picture, drawn where nothing else stands
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "air.gdshaderinc"
uniform sampler2D galaxy : filter_linear_mipmap, repeat_enable;
uniform float galaxy_light = 0.20;  // NASA's map of the Milky Way, see CREDITS.md
uniform sampler2D feathers : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 cloud : source_color;
uniform vec4 cloud_low : source_color;
uniform float amount = 1.0;
uniform vec4 lay = vec4(0.30, 0.0, 0.0, 0.0);
global uniform vec4 sky_halo;
global uniform vec4 sky_stars;  // stars: how many show, how far the heaven has turned
varying vec3 dir;
varying flat vec3 eye_;
vec4 rnd(vec3 c) {
    uvec3 v = uvec3(ivec3(c) + 4096);
    v = v * 1664525u + 1013904223u;
    v.x += v.y * v.z;
    v.y += v.z * v.x;
    v.z += v.x * v.y;
    v ^= v >> 16u;
    v.x += v.y * v.z;
    v.y += v.z * v.x;
    v.z += v.x * v.y;
    return vec4(vec3(v >> 8u) / 16777216.0, float((v.x ^ v.y) >> 8u) / 16777216.0);
}
float stars(
    vec3 d, float n, float some,
    float px) {  // one star at most in each cell of a grid through which the heaven cuts; never smaller than a pixel, so that none flickers
    vec3 p = d * n, c = floor(p);
    vec4 r = rnd(c);
    vec3 s = normalize(c + 0.25 + r.xyz * 0.5) * n;
    if (r.w > some || abs(length(c + 0.25 + r.xyz * 0.5) - n) > 0.45)
        return 0.0;
    float size = max(px * n * 0.62, 0.0008 * n);
    float bright = pow(r.x * 0.98 + 0.02, 3.5) * 1.6 + 0.12;
    return bright * (1.0 - smoothstep(size * 0.35, size * 1.3, distance(p, s)));
}
vec3 turned(vec3 d) {
    vec3 e = vec3(0.0, 0.0, 1.0);
    float c = cos(sky_stars.y), s = sin(sky_stars.y);
    vec3 k = normalize(vec3(0.0, 0.35, -1.0));
    return d * c + cross(k, d) * s + k * dot(k, d) * (1.0 - c);
}
const vec3 CORE = vec3(0.0101, 0.2672, -0.9636), SIDE = vec3(-0.7292, -0.6574, -0.1899),
           POLE =
               vec3(-0.6842, 0.7045, 0.1882);  // how the galaxy lies in the heaven: around midnight it rises from behind the table mountain
vec3 milky(vec3 h, float px) {
    vec3 g = vec3(dot(h, CORE), dot(h, SIDE), dot(h, POLE));
    vec2 u = vec2(0.5 - atan(g.y, g.x) / TAU, 0.5 - asin(clamp(g.z, -1.0, 1.0)) / PI);
    vec3 c = textureLod(galaxy, u, max(log2(px * 4096.0 / TAU), 0.0)).rgb;
    return c * c;
}
void vertex() {
    POSITION = vec4(VERTEX.xy, 0.0, 1.0);
    vec4 v = INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 0.5, 1.0);
    eye_ = CAMERA_POSITION_WORLD;
    dir = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 0.0)).xyz;
}
float layer(vec3 d, float scale, vec2 off, float turn) {
    vec2 q = d.xz / (d.y + 0.16) * scale;
    float c = cos(turn), s = sin(turn);
    q = vec2(q.x * c - q.y * s, q.x * s + q.y * c) + off + wind.xy * wind.w * 0.00045 * scale;
    return texture(feathers, q).r;
}
uniform float sand = 0.0;  // 1 in the desert: there the wind has combed the clouds into long threads
float wisps(vec2 k, float seed) {  // threads that begin at a head and fray out behind it, one in each long cell
    vec2 cell = floor(k);
    float sum = 0.0;
    for (int j = -1; j <= 1; j++) {
        for (int i = -1; i <= 0; i++) {
            vec2 c = cell + vec2(float(i), float(j));
            vec4 r = rnd(vec3(c, seed));
            if (r.w > 0.52)
                continue;
            vec2 q = k - c - vec2(0.15 + 0.35 * r.x, 0.2 + 0.6 * r.y);  // from the head on, 0..1 along
            float x = q.x / (0.75 + 0.45 * r.z);
            if (x < -0.12 || x > 1.0)
                continue;
            float wide = 0.04 + 0.22 * x * (1.0 - 0.45 * x), y = (q.y + 0.10 * (r.z - 0.5) * x + 0.16 * (r.x - 0.5) * x * x) / wide;
            float body = exp(-y * y * 1.6) * smoothstep(-0.12, 0.10, x) * (1.0 - smoothstep(0.35, 1.0, x));
            float f = texture(noise, vec2(q.x * 0.30 + r.x, y * 0.33 + r.y)).g * 0.6 + texture(noise, vec2(q.x * 0.55 + r.z, y * 0.95 + r.x)).r * 0.4;
            sum = max(sum, body * smoothstep(0.30, 0.72, f + 0.16 * (1.0 - x)) * (0.75 + 0.25 * r.y));
        }
    }
    return sum;
}
float combed(vec3 d) {
    vec2 q = d.xz / (d.y + 0.07), k = vec2(q.x * 0.94 + q.y * 0.34, q.y * 0.94 - q.x * 0.34) + vec2(-wind.w * 0.0008, 0.0);  // x along the threads
    k.y += (textureLod(noise, k * vec2(0.021, 0.03), 1.0).r - 0.5) * 0.35;
    float a = wisps(k / vec2(4.2, 1.5), 3.0), b = wisps(k / vec2(2.9, 0.95) + 7.3, 11.0);
    float thin = texture(noise, k * vec2(0.05, 0.75)).g;
    return clamp(1.0 - (1.0 - a) * (1.0 - 0.6 * b) + 0.05 * smoothstep(0.45, 0.8, thin), 0.0, 1.0);
}
uniform vec4 storm_dark : source_color;
uniform vec4 storm_pale : source_color;
uniform float storm_high = 230.0;
vec2 turn(vec2 q, float a) {
    float c = cos(a), s = sin(a);
    return vec2(q.x * c - q.y * s, q.x * s + q.y * c);
}
float puffs(vec2 k) {  // round heaps, with dark seams between them
    float a = texture(noise, k / 1500.0 + 0.3, 1.5).r, b = texture(noise, k / 620.0 + 0.7, 2.0).r;
    return (1.0 - abs(a * 2.0 - 1.0)) * 0.72 + (1.0 - abs(b * 2.0 - 1.0)) * 0.28;
}
const float ROUND = 46.0;  // seconds
// The inside of the wheel turns faster than its rim. If one kind of cloud were simply turned like that, it would soon be wound up into threads.
// So there are two, half a round apart: each is wound up a little and fades out while the other one stands fresh.
vec4 wheel(vec2 q, float r) {  // x: the large shapes, y: the heaps, z: the large shapes a step nearer to the sun
    float faster = 0.0105 * exp(-r / 620.0), all = 0.62 * log(r / 260.0 + 1.0) - wind.w * 0.0065;
    vec3 sum = vec3(0.0);
    float full = 0.0;
    for (int i = 0; i < 2; i++) {
        float t = fract(wind.w / ROUND + float(i) * 0.5), w = 1.0 - abs(2.0 * t - 1.0), a = all - faster * (t - 0.5) * ROUND;
        vec2 k = turn(q, a) + float(i) * 1370.0, to = turn(sky_sun.xz * 120.0, a);
        sum += w * (vec3(texture(noise, k / 3100.0, 1.0).r, puffs(k), texture(noise, (k + to) / 3100.0, 1.0).r) - 0.5);
        full += w * w;
    }
    return vec4(sum / sqrt(full) + 0.5, 0.0);  // two pictures over each other are flat: give them back their depth
}
vec4 swirl(vec3 d) {
    if (d.y < 0.004)
        return vec4(0.0);
    vec2 q = eye_.xz + d.xz * (storm.z + storm_high - eye_.y) / d.y - storm.xy;
    float r = length(q);
    if (r > 2600.0)
        return vec4(0.0);
    vec4 k = wheel(q, r);
    float arms = sin(atan(q.y, q.x) * 2.0 + 3.1 * log(r / 160.0 + 1.0) - wind.w * 0.013) * smoothstep(60.0, 300.0, r);
    float n = k.x * 0.60 + k.y * 0.40 + arms * 0.10, lit = k.x - k.z;
    float body = 1.0 - smoothstep(420.0, 2100.0, r), hole = exp(-r * r / 5200.0), from = 0.71 - 0.60 * body;
    float a = smoothstep(from, from + 0.20, n) * smoothstep(0.004, 0.05, d.y) * (1.0 - 0.45 * hole);
    float edge = 1.0 - smoothstep(from + 0.08, from + 0.34, n);  // thin rims let the light through, thick bellies do not
    float tone = clamp(0.30 + edge * 0.38 + (k.y - 0.55) * 0.95 - (k.x - 0.5) * 0.9 - arms * 0.16 + lit * 2.2, 0.0, 1.0);
    vec3 c = mix(storm_dark.rgb, storm_pale.rgb, tone * (1.0 - 0.22 * body) + 0.35 * hole) *
             mix(vec3(dot(day_tint.rgb, vec3(0.3, 0.5, 0.2))), day_tint.rgb, 0.25);  // at night gray, only a little blue
    // light inside the cloud shows its heaps: bright where it is thin, dark where it is thick
    float far = length(q + storm.xy - flash_at.xz), wait = length(q + storm.xy - charge_at.xy), through = 0.12 + 1.5 * k.y * k.y;
    c += flash_color.rgb * flash_at.w * (0.85 * exp(-far / 80.0) + 0.36 * exp(-far / 420.0)) * through;
    c += flash_color.rgb * vec3(0.80, 0.80, 1.0) * (charge_at.z * exp(-wait / 60.0) + charge_at.w * 0.42 * exp(-wait / 230.0)) * through;
    c += shard_light.rgb * 0.10 * exp(-r / 150.0);
    return vec4(c, a);
}
// Under the island there is no land: a sea of clouds far below, with the same light in it, and lightning that goes from one to the other
const float SEA = -190.0;
vec3 sea(vec3 d) {
    float t = (SEA - eye_.y) / min(d.y, -0.002);
    vec2 q = eye_.xz + d.xz * t - isle_set.xy, go = wind.xy * wind.w * 3.0;
    float far = 1.0 - exp(-t / 3600.0);
    float a = texture(noise, (q - go) / 2300.0, 0.5).r, b = texture(noise, (q - go * 1.4) / 900.0 + 0.4, 0.5).g, to = texture(noise, (q - go + sky_sun.xz * 90.0) / 2300.0, 0.5).r;
    float heap = puffs((q - go * 1.7) * 1.3), high = a * 0.55 + b * 0.25 + heap * 0.20;
    float tone = clamp(0.05 + smoothstep(0.34, 0.66, high) * 0.75 + (a - to) * 2.4 + (heap - 0.5) * 0.5, 0.0, 1.0);
    vec3 c = mix(storm_dark.rgb * 0.95, storm_pale.rgb * 1.12, tone) * mix(vec3(dot(day_tint.rgb, vec3(0.3, 0.5, 0.2))), day_tint.rgb, 0.35);
    float wait = length(q + isle_set.xy - charge_at.yx), hit = length(q + isle_set.xy - flash_at.xz);
    c += flash_color.rgb * (charge_at.w * 0.5 * exp(-wait / 260.0) + flash_at.w * 0.30 * exp(-hit / 500.0)) * (0.2 + 1.3 * heap * heap);
    return mix(c, sky_low.rgb, far);
}
float leaves_isle(vec3 d) {  // how far a ray goes before it is over the edge: out there is no dust
    vec2 o = eye_.xz - isle_set.xy, e = d.xz;
    float a = max(dot(e, e), 1e-6), b = dot(o, e), c = dot(o, o) - isle_set.z * isle_set.z, h = b * b - a * c;
    return h > 0.0 ? max((-b + sqrt(h)) / a, 0.0) : 0.0;
}
void fragment() {
    vec3 d = normalize(dir);
    vec3 c = sky_color(d) + glow(d);
    vec3 moon = -sky_sun.xyz;
    float m = dot(d, moon), up = smoothstep(0.0, 0.12, d.y), px = length(fwidth(d));
    if (sky_stars.x > 0.0) {
        vec3 h = turned(d);
        float here = smoothstep(0.35, 1.0, sky_stars.x) * smoothstep(-0.01, 0.16, d.y),
              clear = here * (1.0 - 0.80 * smoothstep(0.93, 0.999, m));
        vec3 way = milky(h, px) * (1.0 - 0.8 * storm.w);  // in the gaps of the storm it would look like brown cloud
        float full = dot(way, vec3(0.3, 0.5, 0.2));
        float a1 = stars(h, 46.0, 0.12, px), a2 = stars(h.zxy, 120.0, 0.05 + 0.75 * sqrt(full), px),
              a3 = stars(h.yzx, 19.0, 0.07, px * 1.5);
        float hue = fract(dot(floor(h * 23.0), vec3(0.37, 0.71, 0.13)));
        c += (a1 * 0.9 + a3 * 1.5) * mix(vec3(0.72, 0.84, 1.0), vec3(1.0, 0.86, 0.66), smoothstep(0.55, 0.95, hue)) * clear +
             a2 * vec3(0.42, 0.48, 0.62) * clear;
        c += way * galaxy_light * mix(vec3(0.72, 0.90, 1.45), vec3(1.08, 0.95, 1.05), smoothstep(0.15, 0.8, full)) * clear;
        c += vec3(0.010, 0.020, 0.014) * here *
             exp(-pow((d.y - 0.16) * 6.0, 2.0));  // the faint green of the air itself, seen only where no lamp burns
    }
    float a = layer(d, lay.x, lay.yz, lay.w), b = layer(d, lay.x * 0.62, vec2(0.41, 0.13) - lay.yz, lay.w + 0.5);
    float veil = 1.0 - (1.0 - a * 0.85) * (1.0 - b * 0.55);
    if (sand > 0.0)
        veil = mix(veil, combed(d) * 0.86, sand);
    veil *= smoothstep(0.015, 0.20, d.y) * amount * (1.0 - 0.55 * smoothstep(0.35, 1.0, sky_stars.x));
    c = mix(c, mix(cloud_low.rgb, cloud.rgb, smoothstep(0.05, 0.5, d.y)), veil);
    float s = max(dot(d, sky_sun.xyz), 0.0);
    c += sky_halo.rgb * (pow(s, 6.0) * 0.05 + pow(s, 60.0) * 0.12 + smoothstep(0.99985, 0.99992, s) * 1.5);
    float shown = smoothstep(-0.03, 0.05, moon.y) * (0.35 + 0.65 * sky_stars.x);  // the full moon, with its dark seas
    if (shown > 0.0 && m > 0.9) {
        vec3 a = normalize(cross(moon, vec3(0.0, 0.0, 1.0))), b = cross(moon, a);
        vec2 q = vec2(dot(d, a), dot(d, b)) / 0.021;
        float r = length(q), edge = fwidth(r);
        float disc = 1.0 - smoothstep(1.0 - edge, 1.0 + edge, r);
        float sea = smoothstep(0.38, 0.62, texture(noise, q * 0.11 + 0.31).r * 0.7 + texture(noise, q * 0.31 + 0.12).g * 0.3);
        vec3 face = mix(vec3(0.90, 0.89, 0.83), vec3(0.58, 0.61, 0.67), sea) * (1.0 - 0.18 * r * r);
        c += vec3(0.40, 0.52, 0.80) * (pow(m, 260.0) * 0.10 + pow(m, 2600.0) * 0.16) * shown;
        c = mix(c, face, disc * shown * (1.0 - veil * 0.45));
    }
    if (storm.w > 0.0) {
        vec4 s = swirl(d);
        c = mix(c, s.rgb, s.a * storm.w);
        if (isle_set.w > 0.5 && d.y < 0.012)
            c = mix(c, sea(d), smoothstep(0.012, -0.004, d.y));
        vec4 fog = dust_seen(CAMERA_POSITION_WORLD, d, isle_set.w > 0.5 ? min(leaves_isle(d), d.y < 0.0 ? max((eye_.y + 20.0) / -d.y, 1.0) : 5000.0) : 5000.0, 1.0 - isle_set.w);
        c = c * (1.0 - fog.a) + fog.rgb;
    }
    vec4 near = gate_dust(CAMERA_POSITION_WORLD, d, 400.0);
    c = c * (1.0 - near.a) + near.rgb;
    ALBEDO = c;
}
