// Light, air and sky for everything in this place: ground, cliffs, grass, bushes and water fade into the same blue.
// The values live in look.json, main.gd hands them over.
#include "storm.gdshaderinc"
global uniform vec4 air_near;  // the blue veil at some hundred metres
global uniform vec4 air_far;   // the veil at the horizon
global uniform vec4
    air_set;  // 1 / distance of the veil, largest amount, height where it has thinned to a third, how quickly it begins (measured in the picture: .64)
global uniform vec4 sky_low;
global uniform vec4 sky_10;
global uniform vec4 sky_25;
global uniform vec4 sky_45;
global uniform vec4 sky_top;
global uniform vec4 shade_color;   // light of the sky, where the sun does not reach
global uniform vec4 bounce_color;  // light from the ground, on undersides
global uniform vec4 sun_dir;       // towards the sun; w: nothing
global uniform vec4 sun_arc;       // x: how far the sun or the moon is on its way, 0..180 degrees
global uniform vec4 sky_glow;      // the band of light over the horizon where the sun stands low
global uniform vec4 sky_sun;       // towards the sun itself, also when it is down and the moon lights the land
global uniform vec4 day_tint;      // how bright the land is against the afternoon: 1

global uniform vec4 dune_gate;     // the dust in the arch between highland and desert, in the space where the eye is: x, y, z; w: 0 on the island, where there is none

vec4 gate_dust(vec3 eye, vec3 dir, float d) {  // light, and how much it hides. Exactly nothing where it would be too thin to see
    if (dune_gate.w <= 0.0)
        return vec4(0.0);
    vec3 q = eye + dir * min(d, distance(eye, dune_gate.xyz));
    float a = ball(eye, dir, d, dune_gate.xyz, 2.7) * 2.6;
    if (a < 0.05)
        return vec4(0.0);
    float t = wind.w, n = textureLod(noise, vec2(q.x + q.z - t * 1.9, q.y * 1.7 + t * 0.5) / 9.0, 1.0).r * 0.6 + textureLod(noise, vec2(q.x + q.z + t * 1.1, q.y * 1.3 - t * 0.8) / 4.3, 1.0).g * 0.4;
    a = 1.0 - exp(-(a - 0.05) * (0.75 + 1.1 * n));
    vec3 c = vec3(0.60, 0.40, 0.23) * (day_tint.rgb * 0.92) * (0.80 + 0.40 * n);
    return vec4(c * a, a);
}
vec3 glow(vec3 dir) {  // nothing by day
    float side = dot(dir.xz, sky_sun.xz) / max(length(dir.xz) * length(sky_sun.xz), 1e-4) * 0.5 + 0.5, up = max(dir.y, 0.0);
    return sky_glow.rgb * side * side * side * (0.70 * exp(-up * 9.0) + 0.30 * exp(-up * 3.0));
}
vec4 air(vec3 world, vec3 eye) {
    vec3 v = world - eye;
    float d = length(v), h = max(air_set.z, 1.0);
    float up = v.y / h;
    float thin = exp(-max(eye.y, 0.0) / h) * (abs(up) > 0.001 ? (1.0 - exp(-up)) / up : 1.0);  // thinner higher up, summed along the way
    float a = 1.0 - exp(-pow(max(d - 40.0, 0.0) * thin * air_set.x, air_set.w));
    vec4 veil = vec4(mix(air_near.rgb, air_far.rgb, a * a) + glow(v / max(d, 0.01)) * a * 0.8, min(a, air_set.y));
    vec4 fog = dust(eye, v / max(d, 0.01), d), sand = gate_dust(eye, v / max(d, 0.01), d);
    fog = vec4(fog.rgb * (1.0 - sand.a) + sand.rgb, 1.0 - (1.0 - fog.a) * (1.0 - sand.a));
    float all = max(1.0 - (1.0 - veil.a) * (1.0 - fog.a), 0.004);  // the dust lies in front of the blue
    vec4 sum = vec4((veil.rgb * veil.a * (1.0 - fog.a) + fog.rgb) / all, all);
    float sunk = isle_set.w * smoothstep(-70.0, -185.0, world.y);  // the root of the island goes down into the clouds
    return mix(sum, vec4(mix(air_near.rgb, air_far.rgb, 0.4), 1.0), sunk);
}
vec3 sky_color(vec3 dir) {
    float e = degrees(asin(clamp(dir.y, -1.0, 1.0)));
    vec3 c = mix(sky_low.rgb, sky_10.rgb, smoothstep(-1.0, 11.0, e));
    c = mix(c, sky_25.rgb, smoothstep(7.0, 28.0, e));
    c = mix(c, sky_45.rgb, smoothstep(20.0, 52.0, e));
    return mix(c, sky_top.rgb, smoothstep(42.0, 90.0, e));
}
float sunlit(vec2 way) {
    float a = sun_arc.x;
    return smoothstep(-1.2, 1.8, a - way.x * 90.0) * smoothstep(-1.2, 1.8, 180.0 - way.y * 90.0 - a);
}  // the hills in the way: way = when the light comes and when it goes (fine_sun, far_sun)
vec3 ambient(vec3 n) {
    return mix(bounce_color.rgb, shade_color.rgb, smoothstep(-1.0, 0.6, n.y)) + flash_on(n);
}
