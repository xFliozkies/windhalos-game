shader_type spatial;  // houses, wells and jars. COLOR: what it is made of (land/dune/dune_village.py, MADE), its tone, how far inside, how open it lies
render_mode specular_disabled, ambient_light_disabled;
#include "dune.gdshaderinc"
uniform vec4 plaster : source_color = vec4(1.0);
uniform vec4 brick : source_color = vec4(1.0);
uniform vec4 timber : source_color = vec4(1.0);
uniform vec4 clay : source_color = vec4(1.0);
instance uniform vec4 level = vec4(-2.0, -1.0, 1e6, 2e6);
varying vec3 world;
varying vec3 at;
varying vec3 side;
varying float lit;
varying flat float away;
varying flat float own;
void vertex() {
    float s = length(MODEL_MATRIX[1].xyz);
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    at = VERTEX * s;
    side = NORMAL;
    away = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
    own = fract(dot(MODEL_MATRIX[3].xz, vec2(0.173, 0.619)));
}
vec4 bricks(vec2 p, vec2 wide) {  // wide: metres of one pixel. red: how deep the joint, green: tone of the brick, blue and alpha: relief
    vec2 q = p / vec2(0.38, 0.125), w = wide / vec2(0.38, 0.125);
    q.x += 0.5 * mod(floor(q.y), 2.0);
    vec2 c = floor(q), f = fract(q);
    vec2 e = min(f, 1.0 - f) * vec2(0.38, 0.125);
    float seen = 1.0 - smoothstep(0.25, 0.8, max(w.x, w.y));
    float joint = 1.0 - smoothstep(0.004, 0.018, min(e.x, e.y));
    float tone = fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
    vec2 lean = (smoothstep(0.84, 1.0, f) - (1.0 - smoothstep(0.0, 0.16, f))) * vec2(0.6, 1.0);
    lean += (vec2(tone, fract(tone * 17.0)) - 0.5) * 0.24;  // none was laid quite straight
    return vec4(mix(0.2, joint, seen), mix(0.5, tone, seen), lean * seen);
}
float fallen(vec4 a, vec4 b, float over) {  // 1: the plaster has come off. a, b: the noise near and wide, over: height on the wall
    return smoothstep(0.595, 0.655, b.r * 0.62 + a.g * 0.20 + a.b * 0.08 + 0.09 * (1.0 - smoothstep(0.2, 1.1, over)));
}
float mended(vec4 a, vec4 b) {  // 1: a younger coat of plaster
    return smoothstep(0.55, 0.61, b.g * 0.65 + a.r * 0.35);
}
float stands_out(vec4 a, vec4 b, float over) {  // the wall as hands have smoothed it, in metres
    return 0.010 * a.r + 0.0025 * a.g - 0.008 * fallen(a, b, over);
}
void fragment() {
    if (away < level.y || away > level.z) {
        float q = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
        if (q >= smoothstep(level.x, level.y, away) || q < smoothstep(level.z, level.w, away))
            discard;
    }
    int made = int(COLOR.r * 4.0 + 0.5);
    vec3 n = normalize(side), o = n, c;
    float open_ = 1.0, d = distance(world, CAMERA_POSITION_WORLD), inside = COLOR.b, over = at.y;
    vec4 n1 = texture(noise, vec2(at.x + at.z, at.y) / 3.1 + own), n2 = texture(noise, vec2(at.x - at.z, at.y * 1.3) / 11.0 + own * 3.0);
    float walls = 1.0 - smoothstep(0.5, 0.8, abs(n.y));
    if (made == 0) {  // mud plaster: sand and small stones, and where it has fallen off, the bricks
        vec4 t = round_about(wash_base, wash_relief, at, n, 1.6, 0.45, o, open_);
        vec3 fine_ = mix(t.rgb / WASH, vec3(1.0), 0.45 + 0.4 * smoothstep(15.0, 60.0, d));
        c = plaster.rgb * fine_ * (0.84 + 0.22 * COLOR.g + 0.14 * (n1.g - 0.5));
        bool sideways = abs(n.x) > abs(n.z);
        vec2 q = sideways ? vec2(at.z, at.y) : vec2(at.x, at.y), wide = fwidth(q);
        vec3 along = sideways ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
        vec4 runs = texture(noise, vec2((at.x + at.z) / 4.7, at.y / 19.0) + own);
        float whole = walls * (1.0 - inside), gone = fallen(n1, n2, over) * whole;
        c *= mix(vec3(0.96, 0.955, 0.95), vec3(1.07, 1.065, 1.05), mended(n1, n2)) * (0.94 + 0.12 * n1.r);
        // where rain has run down, once a year
        c *= 1.0 - (0.08 * smoothstep(0.55, 0.75, runs.g) + 0.12 * smoothstep(0.62, 0.92, runs.a) * smoothstep(0.35, 0.75, n2.g)) * walls;
        // fine cracks in the dry plaster, most of them near the places where it comes off
        float thin = fwidth(n1.r) + 0.001, crack = (1.0 - smoothstep(0.010, 0.010 + thin, abs(n1.r - 0.5))) * min(0.014 / thin, 1.0);
        c *= 1.0 - 0.34 * crack * smoothstep(0.42, 0.62, n2.r) * whole;
        if (gone > 0.0) {
            vec4 b = bricks(q + (n1.rg - 0.5) * 0.02, wide);
            vec3 k = brick.rgb * (0.70 + 0.44 * b.g + 0.12 * n1.b) * mix(vec3(1.05, 0.98, 0.91), vec3(0.96, 1.01, 1.06), fract(b.g * 7.3));
            c = mix(c, k * fine_ * mix(1.0, 0.68, b.r), gone);
            c *= 1.0 + 0.16 * gone * (1.0 - gone);  // the broken edge is fresh and pale
            open_ *= 1.0 - gone * (0.06 + 0.22 * b.r);
            o = normalize(o + (along * b.b + vec3(0.0, b.a, 0.0)) * gone * 0.8);
        }
        float near = (1.0 - smoothstep(30.0, 60.0, d)) * walls;
        if (near > 0.0) {  // hollows and bumps, and the edge of the plaster: it stands a little before the bricks
            float e = max(0.015, d * 0.0009), out_ = stands_out(n1, n2, over);
            vec2 u1 = vec2(at.x + at.z, at.y) / 3.1 + own, u2 = vec2(at.x - at.z, at.y * 1.3) / 11.0 + own * 3.0;
            vec2 s1 = vec2(e / 3.1, 0.0), s2 = vec2((sideways ? -e : e) / 11.0, 0.0), h1 = vec2(0.0, e / 3.1), h2 = vec2(0.0, e * 1.3 / 11.0);
            float lod1 = textureQueryLod(noise, u1).x, lod2 = textureQueryLod(noise, u2).x;
            vec4 a1 = textureLod(noise, u1 + h1, lod1), a2 = textureLod(noise, u2 + h2, lod2);
            float beside = stands_out(textureLod(noise, u1 + s1, lod1), textureLod(noise, u2 + s2, lod2), over);
            vec2 lean = clamp((vec2(out_) - vec2(beside, stands_out(a1, a2, over + e))) / e, -0.45, 0.45) * near * mix(1.0, 0.4, inside);
            o = normalize(o + along * lean.x + vec3(0.0, lean.y, 0.0));
            open_ *= 1.0 - 0.45 * gone * (1.0 - fallen(a1, a2, over + e)) * near;  // the shade under the edge
        }
        c = mix(c, c * vec3(0.92, 0.86, 0.80), inside * 0.6);
    } else if (made == 1) {  // sun-bleached wood
        float g = texture(noise, vec2(dot(at, vec3(1.0, 0.0, 1.0)) * 1.9, at.y * 1.9) + COLOR.g * 3.7).g;
        c = timber.rgb * (0.62 + 0.55 * COLOR.g + 0.45 * (g - 0.5));
    } else if (made == 2) {
        vec4 t = round_about(stone_base, stone_relief, at, n, 2.0, 0.6, o, open_);
        c = mix(t.rgb, STONE, 0.3) * 1.25 * (0.80 + 0.45 * COLOR.g);
    } else {  // fired clay; COLOR.g 0: the water at the bottom of a well
        c = COLOR.g < 0.01 ? vec3(0.02, 0.025, 0.03) : clay.rgb * (0.70 + 0.55 * own + 0.25 * (n1.g - 0.5)) * mix(1.0, 0.55, smoothstep(0.02, 0.0, abs(at.y - 0.42) - 0.018) * step(0.4, own));
    }
    vec3 w = normalize((MODEL_MATRIX * vec4(o, 0.0)).xyz), flat_n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
    // the sand of the ground lies on roofs and steps and climbs a little up the walls
    vec3 sand = sand_color(world.xz);
    float low = over_ground(world);
    float lies = smoothstep(0.75, 0.97, flat_n.y) * (0.45 + 0.45 * smoothstep(0.35, 0.6, n1.r));
    lies = max(lies, (1.0 - smoothstep(0.02, 0.55, low + (n1.g - 0.5) * 0.5)) * 0.85 * (1.0 - inside * 0.6)) * (made == 3 ? 0.3 : 1.0);
    if (made == 0) {  // what the wind has rubbed into the plaster
        float dust = 1.0 - smoothstep(0.15, 1.5, low + (n1.r - 0.5) * 1.1 + (n1.g - 0.5) * 0.3);
        c = mix(c, sand * vec3(0.98, 0.90, 0.78), dust * 0.38 * walls * (1.0 - inside));
    }
    c = mix(c, sand * mix(1.0, 0.82, inside), lies);
    float sky = COLOR.a * open_, sun = sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra);
    float back = (1.0 - smoothstep(0.0, 3.0, low)) * max(0.45 - w.y, 0.0) * (1.0 - inside);
    lit = max(dot(w, sun_dir.xyz), 0.0) * sun;
    ALBEDO = c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = c * ((ambient(w) + bounce_color.rgb * back) * sky + bounce_color.rgb * inside * (0.30 + 0.90 * COLOR.a) + lamp_light(world, w) * mix(1.0, 0.35, inside) * mix(0.5, 1.0, COLOR.a));
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
