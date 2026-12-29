shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Hot air over the ground (Scorching Sands, Judgment of the Sun): what lies behind it trembles
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float strength = 0.010;

void vertex() {
	mat4 view = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], vec4(0.0, 1.0, 0.0, 0.0), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	view[0] *= length(MODEL_MATRIX[0].xyz);
	view[1] *= length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = view;
}

void fragment() {
	vec2 way = vec2(texture(grain, UV * 0.7 + vec2(0.0, TIME * 0.31)).r, texture(grain, UV * 0.9 + vec2(0.4, TIME * 0.43)).r) - 0.5;
	vec2 rim = smoothstep(vec2(0.0), vec2(0.3), min(UV, 1.0 - UV));
	ALBEDO = textureLod(screen, SCREEN_UV + way * strength * rim.x * rim.y, 0.0).rgb;
	ALPHA = rim.x * rim.y;
}
