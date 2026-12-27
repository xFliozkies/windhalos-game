// Dust, the light of the shard and the lightning in it. All of it is worked out along the line of sight with closed formulas: no volume, no real lights, no steps.
// The values live in look.json "storm" and "dust"; storm.gd hands them over.
#ifndef NOISE_KNOWN
#define NOISE_KNOWN
global uniform sampler2D noise : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
global uniform vec4 wind;  // direction x z, strength, time
global uniform vec4 storm;       // the heart: x, z, height of its floor; w: how much of the storm there is where the eye is, 0 in the highland
global uniform vec4 dust_set;    // how thick, height where it has thinned to a third, radius of the thick bank round the heart, how thick that is
global uniform vec4 dust_color;  // w: how strongly it takes the light of the shard
global uniform vec4 shard_light;
global uniform vec4 flash_at;  // where the lightning stands, w: how bright it is at this moment
global uniform vec4 flash_color;
global uniform vec4 flash_dir;  // from the eye to it
global uniform vec4 charge_at;  // x z: where light gathers inside the cloud before a strike, z: how much of it
global uniform vec4 sheet_at;  // x z: where a flash stays up in the cloud, z: how bright it is
global uniform mat4 struck_at;  // the last four strikes. x z: where it hit the ground, z: seconds since then, w: how hard

global uniform vec4 isle_set;  // the island: its middle x z, how far it reaches; w: 1 while the eye is in its space
global uniform vec4 lost_at;    // the place in the crack where one sees nothing: x, z, how far it reaches; w: height of the plain

// A ball of fog: how much of it one looks through. It thins out fast, with the fourth power of the distance
float ball(vec3 from, vec3 dir, float d, vec3 at, float wide) {
    vec3 q = at - from;
    float b = dot(q, dir), h2 = max(dot(q, q) - b * b, 0.0) + wide * wide, h = sqrt(h2);
    float t0 = -b, t1 = d - b, s = wide * wide;
    return s * s * ((t1 / (t1 * t1 + h2) - t0 / (t0 * t0 + h2)) / (2.0 * h2) + (atan(t1 / h) - atan(t0 / h)) / (2.0 * h2 * h));
}
// how much light a lamp throws into even dust along the way: the integral of 1 / distance squared
float lamp(vec3 from, vec3 dir, float d, vec3 at, float soft) {
    vec3 q = at - from;
    float b = dot(q, dir), h = sqrt(max(dot(q, q) - b * b, 0.0) + soft * soft);
    return (atan((d - b) / h) + atan(b / h)) / h;
}
vec4 dust_seen(vec3 eye, vec3 dir, float d, float banks) {  // light it adds, and how much it hides. banks: 0 for the sky, there they would look like curtains
    if (storm.w <= 0.0)
        return vec4(0.0);
    // it drifts over the land in banks, thicker here and thinner there
    float drift = 1.0, much = smoothstep(15.0, 90.0, d) * (1.0 - smoothstep(450.0, 900.0, d)) * (1.0 - smoothstep(-0.012, 0.012, dir.y)) * banks;
    if (much > 0.0) {
        vec2 there = eye.xz + dir.xz * min(d, 700.0) - wind.xy * wind.w * 2.6;
        drift = textureLod(noise, there / 310.0, 1.0).r * 0.65 + textureLod(noise, there / 97.0 + 0.4, 1.0).g * 0.35;
        drift = mix(1.0, 0.15 + 3.6 * smoothstep(0.38, 0.72, drift), much);
    }  // only where one looks down on it; upwards it would hang like curtains
    float h = dust_set.y, up = dir.y * d / h, base = exp(-max(eye.y - lost_at.w, -h) / h);
    float thin = base * (abs(up) > 0.001 ? (1.0 - exp(-clamp(up, -8.0, 40.0))) / up : 1.0);
    vec3 heart = vec3(storm.x, storm.z + 8.0, storm.y);
    float cap = ball(eye, dir, d, heart, dust_set.z) * dust_set.w;  // the cloud that hides the top of the hill
    float lost = lost_at.z > 0.0 ? ball(eye, dir, d, vec3(lost_at.x, lost_at.w + 3.0, lost_at.y), lost_at.z) * 0.62 : 0.0;
    float a = 1.0 - exp(-(d * thin * dust_set.x * drift + cap + lost) * storm.w);
    float away = distance(eye, heart), soft = clamp(away * 0.10, 3.0, 60.0);  // from afar no point of light, only a glow in the cloud
    float red = lamp(eye, dir, d, heart - vec3(0.0, 4.0, 0.0), soft) * (1.0 + soft * 0.09), white = flash_at.w > 0.0 ? lamp(eye, dir, d, flash_at.xyz, 16.0) : 0.0;
    vec3 c = mix(dust_color.rgb, dust_color.rgb * vec3(0.72, 0.80, 0.95), clamp(cap, 0.0, 1.0) * exp(-lost)) * a * (1.0 + flash_color.rgb * flash_at.w * 0.55);
    c += (shard_light.rgb * red * dust_color.w * storm.w + flash_color.rgb * white * flash_at.w * 3.6) * exp(-lost);  // nothing shines through the fog in the crack
    return vec4(c, a);
}
vec4 dust(vec3 eye, vec3 dir, float d) {
    return dust_seen(eye, dir, d, 1.0);
}
vec3 near_shard(vec3 world, vec3 n) {  // its light on stone and earth round about
    vec3 q = vec3(storm.x, storm.z + 3.0, storm.y) - world;
    float r2 = dot(q, q);
    return isle_set.w * shard_light.rgb * (0.35 + 0.65 * max(dot(n, q / sqrt(r2)), 0.0)) * 26.0 / (r2 + 14.0);
}
vec3 flash_on(vec3 n) {  // the lightning on the land: from its side, and a little from everywhere
    return flash_color.rgb * flash_at.w * (0.16 + 0.55 * max(dot(n, flash_dir.xyz), 0.0));
}
