shader_type spatial;  // leaves of the plants of Wrath. Texture 1: color, alpha = distance to the rim. Texture 2: normal x y, shade, 1 leaf / 0 wood
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
#include "wrath_wind.gdshaderinc"
#include "lamps.gdshaderinc"
uniform float drape = 0.0;  // 1: the plant lies on the land like a cloth, on every slope
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D nal : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color = vec4(0.90, 0.86, 0.87, 1.0);          // over everything
uniform vec4 other : source_color = vec4(0.35, 0.40, 0.20, 1.0);  // color of the leaves when the land has burnt back
uniform float recolor = 0.0;                           // 0 Wrath, 1 the color above
uniform float relief = 1.0;
uniform float through = 0.35;                             // light that comes through a leaf from behind
varying vec3 world;
varying flat vec2 level;
varying vec4 c;
varying vec4 veil;
varying float lit;
varying float seen;  // 0: the land stands between here and the sun
void vertex() {
    vec3 foot = MODEL_MATRIX[3].xyz, eye = CAMERA_POSITION_WORLD;
    c = COLOR;
    level = levels(foot, eye, COLOR.g, length(MODEL_MATRIX[1].xyz));
    vec3 w = blown((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz), COLOR, foot);
    w.y += drape * clamp(textureLod(fine_height, on(fine_map, w.xz), 0.0).r - textureLod(fine_height, on(fine_map, foot.xz), 0.0).r, -1.0, 1.0);
    world = w;
    veil = air(w, eye);
    seen = sunlit(textureLod(fine_sun, on(fine_map, foot.xz), 0.0).ra);
    VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
    if (level.x <= 0.0 || level.y >= 1.0) VERTEX = vec3(0.0);
}
void fragment() {
    if (hidden(FRAGCOORD.xy, level)) discard;
    vec4 b = texture(base, UV), t = texture(nal, UV);
    vec2 px = fwidth(UV) * 2048.0;
    float mip = max(0.0, log2(max(px.x, px.y)));
    float a = b.a + 0.012 * mip + 0.062 * max(mip - 1.6, 0.0);  // thin tips do not melt away from afar
    if (a < 0.5) discard;
    vec2 m = (t.rg * 2.0 - 1.0) * relief;
    vec3 n = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + TANGENT * m.x + BINORMAL * m.y);  // both faces of a leaf take the light of the whole crown, so that it shades as one mass
    n = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
    float open = c.a, own = c.g;
    vec3 k = b.rgb * tint.rgb * mix(0.82, 1.16, own);
    k = mix(k, other.rgb * dot(k, vec3(0.3, 0.59, 0.11)) / 0.075, recolor * t.a);
    k *= mix(vec3(0.66, 0.60, 0.70), vec3(1.0), smoothstep(0.2, 0.9, open));
    float f = dot(n, sun_dir.xyz);
    lit = clamp((f + 0.20) / 1.20, 0.0, 1.0) * mix(0.55, 1.0, open) + through * max(-f, 0.0) * t.a * open;
    ALBEDO = k; ROUGHNESS = 1.0; SPECULAR = 0.0;
    EMISSION = k * (near_shard(world, n) * 0.7 + lamp_light(world, n)) + k * ambient(n) * mix(0.45, 1.25, open) * mix(0.55, 1.0, t.b);
    LIGHT_VERTEX = VERTEX + (VIEW_MATRIX * vec4(sun_dir.xyz, 0.0)).xyz * 0.07;  // a leaf throws no dotted shadow on itself
    FOG = veil;
}
void light() { DIFFUSE_LIGHT += lit * seen * ATTENUATION * LIGHT_COLOR / PI; }
