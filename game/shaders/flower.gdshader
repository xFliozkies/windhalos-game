shader_type
    spatial;  // small flowers. The matrix of an instance is no matrix: first column = turn, second = size and own value, third = height of the stem. CUSTOM0: color, a = 0..1 along the stem, 2 = the head
render_mode skip_vertex_transform, specular_disabled, ambient_light_disabled, cull_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
varying vec3 color;
varying float lit;
varying vec4 veil;
varying vec3 up;
void vertex() {
    mat4 M = MODEL_MATRIX;
    vec3 root = M[3].xyz, eye = CAMERA_POSITION_WORLD;
    if (kneels.z > 0.0)
        M[2].x *= 1.0 - 0.85 * knelt(root.xz);
    float c = M[0].x, s = M[0].z, size = M[1].x, high = M[2].x, own = M[2].y, d = distance(root, eye);
    size *= 1.0 - smoothstep(48.0, 62.0, d);
    bool head = CUSTOM0.a > 1.5;
    float t = head ? 1.0 : CUSTOM0.a;
    float gust = textureLod(noise, (root.xz - wind.xy * wind.w * 5.5) / 83.0, 2.0).g - 0.45;
    vec2 way = vec2(c, s) * 0.05 + wind.xy * (0.05 + gust * 0.10) * wind.z +
               vec2(sin(wind.w * 3.1 + own * 40.0), cos(wind.w * 2.7 + own * 31.0)) * 0.008;
    if (shouts[0].w > 0.0)
        way += shouted(root.xz).xy * high * size * 0.9;
    vec3 p = root + vec3(way.x * t * t, high * t * size, way.y * t * t);
    vec3 v = VERTEX;
    float wide = max(1.0, d * 0.0014 * 1.5 / 0.046);
    vec3 lean = normalize(vec3(c * 0.35 + sun_dir.x * 0.25, 1.0, s * 0.35 + sun_dir.z * 0.25)),
         a = normalize(cross(lean, vec3(0.0, 0.0, 1.0))), b = cross(a, lean);
    if (head)
        p += (a * v.x + lean * v.y + b * v.z) * size * wide;
    else
        p += vec3(v.x, 0.0, v.z) * max(1.0, d * 0.0014 / 0.0044) * step(0.001, size);
    up = head ? normalize(a * NORMAL.x + lean * NORMAL.y + b * NORMAL.z) : vec3(0.0, 1.0, 0.0);
    color = CUSTOM0.rgb * (head ? 1.0 : 0.6 + 0.8 * t);
    lit = clamp((dot(up, sun_dir.xyz) + 0.3) / 1.3, 0.0, 1.0) * sunlit(textureLod(fine_sun, on(fine_map, root.xz), 0.0).ra);
    veil = air(p, eye);
    NORMAL = (VIEW_MATRIX * vec4(up, 0.0)).xyz;
    VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}
void fragment() {
    ALBEDO = color;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = color * ambient(normalize(up));
    FOG = veil;
}
void light() {
    DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
