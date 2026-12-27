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
uniform float sand = 0.0;  // 1 in the desert: there the wind frays the clouds into feathers
float combed(vec3 d) {  // no thread runs straight or far: the sheet is bent twice, torn into patches, and thins out inside them
    vec2 q = d.xz / (d.y + 0.24), k = vec2(q.x * 0.94 + q.y * 0.34, q.y * 0.94 - q.x * 0.34) + vec2(-wind.w * 0.0008, 0.0);
    vec2 slow = vec2(textureLod(noise, k * 0.045 + 0.13, 2.0).r, textureLod(noise, k * 0.045 + 0.57, 2.0).r) - 0.5;
    vec2 quick = vec2(textureLod(noise, k * 0.05 + 0.31, 2.0).g, textureLod(noise, k * 0.05 + 0.83, 2.0).g) - 0.5;
    vec2 u = k + slow * vec2(0.7, 1.1) + quick * vec2(0.06, 0.12);
    float a = texture(feathers, u * 0.23 + 0.17).r, b = texture(feathers, vec2(u.x * 0.86 - u.y * 0.50, u.x * 0.50 + u.y * 0.86) * 0.37 + 0.61).r;
    float there = smoothstep(0.30, 0.72, textureLod(noise, k * 0.060 + 0.41, 2.0).r), torn = 0.55 + 0.45 * smoothstep(0.25, 0.70, textureLod(noise, u * vec2(0.09, 0.14), 1.0).g);
    return (1.0 - (1.0 - a * 0.95) * (1.0 - b * 0.50)) * mix(0.25, 1.0, there) * torn;
}
uniform vec4 storm_dark : source_color;
uniform vec4 storm_pale : source_color;
uniform float storm_high = 230.0;
// Where the wheel of cloud turns: x z, height of the ground below it, and how much of it there is. Over the red land the storm of the shard (storm.gd), elsewhere one that a player has called (words/wake.gd)
uniform vec4 wheel_at = vec4(0.0);
uniform vec3 wheel_light = vec3(0.0);  // what shines up into its middle
uniform vec4 wheel_grown = vec4(0.0, 0.0, 1e7, 0.0);  // it grows from this place, x z, so many metres far; w: 0 to 1, how far it has torn open again
uniform float wheel_wrath = 0.0;  // 0 to 1: brick red
uniform vec4 kindled = vec4(0.0, 0.0, 1.0, 0.0);  // light inside the cloud: x z, how far it reaches, how strong
uniform sampler2D word_map : hint_default_black, filter_linear_mipmap, repeat_disable;  // a word that stands in the cloud, lit from behind
uniform vec4 word_at = vec4(0.0);  // where its caller stands, x z, and which way they look
uniform vec4 word_lit = vec4(0.0);  // strength, how high the cloud hangs over the caller, 0 to 1 broken in two
// THE STORM is one great wheel round the heart, to the horizon. Its clouds are not laid out in metres but in turns (angle) and in the logarithm of the distance:
// there every spiral is a straight line, and turning or being sucked in is only a shift. So it can turn for hours and is never wound up,
// and the farther out, the larger the clouds: from one's feet to ten miles away it is the same storm.
const float PITCH = 0.42;  // how steeply the arms run inwards: 0 would be rings
const float ARMS = 3.0;
vec2 wheel(vec2 q) {  // x: turns, y: logarithm of the distance
    return vec2(atan(q.y, q.x) / TAU, log(length(q) + 90.0));
}
vec2 along(vec2 w, float n, float m, float speed, float pull) {  // a place in the noise, drawn out along the arms. n and m are whole numbers, or there would be a seam
    w += vec2(speed / TAU, pull) * wind.w;
    return vec2(n * (w.x + w.y * PITCH / TAU), m * (w.y / (PITCH * TAU) - w.x));
}
float arm(vec2 w, float bend) {
    float a = 0.5 + 0.5 * sin(ARMS * (w.y / PITCH - TAU * w.x - 0.030 * wind.w) + bend);
    return a * a * (3.0 - 2.0 * a);
}
float bellies(vec2 w, float lod) {  // how far the cloud hangs down, 0 to 1: only what is large, for finding the way
    float a = textureLod(noise, along(w, 1.0, 2.0, 0.030, 0.0036), lod).r, b = textureLod(noise, along(w, 3.0, 5.0, 0.042, 0.0075) + 0.37, lod + 0.7).r;
    return arm(w, (a - 0.5) * 4.2) * 0.52 + a * 0.28 + b * 0.20;
}
float deep(float r) {  // how much relief there is, in metres
    return (46.0 + 210.0 * (1.0 - exp(-r / 1700.0))) * smoothstep(0.0, 130.0, r);  // none in the very middle, where all lines meet
}
float roof(float r, float shaft) {  // the height over the heart from which the bellies hang: sunken in the middle, there a shaft goes up. deck() in storm.gd is the same
    return storm_high + 62.0 + 400.0 * (1.0 - exp(-r * r / 3.2e6)) + shaft * exp(-pow(r / 185.0, 2.6));
}
vec3 word_in(vec2 at, float px) {  // px: metres of a pixel
    vec2 to = at - word_at.xy, way = word_at.zw;
    // It lies in the clouds as a drawing lies on a street that is right from one place only: its caller sees it upright, from 15 to 36 degrees over the horizon
    float ahead = dot(to, way);
    if (ahead < 1.0)
        return vec3(0.0);
    const float LOW = 0.262, LONG = 0.366;
    float unit = LONG / 240.0, away = length(vec2(ahead, word_lit.y));  // radians of one unit of the drawing
    vec2 q = vec2(dot(to, vec2(-way.y, way.x)) / away, LOW + 0.5 * LONG - atan(word_lit.y, ahead)) / unit;
    float split = q.y * 0.92 + q.x * 0.40 + 3.0 * sin(q.x * 0.11), side = split > 0.0 ? 1.0 : -1.0, broken = word_lit.z;
    q -= side * broken * vec2(26.0, 34.0);
    vec2 uv = q / vec2(140.0, 240.0) + 0.5;
    if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0))))
        return vec3(0.0);
    float soft = max(px * word_lit.y / (away * away) / unit, 1.6);  // cloud has no sharp edge
    float d = (textureLod(word_map, uv, clamp(log2(soft * 2.0), 0.0, 5.0)).r * 255.0 - 128.0) / 127.0 * 16.0;
    vec2 rim = min(uv, 1.0 - uv);
    float body = smoothstep(-soft, soft, d), halo = exp(min(d, 0.0) * 0.16) * smoothstep(0.0, 0.10, min(rim.x, rim.y));
    return (vec3(1.0, 0.42, 0.33) * body * 1.5 + vec3(0.85, 0.06, 0.05) * halo * 0.50) * word_lit.x;
}
vec4 swirl(vec3 d) {
    float up = max(d.y, 0.004), flat_ = length(d.xz), low = wheel_at.z + storm_high - 10.0 - eye_.y;
    vec2 o = eye_.xz - wheel_at.xy, mid = o + d.xz * (low + 90.0) / up;
    float px = max(length(dFdx(mid)), length(dFdy(mid)) * 0.35) / (length(mid) + 90.0);
    if (d.y < 0.004)
        return vec4(0.0);
    float lod = clamp(log2(px * 512.0 * 0.8), 2.6, 7.0);  // never the finest grain: cloud is soft, hair is not
    // feel the way up to the cloud: never farther than the steepest slope allows
    float t = max(low, 0.0) / up, r = 0.0;
    float lean = min(up / max(flat_, 0.001) / 0.85, 1.0);  // the flatter one looks, the flatter the relief: a sight line must meet the cloud only once, or it glitters
    vec2 q = o;
    for (int i = 0; i < 20; i++) {
        q = o + d.xz * t;
        r = length(q);
        float gap = roof(r, 210.0 * lean) - deep(r) * mix(0.45, bellies(wheel(q), lod + log2((r + 90.0) / (r + 6.0))), lean) + wheel_at.z - eye_.y - d.y * t;
        t += gap / (up + flat_ * (0.12 + 0.55 * lean + 1.5 * exp(-pow(r / 270.0, 4.0))));
    }
    q = o + d.xz * t;
    r = length(q);
    lod += log2((r + 90.0) / (r + 6.0));
    vec2 w = wheel(q);
    float e = 0.035 * (r + 90.0), h = bellies(w, lod), much = deep(r);
    float hx = bellies(wheel(q + vec2(e, 0.0)), lod), hz = bellies(wheel(q + vec2(0.0, e)), lod);
    // the small heaps: they run ahead of the large ones, faster near the middle
    float f1 = textureLod(noise, along(w, 2.0, 3.0, 0.054, 0.012), lod - 0.6).g, f2 = textureLod(noise, along(w, 5.0, 6.0, 0.075, 0.019) + 0.6, lod).g;
    float heaps = (1.0 - abs(f1 * 2.0 - 1.0)) * 0.62 + f2 * 0.38;
    float slope = (roof(r + e, 210.0) - roof(max(r - e, 0.0), 210.0)) / (2.0 * e);
    vec3 n = normalize(vec3(-(hx - h) * much / e, -0.55, -(hz - h) * much / e) + vec3(q.x, 0.0, q.y) / max(r, 1.0) * slope);
    float thin = clamp(1.0 - smoothstep(0.16, 0.80, h) + (heaps - 0.5) * 0.30, 0.0, 1.0), core = exp(-r / 420.0);
    float side = dot(n, normalize(vec3(sky_sun.x, 0.05, sky_sun.z)));
    float tone = clamp(0.02 + thin * 0.74 + side * 0.22 + (heaps - 0.5) * 0.12, 0.0, 1.0);
    vec3 day = mix(vec3(dot(day_tint.rgb, vec3(0.3, 0.5, 0.2))), day_tint.rgb, 0.25);  // at night gray, only a little blue
    vec3 c = mix(storm_dark.rgb * (1.0 - 0.60 * core), storm_pale.rgb, tone * (1.0 - 0.62 * core)) * day * mix(vec3(1.0), vec3(0.85, 0.42, 0.44), exp(-r / 240.0));  // blood in the middle, not pink
    // light inside the cloud shows its heaps: bright where it is thin, dark where it is thick
    c *= mix(vec3(1.0), vec3(0.92, 0.50, 0.46), wheel_wrath);
    vec2 at = q + wheel_at.xy;
    float far = length(at - flash_at.xz), wait = length(at - charge_at.xy), up_there = length(at - sheet_at.xy), through = 0.10 + 1.5 * thin * thin;
    float turned_to = 0.55 + 0.9 * max(dot(n.xz, (flash_at.xz - at) / max(far, 1.0)), 0.0);
    c += flash_color.rgb * flash_at.w * (0.85 * exp(-far / 80.0) + 0.36 * exp(-far / 420.0) * turned_to) * through;
    c += flash_color.rgb * vec3(0.80, 0.80, 1.0) * (charge_at.z * exp(-wait / 60.0) + sheet_at.z * 0.42 * exp(-up_there / 230.0)) * through;
    // the shard shines up into the shaft and on every belly that looks at it
    float height = d.y * t + eye_.y - wheel_at.z;
    vec3 to = normalize(vec3(-q.x, -height, -q.y));
    c += wheel_light * (0.10 + 0.55 * max(dot(n, to), 0.0)) * (0.15 + 1.05 * thin) * exp(-r / 230.0) * 0.85;
    if (kindled.w > 0.0)
        c += wheel_light * kindled.w * exp(-length(at - kindled.xy) / kindled.z) * (0.10 + 1.6 * thin * thin);
    if (word_lit.x > 0.0)
        c += word_in(at, px * (r + 90.0)) * (0.55 + 0.75 * thin);
    // far out it tears open; at the horizon a strip of clear sky stays
    float from = mix(-0.40, 0.44, smoothstep(1800.0, 9000.0, r));
    float begun = length(at - wheel_grown.xy) / max(wheel_grown.z, 1.0);  // a storm that is called runs outward from one place, its rim in rags
    from = max(from, mix(-0.40, 1.15, smoothstep(0.45, 1.0, begun))) + 1.5 * wheel_grown.w;
    float a = smoothstep(from, from + 0.22, h + (heaps - 0.5) * 0.22) * smoothstep(0.012, 0.060, d.y);
    c = mix(c, mix(sky_low.rgb, sky_10.rgb, 0.5), 0.80 * (1.0 - exp(-t / 11000.0)));
    return vec4(c, a);
}
// Under the island there is no land: a sea of clouds far below that turns with the storm, with the same light in it, and lightning that goes from one to the other
const float SEA = -190.0;
vec3 sea(vec3 d) {
    float t = (SEA - eye_.y) / min(d.y, -0.002);
    vec2 q = eye_.xz + d.xz * t - storm.xy;
    float r = length(q), far = 1.0 - exp(-t / 4200.0), e = 0.035 * (r + 90.0);
    float lod = clamp(log2(t * t / 190.0 / 1000.0 / (r + 90.0) * 180.0), 2.0, 7.0);
    vec2 w = wheel(q), sun = normalize(sky_sun.xz + 1e-4);
    float h = bellies(w, lod), to = bellies(wheel(q + sun * e), lod);
    float f = textureLod(noise, along(w, 2.0, 4.0, 0.054, 0.012), lod).g, heap = 1.0 - abs(f * 2.0 - 1.0);
    float tone = clamp(0.06 + smoothstep(0.18, 0.80, h) * 0.66 + (h - to) * 1.5 + (heap - 0.5) * 0.24, 0.0, 1.0);
    vec3 c = mix(storm_dark.rgb * 0.95, storm_pale.rgb * 1.12, tone) * mix(vec3(dot(day_tint.rgb, vec3(0.3, 0.5, 0.2))), day_tint.rgb, 0.35);
    float wait = length(q + storm.xy - sheet_at.xy), hit = length(q + storm.xy - flash_at.xz);
    c += flash_color.rgb * (sheet_at.z * 0.5 * exp(-wait / 260.0) + flash_at.w * 0.30 * exp(-hit / 500.0)) * (0.2 + 1.3 * heap * heap);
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
    if (wheel_at.w > 0.0) {
        vec4 s = swirl(d);
        c = mix(c, s.rgb, s.a * wheel_at.w);
    }
    if (storm.w > 0.0) {
        if (isle_set.w > 0.5 && d.y < 0.012)
            c = mix(c, sea(d), smoothstep(0.012, -0.004, d.y));
        vec4 fog = dust_seen(CAMERA_POSITION_WORLD, d, isle_set.w > 0.5 ? min(leaves_isle(d), d.y < 0.0 ? max((eye_.y + 20.0) / -d.y, 1.0) : 5000.0) : 5000.0, 1.0 - isle_set.w);
        c = c * (1.0 - fog.a) + fog.rgb;
    }
    vec4 near = gate_dust(CAMERA_POSITION_WORLD, d, 400.0);
    c = c * (1.0 - near.a) + near.rgb;
    ALBEDO = c;
}
