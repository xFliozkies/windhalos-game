// The bare earth of this place. Ground and rock both take it from here, so that where they meet nobody can say where one ends.
uniform vec4 dirt : source_color;
uniform vec4 dirt_dark : source_color;
vec3 earth_of(vec3 light_, vec3 dark_, vec2 p, vec4 q1, float hollow) {  // q1: noise at p / 2.1
    float a = texture(noise, p / 6.0).r, wide = texture(noise, p / 43.0).g;
    vec3 c = mix(dark_, light_, smoothstep(0.1, 0.8, a * 0.4 + q1.r * 0.3 + hollow * 0.25 + (wide - 0.5) * 0.5));
    return c * (1.0 + (q1.b - 0.5) * 0.16);
}
vec3 earth(vec2 p, vec4 q1, float hollow) {
    return earth_of(dirt.rgb, dirt_dark.rgb, p, q1, hollow);
}
