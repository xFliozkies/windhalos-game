// The rock of the red land: large calm painted planes, light worn edges, dark hollows, soft beds; earth on everything flat and round the foot.
// Points bring: color = how open to the sky, edge or hollow, when the sun comes and goes (sculpt.c, shade); uv.x = the place in the layers of stone, metres.
#include "air.gdshaderinc"
#include "place.gdshaderinc"
#include "earth.gdshaderinc"
#include "lamps.gdshaderinc"
#include "magic.gdshaderinc"
global uniform sampler2D plant_glow : filter_linear, repeat_disable;  // how much light the magical plants throw there (land/flora.py)
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 pale : source_color;
uniform vec4 dark : source_color;
uniform vec4 rust : source_color;
uniform float baked = 1.0;  // 0: a wall without these values
varying vec3 world;
varying vec3 flat_n;
varying vec4 lay;
varying float seen;
varying float low;  // 1 where the stone comes out of the earth: there it has the soil, the relief and the light of the ground beside it
uniform sampler2D pebbles : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 stone : source_color;
// From three sides, but only from those that count here: mostly one or two. s: size in metres, x y: how the place changes from pixel to pixel
// An ordinary read of a texture is much cheaper than one with given slopes, but inside a branch it is only right if the four pixels of a block all go there.
// even: they do (fragment() asks once for all branches below). Where they part, the slopes are given.
vec4 three(sampler2D t, vec3 p, vec3 k, float s, vec3 x, vec3 y, bool even) {
    vec4 c = vec4(0.0);
    if (k.x > 0.0)
        c += (even ? texture(t, p.zy) : textureGrad(t, p.zy, x.zy / s, y.zy / s)) * k.x;
    if (k.y > 0.0)
        c += (even ? texture(t, p.xz) : textureGrad(t, p.xz, x.xz / s, y.xz / s)) * k.y;
    if (k.z > 0.0)
        c += (even ? texture(t, p.xy) : textureGrad(t, p.xy, x.xy / s, y.xy / s)) * k.z;
    return c;
}
vec3 dent(vec3 p, vec3 k, float s, vec3 x, vec3 y, bool even) {  // a soft relief
    vec3 r = vec3(0.0);
    vec2 a;
    if (k.x > 0.0) {
        a = (even ? texture(grain, p.zy) : textureGrad(grain, p.zy, x.zy / s, y.zy / s)).rg - 0.5;
        r += vec3(0.0, a.y, a.x) * k.x;
    }
    if (k.y > 0.0) {
        a = (even ? texture(grain, p.xz) : textureGrad(grain, p.xz, x.xz / s, y.xz / s)).rg - 0.5;
        r += vec3(a.x, 0.0, -a.y) * k.y;
    }
    if (k.z > 0.0) {
        a = (even ? texture(grain, p.xy) : textureGrad(grain, p.xy, x.xy / s, y.xy / s)).rg - 0.5;
        r += vec3(a.x, a.y, 0.0) * k.z;
    }
    return r;
}
uniform sampler2D hewn : filter_linear_mipmap_anisotropic, repeat_enable;  // facets: normal x y, tone, seam
void cut(vec3 p, vec3 k, float s, vec3 x, vec3 y, bool even, out vec3 lean, out vec2 tone) {
    lean = vec3(0.0);
    tone = vec2(0.0);
    vec4 a;
    if (k.x > 0.0) {
        a = (even ? texture(hewn, p.zy) : textureGrad(hewn, p.zy, x.zy / s, y.zy / s));
        lean += vec3(0.0, a.g - 0.5, a.r - 0.5) * k.x;
        tone += a.ba * k.x;
    }
    if (k.y > 0.0) {
        a = (even ? texture(hewn, p.xz) : textureGrad(hewn, p.xz, x.xz / s, y.xz / s));
        lean += vec3(a.r - 0.5, 0.0, a.g - 0.5) * k.y;
        tone += a.ba * k.y;
    }
    if (k.z > 0.0) {
        a = (even ? texture(hewn, p.xy) : textureGrad(hewn, p.xy, x.xy / s, y.xy / s));
        lean += vec3(a.rg - 0.5, 0.0) * k.z;
        tone += a.ba * k.z;
    }
}
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    flat_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
    lay = mix(vec4(1.0, 0.5, 0.0, 0.0), COLOR, baked);
}
void fragment() {
    vec3 n = normalize(flat_n), k = max(pow(abs(n), vec3(5.0)) - 0.02, 0.0), px = dFdx(world), py = dFdy(world);
    k /= k.x + k.y + k.z;
    float d = distance(world, CAMERA_POSITION_WORLD), close = 1.0 - smoothstep(40.0, 170.0, d), touch = 1.0 - smoothstep(6.0, 26.0, d);
    float ways = dot(vec3(greaterThan(k, vec3(0.0))), vec3(1.0, 2.0, 4.0)) + (close > 0.0 ? 8.0 : 0.0) + (d < 60.0 ? 16.0 : 0.0) + (touch > 0.0 ? 32.0 : 0.0);
    float parted = fwidthFine(ways);  // the neighbours beside and above; asked twice it reaches the one across too
    bool even = parted + fwidthFine(parted) == 0.0;
    vec4 wide = three(noise, world / 61.0, k, 61.0, px, py, even), mid = three(noise, world / 13.0 + 0.3, k, 13.0, px, py, even), small = vec4(0.5);
    if (close > 0.0)
        small = mix(small, three(noise, world / 2.9 + 0.6, k, 2.9, px, py, even), close);
    // the layers: broad soft bands, and here and there a fine line between two of them
    float bed = mix(world.y + (wide.b - 0.5) * 9.0, UV.x, baked), w = fwidth(bed);
    float band = texture(noise, vec2(bed / 23.0, 0.37)).r, l = fract(bed / 4.3 + (mid.r - 0.5) * 0.22);
    float line = (1.0 - smoothstep(0.0, 0.035, min(l, 1.0 - l))) * (1.0 - smoothstep(0.10, 0.5, w)) * smoothstep(0.35, 0.75, mid.g) * (1.0 - smoothstep(0.5, 0.85, n.y));
    float tone = 0.50 + (wide.r - 0.5) * 0.55 + (band - 0.5) * 0.50 + (mid.b - 0.5) * 0.20 + (smoothstep(0.44, 0.56, small.r) - 0.5) * 0.10 + (small.g - 0.5) * 0.18;
    float edge = lay.g + (small.b - 0.5) * 0.10 * close;
    vec3 c = mix(dark.rgb, pale.rgb, clamp(tone, 0.0, 1.0));
    c = mix(c, rust.rgb, smoothstep(0.50, 0.75, wide.g) * 0.45);
    c = mix(c, pale.rgb * 1.16, smoothstep(0.57, 0.80, edge) * 0.55);
    c *= mix(0.62, 1.0, smoothstep(0.16, 0.46, edge)) * (1.0 - 0.16 * line);
    vec3 r = n, lean;
    float at_hand = 1.0 - smoothstep(16.0, 60.0, d);
    vec2 face;
    cut(world / 29.0 + 0.1, k, 29.0, px, py, even, lean, face);
    float some = 1.0 - smoothstep(150.0, 420.0, d);
    r += lean * 0.95 * some;
    c *= 1.0 + (face.x - 0.5) * 0.60 * some - (1.0 - face.y) * 0.07 * some;
    if (close > 0.0) {
        cut(world / 8.3 + 0.4, k, 8.3, px, py, even, lean, face);
        r += lean * mix(0.42, 0.75, at_hand) * close;
        c *= 1.0 + (face.x - 0.5) * mix(0.22, 0.45, at_hand) * close - (1.0 - face.y) * 0.04 * close;
    }
    float hollow_ = 1.0;
    if (d < 60.0) {  // what one sees standing before it: small broken faces with joints between them
        cut(world / 2.7 + 0.7, k, 2.7, px, py, even, lean, face);
        r += lean * 0.70 * at_hand;
        c *= 1.0 + (face.x - 0.5) * 0.34 * at_hand;
        hollow_ = 1.0 - (1.0 - face.y) * 0.13 * at_hand * smoothstep(0.35, 0.65, mid.b + (wide.b - 0.5) * 0.6);
    }
    if (touch > 0.0) {
        r += dent(world / 1.3, k, 1.3, px, py, even) * 0.40 * touch;
        c *= 1.0 + (three(noise, world / 0.7, k, 0.7, px, py, even).g - 0.5) * 0.20 * touch;
    }
    r = normalize(r);
    vec2 u = on(fine_map, world.xz);
    float over = world.y - LAND_LOD(height, u, 0.0).r;
    // earth lies on what is flat, and is blown and washed against the foot
    float rest = smoothstep(0.66, 0.96, n.y + (wide.r - 0.5) * 0.30 + (mid.r - 0.5) * 0.14 + (small.g - 0.5) * 0.10 * close);
    float foot = (1.0 - smoothstep(0.05, 1.5, over + (mid.g - 0.5) * 1.2 + (small.g - 0.5) * 0.6)) * step(-60.0, over);
    float covered = max(rest * 0.92, foot * smoothstep(-0.2, 0.35, n.y + 0.15));
    // the seam. The ground is unfolded up the wall, so that nothing on it is drawn out into streaks; its upper edge is ragged
    float rag = (mid.g - 0.5) * 0.9 + (small.r - 0.5) * 0.8 + (small.g - 0.5) * 0.5, here = step(-60.0, over);
    vec2 p = world.xz - n.xz * clamp(over, 0.0, 3.0);
    low = (1.0 - smoothstep(0.06, 1.0, over + rag * 0.6 * smoothstep(0.0, 0.5, over))) * here;  // at the line itself nothing but ground
    covered = max(covered, (1.0 - smoothstep(0.2, 1.7, over + rag * 0.9 * smoothstep(0.0, 0.7, over))) * here);
    vec4 light_ = vec4(0.5, 0.5, 0.0, 1.0);
    vec2 dp = dFdx(p), ep = dFdy(p), du = dFdx(u), eu = dFdy(u);
    if (max(covered, low) > 0.0) {  // most of a wall is bare: no earth to be worked out there
        vec4 q1 = textureGrad(noise, p / 2.1, dp / 2.1, ep / 2.1);
        float fine_ = textureGrad(noise, p / 6.0, dp / 6.0, ep / 6.0).r, broad = textureGrad(noise, p / 43.0, dp / 43.0, ep / 43.0).g;
        vec3 way = earth_mix(dirt.rgb, dirt_dark.rgb, q1, 1.0, fine_, broad);
        if (low > 0.0) {
            light_ = LAND_GRAD(light, u, du, eu);
            vec3 g;
            g.xz = light_.rg * 2.0 - 1.0;
            g.y = sqrt(max(1.0 - dot(g.xz, g.xz), 0.02));
            float hollow = smoothstep(0.55, 1.0, LAND_GRAD(grows, u, du, eu).g), near = 1.0 - smoothstep(14.0, 45.0, d);
            vec3 there = earth_mix(dirt.rgb, dirt_dark.rgb, q1, hollow, fine_, broad);
            there = mix(there, dirt.rgb * 1.30, smoothstep(0.25, 0.95, LAND_GRAD(more, u, du, eu).r + (q1.g - 0.5) * 0.3) * 0.62);
            if (near > 0.0) {
                vec4 pb = textureGrad(pebbles, p / 2.2, dp / 2.2, ep / 2.2);
                vec2 so = textureGrad(soil_relief, p / 1.9, dp / 1.9, ep / 1.9).rg - 0.5;
                pb.a = smoothstep(0.12, 0.30, pb.b) * smoothstep(-0.03, 0.03, pb.a - 0.60 + 0.30 * hollow - (q1.r - 0.5) * 0.6);
                there = mix(there, stone.rgb * (0.70 + 0.40 * pb.b), pb.a * near);
                g.xz -= mix(so * 1.3, (pb.rg - 0.5) * 1.7, pb.a) * near;
            }
            way = mix(way, there, low);
            r = normalize(mix(r, normalize(g), low));
        }
        c = mix(c, way, covered);
    }
    c = mix(c, c * 0.72 + dirt_dark.rgb * 0.2, (1.0 - smoothstep(0.0, 5.0, over)) * (1.0 - covered) * 0.35);
    NORMAL = normalize((VIEW_MATRIX * vec4(r, 0.0)).xyz);
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    float arc = sun_arc.x;  // softer than on the ground: the light changes from point to point here
    seen = mix(1.0, smoothstep(-9.0, 9.0, arc - lay.b * 90.0) * smoothstep(-9.0, 9.0, 180.0 - lay.a * 90.0 - arc), baked);
    if (low > 0.0)
        seen = mix(seen, sunlit(LAND_GRAD(sun, u, du, eu).ra), low);
    c = mix(c * hollow_, c, max(low, covered));
    ALBEDO = c;
    vec3 sky_light = mix(ambient(r), mix(bounce_color.rgb, shade_color.rgb, 0.75), 0.45 * (1.0 - lay.r) * (1.0 - low));  // deep in a hollow the light has gone round many corners
    EMISSION = c * (sky_light * mix(mix(0.42, 1.0, lay.r) * mix(0.75, 1.0, smoothstep(0.2, 0.5, lay.g)), mix(0.45, 1.0, light_.a), low) + (near_shard(world, r) + lamp_light(world, r)) * mix(0.4, 1.0, lay.r));
    if (d < 160.0 && over > -3.0 && over < 14.0) {  // the light of the plants on the rock: weak in the open, strong in a tunnel, up to its roof
        float deep = dark_place(world.xz), high = max(over, 0.0);
        float g = (isle_set.w > 0.5 ? textureLod(plant_glow, u, 0.0).r : 0.0) * exp(-high / mix(1.0, 4.2, deep)) * mix(0.10, 0.85, deep) * (1.0 - 0.75 * low);
        EMISSION += c * shard_light.rgb * g * (0.92 + 0.08 * sin(wind.w * 0.9) + 0.9 * clamp(charge_at.z, 0.0, 1.0)) * mix(0.45, 1.0, lay.r) * (1.0 - smoothstep(110.0, 160.0, d));
    }
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * mix(smoothstep(0.02, 0.48, dot(normalize(flat_n), sun_dir.xyz)), 1.0, low) * ATTENUATION * seen * LIGHT_COLOR / PI;
}  // where the sun only grazes a wall, the shadow map would draw little stairs
