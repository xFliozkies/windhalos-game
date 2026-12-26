shader_type spatial;  // the kingdom remembered (remembrance/kingdom.gd): what of it is not built of stone. Water that runs, water that falls, leaves and blossoms, the sand round the city, the light in the arch
render_mode ambient_light_disabled, cull_disabled;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
uniform int kind = 0;  // 0 water, 1 a fall, 2 leaves, 3 sand, 4 the way back
uniform float still = 0.0;                // 1: little motion, nothing runs
uniform vec2 runs = vec2(0.0, 0.0);       // which way the water goes, metres a second
uniform vec4 banks = vec4(0.0);           // x of the two banks in the world, height of their upper edge, z in the world where water falls in. 0: a round basin
uniform vec4 bed : source_color = vec4(0.56, 0.62, 0.50, 1.0);
uniform vec4 deep : source_color = vec4(0.03, 0.42, 0.43, 1.0);
uniform vec4 bank : source_color = vec4(0.70, 0.56, 0.40, 1.0);
uniform vec4 pale : source_color = vec4(0.90, 0.95, 0.94, 1.0);
varying vec3 world;
varying vec3 side;
varying vec3 tone;
varying float seen;
varying float open;  // how much light reaches a leaf
float time() {
    return wind.w * (1.0 - still);
}
void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    side = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
    tone = pow(COLOR.rgb, vec3(2.2));
    open = COLOR.a;
    if (kind == 2) {  // UV2.x: how far out it hangs
        float t = time(), ph = dot(world, vec3(1.7, 1.1, 2.3));
        world += vec3(wind.x, 0.1, wind.y) * UV2.x * (0.035 * sin(t * 1.3 + ph * 0.35) + 0.014 * sin(t * 4.1 + ph));
        VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
    }
    seen = sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra);
}
void fragment() {
    vec3 eye = CAMERA_POSITION_WORLD;
    if (kind == 0) {  // water
        float t = time(), d = distance(world, eye);
        vec3 v = (world - eye) / d;
        vec2 p = world.xz, q = p - runs * t;
        vec2 a = texture(noise, q / 4.7 + vec2(t * 0.013, 0.0)).gb - 0.5, b = texture(noise, (q.yx + vec2(t * 0.09, -t * 0.06)) / 1.9).gb - 0.5;
        float near = banks.w == 0.0 ? 0.0 : exp(-abs(p.y - banks.w) * 0.42);  // where it falls in
        vec2 s = (a * 0.6 + b * 0.4) * (0.13 + 0.5 * near) / (1.0 + d * 0.03);
        vec3 n = normalize(vec3(s.x, 1.0, s.y)), r = reflect(v, n);
        r.y = abs(r.y) + 0.004;
        vec3 mirror = sky_color(r) + glow(r);
        if (banks.z > 0.0) {  // the banks stand in it, and the walls behind them
            float to = (r.x > 0.0 ? banks.y - p.x : p.x - banks.x) / max(abs(r.x), 1e-3), over = world.y + r.y * to;
            vec3 wall = bank.rgb * mix(0.55, 1.0, r.x > 0.0 ? 1.0 : 0.25) * day_tint.rgb * (0.85 + 0.3 * texture(noise, vec2(p.y + r.z * to, over) / 5.0).r);
            mirror = mix(wall, mirror, smoothstep(-0.12, 0.12, over - banks.z));
        }
        float up = max(dot(-v, n), 0.0), fres = 0.03 + 0.97 * pow(1.0 - up, 5.0);
        float net = 1.0 - abs(texture(noise, q / 2.9 + s).r - texture(noise, q.yx / 3.4 - t * 0.02).g) * 6.0;
        float thick = 1.0 - exp(-0.9 / max(up, 0.12));
        vec3 under = mix(bed.rgb * (0.75 + 0.45 * texture(noise, p / 1.7).g), deep.rgb, thick * 0.72);
        under += vec3(0.20, 0.42, 0.36) * pow(clamp(net, 0.0, 1.0), 5.0) * 0.55;
        float foam = near * smoothstep(0.36, 0.62, texture(noise, q / 1.3 + s * 3.0).r + near * 0.22);
        under = mix(under, pale.rgb, foam);
        fres *= 1.0 - foam;
        ALBEDO = under * (1.0 - fres);
        NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
        EMISSION = ALBEDO * ambient(vec3(0.0, 1.0, 0.0)) + mirror * fres;
        ROUGHNESS = 0.12;
    } else if (kind == 1) {  // UV: across in metres, down in metres
        float t = time(), way = UV.y - 0.6 * sqrt(max(UV.y, 0.0));
        float a = texture(noise, vec2(UV.x / 2.1, (way - t * 4.2) / 9.0)).r, b = texture(noise, vec2(UV.x / 0.7, (way - t * 5.3) / 5.0) + 0.37).g;
        float body = a * 0.6 + b * 0.4, edge = 1.0 - smoothstep(0.80, 1.0, abs(UV2.x));
        float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
        if (smoothstep(0.22, 0.46, body + 0.10) * edge < grain * 0.9 + 0.05)
            discard;
        vec3 c = mix(vec3(0.42, 0.60, 0.54), vec3(1.0, 0.97, 0.90), smoothstep(0.36, 0.60, body) * 0.85 + 0.15 * smoothstep(0.0, 4.0, UV.y));
        ALBEDO = c;
        ROUGHNESS = 0.5;
        vec3 sky = ambient(normalize(side + vec3(0.0, 0.8, 0.0)));
        EMISSION = c * mix(sky, vec3(dot(sky, vec3(0.34))) * vec3(1.05, 1.0, 0.94), 0.65) * 1.25;  // foam throws back light from all sides, not only the blue
    } else if (kind == 2) {  // leaves
        ALBEDO = tone;
        ROUGHNESS = 0.8;
        EMISSION = tone * ambient(mix(normalize(side), vec3(0.0, 1.0, 0.0), 0.35)) * open;
    } else if (kind == 3) {  // sand
        vec2 p = world.xz;
        float a = texture(noise, p / 61.0).r, b = texture(noise, p / 9.0).g, c = texture(noise, p.yx / 1.3).b;
        float far = distance(world, CAMERA_POSITION_WORLD);
        vec3 k = mix(vec3(0.60, 0.365, 0.185), vec3(0.70, 0.45, 0.25), a) * (0.90 + 0.14 * b + 0.12 * (c - 0.5) * exp(-far / 30.0));
        ALBEDO = k;
        ROUGHNESS = 1.0;
        EMISSION = k * ambient(normalize(side));
    } else {  // the present: dark and cool, with grains of light that sink in it
        float t = time();
        vec2 u = UV;
        float a = textureLod(noise, u / 7.0 + vec2(t * 0.008, t * 0.021), 4.0).r, b = textureLod(noise, u / 4.0 - vec2(t * 0.012, -t * 0.030), 4.5).g;
        float rim = smoothstep(0.80, 1.0, length(UV2.xy));
        vec3 c = mix(vec3(0.004, 0.018, 0.026), vec3(0.030, 0.100, 0.115), smoothstep(0.25, 0.75, a * 0.6 + b * 0.4));
        c += vec3(0.62, 0.40, 0.18) * rim * rim * (0.5 + 0.5 * b);
        ALBEDO = vec3(0.0);
        EMISSION = c;
    }
    FOG = air(world, eye);
}
void light() {
    if (kind != 4) {
        vec3 sun = LIGHT_COLOR * ATTENUATION * seen;
        float nl = dot(NORMAL, LIGHT);
        if (kind == 2)  // light goes through a leaf
            nl = (max(nl, 0.0) * 0.72 + max(-nl, 0.0) * 0.40 + 0.12) * open;
        else if (kind == 1)
            nl = 0.55 + 0.35 * nl;
        DIFFUSE_LIGHT += max(nl, 0.0) * sun / PI;
        if (kind == 0) {
            float k = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
            SPECULAR_LIGHT += sun * (pow(k, 420.0) * 3.0 + pow(k, 60.0) * 0.05);
        }
    }
}
