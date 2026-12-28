shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;
// The sand of a storm in the eyes (Sandstorm): it hides what is far, not what is near. Drawn before the rings of the warnings, so these stay clear.
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float much = 0.0;
uniform float light = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	float d = texture(depth_map, SCREEN_UV).r;
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float far = d <= 0.0 ? 1000.0 : length(p.xyz / p.w);
	vec2 drift = vec2(TIME * 0.9, TIME * 0.13);
	float dust = texture(grain, SCREEN_UV * vec2(1.7, 1.0) + drift).r * 0.5 + texture(grain, SCREEN_UV * vec2(3.1, 2.2) + drift * 1.7).r * 0.5;
	ALBEDO = mix(vec3(0.34, 0.23, 0.12), vec3(0.66, 0.49, 0.29), dust) * light;
	ALPHA = much * (1.0 - exp(-max(far - 2.5, 0.0) * mix(0.13, 0.24, dust))) * 0.96;
}
