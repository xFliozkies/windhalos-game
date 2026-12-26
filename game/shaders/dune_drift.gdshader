shader_type spatial;  // sand in the air: gusts that roll low over the ground round the eye (part 0), and threads that the wind lifts off sharp crests (part 1)
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, blend_mix;
#include "dune.gdshaderinc"
uniform float part = 0.0;
uniform float reach = 46.0;
varying vec3 world;
varying float much;
varying flat vec3 origin;
varying flat vec3 axis;
varying flat vec3 radius;
varying vec4 q;  // low drift: layer and lift. Crest plume: quad coordinates, seed and sunlight.
float rolls(vec2 p) {  // billows inside the gust, wider across the wind than along it. They run with it
    vec2 k = crosswise(p);
    float n = textureLod(noise, vec2(k.x / 190.0, (k.y - wind.w * wind.z * 6.2) / 105.0), 2.0).r;
    return smoothstep(0.35, 0.85, n) * front(p) * wind.z;
}
void vertex() {
    vec3 eye = CAMERA_POSITION_WORLD;
    if (part < 0.5) {  // sheets that lie one over the other a hand's breadth above the ground; a billow lifts and parts them
        float cell = reach / 20.0;  // keep the billows anchored to their grid as the camera walks
        vec2 p = round(eye.xz / cell) * cell + VERTEX.xz * reach;
        float h = textureLod(fine_height, on(fine_map, p), 0.0).r, roll = rolls(p);
        world = vec3(p.x, h + VERTEX.y * (0.36 + 0.65 * front(p) + 3.0 * roll) + 0.05 * roll, p.y);
        much = (1.0 - smoothstep(0.55, 1.0, length(VERTEX.xz))) * smoothstep(1.5, 7.0, distance(world, eye));
        much *= 1.0 - smoothstep(0.2, 0.7, textureLod(fine_grows, on(fine_map, p), 2.0).g);  // not through houses and lanes
        much *= smoothstep(0.02, 0.30, abs(normalize(world - eye).y) + 0.10);  // seen from the edge a sheet would be a line
        q = vec4(VERTEX.y, roll, 0.0, 0.0);
    } else {  // INSTANCE_CUSTOM: how sharp the crest is, a number of its own
        vec3 foot = MODEL_MATRIX[3].xyz;
        float own = INSTANCE_CUSTOM.y, away = distance(foot, eye), gust = front(foot.xz), sharp = INSTANCE_CUSTOM.x;
        much = sharp * mix(0.38, 1.0, smoothstep(0.15, 0.90, gust)) * wind.z * (1.0 - smoothstep(420.0, 700.0, away));
        float turn = (own - 0.5) * 0.30, c = cos(turn), s = sin(turn);
        vec3 go = normalize(vec3(wind.x * c - wind.y * s, 0.0, wind.x * s + wind.y * c)), to = (eye - foot) / max(away, 0.01);
        // Project a wind-aligned volume. Its thickness stays visible even looking straight downwind.
        float pulse = sin(wind.w * 1.8 + own * 40.0 + dot(foot.xz, wind.xy) * 0.27);
        radius = vec3((3.9 + 2.5 * sharp) * (0.82 + 0.24 * own), 1.1 + sharp * (0.55 + gust * 0.84 + 0.18 * pulse), 4.1 + own);
        axis = go;
        origin = foot + go * radius.x * 0.61 + vec3(0.0, radius.y * 0.19, 0.0);
        vec3 right = normalize(cross(to, vec3(0.0, 1.0, 0.0)) + 0.00001);
        vec3 up = cross(right, to);
        vec2 corner = VERTEX.xy * 2.0 - 1.0;
        world = origin + right * corner.x * 7.5 + up * corner.y * (radius.y + 6.8 * abs(to.y));
        q = vec4(corner, own, sunlit(textureLod(fine_sun, on(fine_map, foot.xz), 0.0).ra));
        much *= smoothstep(4.0, 11.0, away);
        if (much < 0.01)
            world = foot;  // nothing to draw
    }
    VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}
void fragment() {
    float a, sun, t = wind.w * wind.z;
    vec2 k = crosswise(world.xz);
    if (part < 0.5) {
        float layer_ = q.x * 9.0, x = running(world.xz + layer_ * 0.7);
        float fine_ = texture(noise, vec2(k.x / 11.0 + layer_, (k.y - t * 8.1) / 39.0)).g, soft = texture(noise, vec2(k.x / 23.0 + layer_, (k.y - t * 7.0) / 61.0)).r;
        a = x * smoothstep(0.20, 0.95, fine_) * (0.105 - 0.23 * q.x);
        a += q.y * smoothstep(0.30, 0.90, soft * 0.65 + fine_ * 0.35) * (0.19 - 0.32 * q.x);  // the body of the billow, without an edge
        a *= much;
    } else {
        mat3 frame = mat3(axis, vec3(0.0, 1.0, 0.0), vec3(-axis.z, 0.0, axis.x));
        vec3 local = ((world - origin) * frame) / radius;
        vec3 ray = normalize(((world - CAMERA_POSITION_WORLD) * frame) / radius);
        vec3 p = local - ray * dot(local, ray);
        float edge = 1.0 - smoothstep(0.0, 0.99, dot(p, p));
        vec3 metres = p * radius;
        float along = metres.x - t * 6.2;
        float billow = texture(noise, vec2(along / 52.0, metres.z / 24.0 + q.z)).r;
        float lift = metres.y - metres.x * 0.14 + 0.38 * (billow - 0.5);
        float fine_ = texture(noise, vec2(along / 32.0, lift / 10.0 + metres.z / 24.0 + q.z)).g;
        float body = texture(noise, vec2(along / 55.0, lift / 17.0 + q.z)).r;
        edge *= 1.0 - smoothstep(0.72, 1.0, max(abs(q.x), abs(q.y)));
        a = much * edge * edge * (0.10 + 0.49 * smoothstep(0.25, 0.84, body * 0.55 + fine_ * 0.45));
    }
    if (a < 0.004)
        discard;
    // each grain takes sun from every side, most of all when one looks towards it. What flies off a crest is still in its sun when the ground below is not
    vec2 uv = on(fine_map, world.xz);
    a *= 1.0 - smoothstep(0.02, 0.90, textureLod(fine_grows, uv, 0.0).a);
    float here = sunlit(textureLod(fine_sun, uv, 0.0).ra);
    sun = part < 0.5 ? here : mix(here, q.w, 0.8);
    float forward = pow(max(dot(normalize(world - CAMERA_POSITION_WORLD), sky_sun.xyz), 0.0), 3.0);
    float low_sun = smoothstep(0.0, 0.13, sky_sun.y) * (1.0 - smoothstep(0.35, 0.60, sky_sun.y));
    vec3 dust_light = mix(SAND * sand_tone(world.xz), vec3(1.0, 0.69, 0.40), low_sun * (0.3 + 0.7 * forward));
    ALBEDO = dust_light * day_tint.rgb * (0.38 + 0.86 * sun + (0.95 + 1.2 * low_sun) * forward * sun);
    ALPHA = a;
    FOG = air(world, CAMERA_POSITION_WORLD);
}
