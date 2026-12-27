shader_type spatial;  // the soft dark spot on the floor below a thing
render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
varying vec2 half_;
void vertex() {
    half_ = UV2;
    vec3 p = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;  // a little nearer to the eye: slabs of stone are not even, they would come through
    VERTEX = p * (1.0 - min(0.05 / max(length(p), 0.1), 0.3));
}
void fragment() {
    vec2 q = abs(UV) - half_;
    float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
    float s = 1.0 - smoothstep(-0.16, 0.20, d);
    ALBEDO = vec3(1.0) - vec3(0.50, 0.54, 0.58) * s * s;
}
