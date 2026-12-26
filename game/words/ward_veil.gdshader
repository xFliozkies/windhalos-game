// "rag mulu" (ward.gd): what it does to the world round whoever says it. For every point of the picture the depth tells what is there, and how far from them.
// Before the shard breaks the light goes out of everything but them; then a wave runs over grass, stone and sky's edge; afterwards the ground beats with their heart.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, fog_disabled;
#include "../shaders/air.gdshaderinc"
#include "../ritual/look.gdshaderinc"
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
instance uniform float dark = 0.0; // 0 to 1
instance uniform float wave = -1.0; // metres it has run; below 0: none
instance uniform float force = 0.0;
instance uniform float beats = -1.0; // the same for the beat of the heart in the ground
instance uniform float told = -1.0; // "ren" (voice.gd): a line on the ground so far out, for whoever is about to speak
instance uniform float tells = 0.0;
instance uniform float ember = 0.0; // how red the ground glows under them

void fragment() {
	float raw = texture(depth_map, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(raw, 1e-6), 1.0);
	vec3 there = (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz, from = there - MODEL_MATRIX[3].xyz;
	bool sky = raw < 2e-6;
	float far = length(v.xyz / v.w), flat_ = length(from.xz), r = sky ? 1e4 : length(from);
	float near_ = 1.0 - smoothstep(0.7, 1.4, far); // the own hands are drawn nearer than they are
	vec3 light = vec3(0.0);
	float shade = dark * mix(0.94, 0.0, near_ * 0.9) * smoothstep(0.8, 9.0, r);
	if (!sky) {
		float a = atan(from.z, from.x), wild = textureLod(noise, there.xz / 2.6, 1.0).r - 0.5, fine = textureLod(noise, there.xz / 0.55, 1.0).g - 0.5;
		float low = smoothstep(2.6, 0.6, abs(from.y)) * (1.0 - near_), under = smoothstep(0.45, -0.05, from.y) * low; // not on their coat
		light += light_color(0.05) * ember * under * exp(-flat_ / 1.5) * (0.5 + 0.9 * fine + 0.5);
		if (wave > 0.0) {
			float at = r + wild * 1.6 + fine * 0.4 - wave, thick = 0.30 + 0.05 * wave;
			float front = exp(-sq(at / thick)), behind = step(at, 0.0) * exp(at / (0.7 + 0.07 * wave));
			light += (light_color(0.35 + 0.5 * force) * front * 1.6 + glow_color * behind * (0.55 + 0.7 * fine)) * force * (1.0 - near_);
			shade = max(shade, 0.55 * behind * force * (1.0 - near_));
		}
		if (told > 0.0) {
			float thick = 0.05 + 0.007 * far, at = flat_ + wild * 0.18 - told;
			light += light_color(0.10) * (exp(-sq(at / thick)) * 0.75 + 0.16 * exp(-abs(at) / (thick * 5.0))) * tells * (0.7 + 0.8 * fine) * (1.0 - near_) * smoothstep(5.0, 2.5, abs(from.y));
		}
		if (beats > 0.0) {
			float at = flat_ + wild * 0.9 + fine * 0.25 - beats;
			light += light_color(0.12) * exp(-sq(at / 0.16)) * exp(-beats / 1.7) * 0.65 * under;
		}
	}
	ALBEDO = light + vec3(0.010, 0.0008, 0.0015) * shade;
	ALPHA = shade;
}
