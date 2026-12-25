// The shards of light that put themselves together to the new God Shard. They are cut from its body (pieces.gd): joined, they are the God Shard itself.
// They come with the shoal and gather round the first splinter, each already turned as it will lie. Then all of them draw together, the inner ones first,
// and a wave of light runs from the tip downward and melts them into one (crystal.gdshader).
// Each is a piece of glass with light in it: one sees its far facets through the near ones. The inner ones are drawn first, so the outer ones lie over them.
// A further shard of the same color: then some of the pieces are the own God Shard itself. It opens like a blossom, six petals, the tip rises, the foot stays;
// the new shards fill its middle, and it closes round them.
// UV.x: number of the piece, UV.y: how far the next edge of this facet is.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "shoal.gdshaderinc"
#include "look.gdshaderinc"
// For each piece: middle and the moment it arrives; birth and its turn (0 first, 1 last); way out; random; random; half its width, length and depth, and its kind:
// 0 a new one. Those that were there before: 1 a petal, 2 the tip, 3 the foot. A petal has instead of these: how wide it opens; its hinge; the way it opens and how late.
uniform sampler2D pieces : filter_nearest, hint_default_black;
uniform int only = 0; // 1: all but the petals on the side of the eye, 2: just these. So the others are seen through them
uniform float modest = 1.0; // a large shard opens less wide, so it does not touch the hands
uniform float wave = -1.0; // where the wave of light is, 0 at the tip, 1 at the foot
uniform float heart = 1.0;
uniform vec2 in_flight = vec2(0.34, 0.62); // so thick and so long are they in the stream
uniform sampler2D veil_map : hint_default_black, filter_linear_mipmap, repeat_enable; // wisps, cloud, threads
uniform vec2 floating = vec2(0.80, 0.90); // and so while they float round the middle: light shines through between them. They grow to their full size when they join
// All of this in the space of the shard, as if the piece already lay there.
varying vec3 at; // from the middle of the piece
varying vec3 own; // from the middle of the shard
varying flat vec3 line; // the shard's middle line, as the piece sees it
varying flat float old; // 1: it was there before, a large clear petal
varying float down; // where this place will lie, 0 at the tip, 1 at the foot
varying float border;
varying flat vec3 n;
varying flat vec3 eye; // from the middle of the piece
varying flat vec3 key; // the light on its facets comes from the upper left of the picture, so it has a clear form in every weather
varying flat vec3 half_;
varying flat vec4 lit; // heat, 1 once it lies as in the shard, random, random

vec3 rolled(vec3 v, vec3 round_, float a) {
	return v * cos(a) + cross(round_, v) * sin(a) + round_ * dot(round_, v) * (1.0 - cos(a));
}

