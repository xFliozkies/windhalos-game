shader_type spatial;  // awnings. UV: place on the cloth 0..1; COLOR: its dye, alpha: how freely this point moves; UV2.x: number of stripes
render_mode specular_disabled, ambient_light_disabled, cull_disabled;
#include "dune.gdshaderinc"
varying vec3 world;
varying vec3 side;
varying float lit;
vec3 blown(vec3 p, float free) {
    float t = wind.w, g = 0.25 + 0.9 * front(p.xz) + 0.5 * (textureLod(noise, (p.xz - wind.xy * t * 5.0) / 19.0, 1.0).r - 0.5);
    float k = dot(p.xz, wind.xy), q = dot(p.xz, vec2(-wind.y, wind.x));
    float up = 0.55 * sin(k * 2.1 - t * 4.3 + q * 0.5) + 0.30 * sin(k * 4.7 - t * 8.1 - q * 1.7) + 0.20 * sin(q * 3.3 + t * 3.1);
    return p + (vec3(0.0, 1.0, 0.0) * (up * 0.15 * g + 0.10 * g) + vec3(wind.x, 0.0, wind.y) * 0.10 * g * (1.0 + 0.6 * up)) * free * wind.z;
}
void vertex() {
    vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
    vec3 a = normalize(cross(n, vec3(0.31, 0.2, 0.93))), b = cross(n, a);
    world = blown(p, COLOR.a);
    side = normalize(cross(blown(p + a * 0.1, COLOR.a) - world, blown(p + b * 0.1, COLOR.a) - world));
    side *= sign(dot(side, n));
    VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}
void fragment() {
    vec3 v = normalize(CAMERA_POSITION_WORLD - world), n = normalize(side);
    float under = step(dot(v, n), 0.0), d = distance(world, CAMERA_POSITION_WORLD);
    vec3 dye = pow(COLOR.rgb, vec3(2.2)), plain = vec3(0.60, 0.48, 0.32);
    float w = fwidth(UV.x * UV2.x) + 0.001, s = abs(fract(UV.x * UV2.x) - 0.5) * 2.0;
    vec3 c = UV2.x > 0.5 ? mix(dye, plain, smoothstep(0.62 - w, 0.62 + w, s)) : dye;
    vec4 q = texture(noise, UV * 1.3 + COLOR.r);
    c = mix(c, vec3(dot(c, vec3(0.35, 0.5, 0.15))) * vec3(1.1, 1.0, 0.85), 0.18 + 0.25 * q.g) * (0.84 + 0.32 * q.r);  // faded by the sun
    vec2 weave = UV * vec2(420.0, 300.0);
    c *= 1.0 - 0.14 * (0.5 + 0.5 * sin(weave.x * 6.283) * sin(weave.y * 6.283)) * (1.0 - smoothstep(0.2, 0.7, max(fwidth(weave.x), fwidth(weave.y))));
    float sun = dot(n, sun_dir.xyz), on_it = sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra);
    lit = (under > 0.5 ? max(sun, 0.0) * 0.34 : max(sun, 0.0)) * on_it;  // from below one sees the light that comes through
    vec3 up = under > 0.5 ? -n : n;
    ALBEDO = under > 0.5 ? c * c * 1.5 : c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = c * (ambient(up) * mix(1.0, 0.6, under) + bounce_color.rgb * under * 0.6 + lamp_light(world, up));
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += lit * mix(ATTENUATION, 1.0, 0.35 * step(dot(VIEW, NORMAL), 0.0)) * LIGHT_COLOR / PI;
}
