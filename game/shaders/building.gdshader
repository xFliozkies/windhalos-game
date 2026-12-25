shader_type spatial;  // villages and ruins of Wrath
render_mode specular_disabled, ambient_light_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
#include "earth.gdshaderinc"
#include "lamps.gdshaderinc"
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic, repeat_disable;  // alpha: how open the place lies
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform vec4 fade = vec4(-2.0, -1.0, 9000.0, 9001.0);  // metres: this level comes, and goes
instance uniform float foot = 0.0;                               // height of the ground at this piece, above its own origin
varying vec3 world;
varying float over;
varying float lit;
varying flat vec2 level;
void vertex() {
    float d = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
    level = vec2(smoothstep(fade.x, fade.y, d), smoothstep(fade.z, fade.w, d));
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    over = VERTEX.y - foot;
}
void fragment() {
    if (level.x < 1.0 || level.y > 0.0) {
        float g = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
        if (g >= level.x || g < level.y)
            discard;
    }
    vec4 t = texture(base, UV), q1 = texture(noise, world.xz / 2.1), q2 = texture(noise, (world.xz + world.y * 0.7) / 0.9);
    vec3 c = t.rgb * COLOR.rgb;
    float open = t.a * COLOR.a;
    vec3 m = texture(relief, UV).xyz * 2.0 - 1.0;
    m.z = sqrt(max(1.0 - dot(m.xy, m.xy), 0.0));
    vec3 flat_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
    vec3 w = normalize((INV_VIEW_MATRIX * vec4(TANGENT * m.x + BINORMAL * m.y + NORMAL * m.z, 0.0)).xyz);
    // the same earth as on the ground lies at the foot and, as dust, on what is flat
    vec3 soil = earth(world.xz, q1, 1.0);
    float low = 1.0 - smoothstep(0.02, 0.42, over + (q1.g - 0.5) * 0.35 + (q2.r - 0.5) * 0.22);
    c = mix(c, soil * 0.92, low * 0.80);
    c = mix(c, soil, smoothstep(0.55, 0.95, flat_n.y) * smoothstep(0.35, 0.75, q2.g * 0.6 + q1.r * 0.4) * 0.45 * open);
    lit = max(dot(w, sun_dir.xyz), 0.0) * sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra);
    ALBEDO = c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = c * (ambient(w) * open + near_shard(world, w) + lamp_light(world, w) * mix(0.5, 1.0, open));
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
