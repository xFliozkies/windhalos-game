// The figure in the black coat, in the light and air of the game. Same formulas for every graphics setting.
// figure.gdshader: the others. figure_own.gdshader: the player's own body. figure_hands.gdshader: the player's hands before their own eyes.
#include "air.gdshaderinc"
#include "place.gdshaderinc"
#include "nearer.gdshaderinc"
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;  // shade in the folds, roughness, nothing
uniform float shine = 0.3;  // share of the usual reflection: cloth throws back far less of the sky than leather
uniform float soft = 0.15;  // how far the light creeps round the edge of the shadow
uniform float fluff = 0.0;  // fine fibres that catch the sky along the outline
uniform float bright = 1.0;  // the straw hat has dark gaps between its white strands: from afar only a little more light makes it white
uniform float crisp = 0.0;  // the picture one step finer than usual at a distance, for writing
instance uniform vec4 held_at = vec4(0.0);  // light between the hands (ritual.gd): its place in the world, w: how strong. No real light
instance uniform float stony = 0.0;  // 0 to 1: the hands have turned to gray stone (words/wake.gd). It creeps up from the fingertips
instance uniform float burning = 0.0;  // the cracks in them glow (words/ward.gd)
instance uniform float sanded = 0.0;  // 0 to 1: the black cloth has turned to sand, from the feet up (skills/form.gd)
instance uniform vec3 held_color : source_color = vec3(1.0);
#ifdef OWN
instance uniform float bare = 0.0;  // 1: the forearms are not drawn, the hands before the eyes take their place. Their shadow stays
uniform float forearm = 0.0;        // the whole piece belongs to the forearm
varying float hides;
#endif
#ifdef HANDS
uniform float fov = 50.0;        // own field of view: the hands look the same whatever the player sets
uniform float near_part = 0.55;  // drawn at this part of the distance: they never cut into walls
#endif
uniform sampler2D ink_map : filter_linear_mipmap_anisotropic, repeat_disable;  // hom, the word on the back of the right hand (kirren/build.py): how far inside a stroke
uniform float inked = 0.0;
instance uniform float spoken = 0.0;  // 1: it glows
uniform float nearer = 0.0;  // metres: cloth over other cloth
varying vec3 mark;
varying vec3 world;
varying float seen;

void vertex() {
    mark = CUSTOM0.xyz;
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    seen = sunlit(LAND_LOD(sun, on(fine_map, world.xz), 0.0).ra);
#ifdef OWN
    hides = PROJECTION_MATRIX[3][3] > 0.5 ? 0.0 : bare * max(forearm, COLOR.r);  // the picture of the sun has no perspective
#endif
#ifndef HANDS
    POSITION = nearer_by(nearer, MODELVIEW_MATRIX, PROJECTION_MATRIX, VERTEX);
#endif
#ifdef HANDS
    float f = 1.0 / tan(radians(fov) * 0.5), aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
    PROJECTION_MATRIX[0][0] = f / abs(aspect);
    PROJECTION_MATRIX[1][1] = f * sign(PROJECTION_MATRIX[1][1]);
    Z_CLIP_SCALE = near_part;
#endif
}

void fragment() {
#ifdef OWN
    if (hides > 0.5)
        discard;
#endif
    vec3 o = texture(orm, UV).rgb;
    vec3 m = texture(bumps, UV).xyz * 2.0 - 1.0;
    m.z = sqrt(max(1.0 - dot(m.xy, m.xy), 0.0));
    NORMAL = normalize(TANGENT * m.x + BINORMAL * m.y + NORMAL * m.z);
    vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
    float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
    ALBEDO = min(texture(base, UV, -crisp).rgb * bright, vec3(0.92));
    ROUGHNESS = clamp(o.g, 0.08, 1.0);
    if (stony > 0.0) {
        vec2 grain = vec2(textureLod(noise, UV * 1.7, 0.0).r, textureLod(noise, UV * 2.3 + 0.3, 0.0).g);
        float there = smoothstep(0.0, 0.25, stony * 1.25 - grain.x), seam = 1.0 - smoothstep(0.004, 0.018, abs(grain.x - 0.5));  // few cracks, and the skin still shows in the relief
        float worn = dot(ALBEDO, vec3(0.3, 0.5, 0.2)) / max(dot(textureLod(base, UV, 5.0).rgb * bright, vec3(0.3, 0.5, 0.2)), 0.02);
        ALBEDO = mix(ALBEDO, vec3(0.185, 0.176, 0.172) * clamp(worn, 0.5, 1.4) * (0.85 + 0.3 * grain.y) * (1.0 - 0.75 * seam), there);
        ROUGHNESS = mix(ROUGHNESS, 0.92, there);
        NORMAL = normalize(NORMAL + (TANGENT * (grain.y - 0.5) + BINORMAL * (grain.x - 0.5)) * 0.12 * there);
    }
    if (sanded > 0.0) {
        float grain = textureLod(noise, UV * 2.1, 0.0).r, there = smoothstep(0.0, 0.2, sanded * 1.2 - grain);
        float worn = dot(ALBEDO, vec3(0.3, 0.5, 0.2)) / max(dot(textureLod(base, UV, 5.0).rgb * bright, vec3(0.3, 0.5, 0.2)), 0.004);
        ALBEDO = mix(ALBEDO, vec3(0.46, 0.335, 0.20) * clamp(worn, 0.55, 1.5) * (0.8 + 0.4 * grain), there);
        ROUGHNESS = mix(ROUGHNESS, 0.95, there);
    }
    vec3 lit_ink = vec3(0.0);
    if (inked > 0.5 && mark.z > 0.0 && all(greaterThan(mark.xy, vec2(0.0))) && all(lessThan(mark.xy, vec2(1.0)))) {
        float d = (texture(ink_map, mark.xy).r * 255.0 - 128.0) / 127.0 * 16.0, w = max(fwidth(d), 0.3), on = smoothstep(0.05, 0.30, mark.z);
        float body = smoothstep(-w, w, d) * on;
        ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.13, 0.15, 0.24), body * 0.88);
        float pen = clamp(spoken * 1.6 - mark.y * 0.6, 0.0, 1.0);  // the light runs from the fingers to the wrist
        lit_ink = (vec3(0.80, 0.92, 1.0) * body * 1.9 + vec3(0.25, 0.50, 1.0) * exp(min(d, 0.0) * 0.42) * 0.55 * on) * pen * pen;
    }
