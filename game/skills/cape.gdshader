shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
// The torn cape and the hood of Dominion. A stand-in: there is no fitted cloth yet
#include "res://shaders/air.gdshaderinc"
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float waves = 1.0;

void vertex() {
	float down = UV.y * waves;
	VERTEX.z -= down * down * 0.22 + sin(TIME * 5.0 - UV.y * 6.0 + UV.x * 3.0) * 0.06 * down;
	VERTEX.x += sin(TIME * 3.1 - UV.y * 4.0) * 0.04 * down;
}

void fragment() {
	float g = texture(grain, UV * vec2(2.0, 1.4)).r;
	if (waves > 0.0 && UV.y > 0.45 + 0.75 * texture(grain, vec2(UV.x * 1.3, 0.2)).r)
		discard;
	ALBEDO = vec3(0.50, 0.36, 0.21) * (0.7 + 0.5 * g);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	EMISSION = ALBEDO * ambient((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	FOG = air((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
}
