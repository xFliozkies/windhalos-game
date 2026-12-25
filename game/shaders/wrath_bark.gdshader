shader_type spatial;  // wood of Wrath. The bark repeats every metre. Texture 1: color, texture 2: normal x y, shade, height
render_mode specular_disabled, ambient_light_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
#include "wrath_wind.gdshaderinc"
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nah : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 bark : source_color = vec4(0.43, 0.345, 0.32, 1.0);
uniform vec4 crack : source_color = vec4(0.20, 0.10, 0.09, 1.0);
uniform vec4 earth : source_color = vec4(0.424, 0.235, 0.208, 1.0);  // red earth that settles on top and at the foot
uniform float relief = 1.0;
uniform float roots = 1.7;  // up to here the wood lies on the land: it follows every slope, and no wind moves it
uniform vec2 lay = vec2(1.0);  // how often the bark repeats on a metre: smaller = longer, calmer grain
uniform vec4 burnt : source_color = vec4(0.115, 0.10, 0.105, 1.0);  // UV2.x says where the wood is charred
varying vec3 world;
varying flat vec2 level;
varying vec4 c;
varying vec4 veil;
varying float lit;
varying float seen;  // 0: the land stands between here and the sun
varying float over;
void vertex() {
    vec3 foot = MODEL_MATRIX[3].xyz, eye = CAMERA_POSITION_WORLD;
    c = COLOR;
    level = levels(foot, eye, COLOR.g, length(MODEL_MATRIX[1].xyz));
    vec4 bends = COLOR;
    bends.r *= smoothstep(0.7, roots + 0.3, VERTEX.y);
    vec3 w = blown((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, NORMAL, bends, foot);
    float lies_ = 1.0 - smoothstep(0.25, roots, VERTEX.y);
    if (lies_ > 0.0)
        w.y += lies_ * clamp(textureLod(fine_height, on(fine_map, w.xz), 0.0).r - textureLod(fine_height, on(fine_map, foot.xz), 0.0).r, -2.5, 2.5);
    world = w;
    over = VERTEX.y;
    veil = air(w, eye);
    seen = sunlit(textureLod(fine_sun, on(fine_map, foot.xz), 0.0).ra);
    VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
    if (level.x <= 0.0 || level.y >= 1.0) VERTEX = vec3(0.0);
}
void fragment() {
    if (hidden(FRAGCOORD.xy, level)) discard;
    vec4 b = texture(base, UV * lay), t = texture(nah, UV * lay);
    vec2 m = (t.rg * 2.0 - 1.0) * relief;
    vec3 n0 = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), n = normalize((INV_VIEW_MATRIX * vec4(normalize(NORMAL + TANGENT * m.x + BINORMAL * m.y), 0.0)).xyz);
    vec3 k = mix(crack.rgb, bark.rgb, smoothstep(0.15, 0.75, t.b)) * (b.r / 0.155) ;
    float cloud = texture(noise, vec2(world.x + world.z, world.y * 0.6) / 3.1).g;
    k *= mix(0.86, 1.12, cloud) * mix(0.62, 1.0, smoothstep(0.25, 0.8, c.a));
    float coal = smoothstep(0.40, 0.56, UV2.x + (t.a - 0.5) * 0.35 + (cloud - 0.5) * 0.3);
    if (coal > 0.0) {  // charred: matt black, broken into small blocks by cracks across the grain
        float across = texture(nah, vec2(UV.y * 1.9, UV.x * 1.3)).b;
        k = mix(k, burnt.rgb * mix(0.45, 1.25, t.b * smoothstep(0.35, 0.85, across)) * mix(0.85, 1.25, cloud), coal);
    }
    float lies = smoothstep(0.45, 0.95, n0.y + (cloud - 0.5) * 0.8) * mix(0.35, 0.12, smoothstep(0.6, 2.5, over)) + pow(1.0 - smoothstep(-0.05, 0.62 + 0.22 * cloud, over), 1.6) * 0.72;
    lies *= mix(1.0, 0.55, coal);  // coal sheds the dust
    k = mix(k, earth.rgb * (0.7 + 0.4 * t.b), lies);
    lit = clamp((dot(n, sun_dir.xyz) + 0.08) / 1.08, 0.0, 1.0);
    ALBEDO = k; ROUGHNESS = 1.0; SPECULAR = 0.0;
    EMISSION = k * near_shard(world, n) * 0.7 + k * ambient(n) * c.a * mix(0.55, 1.0, t.b);
    LIGHT_VERTEX = VERTEX + (VIEW_MATRIX * vec4(sun_dir.xyz, 0.0)).xyz * 0.03;
    FOG = veil;
}
void light() { DIFFUSE_LIGHT += lit * seen * ATTENUATION * LIGHT_COLOR / PI; }
