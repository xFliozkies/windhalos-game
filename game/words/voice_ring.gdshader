// The voice of "ren" (voice.gd): a wave of pressed air that rolls outward over the land. One sees it by what stands behind it: that is bent and swims. At its foot it carries dust.
// The mesh is a band: VERTEX.x once round, VERTEX.y from the ground to the top.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
uniform sampler2D picture : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
global uniform sampler2D fine_height : filter_linear, repeat_disable;
global uniform sampler2D isle_height : filter_linear, repeat_disable;  // the same on the island, see LAND in shaders/place.gdshaderinc
global uniform vec4 fine_map;
instance uniform float radius = 1.0;
instance uniform float strength = 0.0; // of the bent air
instance uniform float settles = 0.0; // 0 to 1: the dust that is left comes to rest
instance uniform float age = 0.0;
instance uniform float red = 0.0;
varying vec3 world;
varying vec3 out_;
varying vec2 at; // metres round, 0 to 1 up
varying vec4 haze;

void vertex() {
	float a = VERTEX.x * TAU, v = VERTEX.y;
	vec3 foot = MODEL_MATRIX[3].xyz, way = vec3(sin(a), 0.0, cos(a));
	float high = 2.4 * smoothstep(0.0, 3.0, radius + 0.8) * mix(1.0, 0.75, settles);
	float r = radius + 0.55 * sin(v * 2.6) - 0.95 * v * v + 0.8 * settles * v; // it leans outward like a sail, and its top falls behind
	vec3 p = foot + way * max(r, 0.05);
	p.y = (isle_set.w > 0.5 ? textureLod(isle_height, (p.xz - fine_map.xy) * fine_map.zw, 0.0) : textureLod(fine_height, (p.xz - fine_map.xy) * fine_map.zw, 0.0)).r + v * high - 0.05;
	world = p;
	out_ = way;
	at = vec2(VERTEX.x, v);
	haze = air(p, CAMERA_POSITION_WORLD);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	vec3 to = normalize(CAMERA_POSITION_WORLD - world);
	float far = -VERTEX.z, round_ = at.x * 14.0;
	float wild = textureLod(noise, vec2(at.x * 5.0, at.y * 0.22 - age * 0.35), 1.0).r - 0.5, fine = textureLod(noise, vec2(at.x * 16.0, at.y * 0.55 - age * 0.8), 0.5).g - 0.5;
	// how deep one looks through it: along its flank much, straight through little
	vec3 n = normalize(out_ + vec3(0.0, 1.1 * at.y - 0.35, 0.0));
	float flank = 1.0 - abs(dot(n, to));
	float body = smoothstep(0.0, 0.22, at.y) * (1.0 - smoothstep(0.55, 1.0, at.y + 0.35 * wild));
	float bends = strength * body * (0.45 + 0.9 * flank);
	vec2 aim = normalize((VIEW_MATRIX * vec4(out_, 0.0)).xy + vec2(1e-4)) * vec2(1.0, -1.0);
	vec2 off = (aim * (0.042 + 0.09 * wild) + vec2(fine, wild) * 0.036) * bends * clamp(6.0 / max(far, 1.0), 0.25, 1.4);
	vec2 rim = min(SCREEN_UV, 1.0 - SCREEN_UV);
	off *= smoothstep(0.0, 0.09, min(rim.x, rim.y)); // beyond the picture there is nothing to bend
	vec2 there = clamp(SCREEN_UV + off, vec2(0.002), vec2(0.998));
	vec4 v = INV_PROJECTION_MATRIX * vec4(there * 2.0 - 1.0, texture(depth_map, there).r, 1.0);
	if (-v.z / v.w < far - 0.3) // what stands before it, a hand for example, is not bent
		there = SCREEN_UV;
	vec3 seen = textureLod(picture, there, 0.0).rgb;
	vec3 least = seen;
	for (int i = 0; i < 4; i++)
		least = min(least, textureLod(picture, there + vec2(ivec2(i / 2 * 2 - 1, i % 2 * 2 - 1)) * 1.5 / VIEWPORT_SIZE, 0.0).rgb);
	float known = smoothstep(0.0002, 0.003, max(least.r, max(least.g, least.b))); // bushes are drawn later than this picture is taken and are black in it: there nothing is bent
	float crest = exp(-sq((at.y - 0.62 - 0.25 * wild) / 0.11)) * (0.30 + 0.70 * flank) * strength; // the light breaks on its edge
	seen = seen * (1.0 - 0.16 * bends) + seen * crest * 0.75 + glow_color * 0.13 * crest;
	float clear = clamp(bends * 2.2, 0.0, 1.0) * known;
	// dust
	float puff = textureLod(noise, vec2(at.x * 7.0, at.y * 0.30 - age * 0.12 + 0.3), 1.0).r * 0.65 + textureLod(noise, vec2(at.x * 19.0, at.y * 0.7 - age * 0.2), 1.0).g * 0.35;
	float low = (1.0 - smoothstep(0.15, 0.75, at.y)) * smoothstep(0.0, 0.10, at.y);
	float dust_ = smoothstep(0.22, 0.88, puff + 0.25 * low) * low * smoothstep(1.0, 3.5, radius) * (1.0 - settles) * 0.55;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_map, SCREEN_UV).r, 1.0);
	dust_ *= smoothstep(0.0, 0.5, -w.z / w.w - far) * smoothstep(0.4, 1.4, far);
	clear *= smoothstep(0.3, 0.9, far);
	vec3 ground = mix(vec3(0.34, 0.29, 0.20), vec3(0.36, 0.17, 0.13), red) * day_tint.rgb * mix(1.4, 1.05, red) * (0.75 + 0.5 * puff);
	ground = mix(ground, haze.rgb, haze.a);
	float a = 1.0 - (1.0 - clear) * (1.0 - dust_);
	ALBEDO = seen * clear * (1.0 - dust_) + ground * dust_;
	ALPHA = a;
}
