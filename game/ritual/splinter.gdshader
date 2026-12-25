// Splinters of light. Each is one small picture turned to the eye, drawn by calculation: a shard with two flat faces and a ridge between them.
// When it rolls, the ridge wanders and one face catches the eye: a flash. Round it lies its own glow, because the game has no glow of its own.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "shoal.gdshaderinc"
#include "look.gdshaderinc"
uniform float piece = 0.060; // metres, the usual length in the stream
uniform float at_home = 0.010; // metres, at the small shard
uniform float largest = 0.021; // no splinter looks longer than this part of its distance: near the eye they are fine, not planks
uniform float halo = 0.19; // strength of the glow round one splinter
// What a glow costs is its area, not its calculation (measured): so they are few and no larger than one sees.
uniform float tight = 0.76; // size of that glow, as a part of the splinter
uniform float wide_share = 0.026; // part of the splinters that carry a wide soft light: the air round the stream shines
uniform float wide_size = 0.26; // metres
uniform float wide_halo = 0.085;
varying vec2 at; // metres from its middle: across, along
varying flat vec4 form; // half width, half length, where the ridge is, metres of a pixel
varying flat vec4 lit; // light of the left face, of the right face, how much is there, share of the wide glow
varying flat float airy; // how much glow it carries

void vertex() {
	vec3 birth = MODEL_MATRIX[0].xyz;
	vec3 way_out = MODEL_MATRIX[1].xyz;
	vec4 r = INSTANCE_CUSTOM;
	vec4 q = COLOR;
	Fly f = begin_fly(birth, way_out, r, q, now);
	find_home(f, r);
	float home = home_at(f);
	float seen = smoothstep(0.0, 0.10, f.out_) * (1.0 - smoothstep(home - 0.12, home + 0.05, f.out_));
	if (seen <= 0.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		vec3 p = place(birth, way_out, r, q, f, 0.0);
		vec3 way = place(birth, way_out, r, q, f, 0.025) - place(birth, way_out, r, q, f, -0.025);
		// Its long axis: first like the stone's, then the way it swims, in the end like the small shard's.
		vec3 stone_up = normalize((stone * vec4(0.36, 1.0, 0.0, 0.0)).xyz);
		vec3 axis = normalize(mix(-stone_up, way / max(length(way), 1e-5), smoothstep(0.35, 0.95, f.out_ + 0.3 * r.y)) + vec3(1e-5));
		axis = normalize(mix(axis, normalize(seat_turn * f.along), smoothstep(home - 0.40, home - 0.05, f.out_)));
		vec3 eye = CAMERA_POSITION_WORLD - p;
		float away = length(eye);
		eye /= away;
		float big_ = q.w * q.w * q.w; // few large ones, many small ones
		float size = mix(piece * (0.50 + 1.9 * big_), at_home * zoom, smoothstep(home - 1.1, home - 0.2, f.out_));
		size = min(size, away * largest * zoom * (0.50 + 0.50 * big_)) * smoothstep(0.0, 0.45, f.out_);
		// Neighbors roll alike: waves of flashes run through the shoal.
		float roll = 0.8 * r.z + 1.4 * sin(dot(p, vec3(1.3, 1.9, 1.1)) - clock * 2.2) + clock * (0.35 + 0.5 * r.w);
		float turn = fract(roll / (0.5 * PI));
		float px = away * 2.0 / abs(PROJECTION_MATRIX[1][1]) / VIEWPORT_SIZE.y;
		float across = length(cross(axis, eye)); // seen from its point it is short
		float hl = 0.5 * size * mix(0.30, 1.0, across) * (1.0 + 0.10 * min(length(way) / 0.05, 4.0));
		float hw = 0.5 * size * 0.25 * mix(0.75, 1.0, abs(2.0 * turn - 1.0));
		float least = 0.80 * px;
		float faint = min(hw / least, 1.0);
		hw = max(hw, least);
		hl = max(hl, least * 1.4);
		float glow = max(size * tight, 3.0 * px);
		airy = 1.0 - 0.80 * smoothstep(home - 1.9, home - 0.7, f.out_); // near the hands single splinters count, not the glow
		float big = step(1.0 - wide_share, fract(q.x * 12.0)) * (1.0 - smoothstep(home - 2.0, home - 1.0, f.out_));
		glow = mix(glow, min(wide_size, 0.13 * away), big);
		vec3 along = axis - eye * dot(axis, eye);
		along = length(along) > 0.02 ? normalize(along) : normalize(cross(eye, vec3(1.0, 0.0, 0.0)));
		vec3 side = cross(along, eye);
		at = VERTEX.xy * (vec2(hw, hl) + glow);
		form = vec4(hw, hl, 2.0 * turn - 1.0, px);
		lit = vec4(face_light((turn - 1.0) * 0.5 * PI), face_light(turn * 0.5 * PI), seen * faint, big);
		vec3 w = p + side * at.x + along * at.y;
		VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
		Z_CLIP_SCALE = near_hands(away);
	}
}

void fragment() {
	vec4 l = splinter_light(at, UV, form, lit, halo * airy, wide_halo * airy);
	ALBEDO = l.rgb;
	ALPHA = l.a;
}
