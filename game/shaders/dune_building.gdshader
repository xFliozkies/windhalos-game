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
vec4 bricks(vec2 p) {  // red: how deep the joint, green: tone of the brick, blue and alpha: relief
    vec2 q = p / vec2(0.38, 0.125);
    q.x += 0.5 * mod(floor(q.y), 2.0);
    vec2 c = floor(q), f = fract(q), w = fwidth(q);
    vec2 e = min(f, 1.0 - f) * vec2(0.38, 0.125);
    float joint = 1.0 - smoothstep(0.004, 0.016, min(e.x, e.y));
    vec2 lean = (smoothstep(0.86, 1.0, f) - smoothstep(0.14, 0.0, f)) * vec2(0.5, 0.8);
    float seen = 1.0 - smoothstep(0.25, 0.8, max(w.x, w.y));
    return vec4(joint * seen, mix(0.5, fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453), seen), lean * seen);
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
        float gone = smoothstep(0.60, 0.66, n2.r * 0.62 + n1.b * 0.30 + 0.09 * (1.0 - smoothstep(0.2, 1.1, over))) * walls * (1.0 - inside);
        if (gone > 0.0) {
            vec2 q = abs(n.x) > abs(n.z) ? vec2(at.z, at.y) : vec2(at.x, at.y);
            vec4 b = bricks(q + (n1.rg - 0.5) * 0.02);
            vec3 k = brick.rgb * (0.72 + 0.5 * b.g) * fine_ * mix(1.0, 0.55, b.r);
            c = mix(c, k, gone);
            vec3 along = abs(n.x) > abs(n.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
            o = normalize(o + (along * b.b + vec3(0.0, b.a, 0.0)) * gone * 0.8);
        }
        c *= 1.0 - 0.09 * smoothstep(0.55, 0.75, texture(noise, vec2((at.x + at.z) / 4.7, at.y / 29.0) + own).g) * walls;  // where rain has run down, once a year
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
