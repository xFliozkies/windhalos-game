// What everything in the desert shares: the four materials of the project owner, the one color of the sand, the wind that drives it, and how levels melt into each other.
#include "air.gdshaderinc"
#include "place.gdshaderinc"
#include "lamps.gdshaderinc"
uniform sampler2D dune_base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;  // alpha: height
uniform sampler2D dune_relief : filter_linear_mipmap_anisotropic, repeat_enable;              // red, green: relief; blue: how open
uniform sampler2D ripple_base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ripple_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wash_base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wash_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 sand_warm : source_color = vec4(1.0);  // look_dune.json, "ground": the two tones between which the sand changes from place to place
uniform vec4 sand_pale : source_color = vec4(1.0);
uniform vec4 fade = vec4(-2.0, -1.0, 1e6, 2e6);  // this level comes between x and y metres and goes between z and w
// the middle color of the materials, linear. From afar the ground takes these, so no repeat can be seen
const vec3 SAND = vec3(0.628, 0.379, 0.186);
const vec3 WASH = vec3(0.447, 0.242, 0.115);
const vec3 STONE = vec3(0.357, 0.138, 0.072);

vec2 crosswise(vec2 p) {  // x along the crests of the ripples, y with the wind
    return vec2(dot(p, vec2(-wind.y, wind.x)), dot(p, wind.xy));
}
vec3 sand_tone(vec2 p) {
    float n = textureLod(noise, p / 410.0, 0.0).r * 0.55 + textureLod(noise, p / 67.0, 1.0).g * 0.45;
    return mix(sand_warm.rgb, sand_pale.rgb, smoothstep(0.32, 0.68, n)) * vec3(1.10, 1.17, 1.27);
}
// How much gravel lies here. Where it ends sand reaches over it with the wind, over some metres: fine_grows itself ends sharply
float gravel(vec2 p) {
    vec2 q = crosswise(p);
    float a = textureLod(noise, vec2(q.x / 23.0, q.y / 90.0), 3.0).r - 0.5, b = textureLod(noise, vec2(q.x / 9.0 + 0.3, q.y / 41.0), 3.0).g - 0.5;
    vec2 u = on(fine_map, p + wind.xy * (a * 5.0 + b * 2.0));
    return (textureLod(fine_grows, u, 1.5).b + textureLod(fine_grows, u, 3.0).b + textureLod(fine_grows, u, 4.0).b) / 3.0;
}
// The one color of the ground: whatever stands on it, lies on it or is half covered by it takes it from here
vec3 sand_color(vec2 p) {
    return mix(SAND, WASH, gravel(p) * 0.75) * sand_tone(p);
}
// One picture laid twice, moved by an amount that changes slowly from place to place: the eye finds no repeat (after Inigo Quilez)
struct Two {
    vec2 a;
    vec2 b;
    float k;
};
Two moved_about(vec2 uv, float n) {
    float l = n * 5.0, i = floor(l), f = fract(l);
    return Two(uv + sin(vec2(3.0, 7.0) * i), uv + sin(vec2(3.0, 7.0) * (i + 1.0)), smoothstep(0.2, 0.8, f));
}
vec4 lay_two(sampler2D s, Two t, vec2 dx, vec2 dy) {
    if (t.k <= 0.0)
        return textureGrad(s, t.a, dx, dy);
    if (t.k >= 1.0)
        return textureGrad(s, t.b, dx, dy);
    return mix(textureGrad(s, t.a, dx, dy), textureGrad(s, t.b, dx, dy), t.k);
}
// Sand that runs over the ground in long thin tongues while a gust goes by. The same front and the same clock as the grass outside and the sound
float running(vec2 p) {
    vec2 q = crosswise(p);
    float t = wind.w * wind.z, wave = front(p);
    q.x += 1.3 * sin((q.y - t * 3.0) / 13.0 + 1.4 * sin(q.x / 21.0)) + 0.35 * sin((q.y - t * 4.0) / 4.7 + 1.1 * sin(q.x / 6.1));  // soft, or the tongues fold into swirls
    float a = texture(noise, vec2(q.x / 9.0, (q.y - t * 6.2) / 47.0)).r, b = texture(noise, vec2(q.x / 3.1 + 0.3, (q.y - t * 7.4) / 21.0)).g;
    return smoothstep(0.44, 0.78, a * 0.6 + b * 0.4) * (0.10 + 0.90 * wave) * wind.z;
}
bool melted(vec2 pixel, float d) {  // true: this level does not show here
    if (d > fade.y && d < fade.z)
        return false;
    float q = fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
    return q >= smoothstep(fade.x, fade.y, d) || q < smoothstep(fade.z, fade.w, d);
}
vec3 leaned(vec3 n, vec3 t, vec3 b, vec2 m, float much) {  // n, tipped by a relief that lies along t and b
    return normalize(n + (t * m.x + b * m.y) * much);
}
// A picture on all sides of a body, its layers always level: color with height, and the tipped normal. at: place on the body in metres, wide: metres of one picture
vec4 round_about(sampler2D base, sampler2D relief, vec3 at, vec3 n, float wide, float much, out vec3 tipped, out float open_) {
    vec3 w = pow(abs(n), vec3(5.0));
    w /= w.x + w.y + w.z;
    vec4 c = vec4(0.0);
    vec3 m = vec3(0.0), sum = vec3(0.0);
    open_ = 0.0;
    vec2 px = vec2(at.z, -at.y) / wide, pz = vec2(at.x, -at.y) / wide + 0.37, py = at.xz / wide + 0.71;
    vec2 pxx = dFdx(px), pxy = dFdy(px), pzx = dFdx(pz), pzy = dFdy(pz), pyx = dFdx(py), pyy = dFdy(py);
    if (w.x > 0.02) {
        c += textureGrad(base, px, pxx, pxy) * w.x;
        m = textureGrad(relief, px, pxx, pxy).rgb;
        sum += vec3(0.0, m.g * 2.0 - 1.0, m.r * 2.0 - 1.0) * w.x;
        open_ += m.b * w.x;
    }
    if (w.z > 0.02) {
        c += textureGrad(base, pz, pzx, pzy) * w.z;
        m = textureGrad(relief, pz, pzx, pzy).rgb;
        sum += vec3(m.r * 2.0 - 1.0, m.g * 2.0 - 1.0, 0.0) * w.z;
        open_ += m.b * w.z;
    }
    if (w.y > 0.02) {
        c += textureGrad(base, py, pyx, pyy) * w.y;
        m = textureGrad(relief, py, pyx, pyy).rgb;
        sum += vec3(m.r * 2.0 - 1.0, 0.0, 1.0 - m.g * 2.0) * w.y;
        open_ += m.b * w.y;
    }
    tipped = normalize(n + sum * much);
    return c;
}
float over_ground(vec3 world) {
    return world.y - textureLod(fine_height, on(fine_map, world.xz), 0.0).r;
}

