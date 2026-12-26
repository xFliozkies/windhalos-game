// Where the lightning hits: dust that is thrown up and glowing crumbs. One mesh, moved by its age alone; nothing is counted on the processor.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
#include "air.gdshaderinc"
uniform float age = 0.0;
uniform float close = 1.0;  // finer grain for one that strikes beside the player
uniform float red = 1.0;  // 0: earth of the highland
varying vec4 veil;
varying float crumb;
varying float left;

void vertex() {  // vertex: way it flies, uv: corner, color: luck, size, luck, 1 for a crumb
    vec3 at = MODEL_MATRIX[3].xyz;
    vec3 eye = CAMERA_POSITION_WORLD;
    crumb = COLOR.a;
    vec2 q = UV * 2.0 - 1.0;
    vec3 p;
    vec3 x = INV_VIEW_MATRIX[0].xyz;
    vec3 y = INV_VIEW_MATRIX[1].xyz;
    if (crumb > 0.5) {
        float life = 0.5 + 0.9 * COLOR.r;
        left = clamp(1.0 - age / life, 0.0, 1.0);
        vec3 fly = VERTEX * (9.0 + 13.0 * COLOR.b);
        p = at + fly * age + vec3(0.0, -8.0 * age * age, 0.0);
        vec3 along = normalize(fly + vec3(0.0, -16.0 * age, 0.0));
        vec3 across = normalize(cross(along, eye - p));
        float thick = max(0.035, distance(eye, p) * 0.0008);
        p += (along * q.y * thick * 5.0 + across * q.x * thick) * step(0.001, left);
    } else {
        float slow = 1.0 - exp(-age * 3.4);  // fast at first, then the air stops it
        left = smoothstep(0.0, 0.05, age) * pow(clamp(1.0 - age / (1.8 + 1.4 * COLOR.r), 0.0, 1.0), 1.5);
        p = at + VERTEX * (3.0 + 7.0 * COLOR.b) * slow + vec3(wind.x, 0.0, wind.y) * age * 1.6;
        float size = (1.2 + 3.4 * COLOR.g) * (0.35 + 0.9 * slow) * step(0.001, left);
        float a = COLOR.r * TAU + age * (COLOR.b - 0.5);
        p += (x * (q.x * cos(a) - q.y * sin(a)) + y * (q.x * sin(a) + q.y * cos(a))) * size;
    }
    VERTEX = p - at;
    veil = air(p, eye);
}

void fragment() {
    vec2 q = UV * 2.0 - 1.0;
    float r = length(q);
    if (crumb > 0.5) {
        float a = max(1.0 - r, 0.0) * left * (1.0 - veil.a);
        ALBEDO = mix(shard_light.rgb * 1.5, vec3(1.6, 1.3, 1.5), left * left) * a * 2.0;
        ALPHA = 0.0;
    } else {
        float n = texture(noise, UV * 0.11 * close + COLOR.rb).r * 0.6 + texture(noise, UV * 0.31 * close + COLOR.bg).r * 0.4;
        float a = smoothstep(0.0, 0.75, (1.0 - r) * (0.35 + 1.3 * n)) * left * 0.75;
        vec3 c = mix(vec3(0.23, 0.19, 0.135) * day_tint.rgb, dust_color.rgb * vec3(1.15, 0.68, 0.62), red) * (0.80 + 0.5 * n) + flash_color.rgb * flash_at.w * mix(0.05, 0.5, red);
        c = mix(c, veil.rgb, veil.a);
        ALBEDO = c * a;
        ALPHA = a;
    }
    FOG = vec4(0.0);
}
