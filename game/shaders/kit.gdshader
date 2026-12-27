shader_type spatial;  // the things of Remembrance (remembrance/kit.gd): one shader for all their surfaces, by day in the desert and by candles in the hall
render_mode ambient_light_disabled, cull_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
#include "lamps.gdshaderinc"
uniform sampler2D base : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;    // red, green: green up. The third number follows from them
uniform sampler2D orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;  // how open, how rough, how much metal
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 1.0;  // these two times the picture
uniform float metal = 1.0;
uniform vec3 shines = vec3(0.0);  // light of its own: flames, the lines of the shard
uniform float takes = 0.12;       // how much of "woken" it takes: gold all of it, stone and wood a little
uniform float crystal = 0.0;      // 1: the shard, with a light inside
// the hall: no sky and no sun, only what stands here. The candles are lamps[] (lamps.gdshaderinc)
uniform float hall = 0.0;
uniform vec4 hall_up : source_color = vec4(0.30, 0.35, 0.40, 1.0);    // the little light that comes from above
uniform vec4 hall_down : source_color = vec4(0.33, 0.24, 0.17, 1.0);  // and from floor and walls
uniform vec4 hall_air = vec4(0.030, 0.026, 0.024, 0.006);             // where the far end fades to, w: how much of it a metre
uniform vec4 candle : source_color = vec4(1.0, 0.68, 0.40, 1.0);
uniform float candle_strong = 1.5;
uniform vec4 shafts[4];                                       // light through holes in the roof: a point on its middle line, radius. 0: none
uniform vec4 shaft_from = vec4(0.32, 0.90, 0.29, 0.0);        // towards the light
uniform vec4 shaft_color : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float shaft_strong = 1.5;
uniform vec4 hall_box = vec4(0.0);  // x, z to x, z in the world; hall_high 0: not known
uniform float hall_high = 0.0;
instance uniform vec4 woken = vec4(0.0);  // color, and how strong: something has woken
instance uniform float open = 1.0;       // how much sky reaches it; about 0.3 in the middle of a house
instance uniform float blown = 0.0;       // 0 to 1: a gust takes it (cloth, which hangs from its upper edge)
varying vec3 world;
varying vec3 at;
varying vec3 side;
varying flat vec3 eye;
varying float seen;
void vertex() {
    if (blown > 0.0) {
        float hangs = clamp((1.93 - VERTEX.y) / 1.93, 0.0, 1.0);
        VERTEX.z += blown * hangs * (0.55 + 0.26 * sin(wind.w * 7.0 + VERTEX.x * 3.0 - hangs * 5.0));
        VERTEX.y += blown * hangs * hangs * 0.35;
    }
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    at = VERTEX;
    side = NORMAL;
    eye = crystal > 0.5 ? (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz : vec3(0.0);
    seen = hall > 0.5 ? 0.0 : sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra);
}
float gloss(float nh, float r) {  // how much of a small light one sees in the surface, with everything that belongs to it but its color
    float a = r * r, a2 = a * a, d = nh * nh * (a2 - 1.0) + 1.0;
    return 0.25 * a2 / (3.1416 * d * d) / max(r, 0.2);
}
vec3 hall_ambient(vec3 n) {
    return mix(hall_down.rgb, hall_up.rgb, smoothstep(-1.0, 0.6, n.y));
}
float corners(vec3 n) {  // where two sides of the room meet, less light comes in
    if (hall_high <= 0.0)
        return 1.0;
    vec4 d = max(vec4(world.xz - hall_box.xy, hall_box.zw - world.xz), 0.0);
    vec2 h = max(vec2(world.y, hall_high - world.y), 0.0);
    vec3 a = vec3(1.0) - abs(n);
    float k = a.x * exp(-min(d.x, d.z) * 1.1) + a.z * exp(-min(d.y, d.w) * 1.1) + a.y * (exp(-h.x * 1.6) + exp(-h.y * 0.8));
    return 1.0 - 0.55 * min(k, 1.0);
}
vec3 hall_light(vec3 n, vec3 v, float r, out vec3 spark) {
    vec3 sum = vec3(0.0);
    spark = vec3(0.0);
    for (int i = 0; i < 12; i++) {
        vec3 q = lamps[i].xyz - world;
        float r2 = dot(q, q);
        if (lamps[i].w <= 0.0 || r2 > 144.0)
            continue;
        q /= sqrt(max(r2, 1e-4));
        float t = wind.w * 1.7 + lamps[i].w * 17.0, edge = 1.0 - r2 / 144.0, nl = dot(n, q);
        float strong = edge * edge * (0.88 + 0.07 * sin(t * 3.1) + 0.05 * sin(t * 7.3 + 1.0)) * candle_strong / (r2 + 0.6);
        sum += candle.rgb * strong * (0.18 + 0.82 * max(nl, 0.0));
        spark += candle.rgb * strong * gloss(max(dot(n, normalize(q + v)), 0.0), r) * smoothstep(0.0, 0.2, nl);
    }
    vec3 to = normalize(shaft_from.xyz);
    float nl = max(dot(n, to), 0.0);
    for (int i = 0; i < 4; i++) {
        vec3 q = world - shafts[i].xyz;
        float k = shafts[i].w <= 0.0 ? 0.0 : 1.0 - smoothstep(0.6, 1.0, length(q - to * dot(q, to)) / shafts[i].w);
        sum += shaft_color.rgb * shaft_strong * k * nl;
        spark += shaft_color.rgb * shaft_strong * k * nl * gloss(max(dot(n, normalize(to + v)), 0.0), r) * 3.1416;
    }
    return sum;
}
void fragment() {
    vec3 c = texture(base, UV).rgb * tint.rgb, o = texture(orm, UV).rgb;
    vec2 m = texture(relief, UV).rg * 2.0 - 1.0;
    float r = clamp(o.g * rough, 0.08, 1.0), k = o.b * metal;
    NORMAL = normalize(TANGENT * m.x + BINORMAL * m.y + NORMAL * sqrt(max(1.0 - dot(m, m), 0.0)));
    vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, back = reflect(-v, n);
    vec3 own = mix(vec3(0.04), c, k);  // the color of what it throws back
    own += (max(vec3(1.0 - r), own) - own) * pow(1.0 - max(dot(n, v), 0.0), 5.0);
    k *= 0.72;  // tarnish: a part of it is lit like stone, or a flat piece that mirrors only blue sky would look like lead
    vec3 body = c * (1.0 - k), light_;
    if (hall > 0.5) {
        vec3 spark, near = hall_light(n, v, r, spark);
        // metal shows the dark room: a pale roof, a dark band, a warm floor
        vec3 room = hall_ambient(back) * mix(1.0, 0.35 + 1.5 * smoothstep(0.0, 0.8, abs(back.y)), 1.0 - r) + near * 0.35;
        light_ = (body * (hall_ambient(n) + near) + own * (room + spark)) * corners(n);
        FOG = vec4(hall_air.rgb, 1.0 - exp(-distance(world, CAMERA_POSITION_WORLD) * hall_air.w));
    } else {
        // metal shows sky over sand; the rougher it is, the more only the mean light of that side
        float edge = 0.05 + 0.6 * r;
        vec3 far = mix(bounce_color.rgb * 2.0, sky_color(vec3(back.x, max(back.y, 0.0), back.z)), smoothstep(-edge, edge, back.y));
        far = mix(far, dot(far, vec3(0.30, 0.59, 0.11)) * vec3(1.12, 1.0, 0.86), 0.8 * k);  // gold stays gold under a blue sky
        vec3 fires = lamp_light(world, n);
        light_ = (body * ambient(n) + own * mix(far, ambient(back) * 1.3, r)) * open + (body + own * 0.6) * fires;
        FOG = air(world, CAMERA_POSITION_WORLD);
    }
    ALBEDO = c;
    ROUGHNESS = r;
    METALLIC = k;
    if (crystal > 0.5) {  // the light inside, where the way of the eye through the stone comes closest to its middle
        vec3 in_ = refract(normalize(at - eye), normalize(side), 0.66);
        vec3 q = at + in_ * clamp(dot(vec3(0.0, 0.26, 0.0) - at, in_), 0.0, 0.3) - vec3(0.0, 0.26, 0.0);
        q.y *= 0.42;
        float core = exp(-dot(q, q) * 420.0), face = 0.5 + 0.5 * dot(normalize(side), vec3(-0.45, 0.80, 0.40));  // of the stone, not of the world: seven of them are equally bright, whichever way they stand
        ALBEDO = vec3(0.0);
        light_ = own * light_ * 0.5 + mix(vec3(0.62, 0.19, 0.012) * (0.35 + 0.75 * face), vec3(1.0, 0.60, 0.13), core) + vec3(0.9, 0.85, 0.62) * core * core;
    }
    EMISSION = light_ * o.r + shines + woken.rgb * woken.w * takes;
}
void light() {  // the sun. The same formulas as for the clothes of the figure
    float nl = dot(NORMAL, LIGHT);
    if (hall < 0.5 && nl > 0.0) {
        vec3 sun = LIGHT_COLOR * ATTENUATION * seen;
        vec3 h = normalize(LIGHT + VIEW);
        float a = ROUGHNESS * ROUGHNESS, a2 = a * a, nh = max(dot(NORMAL, h), 0.0), nv = max(dot(NORMAL, VIEW), 0.02);
        float d = nh * nh * (a2 - 1.0) + 1.0, g = 0.5 / max(mix(2.0 * nl * nv, nl + nv, a), 1e-4);
        vec3 f = mix(vec3(0.04), ALBEDO, METALLIC);
        f += (1.0 - f) * pow(1.0 - max(dot(LIGHT, h), 0.0), 5.0);
        DIFFUSE_LIGHT += nl * sun / PI;
        SPECULAR_LIGHT += min(a2 / (PI * d * d) * g, 12.0) * f * nl * sun;
    }
}
