// Grit in the wind round about the eye, and glowing flakes near the heart. A box full of it goes along with the eye; where a grain is follows from the time alone.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
#include "air.gdshaderinc"
const vec3 BOX = vec3(44.0, 13.0, 44.0);
varying vec4 tone;

void vertex() {  // vertex: its place in the box 0..1, uv: corner, color: luck
    vec3 eye = CAMERA_POSITION_WORLD;
    float t = wind.w;
    float speed = 4.5 + 5.0 * COLOR.r;
    vec3 go = vec3(wind.x * speed, -0.35 + 0.7 * COLOR.g, wind.y * speed);
    vec3 p = VERTEX * BOX + go * t;
    p += vec3(sin(t * 1.3 + COLOR.b * 40.0), sin(t * 1.9 + COLOR.r * 40.0) * 0.6, cos(t * 1.1 + COLOR.g * 40.0)) * 0.5;
    p = eye + mod(p - eye, BOX) - BOX * 0.5;
    float d = distance(p, eye);
    vec2 to = p.xz - storm.xy;
    float hot = step(COLOR.b, 0.9 * exp(-dot(to, to) / 5200.0));  // the nearer to the heart, the more of them glow
    vec3 along = normalize(go);
    vec3 across = normalize(cross(along, eye - p));
    float size = mix(0.007, 0.014, COLOR.g) * (1.0 + hot * 1.3);
    float shown = max(size, d * 0.0007);
    vec2 q = UV * 2.0 - 1.0;
    VERTEX = p + across * q.x * shown + along * q.y * shown * mix(3.4, 1.6, hot);
    float edge = min(BOX.x * 0.5 - max(abs(p.x - eye.x), abs(p.z - eye.z)), BOX.y * 0.5 - abs(p.y - eye.y));
    float a = min(size / shown, 1.0) * smoothstep(0.0, 3.0, edge) * smoothstep(1.5, 4.0, d) * storm.w;
    vec3 c = dust_color.rgb * 0.62 + flash_color.rgb * flash_at.w * 0.3;
    float glim = 0.6 + 0.4 * sin(t * (3.0 + 5.0 * COLOR.r) + COLOR.g * 30.0);
    tone = mix(vec4(c * a * 0.8, a * 0.8), vec4(shard_light.rgb * glim * a * 2.2, 0.0), hot);
}

void fragment() {
    vec2 q = UV * 2.0 - 1.0;
    float a = 1.0 - smoothstep(0.35, 1.0, length(q));
    ALBEDO = tone.rgb * a;
    ALPHA = tone.a * a;
    FOG = vec4(0.0);
}
