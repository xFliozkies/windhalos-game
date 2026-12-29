shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// It covers a part of what is behind it, or it would turn white before a bright sky.
// Light with a body: the tubes of the beam, the glow round the sun, the shine of a throw. Brightest where one looks through most of it.
#include "desert.gdshaderinc"
uniform vec3 tint = vec3(1.0, 0.62, 0.22);
uniform float hard = 2.0;  // how quickly it fades towards its rim
uniform float runs = 0.0;  // streaks that fall down a tube
uniform float power = 1.0;
instance uniform float opacity = 1.0;

void fragment() {
	float facing = abs(dot(normalize(NORMAL), VIEW)), n = 1.0;
	if (runs > 0.0)
		n = 0.45 + 0.9 * texture(noise, vec2(UV.x * 3.0 + TIME * 0.35, UV.y * 1.5 - TIME * runs)).r * (0.6 + 0.8 * texture(noise, vec2(UV.x * 7.0 - TIME * 0.6, UV.y * 5.0 - TIME * runs * 2.0)).g);
	float much = power * opacity * pow(facing, hard) * n * soft(SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.8);
	ALBEDO = tint * much;
	ALPHA = clamp(much * 0.8, 0.0, 1.0);
}
