shader_type spatial;  // the Shadow Guide (remembrance/guide.gd): dark cloth that follows its legs, and whose hem falls into sand. No light passes through it: what is not there is left out point by point, so its shadow is right and no dune ever lies behind it
render_mode ambient_light_disabled, cull_disabled;
#include "dune.gdshaderinc"
uniform sampler2D base : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 1.0;
uniform float metal = 1.0;
uniform float dark = 0.0;  // 1: nothing to be seen but dark, inside the hood
instance uniform float cloth = 0.0;       // 1 the mantle, less the others, 0 the boots
instance uniform vec3 foot_a = vec3(0.0);  // in the world
instance uniform vec3 foot_b = vec3(0.0);
instance uniform vec4 root = vec4(0.0);    // where it stands, and how much of it is there
instance uniform vec4 drag = vec4(0.0);    // x, z: how fast it goes; y: how much wind it takes; w: 0 stands, 1 walks
varying vec3 world;
varying float over;  // metres over the sand
varying float seen;
varying float end_;  // of a sleeve: metres to its lower edge
float ground_(vec2 p) {
    return textureLod(fine_height, on(fine_map, p), 0.0).r;
}
vec2 pushed(vec2 q, vec2 leg, float low) {  // the cloth lies over the leg
    float far = length(leg);
    float reach = far * low + mix(0.10, 0.21, smoothstep(0.55, 0.9, low));
    float to = smoothstep(0.15, 0.95, dot(normalize(q + vec2(1e-4)), leg / max(far, 1e-3)));
    return leg / max(far, 1e-3) * max(reach - length(q), 0.0) * to * smoothstep(0.05, 0.3, far);
}
void vertex() {
    end_ = VERTEX.y + 0.47;
    vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
    if (cloth > 0.9) {
        float h = w.y - root.y, low = clamp(1.0 - h / 1.05, 0.0, 1.0);
        vec2 q = w.xz - root.xz;
        vec2 move = pushed(q, foot_a.xz - root.xz, low) + pushed(q, foot_b.xz - root.xz, low);
        float round_ = atan(q.y, q.x), t = wind.w;
        move -= drag.xz * low * low * 0.075 * smoothstep(-0.9, 0.5, -dot(normalize(q + vec2(1e-4)), normalize(drag.xz + vec2(1e-4))));  // behind it more than before it
        float wave = sin(round_ * 3.0 + t * 2.1 + h * 4.0) * 0.6 + sin(round_ * 5.0 - t * 3.3 + h * 6.0) * 0.4;
        move += normalize(q + vec2(1e-4)) * wave * low * (0.010 + 0.016 * drag.w + 0.012 * wind.z) * drag.y;
        w.xz += move;
        w.y += (ground_(w.xz) - root.y) * low;
        w.y = max(w.y, ground_(w.xz) + 0.01);
    } else if (cloth > 0.5) {  // the sleeves
        float low = clamp(-VERTEX.y / 0.55, 0.0, 1.0);
        w.xz -= drag.xz * low * low * 0.028;
        w.xz += vec2(sin(wind.w * 2.3 + VERTEX.y * 7.0), cos(wind.w * 1.9 + VERTEX.y * 6.0)) * low * 0.006 * drag.y;
    }
    world = w.xyz;
    over = world.y - ground_(world.xz);
    seen = sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra);
    VERTEX = (inverse(MODEL_MATRIX) * w).xyz;
}
void fragment() {
    float d = distance(world, CAMERA_POSITION_WORLD);
    vec2 u = UV * 0.9 + vec2(wind.w * 0.035, -wind.w * 0.06) * drag.y;
    float cloud = texture(noise, u * 0.55).r * 0.6 + texture(noise, u * 2.3 + 0.31).g * 0.4;
    float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
    float hem = 1.0;
    if (cloth > 0.9)
        hem = smoothstep(-0.02, 0.34, over + (cloud - 0.5) * 0.62);
    else if (cloth > 0.5 && dark < 0.5)
        hem = smoothstep(-0.05, 0.05, end_ + (cloud - 0.5) * 0.12);
    float whole = smoothstep(0.0, 1.0, root.w * 1.7 - cloud * 0.7);
    whole *= smoothstep(0.55, 1.3, d);  // nobody looks into it from within
    if (hem * whole <= grain * 0.98 + 0.01)
        discard;
    vec3 c = texture(base, UV).rgb * tint.rgb, o = texture(orm, UV).rgb;
    vec2 m = texture(relief, UV).rg * 2.0 - 1.0;
    float r = clamp(o.g * rough, 0.25, 1.0), k = o.b * metal * 0.72;
    if (!FRONT_FACING)
        NORMAL = -NORMAL;
    NORMAL = normalize(TANGENT * m.x + BINORMAL * m.y + NORMAL * sqrt(max(1.0 - dot(m, m), 0.0)));
    vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
    vec3 v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
    float edge = pow(1.0 - max(dot(n, v), 0.0), 3.0);
    vec3 dust = SAND * sand_tone(world.xz);
    if (cloth > 0.4)  // sand in the folds and at the edges
        c = mix(c, dust, 0.55 * (1.0 - hem) + 0.10 * smoothstep(0.55, 0.0, over) + 0.05 * cloud);
    float inside = FRONT_FACING ? 1.0 : 0.22;
    c *= mix(1.0, 0.12, dark * step(0.1, cloth) * step(cloth, 0.5));
    vec3 shine = mix(vec3(0.04), c, k);
    vec3 body = c * (1.0 - k) * ambient(n) + shine * ambient(reflect(-v, n)) * 1.3;
    body += ambient(n) * edge * 0.10 * (1.0 - dark);  // the nap of the cloth holds a little of the sky
    body += (c + shine) * lamp_light(world, n);
    ALBEDO = c * inside;
    ROUGHNESS = r;
    METALLIC = k;
    EMISSION = body * o.r * inside;
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {  // the sun, as in kit.gdshader
    float nl = dot(NORMAL, LIGHT);
    if (nl > 0.0) {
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
