shader_type spatial;  // the ground of the whole world. Every color stands here twice, for the highland and for the red land; red_at() says how much of which
render_mode specular_disabled, ambient_light_disabled, cull_back;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
#include "earth.gdshaderinc"
#include "lamps.gdshaderinc"
#include "beat.gdshaderinc"
uniform vec4 gold : source_color;
uniform vec4 red_gold : source_color;
uniform vec4 green : source_color;
uniform vec4 red_green : source_color;
uniform vec4 under_gold : source_color;
uniform vec4 red_under_gold : source_color;
uniform vec4 under_green : source_color;
uniform vec4 red_under_green : source_color;
uniform vec4 heath : source_color;
uniform vec4 red_heath : source_color;
uniform vec4 heath_bud : source_color;
uniform vec4 red_heath_bud : source_color;
uniform vec4 stone : source_color;
uniform vec4 red_stone : source_color;
uniform vec4 far_green : source_color;
uniform vec4 red_far_green : source_color;
uniform float grass_from = 40.0;
uniform float grass_to = 170.0;
uniform float bush_from = 40.0;
uniform float bush_to = 110.0;  // here the blades of grass thin out and the ground takes over their color
uniform sampler2D straw : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pebbles : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : filter_linear_mipmap_anisotropic, repeat_enable;  // the broken planes of the cliffs, for bare stone
uniform sampler2D soil : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying float seen;
varying float wrap;
uniform vec4 red_dirt : source_color;
uniform vec4 red_dirt_dark : source_color;
uniform vec4 red_crack : source_color = vec4(0.05, 0.02, 0.02, 1.0);

// Cracks in the crust round the shard: it has burst there, and one looks down into the glow. Depth without one more triangle:
// the ray of the eye goes on below the ground and meets one of the two walls of a wedge. land/cracks.py has drawn where they run.
uniform sampler2D cracks : filter_linear, repeat_disable;
uniform float cracks_span = 40.0;
struct Split {
    vec2 top;  // the point of the ground that is seen here: one plate stands a little higher than the other
    float open_;  // how much of this pixel looks into the crack
    vec2 lean;  // the worn edge
    float edge;
    float shade;  // 0: in the shadow of the higher plate
    float over;  // metres from the edge
    float warm;
    vec3 wall;  // which way the wall down there faces
    float grain;
    float sun;
    float sky;
    float deep;  // 0..1
};
Split cracked(vec2 p, vec3 v, vec2 dx, vec2 dy) {
    Split o = Split(p, 0.0, vec2(0.0), 0.0, 1.0, 9.0, 0.0, vec3(0.0, 1.0, 0.0), 0.5, 0.0, 1.0, 0.0);
    vec2 c = p - storm.xy;
    float r = length(c);
    if (isle_set.w < 0.5 || r > cracks_span * 0.5)
        return o;
    vec4 b = textureLod(cracks, c / cracks_span + 0.5, 0.0);
    float s = b.r, w = length(b.ba);
    if (b.g > 1.3 || w < 0.0006)
        return o;
    vec3 face = vec3(textureLod(fine_light, on(fine_map, p), 1.0).rg * 2.0 - 1.0, 0.0).xzy;
    face.y = sqrt(max(1.0 - dot(face.xz, face.xz), 0.02));
    float into = max(-dot(v, face), 0.03);
    vec2 m = b.ba / w, mid = p - s * m, vh = (v + face * into).xz / into;  // m: across the crack. vh: metres sideways for one metre into the ground
    float a = dot(vh, m), px = abs(dot(dx, m)) + abs(dot(dy, m)) + 0.0005;
    // broken edges, each side its own: steps instead of waves, because rock breaks
    float right = w * (0.70 + 0.20 * floor(textureLod(noise, mid / 4.1, 2.6).g * 4.0)), left = w * (0.70 + 0.20 * floor(textureLod(noise, mid / 4.1 + 0.37, 2.6).g * 4.0));
    float high = (textureLod(noise, mid / 16.0, 2.0).b - 0.5) * 3.0, most = min(0.45 * w, 0.09 / (1.0 + length(vh)));
    float up_r = clamp(high, 0.0, 1.0) * most, up_l = clamp(-high, 0.0, 1.0) * most, far_ = 5.5 * w + 0.03;  // far_: how deep
    float out_r = s - a * up_r - right, out_l = -(s - a * up_l) - left;  // more than 0: the eye meets the top of that plate
    o.open_ = clamp(0.5 - max(out_r, out_l) / px, 0.0, 1.0) * min(1.0, (right + left) / px);
    float side = out_r > out_l ? 1.0 : -1.0;
    o.over = max(max(out_r, out_l), 0.0);
    o.top = p - vh * (side > 0.0 ? up_r : up_l);
    o.edge = 1.0 - smoothstep(0.0, 0.015 + 0.22 * w, o.over);
    o.lean = -m * side * o.edge;
    vec2 low = -sun_dir.xz / max(sun_dir.y, 0.12);
    o.shade = 1.0 - smoothstep(-0.015, 0.015, (side > 0.0 ? up_l - up_r : up_r - up_l) * dot(low, m) * side - right - left - o.over) * step(0.0, dot(low, m) * side);
    o.warm = exp(-r / 5.0) * smoothstep(0.25, 0.6, textureLod(noise, mid / 9.0, 2.0).r + 0.5 * exp(-r / 2.6)) * storm.w * (0.85 + 0.15 * sin(wind.w * 1.7 - r * 0.5)) * min(w / 0.05, 1.0);
    o.warm += 2.6 * swell(mid) * min(w / 0.05, 1.0);
    if (o.open_ > 0.0) {
        float down_r = a + right / far_, down_l = left / far_ - a, h_r = down_r > 0.0 ? (right - s) / down_r : 99.0, h_l = down_l > 0.0 ? (left + s) / down_l : 99.0;
        float h = min(h_r, h_l), wall = h_r < h_l ? 1.0 : -1.0;
        vec2 hit = p + vh * h;
        float t = dot(hit, vec2(-m.y, m.x));
        o.deep = clamp(h / far_, 0.0, 1.0);
        o.grain = textureLod(noise, vec2(t / 2.4, h / 0.95), 1.0).g * 0.6 + textureLod(noise, vec2(t / 0.9, h / 0.22), 1.0).b * 0.4;
        o.wall = normalize(vec3(-m.x * wall, (wall > 0.0 ? right : left) / far_ + (o.grain - 0.5) * 0.9, -m.y * wall));
        float slope = dot(low, m) * wall;
        o.sun = slope > 0.0 ? 1.0 - smoothstep(0.75, 1.15, h * (slope + 0.18) / (0.6 * (right + left))) : 0.0;
        o.sky = (right + left) / (right + left + 2.2 * max(h, 0.0));
        o.sky *= o.sky * smoothstep(-0.02, 0.35 * w + 0.004, 0.5 * w + h);
    }
    return o;
}