#ifdef HANDS
    ROUGHNESS = max(ROUGHNESS, 0.52);  // this near, worn leather, not chrome
#endif
    // the sky in the surface: a clear picture only in what is smooth, otherwise the mean light from that side
    vec3 r = reflect(-v, n);
    vec3 sky = mix(sky_color(vec3(r.x, max(r.y, 0.0), r.z)) * smoothstep(-0.4, 0.3, r.y), ambient(r), ROUGHNESS);
    float mirror = shine * (0.04 + 0.96 * edge * (1.0 - ROUGHNESS)) * (1.0 - 0.6 * ROUGHNESS);
    EMISSION = (ALBEDO * ambient(n) + sky * (mirror + fluff * edge)) * o.r;
    if (burning > 0.0) {  // few thin cracks, as in the stone, with embers under them
        float grain = textureLod(noise, UV * 1.25 + 0.17, 1.0).r, off = abs(grain - 0.5), px = max(fwidth(grain), 1e-4);
        float swells = smoothstep(0.44, 0.66, textureLod(noise, UV * 2.7 + 0.4, 1.0).g);  // here wide, there gone
        float wide = 0.017 * swells, crack = swells * (1.0 - smoothstep(wide * 0.4, wide + 1.2 * px, off)) * min(1.0, wide / px + 0.25);
        ALBEDO *= 1.0 - 0.85 * exp(-off / 0.034) * swells * burning;
        EMISSION += (mix(vec3(0.75, 0.03, 0.02), vec3(1.0, 0.30, 0.16), crack * crack) * 2.6 * crack + vec3(0.42, 0.012, 0.010) * 0.55 * exp(-off / 0.035) * swells) * burning;
    }
    if (held_at.w > 0.0) {
        vec3 q = held_at.xyz - world;
        float r2 = dot(q, q), l = dot(n, q / sqrt(max(r2, 1e-5)));
        vec3 h = normalize(q / sqrt(max(r2, 1e-5)) + v);
        float gloss = pow(max(dot(n, h), 0.0), mix(60.0, 8.0, ROUGHNESS)) * shine;
        EMISSION += held_color * held_at.w * ((ALBEDO + 0.02) * clamp((l + 0.35) / 1.35, 0.0, 1.0) + 0.10 * gloss) * o.r * 0.06 / (r2 + 0.012);
    }
    EMISSION += lit_ink;
    FOG = air(world, CAMERA_POSITION_WORLD);
}

void light() {
    float nl = dot(NORMAL, LIGHT);
    vec3 sun = LIGHT_COLOR * ATTENUATION * seen;
    DIFFUSE_LIGHT += clamp((nl + soft) / (1.0 + soft), 0.0, 1.0) * sun / PI;
    vec3 h = normalize(LIGHT + VIEW);
    float a = ROUGHNESS * ROUGHNESS, a2 = a * a, nh = max(dot(NORMAL, h), 0.0), nv = max(dot(NORMAL, VIEW), 0.02), c = max(nl, 0.0);
    float d = nh * nh * (a2 - 1.0) + 1.0;
    float g = 0.5 / max(mix(2.0 * c * nv, c + nv, a), 1e-4);
    float f = 0.04 + 0.96 * pow(1.0 - max(dot(LIGHT, h), 0.0), 5.0);
    SPECULAR_LIGHT += shine * a2 / (PI * d * d) * g * f * c * sun;
}
