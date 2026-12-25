shader_type spatial;  // the lightning itself: thin strips that turn to the eye, never thinner than two pixels
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
uniform float power = 1.0;
varying float side;
varying float strong;
void vertex() {
    vec3 to = CAMERA_POSITION_WORLD - VERTEX, s = normalize(cross(NORMAL, to));
    side = COLOR.r * 2.0 - 1.0;
    strong = COLOR.g;
    VERTEX += s * side * max(0.9 * COLOR.g, length(to) * 0.0034 * COLOR.g);
}
void fragment() {
    float a = min(abs(side), 1.0), core = 1.0 - smoothstep(0.10, 0.26, a), halo = pow(1.0 - a, 2.6);
    ALBEDO = (vec3(1.0, 0.98, 1.0) * core * 1.6 + vec3(0.42, 0.50, 1.0) * halo * 0.55) * power * mix(0.55, 1.0, strong);
    FOG = vec4(0.0);
}
