shader_type spatial;  // the door of two hands (remembrance/door.gd). part 0: the painted face of a stone, 1: sand that lies against the walls, 2: the whole picture, that closes over the joints,
// 3: hewn stone. COLOR of it: red 0.5 as it is, 0.65 rubbed pale, 1 carved; green its tone (carved: 0 in the depth, 1 the edge that catches light), blue how far inside, alpha how much sky comes there
// 4: the bed the painted stones slide in; "gap" says where it lies open
render_mode specular_disabled, ambient_light_disabled;
#include "dune.gdshaderinc"
uniform float part = 0.0;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alive = 1.0;  // 0: dead stone, the picture can only be guessed
uniform float whole = 0.0;  // part 2: how much of it is there
uniform vec4 gap = vec4(0.0);  // part 4: middle and half width of what is open, in parts of the board
uniform float dressed = 0.0;  // part 3: 1 for the leaves, that were smoothed before they were carved
varying vec3 at;
varying vec3 world;
varying vec3 side;
varying float seen;
varying float lit;
void vertex() {
    at = VERTEX;
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    side = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
    seen = sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra);
}
void fragment() {
    vec3 n = normalize(side), o = n, c;
    float open_ = 1.0, outside = 1.0;
    if (part > 0.5 && part < 1.5) {
        float d = distance(world, CAMERA_POSITION_WORLD), low = over_ground(world);
        vec2 u = crosswise(world.xz) / 1.5;
        vec4 a = texture(dune_base, u), r = texture(dune_relief, u);
        float near = 1.0 - smoothstep(26.0, 75.0, d);
        c = mix(vec3(1.0), a.rgb / SAND, near) * sand_color(world.xz);
        o = leaned(n, vec3(-wind.y, 0.0, wind.x), vec3(wind.x, 0.0, wind.y), (r.rg * 2.0 - 1.0) * near, 0.8);
        open_ = mix(1.0, r.b, near);
        float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
        if (low < 0.035 * grain)  // it ends in the sand of the ground without a line
            discard;
    } else if (part > 2.5 && part < 3.5) {
        vec3 own = normalize((vec4(n, 0.0) * MODEL_MATRIX).xyz);
        float low = over_ground(world), d = distance(world, CAMERA_POSITION_WORLD), inner = COLOR.b;
        vec4 t = round_about(stone_base, stone_relief, at, own, 2.0, mix(0.55, 0.30, dressed), o, open_);
        vec4 n1 = texture(noise, vec2(at.x + at.z, at.y) / 2.3), n2 = texture(noise, vec2(at.x - at.z, at.y * 1.3) / 7.0 + 0.3);
        o = normalize((MODEL_MATRIX * vec4(o, 0.0)).xyz);
        open_ = mix(open_, 1.0, 0.35 * dressed);
        // what the sun has bleached: paler and browner than the living rock
        vec3 rough = t.rgb / STONE;
        c = mix(STONE, SAND * 0.70, 0.50) * mix(rough, vec3(dot(rough, vec3(0.3333))), 0.6);
        c = mix(c, mix(STONE, SAND * 0.70, 0.50), 0.30 + 0.25 * dressed) * (0.74 + 0.52 * COLOR.g) * (0.86 + 0.28 * n2.g);
        c *= 1.0 - 0.16 * smoothstep(0.55, 0.8, texture(noise, vec2((at.x + at.z) / 2.1, at.y / 11.0)).g) * (1.0 - abs(own.y));  // where rain runs down, once in a life
        vec3 sand = sand_color(world.xz);
        float lies = smoothstep(0.55, 0.95, n.y) * (0.55 + 0.45 * smoothstep(0.3, 0.6, n1.r));
        float blown = 1.0 - smoothstep(0.1, 1.5, low + (n1.r - 0.5) * 1.2);
        lies = max(lies, (1.0 - smoothstep(0.02, 0.42, low + (n1.g - 0.5) * 0.4)) * 0.8);
        c = mix(c, sand, max(lies, blown * 0.30) * (1.0 - 0.7 * inner));
        open_ *= COLOR.a;
        c *= 1.22 - 0.35 * inner;
        c *= 1.0 + 0.45 * step(0.6, COLOR.r) * step(COLOR.r, 0.8);
        if (COLOR.r > 0.8) {  // cut into it: the pattern of the rock ends at its edge
            c = mix(STONE * 0.36, mix(STONE, SAND * 0.70, 0.62) * 1.5, COLOR.g) * (0.88 + 0.24 * n1.g);
            o = n;
            open_ = 0.8;
        }
        outside = max(1.0 - step(0.5, inner), step(COLOR.g, 0.01) * step(COLOR.r, 0.55)) * (1.0 - dressed);  // and what is behind the joints
    } else if (part > 3.5) {
        vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) - gap.xy, in_ = gap.zw - abs(p);
        vec4 rock = texture(stone_base, UV * 0.8), cut = texture(stone_relief, UV * 0.8);
        c = mix(STONE, SAND * 0.70, 0.45) * mix(1.0, dot(rock.rgb / STONE, vec3(0.3333)), 0.6) * 0.92;
        // two grooves worn by the stones, and the shade of those that stand round it: most of it falls from above
        float cell = min(gap.z, gap.w) * 2.0, rail = abs(abs(p.y) - cell * 0.27);
        c *= 1.0 - 0.45 * (1.0 - smoothstep(0.004, 0.009, rail));
        c *= 1.0 + 0.35 * (1.0 - smoothstep(0.0, 0.004, abs(rail - 0.011)));
        float top = gap.w - p.y;
        open_ = (1.0 - 0.72 * exp(-max(top, 0.0) / 0.045)) * (1.0 - 0.55 * exp(-max(in_.x, 0.0) / 0.022)) * (1.0 - 0.35 * exp(-max(gap.w + p.y, 0.0) / 0.018));
        o = normalize(n + vec3(cut.rg * 2.0 - 1.0, 0.0) * 0.4);
        c *= open_;
    } else {
        vec2 p = UV;
        vec4 wide = texture(noise, p * 0.9 + 0.13), fine_ = texture(noise, p * 4.7 + 0.41);
        if (part > 1.5) {
            float comes = wide.r * 0.75 + fine_.g * 0.25;
            if (whole < 0.999 && comes > whole * 1.05 - 0.02)
                discard;
        }
        c = texture(picture, UV).rgb;
        float grey = dot(c, vec3(0.30, 0.59, 0.11));
        // sun and sand have taken some of the color, most of it where the wind scours
        c = mix(c, vec3(grey) * vec3(1.10, 0.98, 0.82), 0.16);
        float worn = smoothstep(0.60, 0.74, wide.g * 0.55 + fine_.r * 0.45);
        vec3 bare = STONE * vec3(1.55, 1.75, 1.95) * (0.75 + 0.5 * fine_.g);
        c = mix(c, bare, worn * 0.65);
        vec4 rock = texture(stone_base, UV * 0.5 + 0.2), cut = texture(stone_relief, UV * 0.5 + 0.2);
        float dead = 1.0 - smoothstep(0.0, 1.0, clamp(alive * 1.8 - wide.r * 0.8, 0.0, 1.0));
        vec3 stone = mix(STONE, SAND * 0.70, 0.45) * mix(1.0, dot(rock.rgb / STONE, vec3(0.3333)), 0.7) * (0.62 + 0.75 * grey);
        c = mix(c, stone, dead);
        // dust from the wind lies thin on it, and thicker below
        c = mix(c, SAND * 0.95, 0.07 + 0.10 * smoothstep(0.5, 1.0, UV.y) * fine_.b) * 1.18;
        o = normalize(n + vec3(fine_.r - 0.5, fine_.g - 0.5, 0.0) * 0.12 + vec3(cut.rg * 2.0 - 1.0, 0.0) * dead * 0.35);
        open_ = 0.85;
    }
    lit = max(dot(o, sun_dir.xyz), 0.0) * seen;
    ALBEDO = c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    float back = max(0.45 - o.y, 0.0) * (1.0 - smoothstep(0.0, 3.0, over_ground(world)));
    EMISSION = c * ((ambient(o) + bounce_color.rgb * back * 0.8) * open_ + (outside > 0.5 && (part > 2.5 || part > 0.5 && part < 1.5) ? fire_light(world, o) : lamp_light(world, o)));
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
