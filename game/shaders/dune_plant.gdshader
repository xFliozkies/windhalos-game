shader_type spatial;  // palms, acacias, scrub, grass and cacti: every color stands in the points themselves (land/dune/dune_flora.py)
render_mode specular_disabled, ambient_light_disabled, cull_disabled;
#include "dune.gdshaderinc"
uniform float sway = 0.55;  // metres that a point with UV.x = 1 moves in a strong gust
varying vec3 world;
varying vec3 side;
varying vec3 tone;
varying float over;
varying float lit;
varying flat float away;
void vertex() {
    vec3 foot = MODEL_MATRIX[3].xyz;
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    over = world.y - foot.y;
    away = distance(foot, CAMERA_POSITION_WORLD);
    side = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
    // it bends in the same gusts that drive the sand
    float t = wind.w, ph = fract(dot(foot.xz, vec2(0.37, 0.73))) * 6.283;
    float gust = front(world.xz) * 0.65 + textureLod(noise, (world.xz - wind.xy * t * 6.0) / 23.0, 1.0).r * 0.55;
    vec3 way = vec3(wind.x, -0.16, wind.y) * (gust - 0.18) + vec3(-wind.y, 0.35, wind.x) * 0.14 * sin(t * 1.7 + ph + world.x * 0.5 + world.y * 0.8);
    world += way * UV.x * sway * wind.z;
    world += side * UV.y * 0.022 * (0.35 + gust) * sin(t * 8.5 + dot(world, vec3(5.1, 3.7, 6.3))) * wind.z * step(0.001, UV.x);
    tone = pow(COLOR.rgb, vec3(2.2)) * (0.90 + 0.20 * fract(ph * 5.1));
    VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}
void fragment() {
    if (melted(FRAGCOORD.xy, away))
        discard;
    vec3 n = normalize(side), v = normalize(CAMERA_POSITION_WORLD - world);
    vec3 c = mix(tone, sand_color(world.xz) * 0.9, (1.0 - smoothstep(0.0, 0.10, over)) * 0.55);  // dust at the foot
    float thin = clamp(UV.y * 1.6, 0.0, 1.0), sun = dot(n, sun_dir.xyz);
    // leaves let the light through
    lit = mix(max(sun, 0.0), max(sun, 0.0) * 0.72 + max(-sun, 0.0) * 0.42 + 0.14, thin) * sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra) * (0.45 + 0.55 * COLOR.a);
    float back = (1.0 - smoothstep(0.0, 1.8, over)) * max(0.4 - n.y, 0.0);
    ALBEDO = c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = c * ((ambient(mix(n, vec3(0.0, 1.0, 0.0), thin * 0.5)) + bounce_color.rgb * back) * COLOR.a + lamp_light(world, n));
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
