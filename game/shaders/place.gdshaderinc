// The two maps of the place: fine (1 m, 4 x 2 km; on the island its own, see LAND below) and far (8 m, 16 x 16 km)
global uniform sampler2D fine_grows : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D far_grows : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D fine_light : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D far_light : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D fine_sun : filter_linear_mipmap_anisotropic,
                                    repeat_disable;  // red: angle at which the sun comes over the land, alpha: how long before 180 it goes
global uniform sampler2D far_sun : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D fine_more : filter_linear_mipmap_anisotropic,
                                     repeat_disable;  // how close the path is, how tall the meadow, flowers, wet ground
#ifndef NOISE_KNOWN
#define NOISE_KNOWN
global uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
global uniform sampler2D fine_height : filter_linear, repeat_disable;
// The same five maps of the island. Both lands stay at hand, and LAND() reads the one where the eye is: when main.gd changed the maps over instead,
// the engine had to put every material together anew, two pictures of 30 ms in the crack
global uniform sampler2D isle_grows : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D isle_light : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D isle_sun : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D isle_more : filter_linear_mipmap_anisotropic, repeat_disable;
global uniform sampler2D isle_height : filter_linear, repeat_disable;
#define LAND(map, at) (isle_set.w > 0.5 ? texture(isle_##map, at) : texture(fine_##map, at))
#define LAND_LOD(map, at, lod) (isle_set.w > 0.5 ? textureLod(isle_##map, at, lod) : textureLod(fine_##map, at, lod))
#define LAND_GRAD(map, at, dx, dy) (isle_set.w > 0.5 ? textureGrad(isle_##map, at, dx, dy) : textureGrad(fine_##map, at, dx, dy))
global uniform vec4 fine_map;  // x, z of the edge, and how much of the map one metre is, along x and z
global uniform vec4 far_map;

vec2 on(vec4 m, vec2 p) {
    return (p - m.xy) * m.zw;
}
float in_fine(vec2 u) {
    if (isle_set.w > 0.5)
        return 1.0;  // round the island there is nothing
    vec2 e = min(u, 1.0 - u);
    return smoothstep(0.004, 0.05, min(e.x, e.y));
}
global uniform sampler2D realm : filter_linear, repeat_disable;  // red: how red the land is (land/red/plain.py, weight)
float red_at(vec2 p) {  // 0: highland, 1: the red land. Everything that has a color of the land asks here: ground, blades, bushes, stones
    if (isle_set.w > 0.5)
        return 1.0;
    float w = textureLod(realm, on(far_map, p), 0.0).r;
    if (w <= 0.0 || w >= 1.0)
        return w;
    float n = textureLod(noise, p / 71.0, 0.5).r * 0.6 + textureLod(noise, p / 23.0, 0.5).g * 0.4;  // it goes over in patches, not like a painted band
    return smoothstep(0.0, 1.0, clamp(w + (n - 0.5) * 6.0 * w * (1.0 - w), 0.0, 1.0));
}
global uniform mat4 shouts;  // "ren" (words/voice.gd), the last four: x z where, z: seconds since the shout, w: how far it goes; 0: none
vec3 shouted(vec2 p) {  // x z: which way the plants are pressed there, z: how much, 0 to 1
    vec3 sum = vec3(0.0);
    for (int i = 0; i < 4; i++) {
        vec4 q = shouts[i];
        if (q.w <= 0.0)
            break;
        vec2 off = p - q.xy;
        float d = length(off);
        if (d >= q.w)
            continue;
        float s = q.z - 0.80 * (1.0 - sqrt(1.0 - d / q.w));  // ROLLS in voice.gd
        if (s <= 0.0)
            continue;
        float much = smoothstep(0.0, 0.07, s) * exp(-max(s - 0.10, 0.0) / 0.42) * cos(min(s * 3.2, 7.0)) * (1.0 - 0.6 * d / q.w);
        sum += vec3(off / max(d, 0.2), 1.0) * much;
    }
    return clamp(sum, vec3(-1.0), vec3(1.0));
}
global uniform vec4 kneels;  // somebody works on the ground (craft/craft.gd): x z of the place, z: how far the plants are pressed down there, w: how wide, in metres
float knelt(vec2 p) {
    return kneels.z * (1.0 - smoothstep(0.65, 1.0, length(p - kneels.xy) / max(kneels.w, 0.01)));
}
float front(vec2 p) {
    return smoothstep(0.30, 0.70, textureLod(noise, (p - wind.xy * wind.w * 7.0) / 330.0, 2.0).r);
}  // the wide slow gust that runs over the land: 0 calm, 1 it blows. The same in sow.glsl and in main.gd, gust_at
