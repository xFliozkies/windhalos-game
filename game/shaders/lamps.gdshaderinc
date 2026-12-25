// The small fires of a village, without real lights: village.gd hands over those of the nearest one
global uniform vec4 lamps_mid;  // middle of the village, w: how strong, 0: none near
uniform vec4 lamps[12];         // place, w: a number of its own
vec3 lamp_light(vec3 world, vec3 n) {
    vec3 sum = vec3(0.0);
    if (lamps_mid.w <= 0.0 || distance(world, lamps_mid.xyz) > 48.0)
        return sum;
    for (int i = 0; i < 12; i++) {
        vec3 q = lamps[i].xyz - world;
        float r2 = dot(q, q);
        if (r2 > 90.0 || lamps[i].w <= 0.0)
            continue;
        float r = sqrt(r2), t = wind.w * 1.7 + lamps[i].w * 17.0;
        float beat = 0.88 + 0.07 * sin(t * 3.1) + 0.05 * sin(t * 7.3 + 1.0);
        float edge = 1.0 - r2 / 90.0;
        sum += vec3(1.0, 0.43, 0.13) * (0.22 + 0.78 * max(dot(n, q / max(r, 0.01)), 0.0)) * edge * edge * beat * 3.4 / (r2 + 0.7);
    }
    return sum * lamps_mid.w;
}
