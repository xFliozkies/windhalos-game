// One clock for everything a crack does: its glow swells before the sparks jump out of it, and dies down after them
uniform vec4 vents[12];  // the places the sparks come from; w: how strong

float rnd(uint n) {  // whole numbers: the same result on every graphics card
    n = (n << 13U) ^ n;
    n = n * (n * n * 15731U + 789221U) + 1376312589U;
    return float(n & 0x7fffffffU) / 2147483647.0;
}
float burst(uint vent, out uint slot, out float since) {  // gives how strong this burst is; since: seconds since it began, below 0 while it is still coming
    float every = mix(4.2, 7.0, rnd(vent * 17U + 3U)), turn = wind.w / every + rnd(vent * 31U + 7U);
    slot = uint(floor(turn));
    since = fract(turn) * every - 0.6 - 0.5 * rnd(slot * 57U + vent);
    float power = rnd(slot * 101U + vent * 13U);
    return (0.10 + 0.90 * power * power) * vents[vent].w * storm.w;  // many weak ones, few strong ones
}
float swell(vec2 p) {  // how much the next sparks add to the glow here
    float sum = 0.0;
    for (int i = 0; i < 12; i++) {
        vec2 q = p - vents[i].xz;
        float d2 = dot(q, q), since;
        if (d2 > 7.0 || vents[i].w <= 0.0)
            continue;
        uint slot;
        sum += burst(uint(i), slot, since) * exp(-d2 / 1.4) * smoothstep(-0.55, 0.05, since) * exp(-max(since, 0.0) / 0.9);
    }
    return sum;
}
