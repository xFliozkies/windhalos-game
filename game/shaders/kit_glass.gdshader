shader_type spatial;  // a memory: pale, and one sees through it. For everything of remembrance/kit.gd, and for bodies
render_mode unshaded, blend_mix, depth_draw_always, shadows_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
uniform sampler2D base : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 pale : source_color = vec4(0.96, 0.90, 0.78, 1.0);
uniform vec3 shines = vec3(0.0);
uniform float takes = 0.12;
uniform float only_depth = 0.0;  // 1: draws nothing, but keeps what lies behind the first surface from showing through (kit.gd, glass)
instance uniform vec4 woken = vec4(0.0);
instance uniform float seen = 1.0;  // 0: gone
varying vec3 world;
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    if (seen <= 0.002)
        discard;
    ALPHA = 0.0;
    if (only_depth < 0.5) {
        vec3 c = texture(base, UV).rgb * tint.rgb;
        float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0), tone = sqrt(dot(c, vec3(0.30, 0.59, 0.11)));
        float mist = textureLod(noise, vec2(world.x + world.z, world.y * 0.7 - wind.w * 0.06) / 1.7, 1.0).r;
        vec3 day = clamp(day_tint.rgb, 0.45, 1.0);  // at night it must not dazzle
        ALBEDO = (mix(pale.rgb, c, 0.22) * (0.72 + 0.40 * tone + 0.50 * edge) + shines * 0.15) * day + woken.rgb * woken.w * takes;
        ALPHA = clamp(0.34 + 0.24 * tone + 0.50 * edge + 0.22 * (mist - 0.5), 0.0, 0.92) * seen;
    }
}
