// The meadow. sow.glsl has worked out every blade in view; here it becomes a thin stem that bends and twists, and it is shaded as if it were round, never as a flat strip.
// Mesh: VERTEX = side -1..1, place along the blade 0..1. The matrix of an instance is no matrix: its rows are root + width, two arms of the curve + twist.
shader_type spatial;
render_mode skip_vertex_transform, specular_disabled, ambient_light_disabled, cull_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
uniform float pixel = 0.0014;
uniform float bold = 1.0;  // width of one pixel at 1 m; bold: broader blades where there are fewer
uniform vec4 straw_foot : source_color;
uniform vec4 red_straw_foot : source_color;
uniform vec4 straw : source_color;
uniform vec4 red_straw : source_color;
uniform vec4 straw_tip : source_color;
uniform vec4 red_straw_tip : source_color;
uniform vec4 pale : source_color;
uniform vec4 red_pale : source_color;
uniform vec4 rust : source_color;
uniform vec4 red_rust : source_color;
uniform vec4 leaf_foot : source_color;
uniform vec4 red_leaf_foot : source_color;
uniform vec4 leaf : source_color;
uniform vec4 red_leaf : source_color;
uniform vec4 leaf_tip : source_color;
uniform vec4 red_leaf_tip : source_color;
uniform float deep_shade = 0.30;
varying vec3 across;
varying vec3 facing;
varying vec3 tint;
varying vec4 mixed;  // mixed: side, open to the light, baked sun, how round
varying vec3 ground_n;
varying float through;
varying float grain;
varying vec4 veil;
varying float lit;  // grain: place along a stalk that carries an ear