#ifdef MIRRORS  // for whatever throws a picture of the land back: water, the mirrors of the court
uniform vec4 plain;  // sun and sky together at the approved hour (dune.gd, apply()); times day_tint, without the sky: the sun now
vec3 beam() {
    return max(day_tint.rgb * plain.rgb - shade_color.rgb, vec3(0.0));
}
vec3 lies(vec2 p, vec3 c) {  // something of this color on the land, in the light it has there
    vec2 u = on(fine_map, p);
    vec4 l = textureLod(fine_light, u, 1.0);
    vec3 n = vec3(l.r * 2.0 - 1.0, 0.0, l.g * 2.0 - 1.0);
    n.y = sqrt(max(1.0 - dot(n.xz, n.xz), 0.02));
    return c * (ambient(n) * l.a + beam() * max(dot(n, sun_dir.xyz), 0.0) * sunlit(textureLod(fine_sun, u, 0.0).ra));
}
#endif

uniform vec4 house[2];  // two corners of a box of stone that small fires do not shine through (remembrance/door.gd). w 0: there is none
vec3 fire_light(vec3 world, vec3 n) {  // lamp_light(), but not through that house
    if (house[0].w < 0.5 || lamps_mid.w <= 0.0 || distance(world, lamps_mid.xyz) > 48.0)
        return lamp_light(world, n);
    vec3 sum = vec3(0.0), a = world + n * 0.03;
    for (int i = 0; i < 12; i++) {
        vec3 q = lamps[i].xyz - a;
        float r2 = dot(q, q);
        if (r2 > 90.0 || lamps[i].w <= 0.0)
            continue;
        vec3 way = q + vec3(1e-4), s = (house[0].xyz - a) / way, e = (house[1].xyz - a) / way, lo = min(s, e), hi = max(s, e);
        float r = sqrt(r2), inside = min(min(min(hi.x, hi.y), hi.z), 1.0) - max(max(max(lo.x, lo.y), lo.z), 0.0);
        float t = wind.w * 1.7 + lamps[i].w * 17.0, beat = 0.88 + 0.07 * sin(t * 3.1) + 0.05 * sin(t * 7.3 + 1.0), edge = 1.0 - r2 / 90.0;
        sum += vec3(1.0, 0.43, 0.13) * (0.22 + 0.78 * max(dot(n, q / max(r, 0.01)), 0.0)) * edge * edge * beat * 3.4 / (r2 + 0.7) * (1.0 - smoothstep(0.0, 0.45, inside * r));
    }
    return sum * lamps_mid.w;
}

