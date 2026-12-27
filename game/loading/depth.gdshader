shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;
// How far off everything is: 0 at one metre, 1 at ten kilometres and in the sky, evenly in powers of ten.
uniform sampler2D depth : hint_depth_texture, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float d = textureLod(depth, SCREEN_UV, 0.0).r;
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float far = -p.z / p.w;
	float k = d <= 0.0000001 ? 1.0 : clamp(log(max(far, 1.0)) / log(10000.0), 0.0, 1.0);
	ALBEDO = vec3(k);
	ALPHA = 0.9999;
}
