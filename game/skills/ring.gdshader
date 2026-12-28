shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, cull_disabled, depth_draw_never;
#include "ground.gdshaderinc"
uniform sampler2D picture : source_color, repeat_disable, filter_linear_mipmap;
uniform bool hostile = true;
uniform bool decorated = true;

void vertex() {
	project_ground(VERTEX, MODEL_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float width = max(fwidth(r), 0.006);
	float outside = 1.0 - smoothstep(1.0 - width, 1.0, r);
	float border = smoothstep(0.92 - width, 0.92, r);
	float rim = smoothstep(0.95 - width, 0.95, r);
	float marks = step(0.45, cos(12.0 * atan(p.y, p.x)));
	float inner = smoothstep(0.78, 0.80, r) * (1.0 - smoothstep(0.83, 0.85, r));
	vec3 ink = hostile ? vec3(1.0, 0.045, 0.012) : vec3(0.04, 0.94, 0.85);
	float detail = decorated ? texture(picture, UV).a * 0.32 : 0.0;
	ALBEDO = mix(mix(ink, vec3(0.012), border), ink, rim);
	ALPHA = outside * max(border, 0.13 + detail + inner * (hostile ? marks : 1.0) * 0.5);
}