#ifdef GROUND  // the sand itself. dune.gd makes this shader: a head of three lines, and this include
// Impressions in the sand itself, so they follow slopes and cannot hover or z-fight.
uniform vec4 prints[16];  // centre, yaw, signed time from dune.gd
float sole_(vec2 delta, float yaw, float foot, float grain, float pixel) {  // one boot: how deep, its raised edge below 0
    vec2 right = vec2(cos(yaw), -sin(yaw));
    vec2 q = vec2(dot(delta, right) * sign(foot), dot(delta, vec2(right.y, -right.x)));
    float arch = smoothstep(0.0, 0.05, -q.x) * (1.0 - smoothstep(0.0, 0.065, abs(q.y + 0.028)));
    vec2 sole = abs(q - vec2(-0.004, 0.054));
    float toe = length(max(sole - vec2(0.009, 0.018), vec2(0.0)) / vec2(0.050, 0.079)) + arch * 0.52;
    float heel = length(max(abs(q - vec2(0.004, -0.094)) - vec2(0.014, 0.015), vec2(0.0)) / vec2(0.035, 0.039));
    float edge = min(toe, heel) + grain * 0.13;
    float ridge = 1.0 - smoothstep(0.02, 0.24, abs(edge - 1.05));
    float tread = abs(fract((q.y - abs(q.x) * 0.42) * 46.0) - 0.5);
    float groove = (1.0 - smoothstep(0.08, 0.22, tread)) * (1.0 - smoothstep(0.003, 0.010, pixel));
    float hollow = (1.0 - smoothstep(0.72, 1.0, edge)) * (1.0 - groove * 0.56);
    return hollow - (0.19 + grain * 0.15) * ridge;
}
float boot(vec2 p, float grain, float pixel) {
    float relief = 0.0;
    for (int i = 0; i < 16; i++) {
        vec4 mark = prints[i];
        if (mark.w == 0.0) break;
        vec2 delta = p - mark.xy;
        if (dot(delta, delta) > 0.0324) continue;
        float age = (wind.w + 1.0 - abs(mark.w)) * (0.7 + 0.45 * wind.z);
        if (age > 26.0) continue;
        float depth = sole_(delta, mark.z, mark.w, grain, pixel) * (1.0 - smoothstep(3.0, 26.0, age + grain * 4.0));
        if (abs(depth) > abs(relief)) relief = depth;
    }
    return relief;
}

