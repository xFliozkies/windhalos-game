shader_type spatial;  // the two magical plants of Wrath. Texture 1: color, alpha = veins that carry light. Texture 2: normal x y, shade, how thin
// Second uv: x = way of the light, 0 at the root, 1 at its end; y: 0 leaf or bark, 0.5 husk, 1 stone (there uv.x = 1 in the middle of a face, 0 at its edge)
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
#include "wrath_wind.gdshaderinc"
#include "magic.gdshaderinc"
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 other : source_color = vec4(0.35, 0.40, 0.20, 1.0);  // color of the leaves when the land has burnt back
uniform float recolor = 0.0;                                       // 0 Wrath, 1 the color above, and no light
varying vec3 world;
varying flat vec2 level;
varying flat float power;
varying flat vec3 foot_;
varying vec4 c;
varying vec4 veil;
varying float lit;
varying float seen;
void vertex() {
    vec3 foot = MODEL_MATRIX[3].xyz, eye = CAMERA_POSITION_WORLD;
    c = COLOR;
    foot_ = foot;
    level = levels(foot, eye, 0.5, length(MODEL_MATRIX[1].xyz));
    vec3 w = blown((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz), COLOR, foot);
    world = w;
    veil = air(w, eye);
    power = strength(foot) * (1.0 - recolor);
    seen = sunlit(textureLod(fine_sun, on(fine_map, foot.xz), 0.0).ra);
    VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
    if (level.x <= 0.0 || level.y >= 1.0) VERTEX = vec3(0.0);
}
void fragment() {
    if (hidden(FRAGCOORD.xy, level)) discard;
    vec3 view = normalize(CAMERA_POSITION_WORLD - world), fire = shard_light.rgb;
    float side = FRONT_FACING ? 1.0 : -1.0;
    if (UV2.y > 0.9) {  // a stone: smoky red glass, its light sits near the husk and looks out through every face
        vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
        vec3 q = world - foot_ - view * 0.06, a = abs(n);
        vec2 on_ = a.y > max(a.x, a.z) ? q.xz : (a.x > a.z ? q.zy : q.xy);
        float face = clamp(dot(n, view), 0.0, 1.0), way = UV2.x, cloud = smoothstep(0.12, 0.88, mix(texture(noise, on_ * 0.55 + c.g).g, texture(noise, on_ * 1.7 + c.g).r, 0.35));
        float edge = 1.0 - smoothstep(0.0, 0.05 + fwidth(UV.x), UV.x), heart = exp(-(way - 0.30) * (way - 0.30) * 7.0) * mix(0.35, 1.0, face * face) * (0.22 + 1.0 * cloud);
        vec3 k = mix(vec3(0.115, 0.012, 0.018), vec3(0.24, 0.055, 0.06), cloud) * mix(1.0, 1.9, edge);
        lit = clamp((dot(n, sun_dir.xyz) + 0.15) / 1.15, 0.0, 1.0);
        ALBEDO = k;
        vec3 up = reflect(-view, n);
        EMISSION = k * (ambient(n) + near_shard(world, n)) + sky_color(vec3(up.x, max(up.y, 0.02), up.z)) * (0.02 + 0.22 * pow(1.0 - face, 4.0));
        EMISSION += (fire * (0.035 + 0.50 * heart + 0.07 * edge) + vec3(1.0, 0.17, 0.11) * heart * heart * 0.42) * power;
    } else {
        vec4 b = texture(base, UV), t = texture(nal, UV);
        vec2 m = t.rg * 2.0 - 1.0;
        vec3 n = normalize(NORMAL * side + TANGENT * m.x * side + BINORMAL * m.y);
        n = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
        float open = c.a, thin = t.a * step(UV2.y, 0.7);
        vec3 k = b.rgb * mix(0.85, 1.12, c.g);
        k = mix(k, other.rgb * dot(k, vec3(0.3, 0.59, 0.11)) / 0.06, recolor * step(0.1, thin));
        k *= mix(vec3(0.62, 0.55, 0.64), vec3(1.0), smoothstep(0.2, 0.9, open));
        float f = dot(n, sun_dir.xyz);
        lit = clamp((f + 0.15) / 1.15, 0.0, 1.0) * mix(0.55, 1.0, open) + 0.45 * max(-f, 0.0) * thin * open;
        ALBEDO = k;
        EMISSION = k * near_shard(world, n) * 0.7 + k * ambient(n) * mix(0.45, 1.2, open) * mix(0.55, 1.0, t.b);
        // the light climbs from the root in slow waves; at the end of its way it is spent
        float wave = 1.0 - fract(UV2.x * 0.75 - wind.w * 0.16 + fract(foot_.x * 0.31 + foot_.z * 0.17) + c.g * 0.18);
        wave = exp(-pow((wave - 0.5) * 3.6, 2.0));
        float left = mix(1.0, 0.30, UV2.x), far = clamp(fwidth(UV.x) * 60.0, 0.0, 1.0);
        float vein = mix(b.a, 0.09, far * 0.6);  // from afar the net of veins melts into an even glow
        EMISSION += (fire * vein * (0.25 + 1.6 * wave) + vec3(1.0, 0.40, 0.33) * vein * vein * wave * 0.55) * left * power;
        float inside = exp(-UV2.x * 3.4) * thin;  // near the foot the whole leaf is lit through
        EMISSION += (fire * 0.07 + k * fire * 2.0) * inside * power * step(UV2.y, 0.3);
    }
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    LIGHT_VERTEX = VERTEX + (VIEW_MATRIX * vec4(sun_dir.xyz, 0.0)).xyz * 0.05;
    FOG = veil;
}
void light() { DIFFUSE_LIGHT += lit * seen * ATTENUATION * LIGHT_COLOR / PI; }
