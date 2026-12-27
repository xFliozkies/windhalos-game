shader_type spatial;  // the dragon (dragon.gd) in the light and air of the game: scales with a dull shine, wings the sun shines through
render_mode ambient_light_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;  // shade between the scales, roughness, nothing
uniform float shine = 0.6;                                 // share of the usual reflection
uniform float thin = 0.0;                                  // wings: how much sun comes through from the other side
varying vec3 world;
varying float seen;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    seen = sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra);
}

void fragment() {
    vec3 o = texture(orm, UV).rgb;
    vec3 m = texture(bumps, UV).xyz * 2.0 - 1.0;
    m.z = sqrt(max(1.0 - dot(m.xy, m.xy), 0.0));
    NORMAL = normalize(TANGENT * m.x + BINORMAL * m.y + NORMAL * m.z);
    vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
    float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
    ALBEDO = texture(base, UV).rgb;
    ROUGHNESS = clamp(o.g, 0.12, 1.0);
    vec3 r = reflect(-v, n);
    vec3 sky = mix(sky_color(vec3(r.x, max(r.y, 0.0), r.z)) * smoothstep(-0.4, 0.3, r.y), ambient(r), ROUGHNESS);
    float mirror = shine * (0.04 + 0.96 * edge * (1.0 - ROUGHNESS)) * (1.0 - 0.6 * ROUGHNESS);
    EMISSION = (ALBEDO * ambient(n) + sky * mirror) * o.r + ALBEDO * near_shard(world, n);
    FOG = air(world, CAMERA_POSITION_WORLD);
}

void light() {
    float nl = dot(NORMAL, LIGHT);
    vec3 sun = LIGHT_COLOR * ATTENUATION * seen;
    DIFFUSE_LIGHT += (max(nl, 0.0) + thin * max(-nl, 0.0) * vec3(1.0, 0.45, 0.25)) * sun / PI;
    vec3 h = normalize(LIGHT + VIEW);
    float a = ROUGHNESS * ROUGHNESS, a2 = a * a, nh = max(dot(NORMAL, h), 0.0), nv = max(dot(NORMAL, VIEW), 0.02), c = max(nl, 0.0);
    float d = nh * nh * (a2 - 1.0) + 1.0;
    float g = 0.5 / max(mix(2.0 * c * nv, c + nv, a), 1e-4);
    float f = 0.04 + 0.96 * pow(1.0 - max(dot(LIGHT, h), 0.0), 5.0);
    SPECULAR_LIGHT += shine * a2 / (PI * d * d) * g * f * c * sun;
}
