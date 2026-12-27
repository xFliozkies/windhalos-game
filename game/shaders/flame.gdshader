shader_type spatial;  // a small fire, always turned to the eye
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;
#include "storm.gdshaderinc"
varying float own;
varying float far_;
void vertex() {
    vec3 root = MODEL_MATRIX[3].xyz, to = CAMERA_POSITION_WORLD - root;
    own = INSTANCE_CUSTOM.x;
    far_ = length(to);
    vec3 side = normalize(vec3(to.z, 0.0, -to.x));
    float big = length(MODEL_MATRIX[1].xyz);
    vec3 p = root + (side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0)) * big + to / max(far_, 0.1) * 0.04;
    VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}
void fragment() {
    float t = wind.w * 1.3 + own * 31.0, y = 1.0 - UV.y;
    float sway = (texture(noise, vec2(own * 7.3, y * 0.10 - t * 0.35)).g - 0.5) * 0.9 * y;
    float x = (UV.x - 0.5) * 2.0 + sway;
    float wide = 0.62 * pow(max(y, 0.0), 0.45) * pow(max(1.0 - y / (0.80 + 0.18 * texture(noise, vec2(t * 0.21, own)).r), 0.0), 0.75);
    float body = smoothstep(0.0, 0.22, wide - abs(x)), core = smoothstep(0.10, 0.42, wide * 0.8 - abs(x) - y * 0.12);
    float glow = exp(-3.2 * length(vec2(x, (y - 0.32) * 1.5))) * 0.10;
    ALBEDO = (vec3(1.0, 0.30, 0.06) * body * 0.9 + vec3(1.0, 0.72, 0.32) * core * 1.1 + vec3(1.0, 0.35, 0.10) * glow * smoothstep(1.0, 0.55, abs(UV.x - 0.5) * 2.0) * smoothstep(1.0, 0.7, y) * smoothstep(0.0, 0.12, y)) * exp(-far_ / 260.0);
}
