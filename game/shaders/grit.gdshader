// Dust in the wind round about the eye.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
#include "air.gdshaderinc"
const vec3 BOX = vec3(44.0, 13.0, 44.0);
varying vec4 tone;

void vertex() {  // vertex: its place in the box 0..1, uv: corner, color: luck
    vec3 eye = CAMERA_POSITION_WORLD, p, along;
    float t = wind.w, size, shown, a, d;
    vec2 q = UV * 2.0 - 1.0;
    float speed = 4.5 + 5.0 * COLOR.r;
    vec3 go = vec3(wind.x * speed, -0.35 + 0.7 * COLOR.g, wind.y * speed);
    p = VERTEX * BOX + go * t + vec3(sin(t * 1.3 + COLOR.b * 40.0), sin(t * 1.9 + COLOR.r * 40.0) * 0.6, cos(t * 1.1 + COLOR.g * 40.0)) * 0.5;
    p = eye + mod(p - eye, BOX) - BOX * 0.5;
    d = distance(p, eye);
    along = normalize(go);
    size = mix(0.004, 0.009, COLOR.g);
    shown = max(size, d * 0.0006);
    float edge = min(BOX.x * 0.5 - max(abs(p.x - eye.x), abs(p.z - eye.z)), BOX.y * 0.5 - abs(p.y - eye.y));
    a = min(size / shown, 1.0) * smoothstep(0.0, 3.0, edge) * smoothstep(1.5, 4.0, d) * storm.w * 0.55;
    tone = vec4((dust_color.rgb * 0.62 + flash_color.rgb * flash_at.w * 0.3) * a, a);
    vec3 across = normalize(cross(along, eye - p));
    VERTEX = p + across * q.x * shown + along * q.y * shown * 3.4;
}
void fragment() {
    float a = 1.0 - smoothstep(0.35, 1.0, length(UV * 2.0 - 1.0));
    ALBEDO = tone.rgb * a;
    ALPHA = tone.a * a;
    FOG = vec4(0.0);
}
