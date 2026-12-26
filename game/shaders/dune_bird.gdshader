shader_type spatial;  // three birds that circle over the great arch. INSTANCE_CUSTOM: radius, height, start, speed; COLOR.r: how far out on the wing
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;
#include "dune.gdshaderinc"
varying vec3 world;
void vertex() {
    float r = 10.0 + 26.0 * INSTANCE_CUSTOM.x, a = INSTANCE_CUSTOM.z * 6.283 + wind.w * (0.10 + 0.05 * INSTANCE_CUSTOM.w);
    float flap_time = wind.w * (5.5 + 2.0 * INSTANCE_CUSTOM.w) + a * 3.0, glide = smoothstep(-0.2, 0.5, sin(wind.w * 0.45 + INSTANCE_CUSTOM.z * 9.0));
    vec3 go = vec3(-sin(a), 0.0, cos(a)), out_ = vec3(cos(a), 0.0, sin(a));
    vec3 p = VERTEX;
    p.y += COLOR.r * COLOR.r * (0.42 * sin(flap_time) * glide + 0.12);
    vec3 right = normalize(out_ + vec3(0.0, -0.28, 0.0)), up = cross(go, right);  // it leans into its circle
    up *= sign(up.y);
    vec3 at = MODEL_MATRIX[3].xyz + out_ * r * vec3(1.6, 0.0, 1.0) + vec3(0.0, INSTANCE_CUSTOM.y * 7.0 + 1.3 * sin(a * 2.0 + INSTANCE_CUSTOM.z * 5.0), 0.0);
    world = at + right * p.x + up * p.y + go * p.z;
    VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}
void fragment() {
    vec4 f = air(world, CAMERA_POSITION_WORLD);
    ALBEDO = vec3(0.045, 0.035, 0.030) * day_tint.rgb;
    FOG = f;
}
