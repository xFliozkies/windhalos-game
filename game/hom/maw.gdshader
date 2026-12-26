// The black hole in the void that takes what is thrown out (space.gd): a black disk, light that runs round it, and the lights behind it bent. One square that looks at the eye.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D veil_map : filter_linear_mipmap, repeat_enable;
instance uniform float wide = 0.0; // 0 to 1
instance uniform float moment = 0.0;
instance uniform float own = 0.0;

void fragment() {
	vec2 m = (UV * 2.0 - 1.0) * vec2(4.0, -4.0) / max(wide, 0.01); // 1: the edge of the black
	float r = length(m), px = max(fwidth(r), 1e-4), a = atan(m.y, m.x);
	float rim = 1.0 - smoothstep(0.65, 0.98, length(UV * 2.0 - 1.0));
	float black = smoothstep(1.0 + px, 1.0 - px, r);
	// what is behind it bends round it
	float bend = 0.9 / max(r * r, 0.6) * rim;
	vec3 behind = textureLod(screen, SCREEN_UV - vec2(m.x, -m.y) / r * bend * wide * 0.055, 0.0).rgb;
	// it swallows light, and the light winds round it before it falls
	float turn = a / TAU + 0.55 / max(r, 0.5) + moment * (0.45 + 0.25 / max(r, 0.6)) + own;
	float strand = textureLod(veil_map, vec2(turn, r * 0.13 + own), 1.0).r * 0.6 + textureLod(veil_map, vec2(turn * 2.0, r * 0.31 - moment * 0.2), 1.0).g * 0.6;
	float disk = exp(-max(r - 1.12, 0.0) * 1.5) * smoothstep(1.0, 1.25, r) * strand * strand;
	float ring = exp(-(r - 1.07) * (r - 1.07) / ((0.045 + px) * (0.045 + px)));
	vec3 light_ = (vec3(0.90, 0.96, 1.0) * ring * 1.7 + mix(vec3(0.20, 0.42, 1.0), vec3(0.80, 0.92, 1.0), disk) * disk * 1.8) * rim * smoothstep(0.0, 0.2, wide);
	float cover = max(black, rim * smoothstep(0.0, 0.2, wide));
	ALBEDO = behind * (cover - black) + light_ * (1.0 - black);
	ALPHA = cover;
}
