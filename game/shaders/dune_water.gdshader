shader_type spatial;  // the water of the oasis: sky, dunes and trees mirrored, clear at its edge. No second camera and no second picture: every point asks what the ray it throws back would meet
render_mode unshaded, shadows_disabled;
#define MIRRORS
#include "dune.gdshaderinc"
uniform vec4 bed : source_color = vec4(0.45, 0.36, 0.2, 1.0);
uniform vec4 deep : source_color = vec4(0.05, 0.16, 0.15, 1.0);
uniform vec4 leaf : source_color = vec4(0.2, 0.26, 0.1, 1.0);
uniform vec4 pond;      // x, z of its middle, y of the water, how many trees
uniform vec4 trees[12];  // foot, and half the width of its picture
uniform float tall[12];  // the height of it, from 0.5 m under the foot
uniform sampler2D stand : source_color, filter_linear_mipmap, repeat_disable;  // their pictures side by side (land/dune/dune_flora.py, oasis())
uniform sampler2D crest : filter_linear, repeat_enable;  // round the water from north by east: how high the ridge stands over it, and how far away
const float ROUND = 6.2831853;
varying vec3 world;
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float ground(vec2 p) {
    return textureLod(fine_height, on(fine_map, p), 0.0).r;
}
void fragment() {
    vec3 eye = CAMERA_POSITION_WORLD, v = normalize(world - eye);
    float d = distance(world, eye), t = wind.w;
    vec2 p = world.xz, w = wind.xy;
    float puff = front(p), depth = max(world.y - ground(p), 0.0);
    vec2 a = texture(noise, (p - w * t * 0.42) / 3.1).gb, b = texture(noise, (p.yx - w.yx * t * 0.30 + 3.0) / 1.7).gb;
    // the sand and the reeds at the edge hold the ripples back
    vec2 s = ((a - 0.5) * 0.6 + (b - 0.5) * 0.4) * mix(0.025, 0.10, puff) * mix(1.0, 0.35, smoothstep(40.0, 160.0, d)) * smoothstep(-0.10, 0.55, depth);
    vec3 n = normalize(vec3(s.x, 1.0, s.y)), r = reflect(v, n);
    r.y = abs(r.y) + 0.002;
    vec2 flat_ = normalize(r.xz);
    float rise = r.y / max(length(r.xz), 0.001);  // metres up for one metre on
    // the bank, up to 40 m
    float q = 1.2, most = -1.0;
    vec2 there = p;
    float green = 0.0;
    for (int i = 0; i < 13; i++) {
        vec2 h = p + flat_ * q;
        float g = textureLod(fine_grows, on(fine_map, h), 2.0).r;
        float over = (ground(h) + g * 1.1 - world.y) / q - rise;  // what grows on the bank stands before the sky too
        if (over > most) {
            most = over;
            there = h;
            green = g;
        }
        if (over > 0.0)
            break;
        q *= 1.34;
    }
    // the ridge. It is known as seen from the middle: go to where the ray crosses it, look there again
    vec2 off = p - pond.xz;
    float along = dot(off, flat_), far = 90.0;
    vec2 ridge = vec2(0.0);
    vec2 way = flat_;
    for (int i = 0; i < 3; i++) {
        ridge = textureLod(crest, vec2(atan(way.x, -way.y) / ROUND, 0.5), 0.0).rg;
        far = sqrt(max(along * along - dot(off, off) + ridge.y * ridge.y, 1.0)) - along;
        way = off + flat_ * far;
    }
    float up = rise * far, soft = 0.006 + fwidth(rise) * 0.6;  // ripples smaller than a point of the picture blur, they do not sparkle
    float dune = smoothstep(-soft, soft, (ridge.x - up) / far), bank = smoothstep(-soft, soft, most);
    vec3 mirror = sky_color(r) + glow(r);
    // the sun itself, as long as it stands over the land
    float glint = max(dot(r, sky_sun.xyz), 0.0);
    mirror += beam() * (pow(glint, 1400.0) * 5.0 + pow(glint, 90.0) * 0.10) * step(0.0, sky_sun.y) * sunlit(textureLod(fine_sun, on(fine_map, p), 0.0).ra);
    if (dune > 0.0 && bank < 1.0) {
        vec2 h = p + flat_ * mix(min(38.0, far), far, clamp(up / max(ridge.x, 0.1), 0.0, 1.0));
        vec4 f = air(vec3(h.x, world.y + up, h.y), world);
        mirror = mix(mirror, mix(lies(h, sand_color(h)), f.rgb, f.a), dune);
    }
    if (bank > 0.0)
        mirror = mix(mirror, lies(there, mix(sand_color(there), leaf.rgb, clamp(green * 1.2, 0.0, 1.0))), bank);
    // the trees: each a picture that always faces the ray
    float before = 1e6, cover = 0.0;
    vec4 wood = vec4(0.0);
    vec2 foot = p;
    for (int i = 0; i < int(pond.w); i++) {
        vec4 e = trees[i];
        vec2 to = e.xz - p;
        float s_ = dot(to, flat_), x = (to.x * -flat_.y + to.y * flat_.x) / e.w, y = (world.y + rise * s_ - e.y + 0.5) / tall[i];
        if (s_ < 1.0 || abs(x) > 0.98 || y < 0.0 || y > 1.0)
            continue;
        vec4 c = textureLod(stand, vec2((float(i) + 0.5 + 0.5 * x) / pond.w, 1.0 - y), clamp(log2(max(soft * s_ * 192.0 / tall[i], 1.0)), 0.0, 4.0));
        if (s_ < before) {
            wood = mix(wood, vec4(c.rgb, 1.0), c.a);
            before = s_;
            foot = e.xz;
        } else {
            wood += vec4(c.rgb, 1.0) * c.a * (1.0 - wood.a);
        }
    }
    if (wood.a > 0.004) {
        cover = wood.a;
        vec3 side = normalize(vec3(-flat_.x, 0.9, -flat_.y));  // the side one sees, and leaves let some light through
        float light_ = max(dot(side, sun_dir.xyz), 0.0) * 0.72 + 0.14;
        vec3 c = wood.rgb / cover * (ambient(side) * 0.85 + beam() * light_ * sunlit(textureLod(fine_sun, on(fine_map, foot), 0.0).ra));
        mirror = mix(mirror, c, cover);
    }
    float fres = 0.03 + 0.97 * pow(1.0 - max(dot(-v, n), 0.0), 5.0), edge = smoothstep(0.0, 0.04, depth);
    // at the very edge the bed is the wet sand beside it
    vec3 low = mix(sand_color(p) * vec3(0.50, 0.46, 0.44), bed.rgb * (0.7 + 0.5 * texture(noise, p / 2.3).g), smoothstep(0.0, 0.35, depth));
    vec3 under = lies(p, mix(low, deep.rgb * 1.3, 1.0 - exp(-depth * 2.4)));
    ALBEDO = mix(under, mirror, clamp(fres * 1.15, 0.0, 1.0) * edge) + lamp_light(world, vec3(0.0, 1.0, 0.0)) * 0.05;
    FOG = air(world, eye);
}
