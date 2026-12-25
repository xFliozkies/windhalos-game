// How strongly a magical plant shines: it breathes slowly, each at its own time; while light gathers in the cloud before a strike all of them grow bright together
// Deep under the rock, where hardly any light of the sky comes, they shine more strongly and farther
float dark_place(vec2 p) { return 1.0 - smoothstep(0.12, 0.50, textureLod(fine_light, on(fine_map, p), 0.0).a); }
float strength(vec3 foot) {
    float own = fract(dot(foot.xz, vec2(0.37, 0.73))) * 6.283;
    return (0.80 + 0.20 * sin(wind.w * 0.9 + own)) * (1.0 + 0.8 * dark_place(foot.xz)) + 1.1 * clamp(charge_at.z, 0.0, 1.0) + 0.5 * clamp(flash_at.w, 0.0, 1.0);
}
