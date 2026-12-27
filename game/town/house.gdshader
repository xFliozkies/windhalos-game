shader_type spatial;  // the houses of the towns: slate, oak, plaster, turf and glass, one material for everything
render_mode specular_disabled, ambient_light_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/place.gdshaderinc"
#include "res://shaders/lamps.gdshaderinc"
uniform sampler2DArray base : filter_linear_mipmap_anisotropic, repeat_enable;  // not a color: round .6, the tint of each stone decides. Alpha: how open; in glass: how much light comes through
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic, repeat_enable;  // packed (tools/town/press.py): alpha and green are the normal, red is the height, from layer 9 on the shine; in the pictures of the far level the height is: how much plaster
uniform sampler2DArray sheet_base : filter_linear_mipmap_anisotropic, repeat_disable;  // the own pictures of models made elsewhere (tools/town/bring.py)
uniform sampler2DArray sheet_relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float far_sheet = 0.0;  // where among them the picture of the far level lies (pack.py)
uniform vec4 gold : source_color;
uniform vec4 green : source_color;
uniform vec4 under_gold : source_color;
uniform vec4 under_green : source_color;
uniform vec4 moss : source_color;
uniform vec4 soil : source_color;
instance uniform vec4 fade = vec4(-2.0, -1.0, 9000.0, 9001.0);  // metres: this level comes, and goes
instance uniform vec3 heart = vec3(0.0);                          // where the house stands: all its parts change over together
instance uniform vec3 wash = vec3(1.0);                           // the color of its plaster against that of the pieces
instance uniform vec3 dye = vec3(1.0);                            // of a thing: the color of its cloth, its yarn or its glaze
instance uniform vec3 middle = vec3(0.0);  // from there it is measured when this level comes: a section of a wall changes for itself, and goes with the whole house
instance uniform ivec4 gone = ivec4(0);  // a bit for each leaf that is drawn for itself, because somebody has opened or shut it (leaves.gd)
instance uniform float own = 0.5;                                 // a number of its own
instance uniform vec4 home = vec4(0.0);                           // place of the house and how far it is turned: for the light in its rooms
uniform float storey = 3.6;  // from floor to floor (measure.json)
instance uniform float slide = -1.0;                              // a curtain: 0 drawn, 1 gathered. The points of half and gathered lie in CUSTOM1 to 3 (kit.gd, cloth_mesh)
instance uniform float heat = 1.0;                                // of embers: more while somebody works the bellows
instance uniform float ajar = 0.0;                                // how far its doors stand open
uniform sampler3D hearth : filter_linear, repeat_disable, hint_default_black;  // the light in the rooms (rooms.gd): sky and door given back by the walls, hearth, candles
uniform sampler3D windows : filter_linear, repeat_disable, hint_default_black;  // what comes straight in through the windows, and from where
uniform sampler3D doors : filter_linear, repeat_disable, hint_default_black;  // the same through the doors, if they stand open
uniform sampler3D hearth_was : filter_linear, repeat_disable, hint_default_black;  // the same three before somebody shut a shutter
uniform sampler3D windows_was : filter_linear, repeat_disable, hint_default_black;
uniform sampler3D doors_was : filter_linear, repeat_disable, hint_default_black;
uniform float fresh = 1.0;  // from the one to the other
uniform float shed = 0.0;  // 1: a workplace with an open side. Nobody's eye gets used to the dark there, so its walls must not glare
uniform float used = 1.0;  // how far the eye has got used to a dim room (town.gd, adapt)
uniform vec4 fire_at = vec4(0.0);  // where the hearth burns, in the house; w: 1 if there is one
uniform vec3 hearth_from = vec3(0.0);
uniform vec3 hearth_size = vec3(1.0);
varying vec3 world;
varying vec4 tint;
varying float over;
varying flat vec2 kind;
varying float inner;  // indoors
varying float bare;  // where a wall goes on over the next storey without a floor
varying flat vec2 level;
varying float lit;
vec3 unfold(vec2 f) {
    f = f * 2.0 - 1.0;
    vec3 n = vec3(f, 1.0 - abs(f.x) - abs(f.y));
    float t = clamp(-n.z, 0.0, 1.0);
    n.xy += mix(vec2(t), vec2(-t), step(vec2(0.0), n.xy));
    return normalize(n);
}
void vertex() {
    tint = CUSTOM0;
    if (slide > -0.5) {
        float a = clamp(slide * 2.0, 0.0, 1.0), b = clamp(slide * 2.0 - 1.0, 0.0, 1.0);
        VERTEX = mix(mix(VERTEX, CUSTOM1.xyz, a), CUSTOM2.xyz, b);
        NORMAL = normalize(mix(mix(NORMAL, unfold(CUSTOM3.xy), a), unfold(CUSTOM3.zw), b));
        tint.a = mix(mix(tint.a, CUSTOM1.w, a), CUSTOM2.w, b);
    }
    float d = distance(heart, CAMERA_POSITION_WORLD);
    level = vec2(smoothstep(fade.x, fade.y, distance(middle, CAMERA_POSITION_WORLD)), smoothstep(fade.z, fade.w, d));
    world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    over = world.y - LAND_LOD(height, on(fine_map, world.xz), 0.0).r;
    kind = floor(UV2 + 0.5);
    int leaf = int(kind.x) / 256 - 1;
    if (leaf >= 0) {
        kind.x -= float(leaf + 1) * 256.0;
        if ((((leaf < 30 ? gone.x : leaf < 60 ? gone.y : leaf < 90 ? gone.z : gone.w) >> (leaf % 30)) & 1) == 1)
            VERTEX = vec3(0.0);  // all its corners in one point: nothing is drawn
    }
    bare = clamp((UV2.y - kind.y) * 4.0, 0.0, 1.0);
    inner = step(15.5, kind.y);
    kind.y -= 16.0 * inner;
    tint.rgb *= tint.rgb;  // stored as roots
}
void fragment() {
    if (level.x < 1.0 || level.y > 0.0) {
        float g = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
        if (g >= level.x || g < level.y)
            discard;
    }
    float layer = kind.x, what = kind.y, sun = 1.0;
    if (what > 5.5 && what < 6.5) {  // behind the leaf of a door: so close to it that its shadow would not hold off the sun
        sun = ajar;
        what = 0.0;
    }
    vec4 t, m;
    bool far_picture = layer > 4.5 && layer < 5.5;
    if (layer > 63.5 || far_picture) {
        float sheet = far_picture ? far_sheet : layer - 64.0;
        t = texture(sheet_base, vec3(UV, sheet), far_picture ? -0.6 : 0.0);  // the near level is made of shapes and never soft
        m = texture(sheet_relief, vec3(UV, sheet));
    } else {
        t = texture(base, vec3(UV, layer));
        m = texture(relief, vec3(UV, layer));
    }
    if (what > 6.5 && what < 7.5) {  // leaves, locks of wool: alpha says where they are. As full from afar as near
        if (t.a * (1.0 + 0.25 * max(textureQueryLod(sheet_base, UV).x, 0.0)) < 0.5)
            discard;
        t.a = 0.8;
    }
    m = layer > 8.5 ? vec4(m.a, m.g, 0.5, m.r) : vec4(m.a, m.g, m.r, 0.0);  // from here on: normal, height, shine
    vec3 c = far_picture || layer > 8.5 ? t.rgb * t.rgb * tint.rgb : t.rgb / 0.6 * tint.rgb;  // from 9 on: painted with their own colors, stored as roots
    float open = pow(max(t.a * tint.a, 0.0), 0.62), wall = what > 2.5 && what < 3.5 ? 1.0 : far_picture ? m.b : 0.0;
    c *= mix(vec3(1.0), wash, wall);
    if (what > 3.5 && what < 4.5)
        c *= layer > 8.5 ? dye * 1.5 : dye;
    // which way the picture lies on the surface
    vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), dx = dFdx(world), dy = dFdy(world);
    vec2 ux = dFdx(UV), uy = dFdy(UV);
    vec3 px = cross(dy, n), py = cross(n, dx), T = px * ux.x + py * uy.x, B = px * ux.y + py * uy.y;
    float s = sign(dot(dx, px)) * inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20));  // without the sign every dent is a bump
    vec2 q = m.xy * 2.0 - 1.0;
    vec3 w = normalize((T * q.x - B * q.y) * s + n * sqrt(max(1.0 - dot(q, q), 0.05)));
    vec4 n1 = texture(noise, (world.xz + world.y * vec2(0.31, 0.57)) / 2.3), n2 = texture(noise, (world.xz + world.y * vec2(0.73, -0.41)) / 9.0 + own);
    float far = smoothstep(20.0, 60.0, distance(world, CAMERA_POSITION_WORLD)), wrap = 0.0, shine = 0.0;
    vec3 more = vec3(0.0), v = normalize(CAMERA_POSITION_WORLD - world);
    if (what > 0.5 && what < 1.5) {  // glass: the sky in it, or a warm room behind it
        w = normalize(mix(w, n, clamp(textureQueryLod(base, UV).x * 0.5, 0.0, 1.0)));  // from afar its waves are finer than a pixel: they would only glitter
        float through = t.a, night = 1.0 - smoothstep(0.40, 0.85, day_tint.g), near = clamp(1.0 - max(dot(v, w), 0.0), 0.0, 1.0);
        vec3 r = reflect(-v, w);
        c = t.rgb * 0.16;
        more = through * (sky_color(vec3(r.x, abs(r.y) + 0.05, r.z)) * day_tint.rgb * (0.05 + 0.55 * near * near * near) * (1.0 - inner));
        more += inner * through * t.rgb * sky_color(normalize(vec3(-v.x, abs(v.y) * 0.5 + 0.12, -v.z))) * day_tint.rgb * 0.85;
        more += (1.0 - inner) * through * t.rgb * vec3(3.4, 1.55, 0.55) * night * step(0.25, fract(own * 7.3 + floor(world.y / storey) * 0.37)) * (0.75 + 0.5 * n1.g);
        open = 1.0;
    } else if (what > 1.5 && what < 2.5) {  // turf: the colors of the meadow
        float old = clamp(0.50 + (n2.r - 0.5) * 0.9 + (n1.g - 0.5) * 0.5, 0.0, 1.0);
        vec3 top = mix(green.rgb, gold.rgb, old), below = mix(under_green.rgb, under_gold.rgb, old);
        float cut = 1.0 - smoothstep(0.55, 0.9, tint.r);  // where it was cut: earth and roots
        c = mix(mix(below, top, 0.35 + 0.35 * far + 0.25 * t.r), soil.rgb * 0.55, cut) * (0.62 + 0.55 * t.r) * mix(0.55, 1.0, tint.r);
        wrap = 0.42;
        open *= mix(0.72, 0.95, far);
    } else if (inner < 0.5) {
        // moss where rain stays, and where the wall comes out of the ground
        float flat_ = smoothstep(0.35, 0.85, n.y), stony = layer < 0.5 || layer > 7.5 && layer < 8.5 || far_picture ? 1.0 : 0.35;
        float patch_ = n1.g * 0.55 + n2.g * 0.65 + (m.b - 0.5) * 0.12 * step(layer, 4.5);
        float grown = flat_ * smoothstep(0.62, 0.80, patch_) * 0.80;
        float low = 1.0 - smoothstep(0.0, 0.55, over + (n1.r - 0.5) * 0.5 + (n2.b - 0.5) * 0.5);
        grown = max(grown, low * smoothstep(0.30, 0.62, patch_ + low * 0.25) * 0.85) * stony * step(0.0, 1.0 - wall) * step(what, 9.5);  // on what was tipped out lately nothing grows
        vec3 green_ = moss.rgb * mix(0.62, 1.10, n1.b) * mix(vec3(1.0), vec3(0.86, 0.98, 0.72), n2.r);
        c = mix(c, green_, grown);
        w = normalize(mix(w, n, grown * 0.6));
        // rain has washed the wall darker below the eaves and paler in streaks
        float streak = texture(noise, vec2((world.x + world.z) / 1.7, world.y / 11.0 + own)).r;
        c *= 1.0 + (streak - 0.5) * 0.22 * (1.0 - flat_) + (n2.g - 0.5) * 0.16;
        // at its foot the wall takes the color of the ground
        float foot = 1.0 - smoothstep(-0.02, 0.26, over + (n1.g - 0.5) * 0.24);
        c = mix(c, mix(under_green.rgb, soil.rgb, 0.45) * 0.80, foot * 0.75);
        open *= mix(0.55, 1.0, smoothstep(-0.05, 0.40, over));
    }
    float land = sunlit(LAND_LOD(sun, on(fine_map, world.xz), 0.0).ra);
    lit = clamp((dot(w, sun_dir.xyz) + wrap) / (1.0 + wrap), 0.0, 1.0) * land * mix(1.0, 0.0, wrap > 0.0 ? (1.0 - open) * 0.6 : 0.0);
    lit *= sun;
    ALBEDO = c;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
    vec3 light_ = ambient(w) * open * 1.25 + lamp_light(world, w) * mix(0.5, 1.0, open);
    float beat = 0.90 + 0.06 * sin(wind.w * 5.3 + own * 40.0) + 0.04 * sin(wind.w * 12.4 + own * 9.0);
    if (what > 4.5 && what < 5.5)  // embers. In the pictures of the sets alpha says how hot they are
        more += vec3(2.4, 0.62, 0.12) * (layer > 63.5 ? t.a * 1.6 : t.r) * beat * (0.4 + 1.1 * n1.g) * heat;
    if (inner > 0.0 && !(what > 0.5 && what < 1.5)) {
        float co = cos(home.w), si = sin(home.w), dusk = 1.0 - smoothstep(0.40, 0.85, day_tint.g);
        mat3 back = mat3(vec3(co, 0.0, si), vec3(0.0, 1.0, 0.0), vec3(-si, 0.0, co));
        vec3 spot = back * (world - home.xyz), side = back * w;
        vec3 cell = (spot + side * 0.30 + vec3(0.0, 0.10, 0.0) - hearth_from) / hearth_size;
        vec4 g = textureLod(hearth, cell, 0.0);
        vec4 a = textureLod(windows, cell, 0.0);
        if (ajar > 0.0)
            a += textureLod(doors, cell, 0.0) * ajar;
        if (fresh < 1.0) {
            g = mix(textureLod(hearth_was, cell, 0.0), g, fresh);
            a = mix(textureLod(windows_was, cell, 0.0) + textureLod(doors_was, cell, 0.0) * ajar, a, fresh);
        }
        // a window is no point: close to it the light also reaches what stands askew, like the reveal
        float strong = length(a.xyz), soft = mix(0.15, 0.60, smoothstep(0.05, 0.50, a.w));
        float faces = max((dot(side, a.xyz / max(strong, 1e-4)) + soft) / (1.0 + soft), 0.0), straight = strong * faces + (a.w - strong) * 0.3;
        float sky = straight * 1.6 + (g.r + g.g * ajar) * 0.85;
        sky = mix(17.0, 7.5, dusk) * sky / (sky + 0.40) * mix(1.0, 0.42, shed);  // the eye gets used to a dim loft
        float sunny = max(dot(a.xyz, back * sun_dir.xyz), 0.0) * smoothstep(0.45, 0.95, day_tint.g);  // windows on the side of the sun bring more, and warmer light
        // what turns to the fire is bright, the far side of a pot or a chair is not; further off the walls send it from all sides
        vec3 to_fire = fire_at.xyz - spot;
        float off = length(to_fire), warm = mix(1.0, 0.25 + 1.35 * clamp((dot(side, to_fire / max(off, 0.01)) + 0.3) / 1.3, 0.0, 1.0), fire_at.w * (1.0 - smoothstep(1.5, 5.0, off)));
        vec3 day = mix(ambient(vec3(0.0, 0.15, 0.0)), ambient(vec3(0.0, 1.0, 0.0)), 0.5) * vec3(1.32, 1.04, 0.84);
        vec3 in_ = day * (sky + 0.30) * used + vec3(1.0, 0.80, 0.55) * sunny * (0.5 + 2.5 * faces) + vec3(1.0, 0.50, 0.20) * beat * (g.b * 1.7 * warm + g.a * dusk * 2.4);
        in_ *= mix(0.80, 1.12, side.y * 0.5 + 0.5) * open;
        light_ = mix(light_, in_, inner);
        // smoke and hands: brown near the hearth, grubby above the floor
        float low = fract(max(spot.y + 0.15, 0.0) / storey) * storey - 0.15;  // the upper floors have sunk a little
        c *= mix(1.0, 0.82 + 0.18 * smoothstep(0.0, 0.55, low + (n1.g - 0.5) * 0.5), inner * (1.0 - bare * step(what, 6.5)) * step(abs(n.y), 0.5) * step(1.5, layer) * step(layer, 2.5));
        ALBEDO = c;
        if (what > 7.5 && what < 8.5)  // horn before a candle, by day the room behind it
            more += c * mix(in_ * 0.35, vec3(2.6, 1.35, 0.45) * beat, dusk);
        else if (what > 8.5)  // the end of a candle: its flame shines through the wax
            more += vec3(1.25, 0.66, 0.24) * t.rgb * t.rgb * bare * bare * beat * dusk;
    }
    if (layer > 8.5) {  // iron, copper, glaze: a weak shine
        float flat_ = clamp(1.0 - max(dot(v, w), 0.0), 0.0, 1.0);
        flat_ *= mix(1.0 - smoothstep(5.0, 14.0, distance(world, CAMERA_POSITION_WORLD)), 1.0, inner);  // the leads of a window are thinner than a pixel by then: they would flash
        more += m.a * (0.10 + 0.55 * flat_ * flat_ * flat_) * light_ * mix(vec3(0.45), c * 1.6, 0.5);
    }
    vec3 seen = c * light_;
    float bright = max(max(seen.r, seen.g), max(seen.b, 1e-4));
    if (inner > 0.0 && bright > 0.55)  // a white wall beside a window stays a wall, it does not burn out
        seen *= mix(1.0, (0.55 + 0.40 * (1.0 - exp(-(bright - 0.55) / 0.40))) / bright, inner);
    EMISSION = seen + more;
    FOG = air(world, CAMERA_POSITION_WORLD);
}
void light() {
    // the soft edge of a shadow comes as single dots; four neighbours share theirs, or plain walls would look like cloth
    vec2 side = 1.0 - 2.0 * mod(floor(FRAGCOORD.xy), 2.0);
    float a = ATTENUATION;
    a += 0.5 * side.x * dFdxFine(a);
    a += 0.5 * side.y * dFdyFine(a);
    DIFFUSE_LIGHT += lit * clamp(a, 0.0, 1.0) * LIGHT_COLOR / PI;
}
