shader_type spatial;  // the grass on a turf roof: same colors, light and wind as the meadow (shaders/grass.gdshader)
render_mode cull_disabled, specular_disabled, ambient_light_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/place.gdshaderinc"
uniform vec4 leaf_foot : source_color;
uniform vec4 leaf : source_color;
uniform vec4 leaf_tip : source_color;
uniform vec4 straw_foot : source_color;
uniform vec4 straw : source_color;
uniform vec4 straw_tip : source_color;
uniform vec4 pale : source_color;
instance uniform vec4 fade = vec4(-2.0, -1.0, 9000.0, 9001.0);
instance uniform vec3 heart = vec3(0.0);
instance uniform vec3 middle = vec3(0.0);  // as in house.gdshader
instance uniform float own = 0.5;
varying vec3 world;
varying vec3 color;
varying float open;
varying float sunny;
varying flat vec2 level;
varying float lit;
void vertex() {
    float d = distance(heart, CAMERA_POSITION_WORLD), t = UV.x, r = UV.y, len = CUSTOM0.x;
    level = vec2(smoothstep(fade.x, fade.y, distance(middle, CAMERA_POSITION_WORLD)), smoothstep(fade.z, fade.w, d));
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    vec2 q = world.xz;
    float f = front(q);
    float g = textureLod(noise, (q - wind.xy * wind.w * 5.5) / 83.0, 2.0).g * 0.75 + textureLod(noise, (q - wind.xy * wind.w * 3.6) / 31.0, 1.0).g * 0.45 - 0.6;
    g = (g * (0.6 + 0.8 * f) + (f - 0.5) * 0.5) * wind.z;  // as in sow.glsl
    float by = t * t * len * (0.30 + 0.75 * g + sin(wind.w * (4.0 + 3.0 * r) + r * 40.0 + dot(q, vec2(1.7, 1.1))) * 0.09);
    world += vec3(wind.x * by, -abs(by) * 0.35, wind.y * by);
    VERTEX = transpose(mat3(MODEL_MATRIX)) * (world - MODEL_MATRIX[3].xyz);  // houses are never scaled
    float old = clamp(0.50 + (textureLod(noise, q / 9.0 + own, 1.0).r - 0.5) * 0.9 + (r - 0.5) * 0.5, 0.0, 1.0);
    bool dry = fract(r * 7.7) < mix(0.34, 0.80, old);
    vec3 a = dry ? straw_foot.rgb : leaf_foot.rgb, b = dry ? straw.rgb : leaf.rgb, c = dry ? straw_tip.rgb : leaf_tip.rgb;
    b = mix(mix(leaf.rgb, b, 0.35), b, old);
    c = mix(mix(leaf_tip.rgb, c, 0.45), c, old);
    if (fract(r * 31.0) < 0.12)
        c = mix(c, pale.rgb, 0.7);
    float far = smoothstep(12.0, 70.0, distance(world, CAMERA_POSITION_WORLD));
    color = mix(mix(a, b, smoothstep(0.0, 0.42, t)), c, smoothstep(0.40, 1.0, t)) * (1.0 + (fract(r * 13.0) - 0.5) * 0.30);
    color = mix(color, mix(leaf.rgb, straw.rgb, old), far * 0.45);
    open = mix(mix(0.46, 1.0, smoothstep(0.0, 0.6, t)), 0.92, far * 0.6);
    sunny = sunlit(textureLod(fine_sun, on(fine_map, q), 0.0).ra);
}
void fragment() {
    if (level.x < 1.0 || level.y > 0.0) {
        float g = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
        if (g >= level.x || g < level.y)
            discard;
    }
    vec3 n = normalize((INV_VIEW_MATRIX * vec4(FRONT_FACING ? NORMAL : -NORMAL, 0.0)).xyz);
    n = normalize(vec3(n.x, abs(n.y), n.z));
    lit = clamp((dot(n, sun_dir.xyz) + 0.62) / 1.62, 0.0, 1.0) * sunny * open;
    ALBEDO = color;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = color * ambient(n) * mix(0.55, 1.0, open);
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
