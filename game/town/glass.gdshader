shader_type spatial;  // the panes from near: one looks through them, in both directions. From afar they are part of the wall (house.gdshader) and look the same
render_mode depth_draw_never, specular_disabled, ambient_light_disabled, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/place.gdshaderinc"
uniform float storey = 3.6;  // from floor to floor (measure.json)
uniform sampler2DArray base : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec4 fade = vec4(-2.0, -1.0, 9000.0, 9001.0);
instance uniform vec3 heart = vec3(0.0);
instance uniform vec3 middle = vec3(0.0);  // from there it is measured when this level comes: a section of a wall changes for itself, and goes with the whole house
instance uniform ivec4 gone = ivec4(0);  // a bit for each leaf that is drawn for itself, because somebody has opened or shut it (leaves.gd)
instance uniform float own = 0.5;
varying vec3 world;
varying flat vec2 level;
varying flat float solid;
varying flat float room;
void vertex() {
    int leaf = int(UV2.x + 0.5) / 256 - 1;
    if (leaf >= 0 && (((leaf < 30 ? gone.x : leaf < 60 ? gone.y : leaf < 90 ? gone.z : gone.w) >> (leaf % 30)) & 1) == 1)
        VERTEX = vec3(0.0);
    room = step(15.5, UV2.y);  // the pane that looks into the room
    float d = distance(heart, CAMERA_POSITION_WORLD);
    level = vec2(smoothstep(fade.x, fade.y, distance(middle, CAMERA_POSITION_WORLD)), smoothstep(fade.z, fade.w, d));
    solid = smoothstep(fade.z * 0.55, fade.z * 0.96, d);  // before the change of the level they get as thick as those of the next one
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    if (level.y > 0.0) {
        float g = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
        if (g < level.y)
            discard;
    }
    vec4 t = texture(base, vec3(UV, 4.0));
    vec2 m = texture(relief, vec3(UV, 4.0)).ag * 2.0 - 1.0;
    vec3 v = normalize(CAMERA_POSITION_WORLD - world);
    vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
    bool from_room = room > 0.5;
    vec3 w = normalize(n + vec3(m.x, m.y, m.x * 0.6) * 0.9 * (1.0 - clamp(textureQueryLod(base, UV).x * 0.5, 0.0, 1.0)));  // as in house.gdshader
    float through = t.a, night = 1.0 - smoothstep(0.40, 0.85, day_tint.g), near = clamp(1.0 - max(dot(v, w), 0.0), 0.0, 1.0);
    vec3 r = reflect(-v, w);
    float mirror = 0.05 + 0.55 * near * near * near;
    vec3 sky = sky_color(vec3(r.x, abs(r.y) + 0.05, r.z)) * day_tint.rgb;
    // the look from afar
    vec3 far_ = t.rgb * 0.16 * ambient(w) * 1.25 + through * sky * mirror;
    far_ += through * t.rgb * vec3(3.4, 1.55, 0.55) * night * step(0.25, fract(own * 7.3 + floor(world.y / storey) * 0.37)) * 0.95;
    // from near: old glass, greenish and never quite clean; the lead stays
    vec3 lead = t.rgb * 0.16 * ambient(w) * 1.25;
    float dirt = from_room ? 0.10 : 0.16;
    vec3 film = t.rgb * ambient(vec3(0.0, 0.4, 0.0)) * 0.55;
    float a = mix(1.0, clamp(dirt + mirror * (from_room ? 0.25 : 1.0), 0.0, 1.0), through);
    vec3 c = mix(lead, (film * dirt + sky * mirror * (from_room ? 0.25 : 1.0)) / max(a, 0.01), through);
    ALBEDO = vec3(0.0);
    ROUGHNESS = 1.0;
    EMISSION = mix(c, far_, solid);
    ALPHA = mix(a, 1.0, solid);
    FOG = air(world, CAMERA_POSITION_WORLD);
}