void vertex() {
	int i = int(UV.x + 0.5);
	vec4 a = texelFetch(pieces, ivec2(i, 0), 0);
	vec4 b = texelFetch(pieces, ivec2(i, 1), 0);
	vec3 way_out = texelFetch(pieces, ivec2(i, 2), 0).xyz;
	vec4 r = texelFetch(pieces, ivec2(i, 3), 0);
	vec4 q = texelFetch(pieces, ivec2(i, 4), 0);
	vec4 h = texelFetch(pieces, ivec2(i, 5), 0);
	half_ = h.xyz;
	int kind = int(h.w + 0.5);
	bool here = only == 0 || (only == 2) == (kind == 2 || kind == 1 && dot(seat_turn * way_out, CAMERA_POSITION_WORLD - seat) > 0.0);
	vec3 up = normalize(seat_turn * AXIS);
	vec3 p;
	vec3 to;
	float roll;
	vec2 size;
	float lies = 1.0;
	float heat = 0.0;
	line = AXIS;
	old = min(float(kind), 1.0);
	at = VERTEX - a.xyz;
	down = from_tip(VERTEX);
	vec3 shape = at;
	if (kind == 0) {
		vec3 birth = b.xyz;
		Fly f = begin_fly(birth, way_out, r, q, now);
		f.out_ = home_at(f) + now - a.w; // wherever the player stands: it arrives when its turn has come
		float open_ = opened(now, b.w);
		float free = smoothstep(0.0, 0.3, open_);
		f.home = middle_ + (a.xyz - middle_) * (1.0 + open_ + 0.022 * sin(clock * 1.7 + r.z * 6.28) * free);
		f.along = AXIS;
		here = here && f.out_ > 0.0;
		p = place(birth, way_out, r, q, f, 0.0);
		vec3 way = place(birth, way_out, r, q, f, 0.03) - place(birth, way_out, r, q, f, -0.03);
		lies = smoothstep(-0.95, -0.15, now - a.w);
		size = smoothstep(0.0, 0.45, f.out_) * mix(in_flight, mix(vec2(1.0), floating, min(open_ / apart, 1.0)), smoothstep(-0.55, 0.0, now - a.w));
		// In the stream it flies with its point ahead and rolls; before it takes its place it turns as it will lie.
		to = normalize(mix(way / max(length(way), 1e-5), up, lies) + vec3(1e-4, 0.0, 0.0));
		roll = (1.0 - lies) * (r.z * 6.28 + clock * (0.8 + 1.6 * r.w)) + 0.09 * sin(clock * 1.2 + r.w * 6.28) * free;
		own = f.home - MIDDLE;
		heat = exp(-abs(now - a.w) / 0.16) * 0.55;
	} else {
		float late = texelFetch(pieces, ivec2(i, 2), 0).w;
		float open_ = bloom(now, late, b.w);
		vec3 m = a.xyz;
		vec3 leans = AXIS;
		roll = 0.0;
		if (kind == 1) {
			vec3 hinge = cross(AXIS, way_out);
			float angle = a.w * modest * open_ + 0.035 * sin(clock * 1.3 + r.z * 6.28) * min(open_, 1.0);
			m = b.xyz + rolled(m - b.xyz, hinge, angle);
			leans = rolled(AXIS, hinge, angle);
			own = rolled(m - MIDDLE, hinge, -angle);
			line = rolled(AXIS, hinge, -angle);
			// Open, it is a slender blade with a point; it fills out when it closes.
			float high = clamp(dot(at, AXIS) / half_.y * 0.5 + 0.5, 0.0, 1.0);
			shape = AXIS * dot(at, AXIS) + (at - AXIS * dot(at, AXIS)) * (1.0 - min(open_, 1.0) * (0.12 + 0.60 * high * high));
		} else {
			if (kind == 2) {
				m += AXIS * (a.w * open_ + 0.05 * sin(clock * 1.5) * min(open_, 1.0));
				roll = 0.8 * open_;
			}
			own = m - MIDDLE;
		}
		p = seat + seat_turn * (m - MIDDLE);
		to = normalize(seat_turn * leans + vec3(1e-4, 0.0, 0.0));
		size = vec2(1.0);
		heat = 0.5 * exp(-sq((now - opens - 0.55 - 0.40 * late) / 0.22));
	}
	if (!here) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		vec3 x = cross(up, to);
		float turned = 1.0 / max(1.0 + dot(up, to), 0.08);
		float along = dot(shape, AXIS);
		vec3 v = rolled(seat_turn * ((shape - AXIS * along) * size.x + AXIS * along * size.y), up, roll);
		v += cross(x, v) + cross(x, cross(x, v)) * turned;
		vec3 w = p + v;
		n = NORMAL;
		NORMAL = rolled(normalize(seat_turn * NORMAL), up, roll);
		NORMAL = normalize((VIEW_MATRIX * vec4(NORMAL + cross(x, NORMAL) + cross(x, cross(x, NORMAL)) * turned, 0.0)).xyz);
		// The same turns backward: eye and light as the piece sees them.
		vec3 e = CAMERA_POSITION_WORLD - p;
		e = rolled(e - cross(x, e) + cross(x, cross(x, e)) * turned, up, -roll);
		eye = (e * seat_turn) / (dot(seat_turn[0], seat_turn[0]) * max(size.y, 0.01));
		vec3 k = (INV_VIEW_MATRIX * vec4(-0.50, 0.70, 0.50, 0.0)).xyz;
		k = rolled(k - cross(x, k) + cross(x, cross(x, k)) * turned, up, -roll);
		key = normalize(k * seat_turn);
		own += at;
		border = UV.y;
		float since = now - joins(b.w);
		lit = vec4(max(heat, since > 0.0 ? exp(-since / 0.22) : 0.0), lies, r.x, q.y);
		VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
		Z_CLIP_SCALE = near_hands(length(w - CAMERA_POSITION_WORLD));
	}
}

// How near a ray passes a line through the middle, and how high.
vec2 passes(vec3 p, vec3 r, vec3 axis, float far) {
	float b = dot(r, axis);
	float d = dot(r, p);
	float e = dot(axis, p);
	vec3 q = p + r * clamp((b * e - d) / max(1.0 - b * b, 1e-3), 0.0, far);
	float up = dot(q, axis);
	vec3 off = q - axis * up;
	return vec2(dot(off, off), up);
}

