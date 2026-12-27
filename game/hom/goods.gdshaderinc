// Things that can be carried (goods.gd): sun and air as everywhere. The void can pull them: every point runs to the tear, the nearest first, so that a thing grows long and thin and is swallowed.
#include "../shaders/air.gdshaderinc"
#include "../shaders/place.gdshaderinc"
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable; // normal x, normal y, roughness
uniform float metal = 0.0;
uniform vec3 tint = vec3(1.0); // fresh wood on the tree is paler (craft/cut.gd)
uniform float grass = 0.0; // 1: thin blades, the light goes round and through them as in the meadow (shaders/grass.gdshader)
instance uniform vec4 pull = vec4(0.0); // where the tear is; w: how far the thing has been drawn into it, 0 to 1
instance uniform vec4 axis = vec4(0.0, 1.0, 0.0, 1.0); // the long way of the tear; w: metres from the middle of the thing to its farthest point
#ifdef HELD
uniform float fov = 50.0; // in the player's own hand (craft/held.gd): its own field of view and nearer than any wall, as the hands (shaders/figure.gdshaderinc)
uniform float near_part = 0.55;
#endif
instance uniform float inside = 0.0; // it floats in the void: no sun there
instance uniform float chosen = 0.0; // the eyes rest on it
varying vec3 world;
#ifdef BENDS // a dry branch that is being broken off (craft/pull.gd). The same as bent() in tools/craft/pull.py
uniform float much = 0.0; // radians
uniform vec4 bends = vec4(0.0, 0.0, 1.0, 0.36); // that way; w: metres from its foot in which it bends
uniform float low = 0.0; // where its foot is
uniform sampler2D trunk : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // the bark of the tree it grows on, and its color (shaders/bark.gdshader)
uniform vec4 trunk_tint : source_color = vec4(1.0);
#endif
#ifdef THIN
uniform float whole = 1.0; // how many of its blades are there: the whole part of u says which one it is (tools/craft/grass.py)
uniform float high = 1.0; // how far it has come up out of the ground
uniform vec2 span = vec2(-0.20, 96.0); // its lower end, how many blades
#endif
#ifdef MAKING // under the hands (craft/craft.gd): every point knows where it lay on the raw thing, and what brings it to its place
uniform sampler2D raw_base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D raw_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int part = 0; // 0 head, 1 handle, 2 cord on the axe, 3 coil
uniform float blows = 0.0; // how many have fallen
uniform float ground = 0.0; // how far the edge is ground
uniform vec2 bare = vec2(1.0); // down to which height each stroke has taken the bark
uniform vec2 sides = vec2(0.0); // and on which side
uniform float split = 0.0;
uniform float large = 1.0; // so much larger than the model of the workshop
uniform float gap = 0.0; // how far the split stands open
uniform float joined = 1.0; // 1: the parts sit together, and it is dark between them
uniform float cord = 0.0; // metres wound, or how much of the coil is left
varying vec2 raw_uv;
varying vec4 state; // how finished this point is; edge; metres of cord; half of the split
varying vec3 place;
#endif

vec3 drawn(vec3 p) {
	vec3 to = pull.xyz - p;
	float away = length(to) / (2.0 * axis.w);
	float u = clamp(pull.w * 2.1 - 1.1 * smoothstep(0.0, 0.8, away), 0.0, 1.0); // what is near goes first
	u = u * u * (3.0 - 2.0 * u);
	vec3 off = -to, along = axis.xyz * dot(off, axis.xyz), side = off - along;
	float a = u * u * 3.4; // it winds round the tear
	side = side * cos(a) + cross(axis.xyz, side) * sin(a);
	return pull.xyz + along * pow(1.0 - u, 0.8) * (1.0 + 0.7 * u) + side * pow(1.0 - u, 1.7);
}