vec3 veins(vec2 p) {  // where lightning went into the ground: x glows, y stays black for a while, z: how fresh it is
    vec3 all = vec3(0.0);
    for (int i = 0; i < 4; i++) {
        vec4 hit = struck_at[i];
        vec2 q = p - hit.xy;
        float r = length(q);
        if (hit.w <= 0.0 || r > 15.0)
            continue;
        float a = textureLod(noise, q / 23.0 + hit.xy * 0.01, 0.0).r, b = textureLod(noise, q / 8.0 + hit.yx * 0.01, 0.0).g;
        float v = max(1.0 - abs(a - 0.5) * (9.0 + r * 2.2), (1.0 - abs(b - 0.5) * (12.0 + r * 3.0)) * 0.8), here = 1.0 - smoothstep(3.0, 14.0, r);
        v = max(smoothstep(0.35, 0.9, v) * here, 1.0 - smoothstep(0.3, 1.5, r));
        all = max(all, vec3(v * hit.w * exp(-hit.z / 1.1), max(v, 0.45 * (1.0 - smoothstep(0.0, 6.0, r))) * (1.0 - smoothstep(5.0, 8.0, hit.z)), exp(-hit.z * 5.0)));
    }
    return all;
}

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
struct Colors {
    vec3 gold;
    vec3 green;
    vec3 under_gold;
    vec3 under_green;
    vec3 heath;
    vec3 heath_bud;
    vec3 stone;
    vec3 far_green;
    vec3 dirt_dark;
};
Colors colors(float red) {
    return Colors(mix(gold.rgb, red_gold.rgb, red), mix(green.rgb, red_green.rgb, red), mix(under_gold.rgb, red_under_gold.rgb, red), mix(under_green.rgb, red_under_green.rgb, red), mix(heath.rgb, red_heath.rgb, red), mix(heath_bud.rgb, red_heath_bud.rgb, red), mix(stone.rgb, red_stone.rgb, red), mix(far_green.rgb, red_far_green.rgb, red), mix(dirt_dark.rgb, red_dirt_dark.rgb, red));
}
void fragment() {
    vec2 p = world.xz, dx = dFdx(p), dy = dFdy(p);
    vec3 eye = world - CAMERA_POSITION_WORLD;
    float d = length(eye);
    Split split = cracked(p, eye / d, dx, dy);
    p = split.top;
    float red = red_at(p);
    Colors q = colors(red);
    vec2 uf = on(fine_map, p), ur = on(far_map, p);
    float k = in_fine(uf);
    vec4 g, l, m = vec4(0.0, 0.55, 0.0, 0.0);
    float open_ = 0.0;
    if (k < 1.0) {
        g = texture(far_grows, ur);
        l = texture(far_light, ur);
        open_ = sunlit(texture(far_sun, ur).ra);
    }
    if (k >= 1.0) {
        g = texture(fine_grows, uf);
        l = texture(fine_light, uf);
        m = texture(fine_more, uf);
        open_ = sunlit(texture(fine_sun, uf).ra);
    } else if (k > 0.0) {
        g = mix(g, texture(fine_grows, uf), k);
        l = mix(l, texture(fine_light, uf), k);
        m = mix(m, texture(fine_more, uf), k);
        open_ = mix(open_, sunlit(texture(fine_sun, uf).ra), k);
    }
    vec3 n;
    n.xz = l.rg * 2.0 - 1.0;
    n.y = sqrt(max(1.0 - dot(n.xz, n.xz), 0.02));
    vec4 lock = texture(noise, p / 27.0), n2 = texture(noise, p / 71.0);
    vec4 n4 = texture(noise, p / 640.0);
    float close = 1.0 - smoothstep(grass_from, grass_to, d), old = clamp(g.r + (lock.r - 0.5) * 0.35 * (1.0 - smoothstep(120.0, 600.0, d)) +
                                                                             (lock.g - 0.5) * 0.30 * (1.0 - smoothstep(50.0, 220.0, d)),
                                                                         0.0, 1.0);
    // seen from afar: the crowns of the grass in their locks, lit from one side; from close by: old straw in the dark between the blades
    vec2 st = sun_dir.xz * 0.9;
    float fade = 1.0 - smoothstep(60.0, 260.0, d);
    float to = texture(noise, (p + st) / 27.0).g - lock.g, wide = texture(noise, (p + st * 2.6) / 71.0).g - n2.g;
    vec3 tips = mix(mix(q.green, q.far_green, smoothstep(350.0, 1500.0, d) * 0.6), q.gold, old);
    tips *= 1.0 + (lock.g - 0.5) * 0.24 * fade + (n2.r - 0.5) * mix(0.10, 0.22, fade) + (n4.g - 0.5) * 0.16;
    tips *= 1.0 - clamp(to, -0.3, 0.5) * 0.28 * fade - clamp(wide, -0.4, 0.4) * mix(0.08, 0.22, fade);
    vec3 c = tips;
    float worn = 0.0;
    vec3 bump_ = vec3(0.0);
    if (close > 0.0) {
        vec4 s1 = texture(straw, p / 2.6), s2 = texture(straw, p.yx / 3.7 + 0.37);
        float s = clamp((max(s1.r, s2.r * 0.85) - 0.45) * 1.7 + 0.45, 0.0, 1.2);
        vec3 under = mix(mix(q.under_green, q.under_gold, old), q.under_green * 1.1, s1.b * 0.6) * (0.35 + 1.15 * s);
        under = mix(under, mix(tips, q.green, 0.5) * (0.40 + 0.60 * s), smoothstep(0.35, 0.9, m.r) * 0.75 + 0.10);
        c = mix(tips, under, close);
    }
    float bush = smoothstep(0.05, 0.75, g.b) * smoothstep(0.22, 0.66, lock.r * 0.4 + n2.b * 0.3 + g.b * 0.45) * 0.8;
    c = mix(c, mix(q.heath, q.heath_bud, smoothstep(0.55, 0.9, lock.b)) * (0.75 + 0.5 * lock.g),
            bush * smoothstep(bush_from, bush_to, d));
    float bare = g.a * smoothstep(0.35, 0.65, g.a * 0.8 + n2.g * 0.35);
    vec2 rough = vec2(0.0);
    vec3 slab = q.stone * (0.72 + 0.5 * lock.r);
    if (red > 0.0 && bare > 0.01 && d < 160.0) {
        float near = (1.0 - smoothstep(60.0, 160.0, d)) * red;
        vec4 b1 = texture(rock, p / 13.0), b2 = texture(rock, p.yx / 3.1 + 0.3);
        slab *= mix(1.0, (0.10 + 1.15 * b1.b + 0.75 * b2.b) * mix(0.62, 1.0, b1.a) * mix(0.75, 1.0, b2.a), near);
        rough = ((b1.rg - 0.5) * vec2(1.0, -1.0) * 0.9 + (b2.gr - 0.5) * 0.45) * near * bare;
    }
    c = mix(c, slab, bare);
    vec4 q1 = vec4(0.5);
    if (g.g > 0.01) {
        q1 = texture(noise, p / 2.1);
        worn = smoothstep(0.36, 0.64, g.g + (q1.g - 0.5) * 0.45 + (q1.b - 0.5) * 0.25);
    }
    if (worn > 0.0) {
        float hollow = smoothstep(0.55, 1.0, g.g);
        vec3 way = vec3(0.0);
        if (red < 1.0)
            way = mix(dirt_dark.rgb, dirt.rgb, smoothstep(0.1, 0.8, texture(noise, p / 6.0).r * 0.5 + q1.r * 0.35 + hollow * 0.25)) * (1.0 + (q1.b - 0.5) * 0.16);
        if (red > 0.0) {
            vec3 ruddy = earth_of(red_dirt.rgb, red_dirt_dark.rgb, p, q1, hollow);
            way = mix(way, mix(ruddy, red_dirt.rgb * 1.30, smoothstep(0.25, 0.95, m.r + (q1.g - 0.5) * 0.3) * 0.62), red);
        }  // where many feet have gone it is lighter
        float near = (1.0 - smoothstep(14.0, 45.0, d)) * mix(1.0, smoothstep(0.60, 0.86, n.y), red);  // seen from above, pebbles on a steep bank would be drawn out into streaks
        vec4 pb = texture(pebbles, p / 2.2);
        vec2 so = texture(soil, p / 1.9).rg - 0.5;
        pb.a = smoothstep(0.12, 0.30, pb.b) * smoothstep(-0.03, 0.03, pb.a - 0.60 + 0.30 * hollow - (q1.r - 0.5) * 0.6);
        way = mix(way, q.stone * (0.70 + 0.40 * pb.b), pb.a * near);
        n.xz -= mix(so * 1.3, (pb.rg - 0.5) * 1.7, pb.a) * near * worn;
        c = mix(c, way, worn);
    }
    n.xz += rough * (1.0 - worn);  // earth hides the relief of the stone below it, so that it meets the rock as one
    c = mix(c, mix(q.green * 0.62, q.dirt_dark * 0.60, worn), m.a * 0.65);  // wet at the water
    n.xz += split.lean * 0.9;  // the edge is worn round: it catches the light on one side and turns away from it on the other
    c *= 1.0 + 0.25 * split.edge;
    vec3 mark = veins(p);
    c = mix(c, red_crack.rgb, mark.y * 0.75);
    n = normalize(n);
    vec3 shine = c * ambient(n) * mix(0.45, 1.0, l.a) * mix(1.0, 0.72, close * (1.0 - worn)) + c * (near_shard(world, n) + lamp_light(world, n));
    // light out of a crack reaches the worn edge, the wall across and the dust above. The flat ground beside it stays dark: a rim of light there looks painted
    shine += c * shard_light.rgb * 5.0 * split.warm * (0.75 * split.edge * split.edge + 0.10 * exp(-split.over / 0.4));
    seen = open_ * split.shade;
    if (split.open_ > 0.0) {  // inside it is darker than the top everywhere, except where it glows
        vec3 rock_ = mix(red_crack.rgb * 1.6, q.dirt_dark, split.grain);
        float below = 1.0 - split.deep, glow = split.warm * (0.65 + 0.7 * split.grain);
        vec3 fire = shard_light.rgb * (exp(-below / 0.34) * 1.3 + 0.10 + 0.45 * split.deep * split.deep) + vec3(1.0, 0.42, 0.20) * exp(-below / 0.10) * 1.2;
        n = normalize(mix(n, split.wall, split.open_));
        c = mix(c, rock_, split.open_);
        shine = mix(shine, rock_ * ambient(split.wall) * split.sky + fire * glow * 1.8, split.open_);
        seen *= mix(1.0, split.sun * 0.5, split.open_);
    }
    NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
    ALBEDO = c;
    wrap = 0.42 * (1.0 - max(worn, bare)) * (1.0 - split.open_);  // grass catches the light on slopes that turn away from the sun as well
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = shine + mix(shard_light.rgb * 1.6, flash_color.rgb * 3.0, mark.z) * mark.x;
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += clamp((dot(NORMAL, LIGHT) + wrap) / (1.0 + wrap), 0.0, 1.0) * ATTENUATION * seen * LIGHT_COLOR / PI;
}
