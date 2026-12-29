shader_type canvas_item;
// Sand that streams over the whole picture while the arena of Dominion opens and closes. At much = 1 nothing is seen through it: then the player is moved.
uniform float much = 0.0;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
global uniform vec4 day_tint;

void fragment() {
	float wide = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 p = vec2(UV.x * wide, UV.y), q = p - vec2(wide * 0.5, 0.5);
	float r = length(q), turn = atan(q.y, q.x) / TAU;
	float bow = p.y + 0.10 * sin(p.x * 2.2 - TIME * 1.7);  // the wind bends it
	float a = textureLod(grain, vec2(p.x * 0.16 - TIME * 1.1, bow * 1.3 + TIME * 0.10), 1.0).r;
	float b = textureLod(grain, vec2(p.x * 0.34 - TIME * 2.3, bow * 5.0 - TIME * 0.15), 0.0).g;
	float c = textureLod(grain, vec2(turn * 2.0 - TIME * 0.5, r * 0.6 - TIME * 0.35), 0.0).r;
	float n = a * 0.45 + b * 0.35 + c * 0.20;
	float comes = much * 1.7 - 0.7 + (n - 0.5) * 1.6 + (r - 0.6) * 0.7 * (1.0 - much);  // from the rim of the picture inwards
	float thick = max(smoothstep(-0.35, 0.85, comes) * step(0.001, much), smoothstep(0.93, 1.0, much));
	vec3 light = 0.16 + 0.84 * clamp(day_tint.rgb, 0.0, 1.0);
	COLOR = vec4(vec3(0.86, 0.60, 0.33) * mix(0.55, 1.12, n) * light, thick);
}
