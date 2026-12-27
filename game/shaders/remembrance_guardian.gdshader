shader_type spatial;  // the guardian (remembrance/guardian.gd): sandstone or bronze, in the light of the room it stands in. The light of the room is reckoned as in kit.gdshader; new are the light in its chest and the one in its hands
//FADES
#ifdef FADES
render_mode ambient_light_disabled, unshaded, blend_mix, depth_draw_always, shadows_disabled;
#else
render_mode ambient_light_disabled, unshaded, shadows_disabled;
#endif
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/place.gdshaderinc"
#include "res://shaders/lamps.gdshaderinc"
uniform sampler2D base : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float metal = 0.0;       // 1: bronze and gold
uniform float seen = 1.0;        // only with FADES: 0 is gone
uniform float only_depth = 0.0;  // and this pass draws nothing but its depth
uniform vec4 core_at = vec4(0.0);  // the light in the chest: place in the world, how strong
uniform vec4 held_at = vec4(0.0);  // the shard over its hands
const vec3 AMBER = vec3(1.0, 0.56, 0.17);
// of the room, see kit.gdshader
uniform vec4 hall_up : source_color = vec4(0.30, 0.35, 0.40, 1.0);
uniform vec4 hall_down : source_color = vec4(0.33, 0.24, 0.17, 1.0);
uniform vec4 hall_air = vec4(0.030, 0.026, 0.024, 0.006);
uniform vec4 candle : source_color = vec4(1.0, 0.68, 0.40, 1.0);
uniform float candle_strong = 1.5;
varying vec3 world;
varying vec3 at;     // the point as it was made, before the bones moved it: from there comes the picture on it
varying vec3 was;    // and its normal then
varying float open;
varying float kind;  // 0 stone, 1 bronze, 2 gold, 3 its own light
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    at = vec3(UV, UV2.x);
    was = COLOR.rgb * 2.0 - 1.0;
    open = COLOR.a;
    kind = UV2.y;
}
float gloss(float nh, float r) {
    float a = r * r, a2 = a * a, d = nh * nh * (a2 - 1.0) + 1.0;
    return 0.25 * a2 / (3.1416 * d * d) / max(r, 0.2);
}
void near_light(vec4 l, vec3 n, vec3 v, float r, inout vec3 sum, inout vec3 spark) {
    vec3 q = l.xyz - world;
    float r2 = dot(q, q);
    q /= sqrt(max(r2, 1e-4));
    float strong = l.w / (r2 + 0.12);
    sum += AMBER * strong * max(dot(n, q) * 0.8 + 0.2, 0.0);
    spark += AMBER * strong * gloss(max(dot(n, normalize(q + v)), 0.0), r) * step(0.0, dot(n, q));
}
void fragment() {
#ifdef FADES
    if (seen <= 0.003)
        discard;
    ALPHA = only_depth > 0.5 ? 0.0 : smoothstep(0.0, 1.0, seen);
#endif
    if (kind > 2.5) {
        float face = max(dot(NORMAL, VIEW), 0.0);
        ALBEDO = mix(vec3(1.0, 0.42, 0.06), vec3(1.0, 0.86, 0.52), face * face) * (0.10 + 1.15 * clamp(core_at.w, 0.0, 1.2));
    } else {
        // the picture comes from three sides
        float scale = metal > 0.5 ? 0.85 : 0.62;
        vec3 nb = normalize(was), w = pow(abs(nb), vec3(5.0)), p = at * scale;
        w /= w.x + w.y + w.z;
        vec3 c = texture(base, p.zy).rgb * w.x + texture(base, p.xz).rgb * w.y + texture(base, p.xy).rgb * w.z;
        vec3 o = texture(orm, p.zy).rgb * w.x + texture(orm, p.xz).rgb * w.y + texture(orm, p.xy).rgb * w.z;
        vec2 a = texture(relief, p.zy).rg * 2.0 - 1.0, b = texture(relief, p.xz).rg * 2.0 - 1.0, e = texture(relief, p.xy).rg * 2.0 - 1.0;
        vec3 bump = (vec3(0.0, a.y, a.x) * w.x + vec3(b.x, 0.0, b.y) * w.y + vec3(e.x, e.y, 0.0) * w.z) * (metal > 0.5 ? 0.8 : 1.6);
        vec3 t = normalize(abs(nb.y) < 0.95 ? cross(vec3(0.0, 1.0, 0.0), nb) : cross(nb, vec3(0.0, 0.0, 1.0)));
        NORMAL = normalize(normalize(NORMAL) + normalize(TANGENT) * dot(bump, t) + normalize(BINORMAL) * dot(bump, cross(nb, t)));
        vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz, back = reflect(-v, n);
        float r = clamp(o.g, 0.1, 1.0), k = 0.0, gold = smoothstep(1.46, 1.54, kind);
        if (metal > 0.5) {
            c = mix(c * vec3(0.62, 0.50, 0.40), vec3(0.95, 0.62, 0.24) * (0.75 + 0.25 * c.r), gold);
            r = mix(max(r, 0.42), 0.34, gold);
            k = 0.72;
        } else {  // sandstone: layers of the old sea floor, and worn paler where wind and hands come to
            float bend = texture(noise, at.xz / 3.1).r;
            float layer = texture(noise, vec2(at.y * 0.55 + bend * 0.22, 0.37)).r, fine = texture(noise, vec2(at.y * 2.3 + bend * 0.6, 0.71)).g;
            c *= mix(vec3(0.84, 0.70, 0.56), vec3(1.16, 1.06, 0.92), smoothstep(0.30, 0.70, layer * 0.7 + fine * 0.3));
            c *= 0.62 + 0.42 * smoothstep(0.35, 1.0, open);
            float wet = 1.0 - smoothstep(0.05, 0.42 + 0.25 * texture(noise, at.xz / 1.3).g, world.y);
            c *= 1.0 - 0.45 * wet;
            r = mix(r, 0.35, wet * 0.7);
        }
        vec3 own = mix(vec3(0.04), c, k), body = c * (1.0 - k), sum = vec3(0.0), spark = vec3(0.0);
        own += (max(vec3(1.0 - r), own) - own) * pow(1.0 - max(dot(n, v), 0.0), 5.0) * 0.6;
        for (int i = 0; i < 12; i++) {
            vec3 q = lamps[i].xyz - world;
            float r2 = dot(q, q);
            if (lamps[i].w <= 0.0 || r2 > 144.0)
                continue;
            q /= sqrt(max(r2, 1e-4));
            float s = wind.w * 1.7 + lamps[i].w * 17.0, edge = 1.0 - r2 / 144.0, nl = dot(n, q);
            float strong = edge * edge * (0.88 + 0.07 * sin(s * 3.1) + 0.05 * sin(s * 7.3 + 1.0)) * candle_strong / (r2 + 0.6);
            sum += candle.rgb * strong * (0.18 + 0.82 * max(nl, 0.0));
            spark += candle.rgb * strong * gloss(max(dot(n, normalize(q + v)), 0.0), r) * smoothstep(0.0, 0.2, nl);
        }
        near_light(vec4(core_at.xyz + vec3(0.0, 0.0, 0.25), core_at.w * 0.16), n, v, r, sum, spark);
        near_light(vec4(held_at.xyz, held_at.w * 0.42), n, v, r, sum, spark);
        vec3 still = mix(hall_down.rgb, hall_up.rgb, smoothstep(-1.0, 0.6, n.y)), far = mix(hall_down.rgb, hall_up.rgb, smoothstep(-1.0, 0.6, back.y));
        far = far * mix(1.0, 0.35 + 1.5 * smoothstep(0.0, 0.8, abs(back.y)), 1.0 - r) + sum * 0.35;
        ALBEDO = (body * (still + sum) + own * (far + spark)) * mix(1.0, o.r, 0.8) * mix(open, 1.0, 0.25);
    }
    FOG = vec4(hall_air.rgb, 1.0 - exp(-distance(world, CAMERA_POSITION_WORLD) * hall_air.w));
}