vec3 three(float v) {
    float c = floor(v / 65536.0), b = floor((v - c * 65536.0) / 256.0);
    return vec3(v - c * 65536.0 - b * 256.0, b, c) / 255.0;
}
void vertex() {
    float sd = VERTEX.x, t = VERTEX.y;
    mat4 M = MODEL_MATRIX;
    vec3 root = vec3(M[0].x, M[1].x, M[2].x), p1 = vec3(M[0].y, M[1].y, M[2].y), p2 = vec3(M[0].z, M[1].z, M[2].z);
    float wide = M[3].x;
    vec3 a = three(INSTANCE_CUSTOM.x), b = three(INSTANCE_CUSTOM.y), c = three(INSTANCE_CUSTOM.z), e = three(INSTANCE_CUSTOM.w);
    float old = a.x, near_path = b.y, small = c.z, keep = e.z;
    bool is_straw = b.x > 0.4, ear = b.x > 0.7, bleached = b.x > 0.6 && !ear || b.x > 0.9;
    if (shouts[0].w > 0.0) {
        vec3 press = shouted(root.xz);
        float long = length(p2);
        p1 += vec3(press.x, 0.0, press.y) * long * 0.30;
        p2 = normalize(p2 + vec3(press.x, -0.55 * abs(press.z), press.y) * long * 1.5) * long;
    }
    if (kneels.z > 0.0) {
        float k = knelt(root.xz), long = length(p2) * mix(1.0, 0.55, k);
        vec2 off = root.xz - kneels.xy, flat_ = p2.xz / max(length(p2), 1e-3) + 2.2 * off / max(length(off), 0.05);  // away from the work
        vec2 lean = c.xy * 2.0 - 1.0;  // and along the slope, not level
        float fall = -dot(lean, flat_) / sqrt(max(1.0 - dot(lean, lean), 0.02));
        p1 = mix(p1, vec3(p1.x, p1.y * 0.08, p1.z) * 0.55, k);
        p2 = mix(p2, normalize(vec3(flat_.x, fall + 0.05 * length(flat_), flat_.y) + vec3(1e-4, 0.0, 0.0)) * long, k);
    }
    vec3 eye = CAMERA_POSITION_WORLD;
    float d = distance(root, eye);
    vec3 p = root + 2.0 * t * (1.0 - t) * p1 + t * t * p2, along = normalize((1.0 - t) * p1 + t * (p2 - p1));
    p.y -= 0.03 * (1.0 - t);
    // the ribbon: own side, twisted along the way, turned partly to the eye, so that it never shows only its edge
    float twist = M[3].y + t * M[3].z;
    vec3 side = normalize(vec3(-p2.z, 0.0, p2.x + 1e-5)), over = cross(along, side);
    vec3 s = side * cos(twist) + over * sin(twist), to = normalize(eye - p), v = normalize(cross(along, to) + vec3(1e-5));
    v *= dot(v, s) < 0.0 ? -1.0 : 1.0;
    s = normalize(mix(s, v, is_straw ? 0.75 : 0.45));
    float shape = is_straw ? min(1.0, 0.7 + t) * (1.0 - t * t * t) : (0.62 + 1.2 * t) * (1.0 - t * t);
    if (ear)
        shape = mix(shape, 1.25, smoothstep(0.62, 0.72, t) * (1.0 - smoothstep(0.88, 1.0, t)));
    wide = max(wide * shape * bold, pixel * d * 1.05 * min(1.0, shape * 1.6) * keep);
    p += s * sd * wide * 0.5;
    across = s;
    facing = normalize(cross(s, along));
    if (dot(facing, to) < 0.0)
        facing = -facing;
    ground_n.xz = c.xy * 2.0 - 1.0;
    ground_n.y = sqrt(max(1.0 - dot(ground_n.xz, ground_n.xz), 0.02));
    // color: dark foot, light tip; every lock and every blade a little different; from afar the differences melt together
    float far = smoothstep(12.0, 70.0, d), high = t * e.x * 2.0, mood = a.y - 0.5 + (a.z - 0.5) * mix(0.32, 0.14, far);
    float red = red_at(root.xz);
    vec3 straw_foot_ = mix(straw_foot.rgb, red_straw_foot.rgb, red), straw_ = mix(straw.rgb, red_straw.rgb, red), straw_tip_ = mix(straw_tip.rgb, red_straw_tip.rgb, red), pale_ = mix(pale.rgb, red_pale.rgb, red), rust_ = mix(rust.rgb, red_rust.rgb, red), leaf_foot_ = mix(leaf_foot.rgb, red_leaf_foot.rgb, red), leaf_ = mix(leaf.rgb, red_leaf.rgb, red), leaf_tip_ = mix(leaf_tip.rgb, red_leaf_tip.rgb, red);
    vec3 mid = is_straw ? straw_ : leaf_, foot = mix(is_straw ? straw_foot_ : leaf_foot_, mid, 0.55 * near_path),
         tip = is_straw ? straw_tip_ : leaf_tip_;
    mid = mix(mix(leaf_, mid, 0.35), mid, old);
    tip = mix(mix(leaf_tip_, tip, 0.45), tip, old);
    if (bleached) {
        mid = mix(mid, pale_, 0.45 * old);
        tip = mix(tip, pale_, 0.8 * old);
    }
    if (is_straw) {
        float rusty = smoothstep(0.60, 1.0, old + (a.y - 0.5) * 0.6) * 0.65;
        mid = mix(mid, rust_ * 0.82, rusty);
        tip = mix(tip, rust_ * 1.12, rusty * 0.8);
    }  // the ripe crests turn to rust
    tint = mix(foot, mid, smoothstep(0.0, 0.42, t));
    tint = mix(tint, tip, smoothstep(0.40, 1.0, t));
    tint *= 1.0 + mood;
    vec3 mean = mix(leaf_, straw_, old) * (1.0 + (small - 0.5) * 0.3);
    tint = mix(tint, mean, far * 0.45);
    float open = mix(deep_shade, 1.0, smoothstep(0.02, 0.62, high + (small - 0.5) * 0.35 + 0.10)) * mix(1.0, 0.76, e.y * (1.0 - far * 0.6));
    open = mix(open, 0.95, max(far * 0.6, near_path * 0.5));
    mixed = vec4(sd, open, b.z, mix(0.95, 0.35, smoothstep(3.0, 25.0, d)));
    grain = ear ? t : 0.0;
    through = max(-dot(facing, sun_dir.xyz), 0.0) * (is_straw ? 0.45 : 0.75);
    veil = air(p, eye);
    NORMAL = (VIEW_MATRIX * vec4(facing, 0.0)).xyz;
    VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}
void fragment() {
    float s = clamp(mixed.x, -1.0, 1.0);
    vec3 n = normalize(normalize(facing + across * s * mixed.w) * 0.62 + mix(vec3(0.0, 1.0, 0.0), ground_n, 0.55) * 0.38);
    vec3 c = tint * (1.0 - 0.10 * (1.0 - abs(s)) * mixed.w);
    if (grain > 0.64)
        c *= 0.74 +
             0.42 * smoothstep(0.25, 0.75, abs(fract(grain * 34.0 - abs(s) * 0.8) * 2.0 - 1.0));  // the grains of an ear stand like a braid
    lit = clamp((dot(n, sun_dir.xyz) + 0.62) / 1.62, 0.0, 1.0) * mixed.z *
          mixed.y;  // a meadow scatters the light: soft from the sun to the shade
    ALBEDO = c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = c * ambient(n) * mix(0.55, 1.0, mixed.y) * mix(mixed.y, 1.0, 0.45);
    FOG = veil;
}
void light() {
    DIFFUSE_LIGHT += (vec3(lit) + through * mixed.z * mixed.y * vec3(1.05, 1.0, 0.55)) * ATTENUATION * LIGHT_COLOR / PI;
}