void vertex() {
#ifdef THIN
	VERTEX.y = mix(span.x, VERTEX.y, high);
	if (floor(UV.x) >= whole * span.y)
		VERTEX = vec3(0.0, span.x, 0.0); // no triangle is left of it
#endif
#ifdef BENDS
	if (much != 0.0) {
		float up = VERTEX.y - low, u = clamp(up / bends.w, 0.0, 1.0), side = dot(VERTEX, bends.xyz);
		float turn = much * (2.0 * u - u * u), off = much * (bends.w * (u * u - u * u * u / 3.0) + max(up - bends.w, 0.0));
		VERTEX += bends.xyz * (off + side * cos(turn) - side) - vec3(0.0, side * sin(turn), 0.0);
		float along = NORMAL.y, across = dot(NORMAL, bends.xyz);
		NORMAL += bends.xyz * (across * cos(turn) + along * sin(turn) - across) + vec3(0.0, along * cos(turn) - across * sin(turn) - along, 0.0);
	}
#endif
#ifdef MAKING
	raw_uv = CUSTOM2.xy;
	state = vec4(1.0, CUSTOM0.w, CUSTOM1.w, 0.0);
	place = VERTEX;
	if (part == 0) {
		vec4 a = clamp(vec4(blows, blows - 1.0, blows - 2.0, blows - 3.0), 0.0, 1.0);
		vec2 b = clamp(vec2(blows - 4.0, blows - 5.0), 0.0, 1.0);
		float done = dot(CUSTOM2.zw, a.xy) + CUSTOM3.x * a.z + CUSTOM3.y * a.w + dot(CUSTOM3.zw, b);
		VERTEX = mix(CUSTOM0.xyz, VERTEX, done);
		NORMAL = normalize(mix(CUSTOM1.xyz, NORMAL, done));
		state.x = done;
	} else if (part == 1) {
		float off = smoothstep(bare.y - 0.004, bare.y + 0.012, VERTEX.y);
		VERTEX = mix(CUSTOM0.xyz, VERTEX, off);
		NORMAL = normalize(mix(CUSTOM1.xyz, NORMAL, off));
		float up = max(VERTEX.y - split, 0.0) / (0.10 * large);
		VERTEX.x += CUSTOM1.w * gap * 0.0165 * large * up * (2.0 - min(up, 1.0)) * 0.72;
	}
#endif
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (pull.w > 0.0) {
		world = drawn(world);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	}
#ifdef HELD
	if (PROJECTION_MATRIX[3][3] < 0.5) { // not in the picture of the sun: there it lies where it is
		float f = 1.0 / tan(radians(fov) * 0.5), aspect = PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0];
		PROJECTION_MATRIX[0][0] = f / abs(aspect);
		PROJECTION_MATRIX[1][1] = f * sign(PROJECTION_MATRIX[1][1]);
		Z_CLIP_SCALE = near_part;
	}
#endif
}

void fragment() {
	vec4 m = texture(relief, UV);
	vec3 c = texture(base, UV).rgb * COLOR.rgb;
	c *= tint;
	float open = COLOR.a;
#ifdef BENDS
	c = texture(base, UV).rgb;
	if (COLOR.r < 1.0) // where the stump grows out of the trunk, the one bark becomes the other
		c = mix(texture(trunk, UV * vec2(0.6, 0.9)).rgb * trunk_tint.rgb * 4.63, c, smoothstep(0.0, 1.0, COLOR.r));
#endif
#ifdef MAKING
	open = mix(1.0, COLOR.a, joined);
	if (part == 2 && state.z > cord || part == 3 && state.z > cord)
		discard;
	float fresh = 1.0; // 1: the finished skin, 0: the raw one
	if (part < 2) {
		float grain = textureLod(noise, place.yz * 9.0 + place.x * 5.0, 0.0).r - 0.5;
		if (part == 0) {
			fresh = smoothstep(0.42, 0.58, state.x + grain * 0.5) * (1.0 - 0.55 * state.y * (1.0 - smoothstep(0.0, 1.0, ground * 1.4 - 0.4 * state.y + grain * 0.6)));
		} else {
			float around = atan(place.z, place.x), rag = place.y + grain * 0.030;
			float first = step(bare.x, rag) * smoothstep(0.10, 0.22, cos(around - sides.x) + grain * 0.5);
			fresh = max(max(first, step(bare.y, rag)), step(0.5, state.y));
		}
		m = mix(texture(raw_relief, raw_uv), m, fresh);
		c = mix(texture(raw_base, raw_uv).rgb, c, fresh);
	}
#endif
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), dx = dFdx(world), dy = dFdy(world);
	vec2 uv = UV;