#ifdef TRAIL  // the steps of the one who goes ahead (dune.gd, tread())
uniform vec4 treads[48];  // x, z, yaw, foot times how deep
uniform vec4 around[6];   // eight of them each: middle, radius
float trodden(vec2 p, float grain, float pixel) {
    float relief = 0.0;
    for (int i = 0; i < 6; i++) {
        vec2 far = p - around[i].xy;
        if (around[i].z <= 0.0 || dot(far, far) > around[i].z * around[i].z) continue;
        for (int k = i * 8; k < i * 8 + 8; k++) {
            vec2 delta = (p - treads[k].xy) / 1.12;  // a little larger than those of a player
            if (treads[k].w == 0.0 || dot(delta, delta) > 0.0324) continue;
            float depth = sole_(delta, treads[k].z, treads[k].w, grain, pixel) * abs(treads[k].w);
            if (abs(depth) > abs(relief)) relief = depth;
        }
    }
    return relief;
}
#endif

uniform sampler2D wide_light : filter_linear_mipmap_anisotropic, repeat_disable;  // the coarse maps of the desert, 8 m, on to the horizon
uniform sampler2D wide_sun : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wide_grows : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wide_more : filter_linear_mipmap_anisotropic, repeat_disable;  // red: how rippled, alpha: slip face
uniform vec4 wide_map;
#ifdef PIT
uniform vec4 pit;  // west, north, east, south: no sand here, there is a stair (dune.gd, pit())
#endif
uniform vec4 litter : source_color = vec4(0.3, 0.25, 0.12, 1.0);  // under the green of the oasis
varying vec3 world;
varying float lit;
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float bent(vec2 q) {  // no ripple runs straight, but none turns round or breaks: only soft waves of lengths that never meet
    return 1.9 * sin(q.x / 13.7 + 1.6 * sin(q.y / 31.0)) + 0.62 * sin(q.x / 4.9 + 1.3 * sin(q.y / 11.3 + 0.5)) + 0.13 * sin(q.x / 1.7 + 1.2 * sin(q.y / 5.1));
}
vec2 waves(vec2 p, float far) {  // ripples too wide for a picture: slope across the wind, and how high one stands on them
    vec2 q = crosswise(p);
    float bend = bent(q + 31.0) * 1.3;
    float x = (q.y + bend + 0.10 * q.x) / 0.62, y = (q.y + bend * 1.5 - 0.16 * q.x) / 3.3;
    float a = 1.0 - smoothstep(0.22, 0.6, fwidth(x)), b = 1.0 - smoothstep(0.22, 0.6, fwidth(y));
    float much = smoothstep(0.35, 0.65, textureLod(noise, p / 53.0 + 0.2, 1.0).b);
    a *= mix(0.25, 1.0, much);
    float sx = sin(x * 6.283), sy = sin(y * 6.283);
    return vec2(cos(x * 6.283 + 0.5 * sx) * 0.08 * a + cos(y * 6.283 + 0.6 * sy) * 0.055 * b * (1.0 - smoothstep(70.0, 260.0, far)), (sx * a + sy * b) * 0.5);
}
void fragment() {
#ifdef PIT
    if (world.x > pit.x && world.z > pit.y && world.x < pit.z && world.z < pit.w)
        discard;
#endif
    vec2 p = world.xz, uf = on(fine_map, p), uw = on(wide_map, p);
    float d = distance(world, CAMERA_POSITION_WORLD), k = in_fine(uf);
    vec4 g = vec4(0.0), l = vec4(0.0), m = vec4(0.0);  // m: path, ripples, slip face, wet
    vec2 way = vec2(0.0);
    if (k < 1.0) {
        g = texture(wide_grows, uw);
        l = texture(wide_light, uw);
        way = texture(wide_sun, uw).ra;
        m = vec4(0.0, texture(wide_more, uw).ra, 0.0);
    }
    if (k > 0.0) {
        vec4 here = texture(fine_grows, uf);
        here.b = gravel(p);
        g = mix(g, here, k);
        l = mix(l, texture(fine_light, uf), k);
        way = mix(way, texture(fine_sun, uf).ra, k);
        m = mix(m, texture(fine_more, uf), k);
    }
    vec3 n;
    n.xz = l.rg * 2.0 - 1.0;
    n.y = sqrt(max(1.0 - dot(n.xz, n.xz), 0.02));
    vec4 n1 = textureLod(noise, p / 6.7, 3.5), n2 = texture(noise, p / 29.0), n3 = texture(noise, p / 143.0);
    vec3 tone = sand_tone(p);
    float near = 1.0 - smoothstep(26.0, 75.0, d);
    vec3 mean_ = mix(SAND, WASH, g.b * 0.75) * tone, c = mean_;
    vec2 q = crosswise(p);
    // Secondary wind scallops interrupt long straight trains without folding the ripples.
    q.y += bent(q) + 0.047 * sin(q.x * 2.8 + 1.7 * sin(q.y * 0.85)) + 0.018 * sin(q.x * 5.9 + q.y * 1.3);
    vec3 across = vec3(-wind.y, 0.0, wind.x), along = vec3(wind.x, 0.0, wind.y);
    float open_ = 1.0, ripples = m.g * (1.0 - m.r * 0.85) * (1.0 - m.a) * smoothstep(0.15, 0.60, textureLod(noise, p / 29.0, 3.0).b * 0.55 + textureLod(noise, p / 6.7, 4.0).g * 0.35 + 0.12);
    float bare = 0.0;
    vec2 lean = vec2(0.0);
    if (near > 0.0) {
        vec2 u1 = vec2(q.x, -q.y), dx = dFdx(u1), dy = dFdy(u1);
        // soft sand
        Two t = moved_about(u1 / 1.5, textureLod(noise, p / 37.0, 3.5).r);
        vec4 a = lay_two(dune_base, t, dx / 1.5, dy / 1.5), ar = lay_two(dune_relief, t, dx / 1.5, dy / 1.5);
        vec3 near_c = a.rgb / SAND;
        lean = ar.rg * 2.0 - 1.0;
        open_ = ar.b;
        float high = a.a;
        if (ripples > 0.01) {
            t = moved_about(u1 / 2.4 + 0.31, textureLod(noise, p / 41.0 + 0.5, 3.0).g);
            t.k = smoothstep(0.0, 1.0, t.k);
            vec4 b = lay_two(ripple_base, t, dx / 2.4, dy / 2.4), br = lay_two(ripple_relief, t, dx / 2.4, dy / 2.4);
            near_c = mix(near_c, b.rgb / SAND * mix(0.90, 1.07, b.a), ripples);
            lean = mix(lean, (br.rg * 2.0 - 1.0) * mix(0.55, 0.95, abs(2.0 * t.k - 1.0)), ripples);
            open_ = mix(open_, br.b, ripples);
            high = mix(high, b.a, ripples);
        }
        near_c *= SAND * tone;
        float wash = g.b * smoothstep(0.0, 0.5, g.b + (n1.r - 0.5) * 0.6);
        if (wash > 0.01) {
            vec2 u2 = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8) / 1.6, ex = dFdx(u2), ey = dFdy(u2);
            t = moved_about(u2, textureLod(noise, p / 31.0 + 0.7, 3.5).b);
            vec4 e = lay_two(wash_base, t, ex, ey), er = lay_two(wash_relief, t, ex, ey);
            // the sand fills the hollows first: stones look out of it
            bare = smoothstep(0.30, 0.70, wash * 1.5 + (e.a - 0.35) * 0.9 - high * 0.25);
            near_c = mix(near_c, e.rgb * tone, bare);
            vec2 turned = er.rg * 2.0 - 1.0;  // into the frame of the ripples
            vec3 x = vec3(0.8, 0.0, -0.6), z = vec3(-0.6, 0.0, -0.8), s = x * turned.x + z * turned.y;
            lean = mix(lean, vec2(dot(s, across), dot(s, along)), bare);
            open_ = mix(open_, er.b, bare);
        }
        c = mix(c, near_c, near);
        lean *= near;
        open_ = mix(1.0, open_, near);
    }
    // the broad ripples of the middle distance
    vec2 w = waves(p, d) * (1.0 - m.r) * (1.0 - m.a) * (0.35 + 0.65 * m.g) * (1.0 - bare * 0.7);
    lean.y -= w.x;
    c *= 1.0 + w.y * 0.05;
    // grains that slide down a slip face
    if (m.b > 0.01 && d < 160.0) {
        vec2 down = normalize(n.xz + 1e-4);
        float s = texture(noise, vec2(dot(p, vec2(-down.y, down.x)) / 2.3, dot(p, down) / 41.0)).g;
        c *= 1.0 + (s - 0.5) * 0.12 * m.b * (1.0 - smoothstep(70.0, 160.0, d));
    }
    c *= 1.0 + (n3.g - 0.5) * 0.10 + (n2.r - 0.5) * 0.07;
    // sand on its way: pale tongues, over which the ripples blur
    float run = d < 260.0 ? running(p) * (1.0 - m.a) * (1.0 - g.r) * (1.0 - g.a) * (1.0 - smoothstep(150.0, 260.0, d)) : 0.0;
    c = mix(c, SAND * tone * 1.10, run * 0.30);
    lean *= 1.0 - run * 0.45;
    // where people walk; the damp edge of the water; what falls from the green
    c *= 1.0 - m.r * (0.07 + 0.06 * n1.g);
    c = mix(c, c * vec3(0.50, 0.46, 0.44), m.a);
    c = mix(c, litter.rgb * (0.7 + 0.6 * n1.g), clamp(g.r * smoothstep(0.25, 0.6, n1.r * 0.6 + g.r * 0.5), 0.0, 1.0) * 0.85);
    // Convert the screen derivatives of the depression to a slope in world metres.
    vec2 dx = dFdx(p), dy = dFdy(p);
    float pixel = max(length(dx), length(dy));
    float dent = 0.0;
    if (d < 12.0 && pixel < 0.035) {
        vec3 grains = textureGrad(noise, p / 1.6, dx / 1.6, dy / 1.6).rgb - 0.5;
        float grit = grains.g;
        float fine = (1.0 - smoothstep(0.002, 0.009, pixel)) * (1.0 - bare);
        lean += grains.rb * (0.14 * fine);
        c *= 1.0 + grit * (0.18 * fine);
        dent = boot(p, grit, pixel) * (1.0 - smoothstep(0.009, 0.035, pixel)) * (1.0 - smoothstep(8.0, 12.0, d));
        dent *= (1.0 - bare) * (1.0 - g.r);
    }
#ifdef TRAIL
    if (d < 26.0) {
        float steps = trodden(p, 0.5, pixel) * (1.0 - smoothstep(0.03, 0.09, pixel)) * (1.0 - smoothstep(16.0, 26.0, d));
        dent = abs(steps) > abs(dent) ? steps * 1.25 : dent;
    }
#endif
    float det = dx.x * dy.y - dx.y * dy.x;
    vec2 slope = dFdx(dent) * vec2(dy.y, -dy.x) + dFdy(dent) * vec2(-dx.y, dx.x);
    slope *= 0.008 * sign(det) / max(abs(det), 1e-8);
    lean *= 1.0 - 0.85 * max(dent, 0.0);
    lean += clamp(vec2(dot(slope, across.xz), dot(slope, along.xz)), vec2(-0.65), vec2(0.65));
    c *= 1.0 - 0.28 * dent;
    vec3 o = leaned(n, across, along, lean, 1.0);
    lit = max(dot(o, sun_dir.xyz), 0.0) * sunlit(way) * mix(0.75, 1.0, open_);
    ALBEDO = c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = c * (ambient(o) * l.a * mix(0.6, 1.0, open_) + fire_light(world, o));
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
#endif
