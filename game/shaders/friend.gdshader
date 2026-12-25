shader_type spatial;  // the stand-in body of another player, in the light and air of this place
render_mode specular_disabled, ambient_light_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
instance uniform vec4 tint : source_color = vec4(0.5, 0.5, 0.5, 1.0);
varying vec3 world;
varying float seen;
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    seen = sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra);
}
void fragment() {
    vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
    ALBEDO = tint.rgb;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = tint.rgb * ambient(n);
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += clamp((dot(NORMAL, LIGHT) + 0.2) / 1.2, 0.0, 1.0) * ATTENUATION * seen * LIGHT_COLOR / PI;
}
