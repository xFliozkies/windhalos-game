// Somebody has touched the wall of "gar" and burns (fire.gd). kind 0: a card before and behind a body, that turns to the eye; 1: the own eyes, tongues at the lower rim of the picture; the middle stays free, one must still see
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
instance uniform float kind = 0.0;
instance uniform float strength = 0.0;
instance uniform float moment = 0.0;
instance uniform float luck = 0.0;
instance uniform float before = 0.0; // metres toward the eye
varying vec2 at;
varying float haze;

void vertex() {
	if (kind > 0.5) {
		at = VERTEX.xy * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, -1.0); // there y counts downward
		haze = 0.0;
		POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	} else { // the square from -1 to 1 becomes 1.7 m wide and 2.7 m high, its foot at the feet
		at = vec2(VERTEX.x * 0.85, (VERTEX.y + 1.0) * 1.35 - 0.1);
		vec3 foot = MODEL_MATRIX[3].xyz, to = (CAMERA_POSITION_WORLD - foot) * vec3(1.0, 0.0, 1.0);
		to = normalize(to + vec3(1e-4, 0.0, 0.0));
		vec3 p = foot + to * before + vec3(to.z, 0.0, -to.x) * at.x + vec3(0.0, at.y, 0.0);
		haze = air(p, CAMERA_POSITION_WORLD).a;
		VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0); // who writes it in one case must write it in the other
	}
}

void fragment() {
	bool own = kind > 0.5;
	vec2 q = at;
	float t = moment + luck * 7.0;
	float bend = (textureLod(noise, vec2(q.x * 0.13 + luck, q.y * 0.11 - t * 0.21), 2.5).r - 0.5) * 0.5;
	float ridge = 0.5 - 2.6 * abs(textureLod(noise, vec2((q.x + bend) * 0.34 + luck * 0.7, q.y * 0.05 - t * 0.19), 1.5).r - 0.5);
	float lick = textureLod(noise, vec2((q.x + bend) * 0.42 + luck, q.y * 0.10 - t * 0.33), 1.0).r - 0.5;
	float fine = textureLod(noise, vec2((q.x - bend) * 0.7 + luck, q.y * 0.12 - t * 0.45), 0.5).g - 0.5;
	float fuel, hot, cover = 1.0;
	if (own) {
		float side = abs(q.x) / (VIEWPORT_SIZE.x / VIEWPORT_SIZE.y); // 0 in the middle, 1 at the rim
		float up = (q.y + 1.0) / (0.10 + 0.62 * side * side * side) / max(strength, 0.05);
		fuel = 0.70 - 0.85 * up + 0.55 * ridge + 0.45 * lick + 0.20 * fine;
		hot = 0.52 - 0.30 * up + 0.45 * lick + 0.35 * fine + 0.30 * ridge;
		cover = 0.85;
	} else {
		float h = q.y / (2.15 * max(strength, 0.05)), wide = 0.50 * (1.0 - 0.45 * clamp(h, 0.0, 1.0)), over = abs(q.x + bend * smoothstep(0.0, 1.5, q.y)) / wide;
		fuel = 0.85 - 0.75 * over * over - 1.5 * max(h - 0.55, 0.0) + (0.75 * ridge + 0.65 * lick + 0.30 * fine) * smoothstep(-0.2, 0.7, h);
		hot = 0.54 - 0.22 * h + 0.55 * lick + 0.35 * fine + 0.30 * ridge;
		cover = before > 0.0 ? mix(0.30, 0.90, smoothstep(0.25, 0.85, over + 0.5 * lick)) : 0.92; // one still sees who it is
		fuel -= 2.0 * smoothstep(0.65, 0.85, abs(q.x)) + 2.0 * smoothstep(2.2, 2.55, q.y);
	}
	float a = smoothstep(0.0, 0.16, fuel) * cover * smoothstep(0.0, 0.25, strength) * (1.0 - haze);
	hot = smoothstep(-0.12, 1.15, hot);
	ALBEDO = light_color(hot * 0.95) * (0.10 + 0.95 * hot + 0.45 * hot * hot) * a;
	if (own)
		ALBEDO += glow_color * 0.10 * strength * exp(-(at.y + 1.0) * 2.2) * (0.8 + 0.4 * (ridge + 0.5));
	ALPHA = a;
}
