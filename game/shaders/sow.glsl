// grass.gd puts "#version 450" before this, and "#define FIND" for the first of its two programs
// Sows the meadow, every frame, on the graphics card: goes over a grid of places around the eye, keeps those in view, and works out each blade once:
// where it stands, how it bends, how wide it is, which color it leans to. grass.gdshader then only has to draw it.
// First a quick pass over tiles of 8 x 8 cells finds those in view and the stones near them (now.at.w 3); then only these tiles are sown (0).
// Level 0 has one place per cell of 1/30 m. A cell of the next level holds four of them and picks one, always the same. So the far meadow is a part of the near one and nothing jumps.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D height_map;
#ifndef FIND
layout(set = 0, binding = 1) uniform sampler2D grows;
layout(set = 0, binding = 2) uniform sampler2D more;
layout(set = 0, binding = 3) uniform sampler2D light_map;
layout(set = 0, binding = 4) uniform sampler2D noise;
layout(set = 0, binding = 5, std430) restrict writeonly buffer B0 {
    vec4 v[];
}
b0;
layout(set = 0, binding = 6, std430) restrict writeonly buffer B1 {
    vec4 v[];
}
b1;
layout(set = 0, binding = 7, std430) restrict writeonly buffer B2 {
    vec4 v[];
}
b2;
layout(set = 0, binding = 8, std430) restrict writeonly buffer B3 {
    vec4 v[];
}
b3;
#endif
layout(set = 0, binding = 9, std430) restrict buffer C0 {
    uint v[];
}
c0;
layout(set = 0, binding = 10, std430) restrict buffer C1 {
    uint v[];
}
c1;
layout(set = 0, binding = 11, std430) restrict buffer C2 {
    uint v[];
}
c2;
layout(set = 0, binding = 12, std430) restrict buffer C3 {
    uint v[];
}
c3;
layout(set = 0, binding = 13, std140) uniform Look {
    vec4 map;
    vec4 sun;
    vec4 dense;
    vec4 set_;
    vec4 joints;  // the last one: how many points the map has along z; map.w along x
    uvec4 room;
    vec4 keep_out[32];
    vec4 rings[8];
    vec4 tufts[24];
}
look;  // dense: most, a, b, pixel; set_: first fade, last fade, tall, sway; rings: from, to of each level; tufts: clumps of long grass (craft/pick.gd): x z, how tall (1 full, below 0 pulled out), radius
#ifndef FIND
layout(set = 0, binding = 16) uniform sampler2D sun_map;
#endif
layout(set = 0, binding = 14, std430) restrict buffer Tiles {
    uvec4 v[];
}
tiles;  // first cell x z, level and from bit 4 on one bit for each clump near it, one bit for each stone near it
layout(push_constant, std430) uniform Now {
    vec4 plane[4];
    vec4 eye;
    vec4 wind;
    ivec4 at;
    vec4 player;
}
now;  // player: x z, then how far the sun is on its way, then 1: leave out what a hill hides; at: first tile x z, level, what to do
const int HILLS = 12;  // so many places on the way are looked at
const float CELL = 1.0 / 30.0, TUFT = 7.0 / 30.0;
const uint ROOM = 60000u;
#define SIZE vec2(look.map.w, look.joints.w)

