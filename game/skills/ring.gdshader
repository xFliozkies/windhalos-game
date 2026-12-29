shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, cull_front, depth_test_disabled, depth_draw_never;
// The rim of a warning, or of the own goal. It lies on whatever covers the land there, also on grass: asked of the depth, like zone.gdshader. So nothing of the desert hides it.
#include "ground.gdshaderinc"
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D picture : source_color, repeat_disable, filter_linear_mipmap;
uniform bool hostile = true;
uniform bool decorated = true;

vec3 place_at(vec2 uv, mat4 unproject) {  // what the eye sees there, from the eye
	vec4 q = unproject * vec4(uv * 2.0 - 1.0, max(textureLod(depth_map, uv, 0.0).r, 1e-6), 1.0);
	return q.xyz / q.w;
}

float upright(vec2 uv, vec2 px, vec3 here, vec3 up, mat4 unproject) {  // 1 on the side of a chest or a wall: even, and steep. Blades of grass are not even
	vec3 a = place_at(uv - vec2(px.x, 0.0), unproject), b = place_at(uv + vec2(px.x, 0.0), unproject);
	vec3 c = place_at(uv - vec2(0.0, px.y), unproject), d = place_at(uv + vec2(0.0, px.y), unproject);
	float even = max(length(a + b - 2.0 * here) / max(length(b - a), 1e-5), length(c + d - 2.0 * here) / max(length(d - c), 1e-5));
	float steep = 1.0 - abs(dot(normalize(cross(b - a, d - c) + vec3(0.0, 0.0, 1e-9)), up));
	return (1.0 - smoothstep(0.15, 0.40, even)) * smoothstep(0.45, 0.65, steep);
}

void fragment() {
	vec3 seen = place_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 world = (INV_VIEW_MATRIX * vec4(seen, 1.0)).xyz, eye = CAMERA_POSITION_WORLD, mid = MODEL_MATRIX[3].xyz;
	float h = world.y - (map_bounds.z == 0.0 ? mid.y : textureLod(heights, (world.xz - map_bounds.xy) * map_bounds.zw, 0.0).r);
	vec2 at = world.xz;
	vec3 way = normalize(world - eye);
	if (h > 0.0 && way.y < 0.0)
		at += way.xz * min(h / -way.y, 8.0);  // not on each blade, but on the earth behind it: a clean line
	vec2 p = (at - mid.xz) / length(MODEL_MATRIX[0].xyz);
	float r = length(p);
	if (r > 1.0 || h > 0.8 || h < -1.0)
		discard;
	float thing = h > 0.06 ? upright(SCREEN_UV, 2.0 / VIEWPORT_SIZE, seen, mat3(VIEW_MATRIX)[1], INV_PROJECTION_MATRIX) : 0.0;
	float width = clamp(distance(world, eye) * 0.0016 / length(MODEL_MATRIX[0].xyz) / max(abs(way.y), 0.2), 0.006, 0.03);
	float outside = 1.0 - smoothstep(1.0 - width, 1.0, r);
	float border = smoothstep(0.93 - width, 0.93, r);
	float rim = smoothstep(0.96 - width, 0.96, r);
	float marks = step(0.45, cos(12.0 * atan(p.y, p.x)));
	float inner = smoothstep(0.78, 0.80, r) * (1.0 - smoothstep(0.83, 0.85, r));
	vec3 ink = hostile ? vec3(1.0, 0.045, 0.012) : vec3(0.04, 0.94, 0.85);
	float detail = decorated ? textureLod(picture, p * 0.5 + 0.5, 1.0).a * 0.32 : 0.0;
	ALBEDO = mix(mix(ink, vec3(0.012), border), ink, rim);
	ALPHA = outside * max(border * (hostile ? 1.0 : 0.75), (hostile ? 0.15 : 0.03) + detail * (hostile ? 1.0 : 0.5) + inner * (hostile ? marks : 0.5) * 0.5) * (1.0 - smoothstep(0.6, 0.8, h)) * (1.0 - body_at(world, 0.6) * smoothstep(0.05, 0.12, h)) * (1.0 - thing);
}
