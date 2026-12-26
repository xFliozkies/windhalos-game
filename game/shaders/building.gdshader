shader_type spatial;  // villages and ruins of Wrath
render_mode specular_disabled, ambient_light_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
#include "earth.gdshaderinc"
#include "lamps.gdshaderinc"
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic, repeat_disable;  // alpha: how open the place lies
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform vec4 fade = vec4(-2.0, -1.0, 9000.0, 9001.0);  // metres: this level comes, and goes
instance uniform float foot = 0.0;                               // height of the ground at this piece, above its own origin
instance uniform vec4 carving = vec4(0.0);                       // words on the front of this piece: x from, height from, x to, height to; nothing: none
uniform sampler2D words : filter_linear_mipmap_anisotropic, repeat_disable;  // how far inside a stroke, 128 = its edge, 1 = 8 cm (kirren/build.py)
varying vec3 own;      // the place on the piece itself
varying vec3 own_n;
varying vec3 from;     // the eye, seen from the piece
varying vec3 world;
varying float over;
varying float lit;
varying flat vec2 level;
void vertex() {
    float d = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
    level = vec2(smoothstep(fade.x, fade.y, d), smoothstep(fade.z, fade.w, d));
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    over = VERTEX.y - foot;
    own = VERTEX;
    own_n = NORMAL;
    from = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
// How deep the chisel went, metres: slanting sides, a flat ground, edges worn by weather
const float GROUND = 0.035;
float cut(vec2 p, vec2 dx, vec2 dy) {
    vec2 s = 1.0 / (carving.zw - carving.xy);
    vec2 at = (p - carving.xy) * s;
    float d = (textureGrad(words, vec2(at.x, 1.0 - at.y), dx * s, dy * s).r * 255.0 - 128.0) / 127.0 * 0.08;
    float worn = textureGrad(noise, p / 2.3, dx / 2.3, dy / 2.3).g - 0.5;
    d += worn * 0.012;
    return GROUND * smoothstep(-0.004, 0.034, d);
}
void fragment() {
    if (level.x < 1.0 || level.y > 0.0) {
        float g = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
        if (g >= level.x || g < level.y)
            discard;
    }
    vec4 t = texture(base, UV), q1 = texture(noise, world.xz / 2.1), q2 = texture(noise, (world.xz + world.y * 0.7) / 0.9);
    vec3 c = t.rgb * COLOR.rgb;
    float open = t.a * COLOR.a;
    vec3 m = texture(relief, UV).xyz * 2.0 - 1.0;
    m.z = sqrt(max(1.0 - dot(m.xy, m.xy), 0.0));
    vec3 flat_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
    vec3 w = normalize((INV_VIEW_MATRIX * vec4(TANGENT * m.x + BINORMAL * m.y + NORMAL * m.z, 0.0)).xyz);
    // the words: the line of sight goes on into the stone until it meets the ground of the cut
    if (carving.z > carving.x) {
        vec2 dx = dFdx(own.xy), dy = dFdy(own.xy);
        float front = smoothstep(0.80, 0.93, normalize(own_n).z);
        if (front > 0.0 && all(greaterThan(own.xy, carving.xy)) && all(lessThan(own.xy, carving.zw))) {
            vec3 go = normalize(own - from);
            vec2 step_ = go.xy / max(-go.z, 0.25) * GROUND / 10.0;
            vec2 p = own.xy;
            float deep = 0.0, last = 0.0;
            for (int i = 0; i < 10; i++) {
                float left_ = cut(p, dx, dy) - deep;
                if (left_ <= 0.0) {  // between the last two steps
                    p -= step_ * (last > 0.0 ? left_ / (left_ - last) : 0.0);
                    break;
                }
                last = left_;
                p += step_;
                deep += GROUND / 10.0;
            }
            float e = max(0.004, 0.7 * max(length(dx), length(dy)));
            float here = cut(p, dx, dy);
            vec2 down = vec2(cut(p + vec2(e, 0.0), dx, dy) - cut(p - vec2(e, 0.0), dx, dy), cut(p + vec2(0.0, e), dx, dy) - cut(p - vec2(0.0, e), dx, dy)) / (2.0 * e);
            w = normalize(w + mat3(MODEL_MATRIX) * vec3(down, 0.0) * front);
            float hollow = here / GROUND * front;
            c *= mix(1.0, 0.62, hollow);     // dust and old rain stay in the cut
            open *= mix(1.0, 0.60, hollow);  // and less sky reaches it
        }
    }
    // the same earth as on the ground lies at the foot and, as dust, on what is flat
    vec3 soil = earth(world.xz, q1, 1.0);
    float low = 1.0 - smoothstep(0.02, 0.42, over + (q1.g - 0.5) * 0.35 + (q2.r - 0.5) * 0.22);
    c = mix(c, soil * 0.92, low * 0.80);
    c = mix(c, soil, smoothstep(0.55, 0.95, flat_n.y) * smoothstep(0.35, 0.75, q2.g * 0.6 + q1.r * 0.4) * 0.45 * open);
    lit = max(dot(w, sun_dir.xyz), 0.0) * sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra);
    ALBEDO = c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = c * (ambient(w) * open + near_shard(world, w) + lamp_light(world, w) * mix(0.5, 1.0, open));
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
