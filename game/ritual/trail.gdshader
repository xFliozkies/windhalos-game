// The line of light behind the first splinter. The script says where it was: way[0] now, way[23] half a second ago.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
#include "look.gdshaderinc"
uniform vec3 way[24];
uniform float strength = 0.0;
varying float x;
varying float back;
varying float there;

void vertex() {
	int i = int(UV.y * 23.0 + 0.5);
	vec3 p = way[i];
	vec3 along = way[max(i - 1, 0)] - way[min(i + 1, 23)];
	vec3 eye = CAMERA_POSITION_WORLD - p;
	float away = length(eye);
	vec3 side = cross(normalize(along + vec3(1e-6)), eye / away);
	float turned = length(side);
	float px = away * 2.0 / abs(PROJECTION_MATRIX[1][1]) / VIEWPORT_SIZE.y;
	float want = min(0.036, 0.014 * away) * (1.0 - 0.75 * UV.y);
	float half_ = max(want, 1.0 * px);
	there = min(want / px, 1.0) * smoothstep(0.02, 0.2, turned);
	x = UV.x * 2.0 - 1.0;
	back = UV.y;
	VERTEX = (VIEW_MATRIX * vec4(p + side / max(turned, 1e-4) * half_ * x, 1.0)).xyz;
	Z_CLIP_SCALE = near_hands(away);
}

void fragment() {
	float k = max(1.0 - x * x, 0.0);
	float fade = max(1.0 - back, 0.0);
	// A soft veil with a fine bright thread in it, which is gone sooner.
	float veil = k * k * k * fade * fade * 0.30;
	float thread = exp(-x * x * 40.0) * fade * fade * fade * 0.55;
	ALBEDO = (glow_color * veil + mix(gold, pale, fade) * thread) * strength * max(there, 0.0);
}
