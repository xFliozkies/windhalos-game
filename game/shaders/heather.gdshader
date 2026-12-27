shader_type spatial;
render_mode cull_disabled, skip_vertex_transform, specular_disabled, ambient_light_disabled, alpha_to_coverage;
// Heather and juniper. COLOR: r sway, g one value per sprig, b open to the sky, a height
#include "air.gdshaderinc"
#include "place.gdshaderinc"
uniform sampler2D sprigs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 bud : source_color;
uniform vec4 leafy : source_color;
uniform vec4 red_bud : source_color;
uniform vec4 red_leafy : source_color;
uniform vec4 fade = vec4(-2.0, -1.0, 130.0, 160.0);
uniform bool last = false;
varying vec3 dome;
varying vec4 data;
varying float lit;
varying float tone;
varying vec4 veil;
varying float seen;
varying flat vec2 level;
varying flat float red;
void vertex() {
    vec3 root = MODEL_MATRIX[3].xyz, eye = CAMERA_POSITION_WORLD;
    float d = distance(root, eye);
    level = vec2(smoothstep(fade.x, fade.y, d), last ? 0.0 : smoothstep(fade.z, fade.w, d));
    if (last)
        VERTEX *= 1.0 - smoothstep(fade.z, fade.w, d);
    if (level.x <= 0.0 || level.y >= 1.0)
        VERTEX = vec3(0.0);
    vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
    vec2 q = root.xz;
    red = red_at(q);
    float own = COLOR.g * 6.283;
    float gust = textureLod(noise, (q - wind.xy * wind.w * 5.5) / 83.0, 2.0).g - 0.45;
    w.xz += (wind.xy * gust * 0.10 + vec2(sin(wind.w * 2.3 + own + q.x), cos(wind.w * 1.9 + own * 1.7 + q.y)) * 0.012) * COLOR.r * wind.z;
    if (shouts[0].w > 0.0)
        w.xz += shouted(q).xy * COLOR.r * 0.28;
    if (kneels.z > 0.0)
        w.y -= max(w.y - root.y, 0.0) * 0.85 * knelt(q);
    dome = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
    data = COLOR;
    tone = fract(dot(root.xz, vec2(0.731, 0.417)));
    veil = air(w.xyz, eye);
    seen = sunlit(textureLod(fine_sun, on(fine_map, q), 0.0).ra);
    VERTEX = (VIEW_MATRIX * w).xyz;
    NORMAL = (VIEW_MATRIX * vec4(dome, 0.0)).xyz;
}
void fragment() {
    if (level.x < 1.0 || level.y > 0.0) {
        float g = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
        if (g >= level.x || g < level.y)
            discard;
    }
    vec4 t = texture(sprigs, UV);
    ALPHA = t.a * (1.0 + max(textureQueryLod(sprigs, UV).x, 0.0) * 0.30);
    ALPHA_SCISSOR_THRESHOLD = 0.45;
    ALPHA_ANTIALIASING_EDGE = 0.30;
    ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(sprigs, 0));
    float pink = smoothstep(0.02, 0.10, t.r - t.g);
    vec3 c = t.rgb * mix(mix(leafy.rgb, red_leafy.rgb, red), mix(bud.rgb, red_bud.rgb, red) * mix(0.70, 1.22, smoothstep(0.35, 1.0, data.a)), pink) * 4.63 * (0.84 + 0.32 * tone) *
             (0.88 + 0.24 * data.g);
    vec3 n = normalize(dome + (vec3(fract(data.g * 7.0), fract(data.g * 13.0), fract(data.g * 23.0)) - 0.5) * 0.7);
    lit = clamp((dot(n, sun_dir.xyz) + 0.35) / 1.35, 0.0, 1.0) * mix(0.25, 1.0, data.b) * seen;
    ALBEDO = c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = c * ambient(n) * mix(0.30, 1.0, data.b);
    FOG = veil;
}
void light() {
    DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
