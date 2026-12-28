shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, cull_front, depth_test_disabled, depth_draw_never;
// The rim of a warning, or of the own goal. It lies on whatever covers the land there, also on grass: asked of the depth, like zone.gdshader. So nothing of the desert hides it.
#include "ground.gdshaderinc"
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D picture : source_color, repeat_disable, filter_linear_mipmap;
uniform bool hostile = true;
uniform bool decorated = true;

void fragment() {
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(texture(depth_map, SCREEN_UV).r, 1e-6), 1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(q.xyz / q.w, 1.0)).xyz, eye = CAMERA_POSITION_WORLD, mid = MODEL_MATRIX[3].xyz;
	float h = world.y - (map_bounds.z == 0.0 ? mid.y : textureLod(heights, (world.xz - map_bounds.xy) * map_bounds.zw, 0.0).r);
	vec2 at = world.xz;
	vec3 way = normalize(world - eye);
	if (h > 0.0 && way.y < 0.0)
		at += way.xz * min(h / -way.y, 8.0);  // not on each blade, but on the earth behind it: a clean line
	vec2 p = (at - mid.xz) / length(MODEL_MATRIX[0].xyz);
	float r = length(p);
	if (r > 1.0 || h > 0.8 || h < -1.0)
		discard;
	float width = clamp(distance(world, eye) * 0.0016 / length(MODEL_MATRIX[0].xyz) / max(abs(way.y), 0.2), 0.006, 0.03);
	float outside = 1.0 - smoothstep(1.0 - width, 1.0, r);
	float border = smoothstep(0.93 - width, 0.93, r);
	float rim = smoothstep(0.96 - width, 0.96, r);
	float marks = step(0.45, cos(12.0 * atan(p.y, p.x)));
	float inner = smoothstep(0.78, 0.80, r) * (1.0 - smoothstep(0.83, 0.85, r));
	vec3 ink = hostile ? vec3(1.0, 0.045, 0.012) : vec3(0.04, 0.94, 0.85);
	float detail = decorated ? textureLod(picture, p * 0.5 + 0.5, 1.0).a * 0.32 : 0.0;
	ALBEDO = mix(mix(ink, vec3(0.012), border), ink, rim);
	ALPHA = outside * max(border * (hostile ? 1.0 : 0.75), (hostile ? 0.15 : 0.03) + detail * (hostile ? 1.0 : 0.5) + inner * (hostile ? marks : 0.5) * 0.5) * (1.0 - smoothstep(0.6, 0.8, h));
}
