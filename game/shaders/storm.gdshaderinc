// Dust, the light of the shard and the lightning in it. All of it is worked out along the line of sight with closed formulas: no volume, no real lights, no steps.
// The values live in look.json "storm" and "dust"; storm.gd hands them over.
global uniform vec4 storm;       // the heart: x, z, height of its floor; w: 1 where there is a storm at all
global uniform vec4 dust_set;    // how thick, height where it has thinned to a third, radius of the thick bank round the heart, how thick that is
global uniform vec4 dust_color;  // w: how strongly it takes the light of the shard
global uniform vec4 shard_light;
global uniform vec4 flash_at;  // where the lightning stands, w: how bright it is at this moment
global uniform vec4 flash_color;
global uniform vec4 flash_dir;  // from the eye to it

// how much light a lamp throws into even dust along the way: the integral of 1 / distance squared
float lamp(vec3 from, vec3 dir, float d, vec3 at, float soft) {
    vec3 q = at - from;
    float b = dot(q, dir), h = sqrt(max(dot(q, q) - b * b, 0.0) + soft * soft);
    return (atan((d - b) / h) + atan(b / h)) / h;
}
vec4 dust(vec3 eye, vec3 dir, float d) {  // light it adds, and how much it hides
    if (storm.w <= 0.0)
        return vec4(0.0);
    float h = dust_set.y, up = dir.y * d / h, base = exp(-max(eye.y - storm.z, -h) / h);
    float thin = base * (abs(up) > 0.001 ? (1.0 - exp(-clamp(up, -8.0, 40.0))) / up : 1.0);
    vec3 heart = vec3(storm.x, storm.z + 6.0, storm.y);
    float bank = lamp(eye, dir, d, heart, dust_set.z) * dust_set.z * dust_set.z;  // metres of the bank one looks through
    float a = 1.0 - exp(-(d * thin * dust_set.x + bank * thin * dust_set.w));
    float red = lamp(eye, dir, d, heart - vec3(0.0, 2.0, 0.0), 3.0), white = lamp(eye, dir, d, flash_at.xyz, 16.0);
    vec3 c = dust_color.rgb * a * (1.0 + flash_color.rgb * flash_at.w * 0.55);
    c += shard_light.rgb * red * dust_color.w + flash_color.rgb * white * flash_at.w * 3.6;
    return vec4(c, a);
}
vec3 near_shard(vec3 world, vec3 n) {  // its light on stone and earth round about
    vec3 q = vec3(storm.x, storm.z + 3.0, storm.y) - world;
    float r2 = dot(q, q);
    return storm.w * shard_light.rgb * (0.35 + 0.65 * max(dot(n, q / sqrt(r2)), 0.0)) * 26.0 / (r2 + 14.0);
}
vec3 flash_on(vec3 n) {  // the lightning on the land: from its side, and a little from everywhere
    return flash_color.rgb * flash_at.w * (0.16 + 0.55 * max(dot(n, flash_dir.xyz), 0.0));
}
