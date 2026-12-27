// What a badly hurt player sees: the edges of the picture lose their color and grow dark, a little more with every beat. And at death all of it.
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D picture : hint_screen_texture, filter_linear;
uniform float hurt = 0.0; // 0 to 1
uniform float beat = 0.0;
uniform float struck = 0.0; // a blow, for a moment
uniform float gone = 0.0; // the whole picture without color
uniform float dark = 0.0;
uniform float flash = 0.0;
uniform vec3 keeps = vec3(0.5, 0.87, 0.2); // where the shard is on the picture, and how far round it what is red stays red: the last color there is

void fragment() {
	vec3 c = textureLod(picture, SCREEN_UV, 0.0).rgb;
	vec2 q = (SCREEN_UV - 0.5) * vec2(1.75, 1.55);
	float r = length(q);
	float gray = dot(c, vec3(0.30, 0.58, 0.12));
	float edge = smoothstep(1.05 - 0.75 * hurt - 0.06 * beat * hurt, 1.35 - 0.35 * hurt, r + 0.25 * hurt);
	float shard = smoothstep(0.10, 0.28, c.r - max(c.g, c.b)) * (1.0 - smoothstep(keeps.z * 0.7, keeps.z, length((SCREEN_UV - keeps.xy) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0))));
	vec3 before = c;
	c = mix(c, vec3(gray) * vec3(1.0, 0.95, 0.94), clamp(edge * step(0.001, hurt) + gone, 0.0, 1.0));
	c *= 1.0 - edge * hurt * (0.45 + 0.20 * beat);
	c = mix(c, before, shard);
	float red = smoothstep(0.55, 1.25, r) * struck;
	c = mix(c, vec3(0.42, 0.015, 0.012), red * 0.55);
	c = mix(c, vec3(0.012, 0.008, 0.010), clamp(dark * (0.55 + 0.9 * r) * (1.0 - 0.5 * shard * (1.0 - dark)), 0.0, 1.0));
	COLOR = vec4(mix(c, vec3(1.0, 0.90, 0.85), flash), 1.0);
}
