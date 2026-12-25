// How strongly a magical plant shines: it breathes slowly, each at its own time; while light gathers in the cloud before a strike all of them grow bright together
float strength(vec3 foot) {
    float own = fract(dot(foot.xz, vec2(0.37, 0.73))) * 6.283;
    return 0.80 + 0.20 * sin(wind.w * 0.9 + own) + 1.1 * clamp(charge_at.z, 0.0, 1.0) + 0.5 * clamp(flash_at.w, 0.0, 1.0);
}
