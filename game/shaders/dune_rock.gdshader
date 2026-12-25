shader_type spatial;  // sandstone: arches, slabs, boulders, small stones
render_mode specular_disabled, ambient_light_disabled;
#include "dune.gdshaderinc"
uniform vec4 pale : source_color = vec4(1.0);
uniform vec4 rust : source_color = vec4(1.0);
uniform float sandy = 1.0;  // how much of the desert's sand lies on it and at its foot
varying vec3 world;
varying vec3 at;
varying vec3 side;
varying float lit;
varying flat float away;
void vertex() {
    vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    at = VERTEX * s + fract(MODEL_MATRIX[3].xyz * 0.137) * 7.0;
    side = NORMAL;
    away = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD);
}
void fragment() {
    if (melted(FRAGCOORD.xy, away))
        discard;
    float d = distance(world, CAMERA_POSITION_WORLD), open_ = 0.0;
    vec3 n = normalize(side), o;
    vec4 t = round_about(stone_base, stone_relief, at, n, 2.0, 0.85, o, open_);
    vec4 n1 = texture(noise, at.xz / 7.0 + at.y / 5.0), n2 = texture(noise, world.xz / 23.0 + world.y / 31.0);
    vec3 plain = STONE * (0.82 + 0.5 * n1.g);
    vec3 c = mix(t.rgb, plain, smoothstep(60.0, 220.0, d) * 0.7);
    // each layer has a tone of its own, and so has each block
    c *= mix(rust.rgb, pale.rgb, smoothstep(0.15, 0.85, COLOR.r * 0.65 + COLOR.b * 0.35)) * (0.88 + 0.24 * n2.r);
    c *= vec3(1.38, 1.95, 2.25);  // the supplied stone is a deep red; in the approved picture the sun has bleached it
    c *= mix(0.55, 1.0, COLOR.g);  // the seams between the layers
    // the relief lies in the frame of the stone, light in that of the world
    vec3 w = normalize((MODEL_MATRIX * vec4(o, 0.0)).xyz), flat_n = normalize((MODEL_MATRIX * vec4(n, 0.0)).xyz);
    // worn edges and flat tops carry sand; so does the foot
    float over = over_ground(world);
    vec3 sand = sand_color(world.xz);
    float lies = smoothstep(0.62, 0.95, flat_n.y) * smoothstep(0.35, 0.62, n1.r * 0.5 + (1.0 - t.a) * 0.5) * 0.75;
    lies = max(lies, 1.0 - smoothstep(0.0, 0.16, over + (n1.b - 0.5) * 0.22 + (t.a - 0.5) * 0.10));
    lies *= sandy;
    c = mix(c, sand, lies);
    w = normalize(mix(w, flat_n, lies * 0.7));
    float sky = COLOR.a * mix(open_, 1.0, lies * 0.6);
    // light that the bright sand throws back onto what stands in it
    float back = (1.0 - smoothstep(0.0, 2.5, over)) * max(0.35 - w.y, 0.0) * sandy;
    lit = max(dot(w, sun_dir.xyz), 0.0) * sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra) * mix(0.65, 1.0, open_);
    ALBEDO = c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    EMISSION = c * (ambient(w) * sky + bounce_color.rgb * back * sky + lamp_light(world, w));
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    DIFFUSE_LIGHT += lit * ATTENUATION * LIGHT_COLOR / PI;
}