void fragment() {
	float ahead = down - wave;
	if (ahead < 0.0) { // the wave has passed: here it is one shard now
		discard;
	}
	vec3 m = normalize(n);
	vec3 v = normalize(at - eye);
	float slant = 1.0 - clamp(dot(-v, m), 0.0, 1.0);
	float sun = smoothstep(-0.45, 0.95, dot(m, key));
	float glint = pow(clamp(dot(m, normalize(key - v)), 0.0, 1.0), 70.0);
	// Into the glass, to the far facets: six slanted walls about where the piece ends.
	vec3 r = refract(v, m, 0.67);
	const mat3 walls = mat3(vec3(0.93, -0.32, 0.18), vec3(0.24, 0.94, -0.24), vec3(-0.30, 0.12, 0.95));
	vec3 rr = r * walls;
	vec3 pp = at * walls;
	vec3 t = max((half_ * 0.92 * sign(rr) - pp) / (abs(rr) + 1e-4) * sign(rr), 0.0);
	float far = min(t.x, min(t.y, t.z));
	vec3 hit = step(t, vec3(far + 1e-5));
	vec3 back_n = walls * (hit * sign(rr));
	float next = min(min(t.x + 9.0 * hit.x, t.y + 9.0 * hit.y), t.z + 9.0 * hit.z);
	float thick = half_.x + half_.z;
	float seam = 1.0 - smoothstep(0.0, 0.16, (next - far) / thick);
	float back = smoothstep(-0.6, 1.0, dot(back_n, key)) * exp(-far / (thick * 3.0));
	// Its own light: a soft line along its middle. And the light of the first splinter, once it is near it.
	vec2 c = passes(at, r, AXIS, 3.0);
	float core = exp(-c.x / (thick * thick * 0.10)) * exp(-sq(c.y / (half_.y * 0.75)));
	vec2 h = passes(own, r, line, 3.0);
	float seen = exp(-h.x / 0.10) * exp(-sq(h.y / 1.05));
	vec3 in_ = -(own - line * dot(own, line));
	float facing = clamp(dot(m, normalize(in_ + 1e-4)), 0.0, 1.0) * exp(-sq(dot(own, line) / 1.3));
	// Light that is caught in glass comes out at its edges and points: the faces stay clear, the edges glow.
	float px = max(fwidth(border), 1e-5);
	float edge = 1.0 - smoothstep(0.3, 1.5, border / px);
	float bevel = exp(-border / 0.030);
	float point = smoothstep(0.45, 1.0, abs(dot(at, AXIS)) / half_.y);
	float light = 0.05 + 0.13 * sun + 0.26 * back * back + 0.06 * seam + mix(0.95, 0.20, lit.y) * core + 0.6 * glint;
	light += (0.75 * seen + 0.40 * facing) * heart * lit.y;
	if (old > 0.5) { // clear glass, lit by what stands in its middle: bright where that is near or shines through, wisps in it, clear toward the point
		vec3 off = own - line * clamp(dot(own, line), -0.7, 0.7);
		float near = 1.0 / (1.0 + dot(off, off) / 0.30);
		vec3 deep_ = at + r * min(far, 0.5) * 0.6;
		vec3 wisps = texture(veil_map, vec2(deep_.x + deep_.z, dot(deep_, AXIS) * 0.45) * 0.85 + lit.zw).rgb;
		float low = exp(-max(dot(at, AXIS) + half_.y, 0.0) / 0.75); // the light climbs into it from below
		light = 0.02 + 0.12 * sun + 0.26 * back * back + 0.16 * seam + 0.5 * glint;
		light += heart * (near * (0.95 * seen + 0.62 * facing * facing) + (0.25 * near + 0.30 * low) * (0.35 + 0.9 * wisps.b + 1.2 * wisps.r * wisps.r));
		light += 0.15 * exp(-border / 0.10) * (0.35 + near + low);
		edge *= 0.45 + 0.9 * near + 0.4 * low;
	}
	light += edge * (0.35 + 0.45 * sun) + bevel * (0.14 + 0.16 * sun) + 0.16 * point + 0.10 * slant * slant;
	light += lit.x * (0.30 + 0.6 * edge + 0.5 * core + 0.3 * back) + 1.3 * exp(-ahead / 0.030);
	light = 1.25 * (1.0 - exp(-1.05 * light));
	float cover = clamp(0.20 - 0.08 * old + 0.45 * slant * slant + 0.35 * edge + 0.25 * bevel + 0.85 * light, 0.0, 1.0);
	ALBEDO = vec3(0.20, 0.15, 0.10);
	ROUGHNESS = 0.24; // a hard mirror flashes white in single facets
	SPECULAR = 0.4;
	EMISSION = light_color(clamp(0.14 + 0.82 * light, 0.0, 1.2)) * light / cover;
	ALPHA = cover;
}
