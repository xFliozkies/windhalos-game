shader_type spatial;  // what the water of the last room shows under one light (remembrance/trial.gd): the stone upside down, or a sign for whoever cannot see that. Both lie in the plane of the water, so what stands before it hides it
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
#include "air.gdshaderinc"
#include "place.gdshaderinc"
uniform float plane_ = 0.06;  // height of the water
uniform float sign_ = 0.0;    // 1: the sign
uniform float still = 0.0;
instance uniform float seen = 0.0;
varying vec3 at;
varying vec3 side;
varying vec3 deep;
void vertex() {
    vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    at = VERTEX;
    side = NORMAL;
    deep = world;
    if (sign_ < 0.5) {
        // the stone as far below the water as it stands over it, and then along the way of the eye up to the water: seen from the eye that is the same
        deep.y = 2.0 * plane_ - world.y;
        vec3 eye = CAMERA_POSITION_WORLD;
        float t = still > 0.5 ? 0.0 : wind.w;
        deep.xz += vec2(sin(deep.y * 9.0 + t * 1.7), cos(deep.y * 7.0 + t * 1.3)) * 0.018;
        world = mix(eye, deep, clamp((eye.y - plane_ - 0.012) / max(eye.y - deep.y, 0.01), 0.0, 1.0));
        vec3 far = (VIEW_MATRIX * vec4(deep, 1.0)).xyz;
        vec4 c = PROJECTION_MATRIX * vec4(far, 1.0), w = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(world, 1.0));
        POSITION = vec4(c.xy, w.z / w.w * c.w, c.w);
        VERTEX = far;
    } else {
        VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
        POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);  // once written above, it counts for both
    }
    NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}
void fragment() {
    if (seen <= 0.002)
        discard;
    float t = still > 0.5 ? 0.0 : wind.w;
    if (sign_ < 0.5) {
        // the light of the stone itself (kit.gdshader, crystal), with the small waves over it
        vec3 q = at - vec3(0.0, 0.26, 0.0);
        q.y *= 0.42;
        float core = exp(-dot(q.xy, q.xy) * 260.0), face = 0.5 + 0.5 * dot(normalize(side), vec3(-0.45, 0.80, 0.40));
        float wave = texture(noise, vec2(deep.x * 0.13 + deep.z * 0.11, deep.y * 0.9 - t * 0.03)).r;
        ALBEDO = mix(vec3(0.62, 0.21, 0.02) * (0.45 + 0.75 * face), vec3(1.0, 0.66, 0.20), core);
        ALPHA = seen * clamp(0.62 + 0.9 * (wave - 0.35), 0.35, 0.92);
    } else {
        // a star with eight rays round the foot, and rings that go out from it. Light with a dark edge: it is known by its shape on any ground
        vec2 p = at.xz;
        float r = length(p), a = atan(p.y, p.x), part = 0.7854;
        a = abs(mod(a + part * 0.5, part) - part * 0.5);
        float ray = max(abs(r * sin(a)) - 0.13 * (1.0 - smoothstep(0.95, 1.75, r)), max(0.95 - r, r - 1.75));
        float run = still > 0.5 ? 1.0 : fract(t * 0.35) * 0.55 + 0.75, ring = abs(r - 1.95 * run) - 0.035;
        float line = min(ray, ring), px = max(fwidth(r), 0.004);
        float fades = still > 0.5 ? 1.0 : ring < ray ? 1.0 - smoothstep(1.0, 1.3, run) : 1.0;
        float light_ = 1.0 - smoothstep(-px, px, line), dark = 1.0 - smoothstep(0.03, 0.09, line);
        ALBEDO = mix(vec3(0.01, 0.02, 0.03), vec3(1.0, 0.93, 0.74), light_);
        ALPHA = max(light_, dark * 0.8) * fades * seen;
    }
}
