shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;
// The sand of a storm in the eyes (Sandstorm): it hides what is far, not what is near. Drawn before the rings of the warnings, so these stay clear.
// Nothing of it hangs on the screen: the eye looks through some layers of dust, and each asks for the place in the world. There streaks of sand race round the middle of the storm, near ones quickly past the eyes, far ones close together. Colors as in zone.gdshader.
#include "desert.gdshaderinc"
uniform float much = 0.0;
uniform vec3 mid = vec3(0.0);  // round this it turns
uniform int looks = 8;  // so many layers

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float streaks(vec3 q, float blur) {  // long along the wind, thin across it. Whole numbers of turns: no seam behind the middle
	float turn = atan(q.z, q.x) / TAU, r = length(q.xz);
	float wide = textureLod(noise, vec2(turn * 2.0 - TIME * 0.42, q.y * 0.16 + r * 0.11), blur).r;
	float fine = textureLod(noise, vec2(turn * 3.0 - TIME * 0.95, q.y * 0.52 - r * 0.29 + 0.37), blur).g;
	return smoothstep(0.34, 0.68, wide * 0.55 + fine * 0.45);
}

void fragment() {
	float d = texture(depth_map, SCREEN_UV).r;
	vec3 v = behind(SCREEN_UV, INV_PROJECTION_MATRIX), way = normalize((INV_VIEW_MATRIX * vec4(v, 0.0)).xyz);
	float far = d <= 0.0 ? 1000.0 : length(v), left = 1.0, near = 0.9;
	float grows = pow(24.0, 1.0 / float(looks));  // the layers reach from 0.9 to 22 m
	vec3 haze = vec3(0.92, 0.43, 0.17) * (0.08 + 0.52 * clamp(day_tint.rgb, 0.0, 1.0)), sum = vec3(0.0);
	for (int i = 0; i < looks; i++) {
		float next = near * grows, at = mix(near, next, 0.5);
		float part = clamp((far - near) / (next - near), 0.0, 1.0) * (next - near);  // what stands in a layer is hidden only by the sand before it
		float s = streaks(CAMERA_POSITION_WORLD + way * at - mid, clamp(log2(at * 0.5), 0.0, 3.0));
		float a = 1.0 - exp(-part * mix(0.05, 0.34, s) * smoothstep(0.6, 4.0, at));
		sum += haze * mix(0.55, 1.12, s) * a * left;
		left *= 1.0 - a;
		near = next;
	}
	ALBEDO = sum / max(1.0 - left, 1e-3);
	ALPHA = much * (1.0 - left) * 0.97;
}
