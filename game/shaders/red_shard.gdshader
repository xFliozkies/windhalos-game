shader_type spatial;  // STAND-IN for the shard of Wrath: deep red glass with a light in its foot
render_mode specular_disabled, ambient_light_disabled, cull_back;
#include "air.gdshaderinc"
varying vec3 world;
varying vec3 flat_n;
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    flat_n = NORMAL;
}
void fragment() {
    vec3 n = normalize(flat_n), v = normalize(CAMERA_POSITION_WORLD - world);
    float up = clamp((world.y - storm.z) / 7.2, 0.0, 1.0), face = max(dot(n, v), 0.0), rim = pow(1.0 - face, 3.0);
    vec3 q = vec3(storm.x, storm.z + 1.6, storm.y) - world;
    float heart = exp(-dot(cross(q, v), cross(q, v)) * 0.55);
    vec3 c = mix(vec3(0.30, 0.012, 0.022), vec3(0.11, 0.006, 0.016), up);
    float beat = 0.85 + 0.15 * sin(wind.w * 1.4);
    ALBEDO = c;
    ROUGHNESS = 1.0;
    EMISSION = c * ambient(n) + vec3(1.0, 0.055, 0.05) * (heart * 1.15 + 0.10 * (1.0 - up)) * beat + vec3(0.55, 0.16, 0.18) * rim * 0.45 +
               sky_25.rgb * 0.16 * pow(max(dot(reflect(-v, n), vec3(0.0, 1.0, 0.0)), 0.0), 2.0);
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;
}