float water(vec2 q) {  // the lake; elsewhere a hollow may lie lower than it and is still dry
    return all(lessThan(abs(q - look.rings[0].zw), look.rings[1].zw)) ? look.sun.w - 0.16 : -1e6;
}
uvec4 pcg(uvec4 v) {
    v = v * 1664525u + 1013904223u;
    v.x += v.y * v.w;
    v.y += v.z * v.x;
    v.z += v.x * v.y;
    v.w += v.y * v.z;
    v ^= v >> 16u;
    v.x += v.y * v.w;
    v.y += v.z * v.x;
    v.z += v.x * v.y;
    v.w += v.y * v.z;
    return v;
}
uvec4 hash(ivec2 c, uint k) {
    return pcg(uvec4(uvec2(c), k, 77u));
}
vec4 unit(uvec4 h) {
    return vec4(h >> 8u) / 16777216.0;
}
float sunlit(vec2 way) {
    float a = now.player.z;
    return smoothstep(-1.2, 1.8, a - way.x * 90.0) * smoothstep(-1.2, 1.8, 180.0 - way.y * 90.0 - a);
}  // as in air.gdshaderinc
float three(float a, float b, float c) {
    vec3 v = floor(clamp(vec3(a, b, c), 0.0, 1.0) * 255.0 + 0.5);
    return v.x + v.y * 256.0 + v.z * 65536.0;
}

