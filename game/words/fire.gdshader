// The wall of "gar" (fire.gd): a closed curtain of fire along a bent way. A slab as thick as a man is wide; from where the eye enters it, its way is followed through the fire until nothing more can be seen.
// So it has depth from every side, also along its length. One slab for each metre of every wall; color: g along it, b the side, a the height. custom0: x 1 and 2 for the two ends, y which one, counted from the farthest from the eye (order).
// It writes its depth: what glows behind it, a word in the hands of somebody, stays hidden
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_always, cull_back, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
#define ALL_WALLS
#include "fire_line.gdshaderinc"
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform float order[120]; // wall * 20 + metre, or -1
const float HIGH = 3.0; // metres
const float ROOM = 4.1; // of the slab, with the tongues
const float THICK = 0.46; // to each side
const int STEPS = 18;
varying vec3 world;
varying vec3 at; // metres along, to the side, over the ground
varying vec2 ahead;
varying float slope;

void vertex() {
	float number = order[int(CUSTOM0.y + 0.5)];
	which = int(max(number, 0.0)) / EACH;
	ends = walls[which].x;
	age = walls[which].y;
	dies = walls[which].z;
	float slab = number < 0.0 ? -1.0 : number - float(which * EACH), u = min(slab + COLOR.g, ends);
	int i = int(max(slab, 0.0));
	vec3 p = on_way(u);
	ahead = heads(u);
	slope = POINT(i + 1).y - POINT(i).y;
	float side = COLOR.b * 2.0 - 1.0;
	at = vec3(u, side * THICK, COLOR.a * (ROOM + 0.4) - 0.4);
	world = p + vec3(-ahead.y, 0.0, ahead.x) * at.y + vec3(0.0, at.z, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	bool first = CUSTOM0.x > 0.5 && CUSTOM0.x < 1.5, last = CUSTOM0.x > 1.5;
	if (slab < 0.0 || slab >= ends || first && slab > 0.5 || last && slab + 1.0 < ends)
		VERTEX = vec3(0.0, 0.0, 10.0);
}

// x: how much fire there is, above 0 it burns; y: how hot
vec2 burns(vec3 q, float lod) {
	float since = age - q.x / FAST, up = clamp(since / 0.38, 0.0, 1.0);
	float gone = clamp((age - dies_at(q.x)) / 0.55, 0.0, 1.0);
	float rise = (1.0 - (1.0 - up) * (1.0 - up)) * (1.0 + 0.22 * sin(clamp(since / 0.75, 0.0, 1.0) * PI)) * (1.0 - 0.75 * gone * gone);
	float flare = touches[which].y * exp(-sq((q.x - touches[which].x) / 1.1));
	float t = age;
	float cut = q.y * mix(0.05, 0.55, smoothstep(1.6, 0.0, min(q.x, ends - q.x))); // at both ends one looks along it, and the tongues must stand beside each other there too
	// slow, wide billows push the whole curtain, quick tongues tear it. Everything streams upward, faster the higher it is
	float billow = textureLod(noise, vec2(q.x * 0.050 + q.y * 0.03, q.z * 0.020 - t * 0.075), lod + 2.5).r - 0.5;
	float bend = (textureLod(noise, vec2(q.x * 0.10 + 0.37, q.z * 0.085 - t * 0.17), lod + 2.5).r - 0.5) * 0.75 * smoothstep(0.0, 1.8, q.z);
	float lick = textureLod(noise, vec2((q.x + bend) * 0.25 + cut, q.z * 0.055 - t * 0.23), lod + 1.2).r - 0.5;
	float tear = textureLod(noise, vec2((q.x - bend * 0.7) * 0.19 + cut * 0.6, q.z * 0.040 - t * 0.165), lod + 0.7).g - 0.5;
	float fine = textureLod(noise, vec2((q.x - bend * 0.5) * 0.44 + cut * 1.4, q.z * 0.075 - t * 0.33), lod + 0.5).g - 0.5; // what one sees from close by
	// where this one crosses its middle stand ridges: they give the tongues their points
	float ridge = 0.5 - 2.6 * abs(textureLod(noise, vec2((q.x + bend * 1.2) * 0.21 + 0.6 + cut, q.z * 0.030 - t * 0.14), lod + 1.0).r - 0.5);
	float high = max(HIGH * rise * (0.95 + 0.45 * billow + 0.30 * flare), 0.02), h = q.z / high;
	float wide = 0.42 * (1.0 - 0.40 * clamp(h, 0.0, 1.0));
	float over = abs(q.y + bend * 0.35) / wide;
	float fuel = 1.0 - 0.55 * over * over - 2.1 * max(h - 0.55, 0.0) + (0.95 * ridge + 0.50 * lick + 0.45 * tear + 0.22 * fine + 0.10) * smoothstep(0.30, 1.0, h) - 1.3 * gone;
	fuel -= 2.6 * smoothstep(0.80, 1.0, q.z / ROOM); // no tongue reaches the lid of the slab
	fuel -= 2.0 * smoothstep(0.9, 0.0, q.x + 0.9 * lick) * smoothstep(0.1, 0.9, h) + 2.0 * smoothstep(0.9, 0.0, ends - q.x + 0.9 * lick) * smoothstep(0.1, 0.9, h); // both ends ragged too
	fuel -= 1.15 * sq(max(1.0 - min(q.x, ends - q.x) / 0.55, 0.0)); // and round, not cut off
	// hot where the fire is thick and low, dark red in the folds and where it tears off
	float hot = 0.78 - 0.30 * h + 0.50 * lick + 0.42 * tear + 0.34 * fine + 0.30 * ridge - 0.25 * over * over + 0.22 * flare + 0.22 * exp(-max(since, 0.0) / 0.20) - 0.35 * gone + 0.30 * exp(-max(q.z, 0.0) / 0.22);
	return vec2(fuel * step(0.0, since), hot);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD, dir = normalize(world - eye);
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_map, SCREEN_UV).r, 1.0);
	float enters = distance(world, eye), behind = length(v.xyz / v.w) - enters; // nothing burns behind what stands in it
	vec2 way = normalize(ahead);
	vec3 go = vec3(dot(dir.xz, way), dir.z * way.x - dir.x * way.y, dir.y - slope * dot(dir.xz, way));
	float far = 2.2;
	if (abs(go.y) > 1e-4)
		far = min(far, (sign(go.y) * THICK - at.y) / go.y);
	far = clamp(min(far, behind), 0.0, 2.2);
	float step_ = far / float(STEPS), lod = max(log2(enters * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) * 60.0), 0.0);
	vec3 light = vec3(0.0);
	float left = 1.0;
	float grain = fract(52.9829 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584))));
	vec2 before = burns(at, lod);
	for (int i = 0; i < STEPS; i++) { // from one place to the next the fire changes evenly: no steps can be seen
		vec3 q = at + go * step_ * (float(i) + grain);
		if (q.z < -0.35 || q.x < -0.05 || q.x > ends + 0.05)
			break;
		vec2 now = burns(q, lod);
		float thick = 0.5 * (clamp(before.x / 0.13, 0.0, 1.0) + clamp(now.x / 0.13, 0.0, 1.0)), a = 1.0 - exp(-thick * 15.0 * step_);
		float hot = smoothstep(-0.12, 1.15, 0.5 * (before.y + now.y));
		light += light_color(hot * 0.95) * (0.10 + 0.95 * hot + 0.45 * hot * hot) * a * left;
		left *= 1.0 - a;
		before = now;
		if (left < 0.03)
			break;
	}
	left = max(left - 0.04, 0.0) / 0.96;
	vec4 haze = air(world, eye);
	float k = smoothstep(0.25, 0.8, enters);
	if ((1.0 - left) * k < 0.03) // else it would hide what glows behind it
		discard;
	ALBEDO = mix(light, haze.rgb * (1.0 - left), haze.a) * k; // the fog lies on it, but nobody sees through it because of the fog
	ALPHA = (1.0 - left) * k;
}
