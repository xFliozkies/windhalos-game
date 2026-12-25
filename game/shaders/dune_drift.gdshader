shader_type spatial;  // sand in the air: low ribbons round the eye (part 0), and plumes that the wind tears off sharp crests (part 1)
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, blend_mix;
#include "dune.gdshaderinc"
uniform float part = 0.0;
uniform float reach = 46.0;
varying vec3 world;
varying float much;
varying vec2 q;
void vertex() {
    vec3 eye = CAMERA_POSITION_WORLD;
    if (part < 0.5) {  // sheets that lie one over the other a hand's breadth above the ground and follow it
        vec2 p = floor(eye.xz) + VERTEX.xz * reach;
        float h = textureLod(fine_height, on(fine_map, p), 0.0).r;
        world = vec3(p.x, h + VERTEX.y * (0.5 + 0.9 * front(p)), p.y);
        much = (1.0 - smoothstep(0.55, 1.0, length(VERTEX.xz))) * smoothstep(1.5, 6.0, distance(world, eye));
        much *= 1.0 - smoothstep(0.2, 0.7, textureLod(fine_grows, on(fine_map, p), 2.0).g);  // not through houses and lanes
        q = vec2(VERTEX.y, 0.0);
    } else {  // INSTANCE_CUSTOM: how sharp the crest is, a number of its own
        vec3 foot = MODEL_MATRIX[3].xyz, go = normalize(vec3(wind.x, 0.0, wind.y)), to = normalize(eye - foot);
        vec3 up = normalize(cross(cross(go, to), go));
        up = normalize(mix(vec3(0.0, 1.0, 0.0), up * sign(up.y + 0.001), 0.35));
        float gust = front(foot.xz), long = 5.0 + 9.0 * INSTANCE_CUSTOM.x, tall = 0.5 + 1.5 * INSTANCE_CUSTOM.x;
        q = vec2(VERTEX.x, VERTEX.y);
        world = foot + go * VERTEX.x * long + up * (VERTEX.y * tall * (0.25 + VERTEX.x) - 0.25) - vec3(0.0, 0.10 * VERTEX.x * VERTEX.x * long, 0.0) + vec3(-go.z, 0.0, go.x) * VERTEX.z * 2.4;
        much = INSTANCE_CUSTOM.x * smoothstep(0.35, 0.95, gust) * wind.z * smoothstep(2.0, 9.0, distance(foot, eye)) * (1.0 - smoothstep(420.0, 700.0, distance(foot, eye)));
    }
    VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}
void fragment() {
    float d = distance(world, CAMERA_POSITION_WORLD), a, t = wind.w * wind.z;
    if (part < 0.5) {
        vec2 k = crosswise(world.xz);
        float layer_ = q.x * 9.0, x = running(world.xz + layer_ * 0.7);
        float fine_ = texture(noise, vec2(k.x / 1.3 + layer_, (k.y - t * 9.5) / 11.0)).g;
        a = x * smoothstep(0.30, 0.75, fine_) * (0.20 - 0.40 * q.x) * much;
    } else {
        vec2 k = crosswise(world.xz);
        float n = texture(noise, vec2((k.y - t * 10.5) / 13.0, world.y / 4.1 + k.x / 23.0)).r * 0.6 + texture(noise, vec2((k.y - t * 13.0) / 4.7, world.y / 1.5 + k.x / 9.0)).g * 0.4;
        float edge = smoothstep(0.0, 0.25, q.y) * (1.0 - smoothstep(0.35, 1.0, q.y)) * smoothstep(0.0, 0.10, q.x) * (1.0 - smoothstep(0.25, 1.0, q.x));
        a = edge * smoothstep(0.36, 0.70, n) * much * 0.55;
    }
    if (a < 0.004)
        discard;
    // each grain takes sun from every side
    float sun = sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra);
    float forward = pow(max(dot(normalize(world - CAMERA_POSITION_WORLD), sky_sun.xyz), 0.0), 4.0);
    ALBEDO = SAND * sand_tone(world.xz) * day_tint.rgb * (0.42 + 0.72 * sun + 0.8 * forward * sun);
    ALPHA = a;
    FOG = air(world, CAMERA_POSITION_WORLD);
}