#ifdef FIND
layout(set = 0, binding = 15, std430) restrict buffer Go {
    uint x, y, z, all;
}
go;
void find() {  // is anything of this tile in view and in the ring of its level?
    ivec2 tile = ivec2(gl_GlobalInvocationID.xy) + now.at.xy;
    int level = now.at.z;
    float side = CELL * 8.0 * float(1 << level);
    vec2 a = vec2(tile) * side - 0.25, b = a + side + 0.5, eye = now.eye.xz, ring = look.rings[level].xy;
    vec2 near = max(max(a - eye, eye - b), 0.0);
    if (dot(near, near) > ring.y * ring.y)
        return;
    vec2 half_ = (b - a) * 0.5, mid = a + half_;
    for (int i = 0; i < 2; i++)
        if (abs(now.plane[i].y) < 0.05 && dot(now.plane[i].xz, mid - eye) - dot(abs(now.plane[i].xz), half_) > 1.4)
            return;
    float low = 1e6, top = -1e6;
    vec2 u0 = (a - look.map.xy) / look.map.z, u1 = (b - look.map.xy) / look.map.z;
    if (any(lessThan(u1, vec2(0.0))) || any(greaterThan(u0, SIZE)))
        return;
    ivec2 n = ivec2(ceil((u1 - u0) * 0.5)) + 1;
    for (int j = 0; j < n.y; j++)
        for (int i = 0; i < n.x; i++) {
            vec4 h = textureGather(height_map, (min(u0 + vec2(i, j) * 2.0, u1) + 0.5) / SIZE);
            low = min(low, min(min(h.x, h.y), min(h.z, h.w)));
            top = max(top, max(max(h.x, h.y), max(h.z, h.w)));
        }
    if (top < water(mid))
        return;
    top += 1.2;
    vec3 half3 = vec3(half_.x, (top - low) * 0.5, half_.y), c = vec3(mid.x, (top + low) * 0.5, mid.y) - now.eye.xyz,
         farthest = abs(c) + half3;
    if (dot(farthest, farthest) < ring.x * ring.x)
        return;
    for (int i = 0; i < 4; i++)
        if (dot(now.plane[i].xyz, c) - dot(abs(now.plane[i].xyz), half3) > 1.0)
            return;
    uint stones = 0u;
    for (int i = 0; i < 32; i++) {
        vec4 k = look.keep_out[i];
        if (k.z <= 0.0)
            break;
        vec2 e = max(max(a - k.xy, k.xy - b), 0.0);
        float r = max(floor(k.z) / 100.0, fract(k.z) * 10.0) + 1.05;
        if (dot(e, e) < r * r)
            stones |= 1u << i;
    }
    uint clumps = 0u;
    for (int i = 0; i < 24; i++) {
        vec4 k = look.tufts[i];
        vec2 e = max(max(a - k.xy, k.xy - b), 0.0);
        if (k.z != 0.0 && dot(e, e) < k.w * k.w * 1.5)
            clumps |= 1u << i;
    }
    uint at = atomicAdd(go.x, 1u);
    if (at < ROOM)
        tiles.v[at] = uvec4(uvec2(tile * 8), uint(level) | clumps << 4u, stones);
    else
        atomicAdd(go.x, 0xffffffffu);
}
void main() {
    if (now.at.w == 1) {
        if (gl_GlobalInvocationID.x + gl_GlobalInvocationID.y == 0u) {
            c0.v[1] = 0u;
            c1.v[1] = 0u;
            c2.v[1] = 0u;
            c3.v[1] = 0u;
            go.x = 0u;
            go.y = 1u;
            go.z = 1u;
        }
        return;
    }
    find();
}
#else
// Does the land hide this blade? Yes if somewhere on the way the ground is higher than the line from the eye to the top of the blade: then all of the blade lies behind it.
// Every doubt is decided for the blade: the lowest corner of the square of ground counts, less its own slope once more (a blade leans up to a metre to the side),
// less what the coarser levels of the ground may be off (one pixel). Rock walls are left out, there the land is drawn by others.
bool hidden(vec3 eye, vec3 way, float top, float d) {
    vec2 from = (eye.xz - look.map.xy) / look.map.z + 0.5, along = way.xz / look.map.z;
    float rise = way.y + top;
    for (int i = 1; i <= HILLS; i++) {
        float s = (float(i) - 0.35) / float(HILLS);
        vec4 h = textureGather(height_map, (from + along * s) / SIZE);
        float low = min(min(h.x, h.y), min(h.z, h.w)), steep = max(max(h.x, h.y), max(h.z, h.w)) - low;
        if (steep < 2.5 && low - steep - 0.15 - 0.003 * d * s > eye.y + rise * s)
            return true;
    }
    return false;
}
void main() {
    if (now.at.w == 2) {
        if (gl_GlobalInvocationID.x + gl_GlobalInvocationID.y == 0u) {
            c0.v[1] = min(c0.v[1], look.room.x);
            c1.v[1] = min(c1.v[1], look.room.y);
            c2.v[1] = min(c2.v[1], look.room.z);
            c3.v[1] = min(c3.v[1], look.room.w);
        }
        return;
    }
    uvec4 mine = tiles.v[gl_WorkGroupID.x];
    ivec2 cell = ivec2(mine.xy) + ivec2(gl_LocalInvocationID.xy), id = cell;
    int level = int(mine.z & 15u);
    vec2 ring = look.rings[level].xy;
    for (int j = level; j > 0; j--) {
        uint h = hash(id, uint(j)).x;
        id = id * 2 + ivec2(h & 1u, (h >> 1u) & 1u);
    }
    vec4 a = unit(hash(id, 101u));
    vec2 q = (vec2(id) + 0.5 + (a.xy - 0.5) * 0.95) * CELL;
    ivec2 ti = ivec2(floor(q / TUFT));
    vec4 tr = unit(hash(ti, 102u));
    vec2 middle = (vec2(ti) + 0.5 + (tr.xy - 0.5) * 0.8) * TUFT;
    q = mix(q, middle, a.z < 0.70 ? mix(0.35, 0.86, a.w) * (0.6 + 0.4 * tr.z) : 0.0);
    vec3 eye = now.eye.xyz;
    vec2 to2 = q - eye.xz;
    if (dot(to2, to2) > ring.y * ring.y)
        return;
    vec3 rough = vec3(to2.x, 0.0, to2.y);
    for (int i = 0; i < 2; i++)
        if (abs(now.plane[i].y) < 0.05 && dot(now.plane[i].xyz, rough) > 1.3)
            return;  // left and right edge of the picture, before anything is looked up
    vec2 uf = ((q - look.map.xy) / look.map.z + 0.5) / SIZE;
    if (any(lessThan(uf, vec2(0.0005))) || any(greaterThan(uf, vec2(0.9995))))
        return;
    vec2 hf = fract(uf * SIZE - 0.5 + 0.002);
    vec4 h4 = textureGather(height_map, uf + 0.002 / SIZE);
    float top = max(max(h4.x, h4.y), max(h4.z, h4.w)), foot = min(min(h4.x, h4.y), min(h4.z, h4.w)),
          high = top - foot > 2.5
                     ? top
                     : mix(mix(h4.w, h4.z, hf.x), mix(h4.x, h4.y, hf.x), hf.y);  // at the edge of a rock wall the turf ends level
    if (foot < -200.0)
        return;  // the last metre before the void: a row of blades would hang in the air there
    if (top - foot > 1.0 && top - foot <= 2.5 && high < top - 0.25 * (top - foot))
        return;  // where a wall runs out low, the land behind the rock is a steep ramp: blades there would stick through the stone
    vec3 root = vec3(q.x, high, q.y), way = root - eye;
    float d = length(way);
    if (root.y < water(q))
        return;  // not in deep water
    if (d < ring.x || d >= ring.y)
        return;
    for (int i = 0; i < 4; i++)
        if (dot(now.plane[i].xyz, way + vec3(0.0, 0.4, 0.0)) > 1.0)
            return;
    vec4 r = unit(hash(id, 103u));
    vec4 r2 = unit(hash(id, 104u));
    float clump = 0.0, cut = 0.0;  // long grass: how much this blade belongs to a clump of it, or to the stubble that is left
    vec2 heart = q;
    for (uint near = mine.z >> 4u; near != 0u; near &= near - 1u) {
        vec4 k = look.tufts[findLSB(near)];
        float in_ = 1.0 - smoothstep(0.50, 1.0, length(q - k.xy) / k.w + (r2.z - 0.5) * 0.35);
        if (in_ > max(clump, cut))
            heart = k.xy;
        clump = max(clump, in_ * max(k.z, 0.0));
        cut = max(cut, in_ * max(-k.z, 0.0));
    }
    // how many blades this distance wants; each has a rank at which it goes
    float most = 1.3 * look.dense.x / (1.0 + pow(d / look.dense.y, look.dense.z)) * (1.0 - smoothstep(look.set_.x, look.set_.y, d)),
          here = 900.0 / float(1 << (2 * level));
    most *= 1.0 + 2.0 * clump;
    uvec4 ph = hash(cell >> 1, uint(level + 1));
    bool stays = (cell & 1) == ivec2(ph.x & 1u, (ph.x >> 1u) & 1u);
    float rank = here * (stays ? 0.25 * r2.w : 0.25 + 0.75 * r2.w), keep = 1.0;
    if (most * 1.7 <= rank)
        return;
    float beside = 1.0;
    vec4 g = textureLod(grows, uf, 0.0), m = textureLod(more, uf, 0.0);
    keep = clamp((most * (1.0 + 0.7 * m.r) - rank) / (rank * 0.3 + 0.2), 0.0, 1.0);
    if (keep <= 0.0)
        return;  // the short turf beside the path is finer and closer
    keep *= 1.0 - smoothstep(0.30, 0.55, g.g + (r2.z - 0.5) * 0.3);
    keep *= 1.0 - smoothstep(0.35, 0.7, g.a);
    for (uint near = mine.w; near != 0u; near &= near - 1u) {
        vec4 k = look.keep_out[findLSB(near)];
        vec2 e = q - k.xy;
        float s = sin(k.w), c = cos(k.w), wide_ = floor(k.z) / 100.0, long_ = fract(k.z) * 10.0;
        e = vec2(e.x * c + e.y * s, -e.x * s + e.y * c) / vec2(long_, wide_);
        float off_ = (length(e) - 1.0) * min(long_, wide_);
        keep *= smoothstep(-0.12, 0.10, off_ + (r2.z - 0.5) * 0.12);
        beside = min(beside, smoothstep(0.0, 0.9, off_));
    }  // stones and trunks: no blades in them, short ones within a metre
    if (keep <= 0.02)
        return;
    vec4 l = textureLod(light_map, uf, 0.0), lock = textureLod(noise, q / 27.0, 1.0);
    float big = lock.r, small = lock.g,
          toward = textureLod(noise, (q + look.sun.xz * 0.55) / 27.0, 1.0).g;  // locks of the meadow: 5 m and 1.6 m
    float reed = smoothstep(0.25, 0.75, m.a) * smoothstep(0.35, 0.6, small * 0.5 + big * 0.5 + 0.12);
    float old = clamp(g.r + (big - 0.5) * 0.35 + (small - 0.5) * 0.30, 0.0, 1.0) * (1.0 - 0.75 * reed);
    old = mix(old, 0.68, clump);
    bool straw = r.x < mix(mix(0.34, 0.80, old), 0.85, clump), low = r2.x > 0.80 && clump < 0.5, ear = straw && r2.x < (clump > 0.5 ? 0.34 : 0.016) && m.r < 0.45;
    float gust = textureLod(noise, (q - now.wind.xy * now.wind.w * 5.5) / 83.0, 2.0).g * 0.75 +
                 textureLod(noise, (q - now.wind.xy * now.wind.w * 3.6) / 31.0, 1.0).g * 0.45 - 0.6;
    float front = smoothstep(0.30, 0.70, textureLod(noise, (q - now.wind.xy * now.wind.w * 7.0) / 330.0, 2.0).r);
    gust = (gust * (0.6 + 0.8 * front) + (front - 0.5) * 0.5) * now.wind.z *
           look.set_.w;  // small waves ride on a wide slow gust: some seconds of calm, then it blows. The same in main.gd, gust_at
    // where it leans: with the wind, turned a little by its lock, and away from the middle of its tuft
    float turn = (big - 0.5) * 1.5 + (small - 0.5) * 1.3;
    vec2 w = vec2(now.wind.x * cos(turn) - now.wind.y * sin(turn), now.wind.x * sin(turn) + now.wind.y * cos(turn));
    vec2 blown = q - look.rings[7].xy;  // the red land: every blade is combed away from the shard
    w = normalize(mix(w, blown / max(length(blown), 1.0), look.rings[7].z) + 1e-4);
    vec2 off = q - middle;
    off = off / max(length(off), 0.001) * clamp(length(off) / 0.05, 0.3, 1.2);
    float an = r.w * 6.2832;
    vec2 own = vec2(cos(an), sin(an));
    vec2 lean = straw ? w * (1.0 + gust * 0.8) + off * 0.42 + own * 0.30 : w * (0.42 + gust * 0.7) + off * 0.95 + own * 0.35;
    vec2 open_ = q - heart;
    lean = mix(lean, open_ / max(length(open_), 0.02) * 0.75 + w * (0.45 + gust * 0.8) + own * 0.35, clump);
    vec2 feet = q - now.player.xy;
    float press = 1.0 - smoothstep(0.15, 0.85, length(feet));
    lean += feet / max(length(feet), 0.01) * press * 2.2;
    float ll = max(length(lean), 0.001);
    vec2 dir = lean / ll;
    float crown = look.set_.z * mix(0.62, 1.12, old) * mix(0.55, 1.30, m.g) * (0.72 + 0.50 * small) * mix(1.0, 0.30, m.r) *
                  (1.0 - 0.45 * g.b) * mix(0.50, 1.0, beside) * (1.0 + 1.1 * reed);  // how tall the meadow stands here
    float len = straw ? mix(0.50, 0.88, r.z) : mix(0.34, 0.60, r.z);
    if (low)
        len *= mix(0.42, 0.7, m.r);
    len = mix(len * crown, mix(1.02, 1.46, r.z) * (straw ? 1.0 : 0.66), clump) * mix(0.75, 1.0, keep) * (1.0 - 0.45 * press) * (1.0 - 0.62 * cut);
    float tilt = (straw ? 0.10 + 0.34 * r.y : 0.12 + 0.50 * r.y) * min(ll, 1.3) + gust * 0.16 + press * 0.7,
          bend = (straw ? 0.70 + 0.75 * r2.y : 0.55 + 0.95 * r2.y) * mix(0.75, 1.1, min(ll, 1.2)) + gust * 0.55 +
                 sin(now.wind.w * (4.0 + 3.0 * r.z) + an + dot(q, vec2(1.7, 1.1))) * 0.07 * now.wind.z * look.set_.w;
    tilt += look.rings[7].z * (straw ? 0.42 : 0.30);
    tilt = mix(tilt, tilt * 0.40, clump);
    bend = mix(bend, bend * 0.62, clump);
    if (low)
        bend *= 0.6;
    bend *= 1.0 - 0.45 * reed;
    tilt *= 1.0 - 0.35 * reed;  // sedge at the water stands upright
    vec2 nxz = l.rg * 2.0 - 1.0;
    vec3 n = vec3(nxz.x, sqrt(max(1.0 - dot(nxz, nxz), 0.02)), nxz.y), up = normalize(mix(vec3(0.0, 1.0, 0.0), n, 0.35)),
         out_ = vec3(dir.x, 0.0, dir.y);
    vec3 p1 = (up * cos(tilt) + out_ * sin(tilt)) * len * 0.50, p2 = p1 + (up * cos(tilt + bend) + out_ * sin(tilt + bend)) * len * 0.56;
    if (now.player.w > 0.5 && d > 10.0 && hidden(eye, way, max(max(p1.y, p2.y), 0.0) + 0.05, d))
        return;
    float wide = straw ? mix(0.0058, 0.0098, r.w) : mix(0.0110, 0.0190, r.z);
    if (low)
        wide *= 0.85;
    wide *= mix(1.0, 0.52, smoothstep(0.1, 0.8, m.r)) * keep;
    float mood = (small - 0.5) * 0.34 + (big - 0.5) * 0.20;
    float shade = smoothstep(0.06, 0.36, toward - small);
    vec4 v0 = vec4(root, wide), v1 = vec4(p1, (r.w - 0.5) * 2.4), v2 = vec4(p2, (r.y - 0.5) * 3.2),
         v3 = vec4(three(old, mood + 0.5, r2.y),
                   three((straw ? 0.5 : 0.0) + (ear ? 0.3 : 0.0) + (straw && r2.x < mix(0.24, 0.62, clump) ? 0.15 : 0.0), m.r,
                         sunlit(textureLod(sun_map, uf, 0.0).ra)),
                   three(l.r, l.g, small), three(len / (0.62 * crown) * 0.5, shade, keep));
    float dj = d * (0.85 + 0.3 * r2.z);
    uint k;
    if (dj < look.joints.x) {
        k = atomicAdd(c0.v[1], 1u) * 4u;
        if (k < look.room.x * 4u) {
            b0.v[k] = v0;
            b0.v[k + 1u] = v1;
            b0.v[k + 2u] = v2;
            b0.v[k + 3u] = v3;
        }
    } else if (dj < look.joints.y) {
        k = atomicAdd(c1.v[1], 1u) * 4u;
        if (k < look.room.y * 4u) {
            b1.v[k] = v0;
            b1.v[k + 1u] = v1;
            b1.v[k + 2u] = v2;
            b1.v[k + 3u] = v3;
        }
    } else if (dj < look.joints.z) {
        k = atomicAdd(c2.v[1], 1u) * 4u;
        if (k < look.room.z * 4u) {
            b2.v[k] = v0;
            b2.v[k + 1u] = v1;
            b2.v[k + 2u] = v2;
            b2.v[k + 3u] = v3;
        }
    } else {
        k = atomicAdd(c3.v[1], 1u) * 4u;
        if (k < look.room.w * 4u) {
            b3.v[k] = v0;
            b3.v[k + 1u] = v1;
            b3.v[k + 2u] = v2;
            b3.v[k + 3u] = v3;
        }
    }
}
#endif