#ifdef MAKING
	uv = fresh < 0.5 ? raw_uv : UV;
#endif
	vec2 ux = dFdx(uv), uy = dFdy(uv);
	vec3 px = cross(dy, n), py = cross(n, dx), T = px * ux.x + py * uy.x, B = px * ux.y + py * uy.y;
	float s = sign(dot(dx, px)) * inversesqrt(max(max(dot(T, T), dot(B, B)), 1e-20)); // without the sign every dent is a bump
	vec2 q = m.xy * 2.0 - 1.0;
	vec3 w = normalize((T * q.x - B * q.y) * s + n * sqrt(max(1.0 - dot(q, q), 0.05))), v = normalize(CAMERA_POSITION_WORLD - world);
	w = normalize(mix(w, vec3(0.0, 1.0, 0.0), 0.38 * grass));
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = clamp(m.b, 0.15, 1.0);
	float edge = 1.0 - max(dot(w, v), 0.0), rim = edge * edge * edge;
	vec3 r = reflect(-v, w);
	vec3 sky = mix(sky_color(vec3(r.x, max(r.y, 0.0), r.z)) * smoothstep(-0.4, 0.3, r.y), ambient(r), ROUGHNESS);
	EMISSION = (c * ambient(w) + sky * mix(vec3(0.04 + 0.5 * rim * (1.0 - ROUGHNESS)) * 0.5, c, metal * 0.7)) * open;
	EMISSION += vec3(0.72, 0.86, 1.0) * (chosen * (1.0 - inside) * (0.015 + 0.30 * rim) + 0.7 * pull.w * rim) * (0.25 + 0.75 * day_tint.g);
	FOG = air(world, CAMERA_POSITION_WORLD);
	if (inside > 0.5) { // the light of the tear from above, cold light from behind
		vec3 e = (VIEW_MATRIX * vec4(w, 0.0)).xyz;
		float key = clamp(dot(e, normalize(vec3(-0.35, 0.75, 0.55))) * 0.6 + 0.4, 0.0, 1.0);
		float lamp = mix(0.42, 0.95, chosen);
		EMISSION = c * open * (key * vec3(1.0, 0.97, 0.92) + vec3(0.05, 0.07, 0.11)) * lamp + vec3(0.45, 0.66, 1.0) * rim * mix(0.16, 0.24, chosen);
		ALBEDO = vec3(0.0);
		FOG = vec4(0.0);
	}
}

void light() {
	float land = sunlit(textureLod(fine_sun, on(fine_map, world.xz), 0.0).ra) * (1.0 - inside), c = max(dot(NORMAL, LIGHT), 0.0);
	vec3 round_ = vec3(clamp((dot(NORMAL, LIGHT) + 0.62) / 1.62, 0.0, 1.0)) + max(-dot(NORMAL, LIGHT), 0.0) * 0.6 * vec3(1.05, 1.0, 0.55);
	DIFFUSE_LIGHT += mix(vec3(c), round_, grass) * ATTENUATION * land * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float a = ROUGHNESS * ROUGHNESS, a2 = a * a, nh = max(dot(NORMAL, h), 0.0), d = nh * nh * (a2 - 1.0) + 1.0;
	SPECULAR_LIGHT += mix(vec3(0.03), ALBEDO, metal) * min(a2 / (PI * d * d), 12.0) * 0.25 * c * ATTENUATION * land * LIGHT_COLOR;
}
